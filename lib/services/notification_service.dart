// lib/services/notification_service.dart
// Developed by Sir Enocks — Cor Technologies
//
// Reminders for tasks in the Farm Calendar. Everything is scheduled on the
// phone (nothing is sent to any server). Reminders are "inexact": Android may
// deliver them a few minutes late to save battery, but they need no special
// alarm permission.

import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'database_service.dart';
import 'farm_calendar_service.dart';

class ReminderPrefs {
  final bool enabled;
  final int hour;
  final int minute;
  final bool eveningBefore;
  const ReminderPrefs(this.enabled, this.hour, this.minute, this.eveningBefore);
  TimeOfDay get time => TimeOfDay(hour: hour, minute: minute);
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'farm_task_reminders';
  static const String _kEnabled = 'reminders_enabled';
  static const String _kHour = 'reminders_hour';
  static const String _kMinute = 'reminders_minute';
  static const String _kEvening = 'reminders_evening_before';
  static const String _kAsked = 'reminders_permission_asked';

  /// Android keeps a limited number of scheduled alarms; stay well below it.
  static const int _maxScheduled = 120;
  static const int _horizonDays = 60;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (_ready || !Platform.isAndroid) return;
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_agric'),
    ));
    _ready = true;
  }

  // ── settings ──────────────────────────────────────────────────────────
  Future<ReminderPrefs> loadPrefs() async {
    final p = await SharedPreferences.getInstance();
    return ReminderPrefs(
      p.getBool(_kEnabled) ?? true,
      p.getInt(_kHour) ?? 7,
      p.getInt(_kMinute) ?? 0,
      p.getBool(_kEvening) ?? true,
    );
  }

  Future<void> savePrefs(ReminderPrefs v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kEnabled, v.enabled);
    await p.setInt(_kHour, v.hour);
    await p.setInt(_kMinute, v.minute);
    await p.setBool(_kEvening, v.eveningBefore);
  }

  // ── permission (Android 13+ asks the user) ────────────────────────────
  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  Future<bool> notificationsAllowed() async {
    if (!Platform.isAndroid) return false;
    await init();
    return await _android?.areNotificationsEnabled() ?? false;
  }

  Future<bool> requestPermission() async {
    if (!Platform.isAndroid) return false;
    await init();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  /// Shows our own explanation once, then Android's permission box.
  Future<void> askPermissionIfNeeded(BuildContext context) async {
    if (!Platform.isAndroid) return;
    await init();
    final prefs = await loadPrefs();
    if (!prefs.enabled || await notificationsAllowed()) return;
    final sp = await SharedPreferences.getInstance();
    if (sp.getBool(_kAsked) ?? false) return;
    if (!context.mounted) return;

    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Allow farm reminders?'),
        content: const Text(
          'AgricAssist ZW can remind you about tasks in your farm calendar, '
          'such as spraying, irrigation and livestock jobs. Reminders are '
          'created on your phone. Nothing is sent to us.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Not now')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Allow'),
          ),
        ],
      ),
    );
    await sp.setBool(_kAsked, true);
    if (yes == true) await requestPermission();
  }

  // ── scheduling ────────────────────────────────────────────────────────
  NotificationDetails _details() => const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Farm task reminders',
          channelDescription: 'Reminders for tasks in your farm calendar',
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_agric',
          color: Color(0xFF2D6A4F),
        ),
      );

  /// A number that is the same on every run (String.hashCode is not).
  int _stableId(String s) {
    var h = 0x811c9dc5;
    for (final b in utf8.encode(s)) {
      h ^= b;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h & 0x3FFFFFFF;
  }

  tz.TZDateTime _at(DateTime local) {
    final u = local.toUtc();
    return tz.TZDateTime.utc(
        u.year, u.month, u.day, u.hour, u.minute, u.second);
  }

  Future<void> _schedule(
      int id, String title, String body, DateTime whenLocal) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      _at(whenLocal),
      _details(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> _queue = Future.value();

  /// Replaces every scheduled reminder with the current open tasks. Calls are
  /// run one after another so quick changes can never overlap.
  Future<void> syncTasks(List<CalendarTask> tasks) {
    final next = _queue.then((_) => _doSync(tasks));
    _queue = next.catchError((_) {});
    return next;
  }

  Future<void> _doSync(List<CalendarTask> tasks) async {
    if (!Platform.isAndroid) return;
    try {
      await init();
      await _plugin.cancelAll();
      final prefs = await loadPrefs();
      if (!prefs.enabled || !await notificationsAllowed()) return;

      final now = DateTime.now();
      final horizon = now.add(const Duration(days: _horizonDays));
      final open = tasks
          .where((t) => !t.isCompleted && !t.isSmartSuggestion)
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));

      var count = 0;
      for (final t in open) {
        if (count >= _maxScheduled) break;
        final day = DateTime(t.date.year, t.date.month, t.date.day);
        if (day.isAfter(horizon)) continue;
        final base = _stableId(t.id) * 2;
        final title = '${t.categoryEmoji} ${t.title}';
        final detail = (t.description != null && t.description!.trim().isNotEmpty)
            ? t.description!.trim()
            : '${t.category} task';

        final at = DateTime(day.year, day.month, day.day, prefs.hour, prefs.minute);
        if (at.isAfter(now)) {
          await _schedule(base, title, 'Today: $detail', at);
          count++;
        }
        if (prefs.eveningBefore && t.priority == 'high') {
          final eve = DateTime(day.year, day.month, day.day - 1, 18, 0);
          if (eve.isAfter(now)) {
            await _schedule(base + 1, title, 'Tomorrow: $detail', eve);
            count++;
          }
        }
      }
    } catch (_) {
      // Reminders are a convenience; never break the app because of them.
    }
  }

  /// Loads the user's tasks straight from the database and reschedules.
  Future<void> syncFromDatabase(String userId) async {
    if (!Platform.isAndroid) return;
    try {
      final db = await DatabaseService().database;
      final rows = await db.query('farm_calendar_tasks',
          where: 'user_id = ?', whereArgs: [userId]);
      await syncTasks(rows.map(CalendarTask.fromMap).toList());
    } catch (_) {
      // The table is created the first time the calendar is opened.
    }
  }

  Future<void> cancelAll() async {
    if (!Platform.isAndroid) return;
    try {
      await init();
      await _plugin.cancelAll();
    } catch (_) {}
  }

  Future<void> showTest() async {
    await init();
    await _plugin.show(
      990001,
      'Reminders are working',
      'You will get reminders for the tasks in your farm calendar.',
      _details(),
    );
  }
}
