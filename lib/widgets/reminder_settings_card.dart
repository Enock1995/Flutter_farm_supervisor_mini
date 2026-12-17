// lib/widgets/reminder_settings_card.dart
// Developed by Sir Enocks — Cor Technologies

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../constants/app_theme.dart';
import '../providers/auth_provider.dart';
import '../services/notification_service.dart';

class ReminderSettingsCard extends StatefulWidget {
  const ReminderSettingsCard({super.key});

  @override
  State<ReminderSettingsCard> createState() => _ReminderSettingsCardState();
}

class _ReminderSettingsCardState extends State<ReminderSettingsCard> {
  ReminderPrefs? _prefs;
  bool _allowed = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await NotificationService.instance.loadPrefs();
    final a = await NotificationService.instance.notificationsAllowed();
    if (mounted) {
      setState(() {
        _prefs = p;
        _allowed = a;
      });
    }
  }

  Future<void> _apply(ReminderPrefs next) async {
    final service = NotificationService.instance;
    setState(() => _prefs = next);
    await service.savePrefs(next);
    if (next.enabled && !await service.notificationsAllowed()) {
      await service.requestPermission();
    }
    final userId = context.mounted
        ? context.read<AuthProvider>().user?.userId
        : null;
    if (userId != null) await service.syncFromDatabase(userId);
    await _load();
  }

  Future<void> _pickTime() async {
    final p = _prefs;
    if (p == null) return;
    final t = await showTimePicker(context: context, initialTime: p.time);
    if (t == null) return;
    await _apply(ReminderPrefs(p.enabled, t.hour, t.minute, p.eveningBefore));
  }

  @override
  Widget build(BuildContext context) {
    final p = _prefs;
    if (p == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warning.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.notifications_active_outlined,
                color: AppColors.warning, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Task reminders',
                      style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.warning)),
                  Text(
                    'Get a reminder for each open task in your Farm Calendar '
                    '(spraying, irrigation, livestock jobs and more).',
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            Switch(
              value: p.enabled,
              onChanged: (v) =>
                  _apply(ReminderPrefs(v, p.hour, p.minute, p.eveningBefore)),
            ),
          ]),
          if (p.enabled) ...[
            const SizedBox(height: 8),
            InkWell(
              onTap: _pickTime,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Expanded(
                      child: Text('Remind me at',
                          style: AppTextStyles.body)),
                  Text(p.time.format(context),
                      style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary)),
                  const SizedBox(width: 6),
                  const Icon(Icons.edit_outlined,
                      size: 18, color: AppColors.primary),
                ]),
              ),
            ),
            Row(children: [
              Expanded(
                  child: Text(
                      'Also remind me the evening before (6 pm) for '
                      'high-priority tasks',
                      style: AppTextStyles.bodySmall)),
              Switch(
                value: p.eveningBefore,
                onChanged: (v) =>
                    _apply(ReminderPrefs(p.enabled, p.hour, p.minute, v)),
              ),
            ]),
            if (!_allowed) ...[
              const SizedBox(height: 6),
              Text(
                'Notifications are blocked for AgricAssist ZW in Android '
                'settings, so reminders cannot appear.',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.error),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                style:
                    OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => openAppSettings(),
                child: const Text('Open Android settings'),
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: _allowed
                  ? () => NotificationService.instance.showTest()
                  : null,
              icon: const Icon(Icons.notifications_none, size: 18),
              label: const Text('Send a test reminder'),
            ),
          ],
        ],
      ),
    );
  }
}
