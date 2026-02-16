import 'dart:io';
import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pos_desktop/core/database/app_database.dart';
import 'package:pos_desktop/core/services/preferences_service.dart';

class BackupSettings {
  final bool autoBackupEnabled;
  final String autoBackupTime; // HH:mm
  final String? backupDestinationPath;
  final int autoBackupRetentionDays;

  const BackupSettings({
    this.autoBackupEnabled = true,
    this.autoBackupTime = '02:00',
    this.backupDestinationPath,
    this.autoBackupRetentionDays = 7,
  });
}

class BackupService {
  static const lastAutoBackupDateKey = 'last_auto_backup_date';
  static const autoBackupEnabledKey = 'backup_auto_enabled';
  static const autoBackupTimeKey = 'backup_auto_time';
  static const backupDestinationPathKey = 'backup_destination_path';
  static const autoBackupRetentionDaysKey = 'backup_auto_retention_days';

  Future<Directory> _resolvedBackupDirectory(String? destinationPath) async {
    if (destinationPath != null && destinationPath.trim().isNotEmpty) {
      final dir = Directory(destinationPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    }

    final supportDir = await getApplicationSupportDirectory();
    final backupDir = Directory(p.join(supportDir.path, 'backups'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    return backupDir;
  }

  ({int hour, int minute}) _parseAutoTime(String raw) {
    final parts = raw.split(':');
    if (parts.length != 2) return (hour: 2, minute: 0);
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return (hour: 2, minute: 0);
    }
    return (hour: h, minute: m);
  }

  String _dateKey(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}';
  }

  DateTime? _dateFromKey(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parts = value.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  Future<BackupSettings> loadSettings(PreferencesService preferences) async {
    final enabled = await preferences.getBool(autoBackupEnabledKey) ?? true;
    final time = await preferences.getString(autoBackupTimeKey) ?? '02:00';
    final destination = await preferences.getString(backupDestinationPathKey);
    final retention = await preferences.getInt(autoBackupRetentionDaysKey) ?? 7;
    return BackupSettings(
      autoBackupEnabled: enabled,
      autoBackupTime: time,
      backupDestinationPath:
          destination == null || destination.trim().isEmpty
              ? null
              : destination,
      autoBackupRetentionDays: retention.clamp(1, 60),
    );
  }

  Future<void> saveSettings(
    PreferencesService preferences,
    BackupSettings settings,
  ) async {
    await preferences.setBool(autoBackupEnabledKey, settings.autoBackupEnabled);
    await preferences.setString(autoBackupTimeKey, settings.autoBackupTime);
    await preferences.setInt(
      autoBackupRetentionDaysKey,
      settings.autoBackupRetentionDays.clamp(1, 60),
    );
    await preferences.setString(
      backupDestinationPathKey,
      settings.backupDestinationPath?.trim() ?? '',
    );
  }

  /// Creates a compressed backup of the database + product images.
  /// Returns the path of the created .zip file.
  Future<String> createBackup({String? destinationPath}) async {
    final dbPath = await AppDatabase.instance.databasePath;
    final supportDir = await getApplicationSupportDirectory();
    final imagesDir = Directory(p.join(supportDir.path, 'product_images'));

    final archive = Archive();

    // Add database file
    final dbFile = File(dbPath);
    if (await dbFile.exists()) {
      final bytes = await dbFile.readAsBytes();
      archive.addFile(ArchiveFile('pos_desktop.db', bytes.length, bytes));
    }

    // Add product images
    if (await imagesDir.exists()) {
      await for (final entity in imagesDir.list(recursive: true)) {
        if (entity is File) {
          final relPath = p.relative(entity.path, from: supportDir.path);
          final bytes = await entity.readAsBytes();
          archive.addFile(ArchiveFile(relPath, bytes.length, bytes));
        }
      }
    }

    // Write zip
    final backupDir = await _resolvedBackupDirectory(destinationPath);
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final zipPath = p.join(backupDir.path, 'backup_$stamp.zip');
    final encoded = ZipEncoder().encode(archive);
    await File(zipPath).writeAsBytes(encoded);

    // Prune old backups (keep last 10)
    await _pruneBackups(backupDir);

    return zipPath;
  }

  Future<void> ensureDailyAutoBackup(PreferencesService preferences) async {
    await ensureScheduledAutoBackup(preferences);
  }

  Future<void> ensureScheduledAutoBackup(PreferencesService preferences) async {
    final settings = await loadSettings(preferences);
    if (!settings.autoBackupEnabled) return;

    final now = DateTime.now();
    final today = _dateKey(now);
    final todayDate = DateTime(now.year, now.month, now.day);
    final schedule = _parseAutoTime(settings.autoBackupTime);
    final scheduledToday = DateTime(
      now.year,
      now.month,
      now.day,
      schedule.hour,
      schedule.minute,
    );

    final lastDate = await preferences.getString(lastAutoBackupDateKey);
    if (lastDate == today) return;

    final lastRunDate = _dateFromKey(lastDate);
    var shouldRun = !now.isBefore(scheduledToday);
    if (!shouldRun && lastRunDate != null) {
      final daysSinceLast = todayDate.difference(lastRunDate).inDays;
      if (daysSinceLast > 1) {
        shouldRun = true;
      }
    }
    if (!shouldRun) return;

    final rootBackupDir = await _resolvedBackupDirectory(
      settings.backupDestinationPath,
    );
    final autoDir = Directory(p.join(rootBackupDir.path, 'auto'));
    if (!await autoDir.exists()) {
      await autoDir.create(recursive: true);
    }

    await AppDatabase.instance.db.execute('PRAGMA wal_checkpoint(TRUNCATE)');

    final dbPath = await AppDatabase.instance.databasePath;
    final stamp =
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final backupPath = p.join(autoDir.path, 'pos_${today}_$stamp.db');
    await File(dbPath).copy(backupPath);

    await _pruneAutoDbBackups(autoDir, keep: settings.autoBackupRetentionDays);
    await preferences.setString(lastAutoBackupDateKey, today);
  }

  /// Restore from a backup .zip file.
  Future<void> restoreBackup(String zipPath) async {
    final supportDir = await getApplicationSupportDirectory();
    final bytes = await File(zipPath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    // Close current DB
    await AppDatabase.instance.close();

    for (final file in archive) {
      final outPath = p.join(supportDir.path, file.name);
      if (file.isFile) {
        final outFile = File(outPath);
        await outFile.create(recursive: true);
        await outFile.writeAsBytes(file.content as List<int>);
      }
    }

    // Re-open DB
    await AppDatabase.instance.init();
  }

  /// List available backup files.
  Future<List<FileSystemEntity>> listBackups({String? destinationPath}) async {
    final backupDir = await _resolvedBackupDirectory(destinationPath);
    if (!await backupDir.exists()) return [];
    final files =
        await backupDir
            .list()
            .where((e) => e is File && e.path.endsWith('.zip'))
            .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  Future<void> _pruneBackups(Directory dir) async {
    final files =
        await dir
            .list()
            .where((e) => e is File && e.path.endsWith('.zip'))
            .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    if (files.length > 10) {
      for (final old in files.sublist(10)) {
        await old.delete();
      }
    }
  }

  Future<void> _pruneAutoDbBackups(Directory dir, {required int keep}) async {
    final files =
        await dir
            .list()
            .where((e) => e is File && e.path.endsWith('.db'))
            .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    if (files.length > keep) {
      for (final old in files.sublist(keep)) {
        await old.delete();
      }
    }
  }
}
