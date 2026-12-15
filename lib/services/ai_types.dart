// lib/services/ai_types.dart
// Developed by Sir Enocks — Cor Technologies
//
// Shared types for the AI layer. AiService builds requests in a simple
// "messages" format; AiRequest.fromBody turns that into a provider-neutral
// request that every provider client understands.

import 'dart:convert';

class AiImage {
  final String mime;
  final String data; // base64
  const AiImage(this.mime, this.data);
}

class AiTurn {
  final bool isUser;
  final String text;
  final List<AiImage> images;
  const AiTurn(this.isUser, this.text, [this.images = const []]);
}

class AiRequest {
  final String? system;
  final List<AiTurn> turns;
  final bool wantsJson;
  final int maxTokens;
  const AiRequest({
    this.system,
    required this.turns,
    this.wantsJson = false,
    this.maxTokens = 0,
  });

  bool get hasImages => turns.any((t) => t.images.isNotEmpty);

  factory AiRequest.fromBody(String body) {
    final m = jsonDecode(body) as Map<String, dynamic>;
    final turns = <AiTurn>[];
    for (final raw in (m['messages'] as List)) {
      final msg = raw as Map<String, dynamic>;
      final isUser = msg['role'] != 'assistant';
      final c = msg['content'];
      final texts = <String>[];
      final images = <AiImage>[];
      if (c is String) {
        texts.add(c);
      } else if (c is List) {
        for (final b in c) {
          final block = b as Map<String, dynamic>;
          if (block['type'] == 'text') {
            texts.add('${block['text']}');
          } else if (block['type'] == 'image') {
            final s = block['source'] as Map<String, dynamic>;
            images.add(AiImage('${s['media_type']}', '${s['data']}'));
          }
        }
      }
      final text = texts.join('\n');
      if (text.isEmpty && images.isEmpty) continue;
      turns.add(AiTurn(isUser, text, images));
    }
    // A conversation must start with a user turn.
    while (turns.isNotEmpty && !turns.first.isUser) {
      turns.removeAt(0);
    }
    final sys = m['system'];
    final lastText = turns.isEmpty ? '' : turns.last.text;
    return AiRequest(
      system: (sys is String && sys.trim().isNotEmpty) ? sys : null,
      turns: turns,
      // Prompts that demand a JSON-only answer say so.
      wantsJson: sys == null && lastText.contains('valid JSON'),
      maxTokens: (m['max_tokens'] as num?)?.toInt() ?? 0,
    );
  }
}

class AiResult {
  final String? text;
  final int status; // HTTP-like: 200 ok, 429 busy, 401/403 key, 0 network
  final String note; // technical detail, shown only on the admin test screen
  const AiResult.ok(String t)
      : text = t,
        status = 200,
        note = 'ok';
  const AiResult.fail(this.status, this.note) : text = null;
  bool get ok => text != null;
}

abstract class AiClient {
  String get id;
  String get label;
  String get signupHint;
  Future<AiResult> generate(AiRequest req, String apiKey, AiDeadline dl);
}

/// A shared time budget so several provider attempts still finish inside the
/// 30 s / 45 s timeouts used by AiService.
class AiDeadline {
  final Stopwatch _sw = Stopwatch()..start();
  final Duration total;
  AiDeadline(this.total);
  Duration get remaining => total - _sw.elapsed;
  bool get exhausted => remaining < const Duration(seconds: 3);
  Duration attempt(Duration max) => remaining < max ? remaining : max;
}

/// Short error text from a provider's JSON error body.
String briefError(String body) {
  try {
    final m = jsonDecode(body);
    if (m is Map && m['error'] is Map) {
      final msg = '${(m['error'] as Map)['message']}';
      return msg.length > 140 ? '${msg.substring(0, 140)}…' : msg;
    }
    if (m is Map && m['error'] != null) return '${m['error']}';
  } catch (_) {}
  return body.length > 100 ? '${body.substring(0, 100)}…' : body;
}
