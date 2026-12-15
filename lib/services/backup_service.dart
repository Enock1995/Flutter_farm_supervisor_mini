// lib/services/backup_service.dart
// Developed by Sir Enocks — Cor Technologies
//
// Backup = a copy of the app's SQLite database file that the user shares to
// Google Drive, WhatsApp, Files, etc. Restore = pick that file and replace the
// current database with it. Photos are NOT included (they are separate files).

import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';
import 'database_service.dart';

class BackupService {
  static const String extension = 'agricbackup';

  /// Copies the database to a temporary file and returns it.
  static Future<File> createBackup() async {
    final dbs = DatabaseService();
    await dbs.checkpoint();
    final src = File(await dbs.databaseFilePath());
    final dir = await getTemporaryDirectory();
    final d = DateTime.now();
    final stamp =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final dest = File(p.join(dir.path, 'AgricAssistZW-backup-$stamp.$extension'));
    if (await dest.exists()) await dest.delete();
    return src.copy(dest.path);
  }

  /// Opens the system share sheet so the user can save or send the backup.
  static Future<void> shareBackup(File file) async {
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/octet-stream')],
      subject: 'AgricAssist ZW backup',
      text: 'AgricAssist ZW backup. Keep this file private: it contains '
          'account and farm data.',
    );
  }

  /// Returns null when the file is a usable backup, otherwise a message to
  /// show the user.
  static Future<String?> validateBackup(File f) async {
    const notBackup = 'This file is not an AgricAssist ZW backup.';
    Database? db;
    try {
      if (await f.length() < 4096) return notBackup;
      final header = await f.openRead(0, 16).first;
      if (String.fromCharCodes(header) != 'SQLite format 3\u0000') {
        return notBackup;
      }
      db = await openDatabase(f.path, readOnly: true);
      final users = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'users'");
      if (users.isEmpty) return notBackup;
      final check = await db.rawQuery('PRAGMA integrity_check');
      if (check.isEmpty || check.first.values.first != 'ok') {
        return 'This backup file is damaged.';
      }
      final v = (await db.rawQuery('PRAGMA user_version'))
          .first
          .values
          .first as int;
      if (v > DatabaseService.schemaVersion) {
        return 'This backup was made by a newer version of the app. '
            'Please update the app first.';
      }
      return null;
    } catch (_) {
      return 'Could not read this file.';
    } finally {
      try {
        await db?.close();
      } catch (_) {}
    }
  }

  /// Replaces the current database with [picked]. The caller must close the
  /// app afterwards. If copying fails, the previous data is put back.
  static Future<void> restoreFrom(File picked) async {
    final dbs = DatabaseService();
    final target = await dbs.databaseFilePath();
    final safety = File('$target.before_restore');
    await dbs.closeDatabase();
    try {
      if (await File(target).exists()) {
        await File(target).copy(safety.path);
      }
      for (final suffix in ['-wal', '-shm', '-journal']) {
        final side = File('$target$suffix');
        if (await side.exists()) await side.delete();
      }
      await picked.copy(target);
    } catch (e) {
      if (await safety.exists()) await safety.copy(target);
      rethrow;
    }
  }
}
