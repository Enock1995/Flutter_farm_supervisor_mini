// lib/services/ai_keys.dart
// Developed by Sir Enocks — Cor Technologies
//
// Where API keys come from, in this order:
//  1. A key the national admin saved on THIS phone (AI settings screen).
//  2. A key compiled into the build with --dart-define / env.json.
// No key is stored in the source code.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AiKeys {
  static const Map<String, String> _compiled = {
    'gemini': String.fromEnvironment('GEMINI_API_KEY'),
    'groq': String.fromEnvironment('GROQ_API_KEY'),
    'openrouter': String.fromEnvironment('OPENROUTER_API_KEY'),
  };

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static final Map<String, String> _runtime = {};
  static bool _loaded = false;

  static Future<void> _load() async {
    if (_loaded) return;
    for (final id in _compiled.keys) {
      try {
        _runtime[id] = (await _storage.read(key: 'ai_key_$id')) ?? '';
      } catch (_) {
        _runtime[id] = '';
      }
    }
    _loaded = true;
  }

  static Future<String> get(String id) async {
    await _load();
    final saved = _runtime[id] ?? '';
    return saved.isNotEmpty ? saved : (_compiled[id] ?? '');
  }

  static Future<void> set(String id, String value) async {
    await _load();
    final v = value.trim();
    _runtime[id] = v;
    try {
      if (v.isEmpty) {
        await _storage.delete(key: 'ai_key_$id');
      } else {
        await _storage.write(key: 'ai_key_$id', value: v);
      }
    } catch (_) {}
  }

  /// 'saved' (on this phone), 'build' (compiled in) or 'none'.
  static Future<String> source(String id) async {
    await _load();
    if ((_runtime[id] ?? '').isNotEmpty) return 'saved';
    if ((_compiled[id] ?? '').isNotEmpty) return 'build';
    return 'none';
  }
}
