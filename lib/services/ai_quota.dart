// lib/services/ai_quota.dart
// Developed by Sir Enocks — Cor Technologies
//
// Limits how many AI answers one phone can use per day, so a few heavy users
// cannot use up the shared free Gemini quota. Change the limit at build time:
//   --dart-define=AI_DAILY_LIMIT=30
// Only answers that succeed are counted.

import 'package:shared_preferences/shared_preferences.dart';

class AiQuota {
  static const int dailyLimit =
      int.fromEnvironment('AI_DAILY_LIMIT', defaultValue: 20);

  static String _key() {
    final d = DateTime.now();
    return 'ai_used_${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
  }

  /// Reserves one use. Returns false when today's limit is reached.
  static Future<bool> tryConsume() async {
    final prefs = await SharedPreferences.getInstance();
    final used = prefs.getInt(_key()) ?? 0;
    if (used >= dailyLimit) return false;
    await prefs.setInt(_key(), used + 1);
    return true;
  }

  /// Gives a reserved use back (the request failed).
  static Future<void> refund() async {
    final prefs = await SharedPreferences.getInstance();
    final used = prefs.getInt(_key()) ?? 0;
    if (used > 0) await prefs.setInt(_key(), used - 1);
  }

  static Future<int> remainingToday() async {
    final prefs = await SharedPreferences.getInstance();
    final left = dailyLimit - (prefs.getInt(_key()) ?? 0);
    return left < 0 ? 0 : left;
  }
}
