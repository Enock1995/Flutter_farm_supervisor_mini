// lib/widgets/reminder_sync.dart
// Developed by Sir Enocks — Cor Technologies
// When the dashboard opens: asks for notification permission (once) and makes
// sure reminders match the tasks in the farm calendar.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/notification_service.dart';

class ReminderSync extends StatefulWidget {
  final Widget child;
  const ReminderSync({super.key, required this.child});

  @override
  State<ReminderSync> createState() => _ReminderSyncState();
}

class _ReminderSyncState extends State<ReminderSync> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    if (!mounted) return;
    final userId = context.read<AuthProvider>().user?.userId;
    if (userId == null) return;
    final service = NotificationService.instance;
    try {
      await service.init();
      // Give the terms / update boxes time to appear first.
      await Future.delayed(const Duration(seconds: 3));
      if (!mounted) return;
      // Only ask when the dashboard is the top screen (no other box open).
      if (ModalRoute.of(context)?.isCurrent ?? false) {
        await service.askPermissionIfNeeded(context);
      }
      await service.syncFromDatabase(userId);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
