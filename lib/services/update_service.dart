// lib/services/update_service.dart
// Developed by Sir Enocks — Cor Technologies
//
// Tells users when a new version is on Google Play and, after some time,
// makes old versions obsolete (like WhatsApp).
//
// Two sources are combined:
//  1. Google Play in-app updates (flexible = download while using the app,
//     immediate = full-screen and blocking). Works only for installs that came
//     from Google Play.
//  2. A small JSON file on your website that YOU edit (see docs/UPDATES.md):
//       { "latest_build": 2, "min_build": 1, "message": "" }
//     - latest_build: newest build number on Play -> friendly "Update" prompt
//     - min_build:    anything older is obsolete -> blocking "Update required"
//
// A version also becomes obsolete automatically when Play reports that the
// update has been waiting for more than [forceAfterStalenessDays] days.
// Every failure is swallowed, so a network problem can never lock a user out.

import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class _RemoteConfig {
  final int latestBuild;
  final int minBuild;
  final String message;
  final DateTime? expiresOn; // end of this day, local time
  const _RemoteConfig(
      this.latestBuild, this.minBuild, this.message, this.expiresOn);
}

String _fmtDate(DateTime d) {
  const m = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}

class UpdateService {
  static const String configUrl =
      'https://www.sect.co.zw/projects/agricassist/app-config.json';

  /// Play reports an update has been waiting this long -> version is obsolete.
  static const int forceAfterStalenessDays = 45;

  /// After tapping "Later", do not ask again for this many days.
  static const int snoozeDays = 2;

  static const Duration recheckEvery = Duration(hours: 6);

  static bool _busy = false;
  static bool _blockingShown = false;
  static DateTime? _lastCheck;

  static Future<void> check(BuildContext context, {bool force = false}) async {
    if (!Platform.isAndroid) return;
    if (_busy || _blockingShown) return;
    final last = _lastCheck;
    if (!force &&
        last != null &&
        DateTime.now().difference(last) < recheckEvery) {
      return;
    }
    _busy = true;
    _lastCheck = DateTime.now();
    try {
      final pkg = await PackageInfo.fromPlatform();
      final installed = int.tryParse(pkg.buildNumber) ?? 0;
      final remote = await _fetchRemote();

      AppUpdateInfo? play;
      try {
        play = await InAppUpdate.checkForUpdate();
      } catch (_) {
        play = null; // not installed from Play, or Play unavailable
      }
      if (!context.mounted) return;

      final playHasUpdate =
          play?.updateAvailability == UpdateAvailability.updateAvailable;
      final staleDays = play?.clientVersionStalenessDays ?? 0;
      final priority = play?.updatePriority ?? 0;
      final belowMin = remote != null && installed < remote.minBuild;
      final remoteNewer = remote != null && installed < remote.latestBuild;

      // Countdown: the website file can say "builds older than latest stop
      // working on this date".
      final expiresOn = remote?.expiresOn;
      final expired = remoteNewer &&
          expiresOn != null &&
          DateTime.now().isAfter(expiresOn);
      final daysLeft = (remoteNewer && expiresOn != null && !expired)
          ? expiresOn.difference(DateTime.now()).inDays + 1
          : null;

      // Obsolete only when an update really exists for this user, so a typo
      // in the JSON can never lock everyone out of an app that is current.
      final mustUpdate = (playHasUpdate &&
              (belowMin ||
                  expired ||
                  priority >= 4 ||
                  staleDays >= forceAfterStalenessDays)) ||
          (play == null && (belowMin || expired));

      if (mustUpdate) {
        await _showBlocking(context, pkg.packageName, play, remote?.message,
            expiredOn: expired ? expiresOn : null);
        return;
      }

      final optional = playHasUpdate || (play == null && remoteNewer);
      if (optional) {
        final build = playHasUpdate
            ? (play?.availableVersionCode ?? 0)
            : (remote?.latestBuild ?? 0);
        await _showOptional(
            context, pkg.packageName, play, remote?.message, build,
            daysLeft: daysLeft, expiresOn: expiresOn);
      }
    } catch (_) {
      // Never let an update check break the app.
    } finally {
      _busy = false;
    }
  }

