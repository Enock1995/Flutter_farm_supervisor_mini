// lib/services/ai_gateway.dart
// Developed by Sir Enocks — Cor Technologies
//
// The one entry point for every AI call in the app. It tries the configured
// free providers in order (Gemini, Groq, OpenRouter) and uses the next one if a
// provider is busy, out of quota or fails. It returns a response shaped like
//   {"content":[{"type":"text","text":"..."}]}
// so AiService can read the answer the same way for every provider.

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'ai_clients.dart';
import 'ai_keys.dart';
import 'ai_quota.dart';
import 'ai_types.dart';

class AiProviderTest {
  final String label;
  final bool hasKey;
  final bool ok;
  final String detail;
  const AiProviderTest(this.label, this.hasKey, this.ok, this.detail);
}

class AiGateway {
  static final List<AiClient> clients = [
    GeminiClient(),
    GroqClient(),
    OpenRouterClient(),
  ];

  /// What happened on the last request (for the admin test screen).
  static List<String> lastReport = const [];

  static void resetCaches() {
    GeminiClient.reset();
    GroqClient.reset();
    OpenRouterClient.reset();
  }

  static Future<bool> _usable(AiClient c, String key) async =>
      key.isNotEmpty || (c.id == 'gemini' && GeminiClient.hasProxy);

  static Future<http.Response> post(String requestBody) async {
    final req = AiRequest.fromBody(requestBody);

    final active = <MapEntry<AiClient, String>>[];
    for (final c in clients) {
      final key = await AiKeys.get(c.id);
      if (await _usable(c, key)) active.add(MapEntry(c, key));
    }
    if (active.isEmpty) return _resp(503, {'error': 'not_configured'});

    // Per-phone daily limit protects the shared free quotas.
    if (!await AiQuota.tryConsume()) {
      return _resp(429, {'error': 'daily_limit'});
    }

    final dl =
        AiDeadline(Duration(seconds: req.hasImages ? 40 : 27));
    final report = <String>[];
    var sawBusy = false;
    var allAuth = true;
    try {
      for (final e in active) {
        if (dl.exhausted) break;
        final res = await e.key.generate(req, e.value, dl);
        report.add('${e.key.label}: ${res.ok ? 'OK' : res.note}');
        if (res.ok) {
          lastReport = report;
          return _resp(200, {
            'content': [
              {'type': 'text', 'text': res.text}
            ]
          });
        }
        if (res.status == 429) sawBusy = true;
        if (res.status != 401 && res.status != 403) allAuth = false;
      }
    } catch (e) {
      report.add('Unexpected error: ${e.runtimeType}');
      allAuth = false;
    }
    lastReport = report;
    await AiQuota.refund();
    if (sawBusy) return _resp(429, {'error': 'busy'});
    if (allAuth && report.isNotEmpty) return _resp(403, {'error': 'auth'});
    return _resp(502, {'error': 'all_failed'});
  }

  /// Tries each configured provider with a tiny question. Does not use the
  /// daily quota. Used by the admin "Test" button.
  static Future<List<AiProviderTest>> testAll() async {
    resetCaches();
    final out = <AiProviderTest>[];
    for (final c in clients) {
      final key = await AiKeys.get(c.id);
      if (!await _usable(c, key)) {
        out.add(AiProviderTest(c.label, false, false, 'No key set'));
        continue;
      }
      final res = await c.generate(
        const AiRequest(turns: [AiTurn(true, 'Reply with the single word: ready')], maxTokens: 50),
        key,
        AiDeadline(const Duration(seconds: 25)),
      );
      if (res.ok) {
        final t = res.text!.trim().replaceAll('\n', ' ');
        out.add(AiProviderTest(c.label, true, true,
            'Working. It answered: "${t.length > 40 ? t.substring(0, 40) : t}"'));
      } else {
        out.add(AiProviderTest(c.label, true, false, res.note));
      }
    }
    return out;
  }

  /// A short, safe message for the farmer. Never includes server output.
  static String friendlyError(int status, String body) {
    if (status == 429 && body.contains('daily_limit')) {
      return 'You have reached the daily AI limit (${AiQuota.dailyLimit} '
          'answers per day). It resets tomorrow.';
    }
    if (status == 503 && body.contains('not_configured')) {
      return 'AI features are not set up in this version of the app.';
    }
    if (status == 429) {
      return 'The free AI services are busy or at their limit right now. '
          'Please try again in a few minutes.';
    }
    if (status == 403) {
      return 'The AI services refused the request. Please try again later or '
          'update the app.';
    }
    return 'The AI services could not answer right now. Please check your '
        'internet connection and try again.';
  }

  static http.Response _resp(int status, Object body) => http.Response(
        jsonEncode(body),
        status,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
}
