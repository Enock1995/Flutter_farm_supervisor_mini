// lib/services/ai_clients.dart
// Developed by Sir Enocks — Cor Technologies
//
// Real clients for free AI providers. Model names change often (providers
// retire models every few months), so none is hard-coded: each client asks the
// provider which models exist and picks suitable ones. A model can be pinned
// with --dart-define=GEMINI_MODEL / GROQ_MODEL / OPENROUTER_MODEL.

import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'ai_types.dart';

// ─────────────────────────────────────────────────────────────────────────
// Google Gemini
// ─────────────────────────────────────────────────────────────────────────
class GeminiClient implements AiClient {
  @override
  String get id => 'gemini';
  @override
  String get label => 'Google Gemini';
  @override
  String get signupHint => 'aistudio.google.com → Get API key (free)';

  static const String _proxyUrl = String.fromEnvironment('GEMINI_PROXY_URL');
  static const String _pinned = String.fromEnvironment('GEMINI_MODEL');
  static const String _base =
      'https://generativelanguage.googleapis.com/v1beta';
  static List<String>? _models;

  static bool get hasProxy => _proxyUrl.isNotEmpty;
  static void reset() => _models = null;

  static double _score(String name) {
    final tier = name.contains('flash-lite')
        ? 3
        : name.contains('flash')
            ? 2
            : 1;
    final v = RegExp(r'gemini-(\d+(?:\.\d+)?)').firstMatch(name);
    final version = v == null ? 0.0 : double.parse(v.group(1)!);
    return tier * 100 + version * 10 - (name.contains('preview') ? 5 : 0);
  }

  Future<List<String>> _candidates(String key, AiDeadline dl) async {
    if (_pinned.isNotEmpty) return [_pinned];
    final cached = _models;
    if (cached != null && cached.isNotEmpty) return cached;

    final scored = <MapEntry<String, double>>[];
    try {
      final r = await http
          .get(Uri.parse('$_base/models?pageSize=200'),
              headers: {'x-goog-api-key': key})
          .timeout(dl.attempt(const Duration(seconds: 8)));
      if (r.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        for (final m in (data['models'] as List? ?? const [])) {
          final map = m as Map<String, dynamic>;
          final name = '${map['name']}'.replaceFirst('models/', '');
          final methods = (map['supportedGenerationMethods'] as List? ??
                  const [])
              .map((e) => '$e')
              .toList();
          if (!methods.contains('generateContent')) continue;
          if (!name.startsWith('gemini-')) continue;
          if (RegExp(
                  r'image|tts|embed|audio|live|native|robotics|computer|aqa|thinking|exp')
              .hasMatch(name)) {
            continue;
          }
          scored.add(MapEntry(name, _score(name)));
        }
      }
    } catch (_) {}
    scored.sort((a, b) => b.value.compareTo(a.value));
    final found = scored.take(4).map((e) => e.key).toList();
    if (found.isEmpty) {
      // Google keeps these aliases pointing at the current models.
      return ['gemini-flash-lite-latest', 'gemini-flash-latest'];
    }
    _models = found;
    return found;
  }

  Map<String, dynamic> _payload(AiRequest req) {
    final contents = <Map<String, dynamic>>[];
    for (final t in req.turns) {
      final parts = <Map<String, dynamic>>[];
      if (t.text.isNotEmpty) parts.add({'text': t.text});
      for (final i in t.images) {
        parts.add({
          'inlineData': {'mimeType': i.mime, 'data': i.data}
        });
      }
      contents.add({'role': t.isUser ? 'user' : 'model', 'parts': parts});
    }
    return {
      'contents': contents,
      'generationConfig': {
        'maxOutputTokens': math.max(4096, req.maxTokens),
        if (req.wantsJson) 'responseMimeType': 'application/json',
      },
      if (req.system != null)
        'systemInstruction': {
          'parts': [
            {'text': req.system}
          ]
        },
    };
  }

  @override
  Future<AiResult> generate(
      AiRequest req, String apiKey, AiDeadline dl) async {
    final payload = jsonEncode(_payload(req));
    final max = Duration(seconds: req.hasImages ? 20 : 12);

    if (hasProxy) {
      return _call(Uri.parse(_proxyUrl),
          {'Content-Type': 'application/json'}, payload, dl.attempt(max), 'proxy');
    }

    final models = await _candidates(apiKey, dl);
    AiResult last = const AiResult.fail(0, 'Gemini: no model available');
    var tried = 0;
    for (final m in models) {
      if (tried >= 3 || dl.exhausted) break;
      tried++;
      final res = await _call(
        Uri.parse('$_base/models/$m:generateContent'),
        {'Content-Type': 'application/json', 'x-goog-api-key': apiKey},
        payload,
        dl.attempt(max),
        m,
      );
      if (res.ok) {
        _models?.remove(m);
        _models?.insert(0, m); // remember the one that worked
        return res;
      }
      last = res;
      if (res.status == 401 || res.status == 403) return res; // bad key
    }
    return last;
  }

