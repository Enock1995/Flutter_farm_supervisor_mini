// lib/services/gemini_adapter.dart
// Developed by Sir Enocks — Cor Technologies
//
// Sends the app's AI requests to Google Gemini. It accepts the request shape
// used by AiService (messages / system / max_tokens, with text and base64
// image blocks), converts it to the Gemini generateContent format, and
// returns a response with body {"content":[{"type":"text","text":"..."}]}
// so the existing parsing code in AiService keeps working unchanged.
//
// NO KEY IS STORED IN SOURCE. Supply one of these at build time:
//
//   --dart-define=GEMINI_PROXY_URL=https://your-proxy.example.workers.dev
//       (recommended: the key stays on the server, see tools/gemini-proxy)
//   --dart-define=GEMINI_API_KEY=your_key
//       (simple, but a key inside an app can be extracted by determined users)
//
// Optional: --dart-define=GEMINI_MODEL=gemini-3.5-flash-lite

import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;

class GeminiAdapter {
  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const String _proxyUrl = String.fromEnvironment('GEMINI_PROXY_URL');
  static const String _model = String.fromEnvironment('GEMINI_MODEL',
      defaultValue: 'gemini-3.5-flash-lite');
  static const String _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models';
  // Tried in order if the first model id is not available to this key.
  static const List<String> _fallbackModels = [
    'gemini-3.1-flash-lite',
    'gemini-2.5-flash-lite',
  ];
  static String? _activeModel; // remembers the model that worked

  static bool get isConfigured => _proxyUrl.isNotEmpty || _apiKey.isNotEmpty;

  /// Drop-in replacement for the old Claude HTTP call.
  static Future<http.Response> post(String requestBody) async {
    if (!isConfigured) return _json(503, {'error': 'not_configured'});

    final req = jsonDecode(requestBody) as Map<String, dynamic>;
    final payload = _toGemini(req);

    final headers = <String, String>{'Content-Type': 'application/json'};
    final body = jsonEncode(payload);
    http.Response raw;
    if (_proxyUrl.isNotEmpty) {
      raw = await http.post(Uri.parse(_proxyUrl), headers: headers, body: body);
    } else {
      headers['x-goog-api-key'] = _apiKey;
      final first = _activeModel ?? _model;
      final models = <String>[
        first,
        ...[_model, ..._fallbackModels].where((m) => m != first),
      ];
      raw = http.Response('', 404);
      for (final m in models) {
        raw = await http.post(Uri.parse('$_endpoint/$m:generateContent'),
            headers: headers, body: body);
        // 404 means this model id is not available to this key: try the next.
        if (raw.statusCode != 404) {
          _activeModel = m;
          break;
        }
      }
    }
    if (raw.statusCode != 200) {
      // Never forward the upstream body to the UI.
      return _json(raw.statusCode, {'error': 'upstream'});
    }

    final data = jsonDecode(utf8.decode(raw.bodyBytes, allowMalformed: true))
        as Map<String, dynamic>;
    final candidates = data['candidates'] as List? ?? const [];
    if (candidates.isEmpty) return _json(422, {'error': 'blocked'});

    final content = (candidates.first as Map)['content'] as Map?;
    final parts = content?['parts'] as List? ?? const [];
    final text = parts
        .where((p) => p is Map && p['text'] is String && p['thought'] != true)
        .map((p) => p['text'] as String)
        .join();
    if (text.trim().isEmpty) return _json(422, {'error': 'empty'});

    return _json(200, {
      'content': [
        {'type': 'text', 'text': text}
      ]
    });
  }

  /// A short, safe message for the farmer. Never includes server output.
  static String friendlyError(int status, String body) {
    if (status == 503 && body.contains('not_configured')) {
      return 'AI features are not set up in this version of the app.';
    }
    switch (status) {
      case 400:
        return 'The AI service rejected the request. If this keeps happening, '
            'the AI key in this build may be invalid.';
      case 429:
        return 'The AI service is busy right now (usage limit reached). '
            'Please try again in a minute.';
      case 500:
      case 502:
      case 503:
      case 504:
        return 'The AI service is temporarily unavailable. '
            'Please try again shortly.';
      case 401:
      case 403:
        return 'The AI service refused the request. Please try again later '
            'or update the app.';
      case 404:
        return 'The AI model is currently unavailable. Please try again later.';
      case 422:
        return 'The AI could not answer that request. '
            'Try rephrasing it or using a different photo.';
      default:
        return 'The AI request failed (code $status). Please try again.';
    }
  }

  // ── conversion ────────────────────────────────────────────────────────

  static Map<String, dynamic> _toGemini(Map<String, dynamic> req) {
    final contents = <Map<String, dynamic>>[];

    for (final m in (req['messages'] as List)) {
      final msg = m as Map<String, dynamic>;
      final role = msg['role'] == 'assistant' ? 'model' : 'user';
      final c = msg['content'];
      final parts = <Map<String, dynamic>>[];

      if (c is String) {
        parts.add({'text': c});
      } else if (c is List) {
        for (final b in c) {
          final block = b as Map<String, dynamic>;
          if (block['type'] == 'text') {
            parts.add({'text': block['text']});
          } else if (block['type'] == 'image') {
            final s = block['source'] as Map<String, dynamic>;
            parts.add({
              'inlineData': {'mimeType': s['media_type'], 'data': s['data']}
            });
          }
        }
      }
      if (parts.isNotEmpty) contents.add({'role': role, 'parts': parts});
    }

    // A conversation must start with a user turn.
    while (contents.isNotEmpty && contents.first['role'] == 'model') {
      contents.removeAt(0);
    }

    // Ask for raw JSON when the prompt demands a JSON-only answer.
    var wantsJson = false;
    if (req['system'] == null && contents.isNotEmpty) {
      for (final p in (contents.last['parts'] as List)) {
        final t = (p as Map<String, dynamic>)['text'];
        if (t is String && t.contains('valid JSON')) wantsJson = true;
      }
    }

    final maxTokens = (req['max_tokens'] as num?)?.toInt() ?? 0;
    final payload = <String, dynamic>{
      'contents': contents,
      'generationConfig': {
        // Headroom so a reply is never cut off mid-JSON.
        'maxOutputTokens': math.max(4096, maxTokens),
        if (wantsJson) 'responseMimeType': 'application/json',
      },
    };
    final system = req['system'];
    if (system is String && system.trim().isNotEmpty) {
      payload['systemInstruction'] = {
        'parts': [
          {'text': system}
        ]
      };
    }
    return payload;
  }

  static http.Response _json(int status, Object body) => http.Response(
        jsonEncode(body),
        status,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
}