  static Future<_RemoteConfig?> _fetchRemote() async {
    try {
      final hour = DateTime.now().millisecondsSinceEpoch ~/ 3600000;
      final r = await http
          .get(Uri.parse('$configUrl?v=$hour'))
          .timeout(const Duration(seconds: 6));
      if (r.statusCode != 200) return null;
      final m = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final d = DateTime.tryParse('${m['expires_on'] ?? ''}');
      return _RemoteConfig(
        (m['latest_build'] as num?)?.toInt() ?? 0,
        (m['min_build'] as num?)?.toInt() ?? 0,
        (m['message'] as String?) ?? '',
        d == null ? null : DateTime(d.year, d.month, d.day, 23, 59, 59),
      );
    } catch (_) {
      return null;
    }
  }

  // ── Blocking: version is obsolete ─────────────────────────────────────
  static Future<void> _showBlocking(BuildContext context, String packageName,
      AppUpdateInfo? play, String? message,
      {DateTime? expiredOn}) async {
    _blockingShown = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Update required'),
          content: Text(
            (message != null && message.trim().isNotEmpty)
                ? message
                : expiredOn != null
                    ? 'This version of AgricAssist ZW stopped working on '
                        '${_fmtDate(expiredOn)}. Please update to keep using '
                        'the app.'
                    : 'This version of AgricAssist ZW is out of date and is no '
                        'longer supported. Please update to keep using the app.',
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => _startUpdate(packageName, play),
              child: const Text('Update now'),
            ),
          ],
        ),
      ),
    );
    _blockingShown = false;
  }

  static Future<void> _startUpdate(
      String packageName, AppUpdateInfo? play) async {
    try {
      if (play != null &&
          play.updateAvailability == UpdateAvailability.updateAvailable &&
          play.immediateUpdateAllowed) {
        await InAppUpdate.performImmediateUpdate();
        return;
      }
    } catch (_) {}
    await openStore(packageName);
  }

  // ── Friendly prompt: a newer version exists ───────────────────────────
  static Future<void> _showOptional(BuildContext context, String packageName,
      AppUpdateInfo? play, String? message, int build,
      {int? daysLeft, DateTime? expiresOn}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'update_snooze_until_$build';
    final until = prefs.getInt(key) ?? 0;
    // In the last week before the cutoff, ask every time.
    final urgent = daysLeft != null && daysLeft <= 7;
    if (!urgent && DateTime.now().millisecondsSinceEpoch < until) return;
    if (!context.mounted) return;

    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New version available'),
        content: Text(
          [
            if (daysLeft != null && expiresOn != null)
              'This version stops working on ${_fmtDate(expiresOn)} '
                  '($daysLeft ${daysLeft == 1 ? 'day' : 'days'} left). '
                  'Please update before then.',
            (message != null && message.trim().isNotEmpty)
                ? message
                : 'A new version of AgricAssist ZW is ready, with improvements '
                    'and fixes. Update now?',
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Later')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Update'),
          ),
        ],
      ),
    );

    if (go != true) {
      await prefs.setInt(
          key,
          DateTime.now()
              .add(const Duration(days: snoozeDays))
              .millisecondsSinceEpoch);
      return;
    }

    if (play != null &&
        play.updateAvailability == UpdateAvailability.updateAvailable &&
        play.flexibleUpdateAllowed) {
      try {
        final result = await InAppUpdate.startFlexibleUpdate();
        if (result == AppUpdateResult.success && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: const Text('Update downloaded.'),
            duration: const Duration(days: 1),
            action: SnackBarAction(
              label: 'RESTART',
              onPressed: () {
                InAppUpdate.completeFlexibleUpdate();
              },
            ),
          ));
        }
        return;
      } catch (_) {}
    }
    await openStore(packageName);
  }

  static Future<void> openStore(String packageName) async {
    try {
      final ok = await launchUrl(
          Uri.parse('market://details?id=$packageName'),
          mode: LaunchMode.externalApplication);
      if (ok) return;
    } catch (_) {}
    try {
      await launchUrl(
          Uri.parse('https://play.google.com/store/apps/details?id=$packageName'),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
  }
}