  Future<AiResult> _call(Uri uri, Map<String, String> headers, String body,
      Duration timeout, String label) async {
    try {
      final r = await http
          .post(uri, headers: headers, body: body)
          .timeout(timeout);
      final text = utf8.decode(r.bodyBytes, allowMalformed: true);
      if (r.statusCode != 200) {
        return AiResult.fail(
            r.statusCode, '$label → ${r.statusCode}: ${briefError(text)}');
      }
      final data = jsonDecode(text) as Map<String, dynamic>;
      final cands = data['candidates'] as List? ?? const [];
      if (cands.isEmpty) return AiResult.fail(422, '$label → blocked or empty');
      final content = (cands.first as Map)['content'] as Map?;
      final parts = content?['parts'] as List? ?? const [];
      final out = parts
          .where((p) => p is Map && p['text'] is String && p['thought'] != true)
          .map((p) => p['text'] as String)
          .join();
      if (out.trim().isEmpty) return AiResult.fail(422, '$label → empty answer');
      return AiResult.ok(out);
    } catch (e) {
      return AiResult.fail(0, '$label → network problem (${e.runtimeType})');
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────
// OpenAI-compatible providers (Groq, OpenRouter)
// ─────────────────────────────────────────────────────────────────────────
abstract class OpenAiCompatClient implements AiClient {
  String get baseUrl;
  Map<String, String> get extraHeaders => const {};

  /// Best models first. [vision] = the request contains photos.
  Future<List<String>> pickModels(String key, bool vision, AiDeadline dl);

  @override
  Future<AiResult> generate(
      AiRequest req, String apiKey, AiDeadline dl) async {
    final models = await pickModels(apiKey, req.hasImages, dl);
    if (models.isEmpty) {
      return AiResult.fail(
          0,
          '$label: no suitable free model found'
          '${req.hasImages ? ' for photos' : ''}');
    }
    AiResult last = AiResult.fail(0, '$label: no answer');
    var tried = 0;
    for (final m in models) {
      if (tried >= 3 || dl.exhausted) break;
      tried++;
      final res = await _chat(m, req, apiKey, dl);
      if (res.ok) return res;
      last = res;
      if (res.status == 401 || res.status == 403) return res; // bad key
    }
    return last;
  }

  Future<AiResult> _chat(
      String model, AiRequest req, String key, AiDeadline dl) async {
    final msgs = <Map<String, dynamic>>[];
    if (req.system != null) msgs.add({'role': 'system', 'content': req.system});
    for (final t in req.turns) {
      if (!t.isUser) {
        msgs.add({'role': 'assistant', 'content': t.text});
      } else if (t.images.isEmpty) {
        msgs.add({'role': 'user', 'content': t.text});
      } else {
        msgs.add({
          'role': 'user',
          'content': [
            if (t.text.isNotEmpty) {'type': 'text', 'text': t.text},
            for (final i in t.images)
              {
                'type': 'image_url',
                'image_url': {'url': 'data:${i.mime};base64,${i.data}'}
              },
          ],
        });
      }
    }
    final body = jsonEncode({
      'model': model,
      'messages': msgs,
      'max_tokens': math.max(4096, req.maxTokens),
    });
    final timeout = dl.attempt(Duration(seconds: req.hasImages ? 20 : 12));
    try {
      final r = await http
          .post(
            Uri.parse('$baseUrl/chat/completions'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $key',
              ...extraHeaders,
            },
            body: body,
          )
          .timeout(timeout);
      final text = utf8.decode(r.bodyBytes, allowMalformed: true);
      if (r.statusCode != 200) {
        return AiResult.fail(
            r.statusCode, '$label ($model) → ${r.statusCode}: ${briefError(text)}');
      }
      final data = jsonDecode(text) as Map<String, dynamic>;
      if (data['error'] != null) {
        return AiResult.fail(502, '$label ($model) → ${briefError(text)}');
      }
      final choices = data['choices'] as List? ?? const [];
      final content = choices.isEmpty
          ? null
          : ((choices.first as Map)['message'] as Map?)?['content'];
      var out = content is String
          ? content
          : (content is List
              ? content.map((p) => p is Map ? '${p['text'] ?? ''}' : '').join()
              : '');
      // Some reasoning models put their thinking inside <think> tags.
      out = out.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '').trim();
      if (out.isEmpty) return AiResult.fail(422, '$label ($model) → empty answer');
      return AiResult.ok(out);
    } catch (e) {
      return AiResult.fail(
          0, '$label ($model) → network problem (${e.runtimeType})');
    }
  }
}

class GroqClient extends OpenAiCompatClient {
  @override
  String get id => 'groq';
  @override
  String get label => 'Groq';
  @override
  String get signupHint => 'console.groq.com → API Keys (free, no card)';
  @override
  String get baseUrl => 'https://api.groq.com/openai/v1';

  static const String _pinned = String.fromEnvironment('GROQ_MODEL');
  static final Map<bool, List<String>> _cache = {};
  static void reset() => _cache.clear();

  static int _rank(String id) {
    if (id.contains('gpt-oss-120b')) return 100;
    if (id.contains('llama-3.3')) return 90;
    if (id.contains('maverick')) return 85;
    if (id.contains('kimi')) return 80;
    if (id.contains('qwen')) return 70;
    if (id.contains('gpt-oss-20b')) return 60;
    if (id.contains('llama')) return 50;
    return 10;
  }

  @override
  Future<List<String>> pickModels(
      String key, bool vision, AiDeadline dl) async {
    if (_pinned.isNotEmpty) return [_pinned];
    final cached = _cache[vision];
    if (cached != null) return cached;
    final ids = <String>[];
    try {
      final r = await http.get(Uri.parse('$baseUrl/models'),
          headers: {'Authorization': 'Bearer $key'}).timeout(
          dl.attempt(const Duration(seconds: 8)));
      if (r.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        for (final m in (data['data'] as List? ?? const [])) {
          final map = m as Map<String, dynamic>;
          if (map['active'] == false) continue;
          final id = '${map['id']}';
          if (RegExp(
                  r'whisper|tts|orpheus|guard|embed|compound|playai|safeguard|moderation')
              .hasMatch(id)) {
            continue;
          }
          ids.add(id);
        }
      }
    } catch (_) {}
    final ranked = ids
        .where((id) => !vision ||
            RegExp(r'maverick|scout|vision|-vl|llava|pixtral').hasMatch(id))
        .toList()
      ..sort((a, b) => _rank(b).compareTo(_rank(a)));
    final top = ranked.take(3).toList();
    if (top.isNotEmpty) _cache[vision] = top;
    return top;
  }
}

class OpenRouterClient extends OpenAiCompatClient {
  @override
  String get id => 'openrouter';
  @override
  String get label => 'OpenRouter (free models)';
  @override
  String get signupHint => 'openrouter.ai → Keys (free models end in :free)';
  @override
  String get baseUrl => 'https://openrouter.ai/api/v1';
  @override
  Map<String, String> get extraHeaders => const {
        'HTTP-Referer': 'https://www.sect.co.zw/projects/agricassist',
        'X-Title': 'AgricAssist ZW',
      };

  static const String _pinned = String.fromEnvironment('OPENROUTER_MODEL');
  static final Map<bool, List<String>> _cache = {};
  static void reset() => _cache.clear();

  @override
  Future<List<String>> pickModels(
      String key, bool vision, AiDeadline dl) async {
    if (_pinned.isNotEmpty) return [_pinned];
    final cached = _cache[vision];
    if (cached != null) return cached;
    final scored = <MapEntry<String, double>>[];
    try {
      final r = await http
          .get(Uri.parse('$baseUrl/models'))
          .timeout(dl.attempt(const Duration(seconds: 10)));
      if (r.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        for (final m in (data['data'] as List? ?? const [])) {
          final map = m as Map<String, dynamic>;
          final id = '${map['id']}';
          final pricing = map['pricing'] as Map<String, dynamic>?;
          final free = id.endsWith(':free') ||
              (pricing != null &&
                  '${pricing['prompt']}' == '0' &&
                  '${pricing['completion']}' == '0');
          if (!free) continue;
          if (RegExp(r'embed|moderation|guard|audio|tts|lyria|veo').hasMatch(id)) {
            continue;
          }
          final arch = map['architecture'] as Map<String, dynamic>?;
          final inputs = (arch?['input_modalities'] as List? ?? const ['text'])
              .map((e) => '$e')
              .toList();
          final outputs = (arch?['output_modalities'] as List? ?? const ['text'])
              .map((e) => '$e')
              .toList();
          if (!outputs.contains('text') || outputs.contains('image')) continue;
          if (vision && !inputs.contains('image')) continue;
          final ctx = (map['context_length'] as num?)?.toDouble() ?? 0;
          final preferred = RegExp(
                  r'gpt-oss|llama-3\.3|llama-4|gemma-3|gemma-4|qwen3|mistral')
              .hasMatch(id);
          scored.add(MapEntry(id, ctx + (preferred ? 2000000 : 0)));
        }
      }
    } catch (_) {}
    scored.sort((a, b) => b.value.compareTo(a.value));
    final top = scored.take(3).map((e) => e.key).toList();
    if (top.isNotEmpty) _cache[vision] = top;
    return top;
  }
}
