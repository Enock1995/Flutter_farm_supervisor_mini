// lib/widgets/backup_restore_card.dart
// Developed by Sir Enocks — Cor Technologies

import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_theme.dart';
import '../services/backup_service.dart';

class BackupRestoreCard extends StatefulWidget {
  const BackupRestoreCard({super.key});

  @override
  State<BackupRestoreCard> createState() => _BackupRestoreCardState();
}

class _BackupRestoreCardState extends State<BackupRestoreCard> {
  bool _busy = false;

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? AppColors.error : AppColors.success,
    ));
  }

  Future<void> _backup() async {
    setState(() => _busy = true);
    try {
      final file = await BackupService.createBackup();
      await BackupService.shareBackup(file);
    } catch (_) {
      _toast('Could not create the backup. Please try again.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.any);
    final path = picked?.files.single.path;
    if (path == null) return;

    setState(() => _busy = true);
    final file = File(path);
    final problem = await BackupService.validateBackup(file);
    if (!mounted) return;
    setState(() => _busy = false);
    if (problem != null) {
      _toast(problem, error: true);
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore this backup?'),
        content: const Text(
          'ALL accounts and records currently on this phone will be replaced '
          'by the contents of the backup. This cannot be undone. The app '
          'will close when it is finished.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Restore',
                  style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await BackupService.restoreFrom(file);
    } catch (_) {
      if (mounted) setState(() => _busy = false);
      _toast('Restore failed. Your existing data was kept.', error: true);
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Restore complete'),
          content: const Text(
              'Your data has been restored. The app will now close. Open it '
              'again and log in.'),
          actions: [
            TextButton(
              onPressed: () => SystemNavigator.pop(),
              child: const Text('Close app'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(minimumSize: const Size(0, 44));
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.backup_outlined,
                color: AppColors.primary, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Backup and restore',
                      style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary)),
                  Text(
                    'Save a copy of your data to Google Drive, WhatsApp or '
                    'your files. It includes every account and record on this '
                    'phone but not photos. Keep the file private.',
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 12),
          if (_busy)
            const Center(
                child: Padding(
                    padding: EdgeInsets.all(8),
                    child: CircularProgressIndicator()))
          else
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: style,
                  onPressed: _backup,
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: const Text('Back up'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: style,
                  onPressed: _restore,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Restore'),
                ),
              ),
            ]),
        ],
      ),
    );
  }
}
