import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

class BackupDbPreview {
  const BackupDbPreview({
    required this.path,
    required this.tableCounts,
    required this.missingTables,
  });

  final String path;
  final Map<String, int> tableCounts;
  final List<String> missingTables;
}

class BackupService {
  static const lastAutoBackupDateKey = 'last_auto_backup_date';
  static const autoBackupEnabledKey = 'backup_auto_enabled';
  static const autoBackupTimeKey = 'backup_auto_time';
  static const backupDestinationPathKey = 'backup_destination_path';
  static const autoBackupRetentionDaysKey = 'backup_auto_retention_days';

  void _log(String message) {
    debugPrint('[BackupService] $message');
  }

  Future<Directory> _defaultBackupDirectory() async {
    final supportDir = await getApplicationSupportDirectory();
    final backupDir = Directory(p.join(supportDir.path, 'backups'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    return backupDir;
  }

  Future<Directory> _resolvedBackupDirectory(String? destinationPath) async {
    if (destinationPath != null && destinationPath.trim().isNotEmpty) {
      try {
        final dir = Directory(destinationPath);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        await dir.list().take(1).drain<void>();
        return dir;
      } catch (e) {
        _log(
          'Cannot access destination "$destinationPath". Falling back to app backup folder. Error: $e',
        );
      }
    }

    return _defaultBackupDirectory();
  }

  Future<Directory> resolveBackupDirectory({String? destinationPath}) async {
    return _resolvedBackupDirectory(destinationPath);
  }

  Future<Directory> resolveAutoBackupDirectory({
    String? destinationPath,
    bool ensureExists = true,
  }) async {
    final root = await _resolvedBackupDirectory(destinationPath);
    final autoDir = Directory(p.join(root.path, 'auto'));
    if (ensureExists && !await autoDir.exists()) {
      await autoDir.create(recursive: true);
    }
    return autoDir;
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

    // The database runs in WAL mode: recent writes (sometimes including
    // schema-creation DDL on a freshly-seeded db) can sit in the -wal
    // sidecar file for a while before SQLite flushes them into the main
    // file on its own schedule. Reading the main file's raw bytes without
    // checkpointing first can silently produce a backup missing recent
    // data - or, on a lightly-used database, missing whole tables that
    // were never checkpointed at all. ensureScheduledAutoBackup already
    // did this; the manual "Create Backup" button didn't.
    if (AppDatabase.instance.db.isOpen) {
      await AppDatabase.instance.db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
    }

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
    try {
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

      await _pruneAutoDbBackups(
        autoDir,
        keep: settings.autoBackupRetentionDays,
      );
      await preferences.setString(lastAutoBackupDateKey, today);
    } catch (e, st) {
      _log('Auto backup skipped due to error: $e');
      _log(st.toString());
    }
  }

  Future<BackupDbPreview> previewDatabase(String dbPath) async {
    final normalized = dbPath.trim();
    if (normalized.isEmpty) {
      throw FileSystemException('Database path is empty', dbPath);
    }

    final localPreviewDbPath = await _preparePreviewDatabase(normalized);
    _log('Previewing database from local copy: $localPreviewDbPath');

    sqfliteFfiInit();
    // NOT opened readOnly: a standalone copy of a WAL-mode database file
    // (no accompanying -wal/-shm sidecar files, which is exactly what
    // _preparePreviewDatabase above always produces - a plain file copy
    // or a zip extraction) cannot be opened read-only by SQLite at all -
    // it needs write access to set up the shared-memory bookkeeping WAL
    // mode requires, even just to read. Opened readOnly, this call always
    // threw for a real backup, since every backup this app produces is a
    // WAL-mode database. Safe to open writable here since this is always
    // a disposable, already-copied preview file - never the live database.
    final db = await databaseFactoryFfi
        .openDatabase(localPreviewDbPath)
        .catchError((e) {
          _log('Failed to open preview DB "$localPreviewDbPath": $e');
          throw e;
        });

    try {
      final tablesRaw = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      );
      final existingTables =
          tablesRaw.map((row) => row['name'] as String).toSet();

      // 'sales'/'sale_items' were this schema's table names before it was
      // renamed to 'orders'/'order_items' - this list was never updated,
      // so every single backup preview reported them as "missing tables"
      // regardless of how healthy the actual backup was.
      const expectedTables = [
        'users',
        'shop_profile',
        'currencies',
        'categories',
        'brands',
        'products',
        'customers',
        'orders',
        'order_items',
        'order_tenders',
        'due_payments',
        'audit_log',
        'shift_sessions',
        'app_settings',
      ];

      final counts = <String, int>{};
      final missing = <String>[];

      for (final table in expectedTables) {
        if (!existingTables.contains(table)) {
          missing.add(table);
          continue;
        }
        final res = await db.rawQuery('SELECT COUNT(*) AS c FROM $table');
        final count = (res.first['c'] as int?) ?? 0;
        counts[table] = count;
      }

      return BackupDbPreview(
        path: normalized,
        tableCounts: counts,
        missingTables: missing,
      );
    } finally {
      await db.close();
    }
  }

  Future<String> _preparePreviewDatabase(String sourcePath) async {
    final supportDir = await getApplicationSupportDirectory();
    final previewDir = Directory(p.join(supportDir.path, 'backups', 'preview'));
    if (!await previewDir.exists()) {
      await previewDir.create(recursive: true);
    }

    final tempDbPath = p.join(previewDir.path, 'preview_pos_desktop.db');
    final sourceLower = sourcePath.toLowerCase();

    if (sourceLower.endsWith('.zip')) {
      final zipFile = File(sourcePath);
      if (!await zipFile.exists()) {
        throw FileSystemException('Backup zip file not found', sourcePath);
      }
      final zipBytes = await zipFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(zipBytes);
      ArchiveFile? dbEntry;
      for (final entry in archive) {
        if (!entry.isFile) continue;
        final name = entry.name.toLowerCase();
        if (name == 'pos_desktop.db' || name.endsWith('/pos_desktop.db')) {
          dbEntry = entry;
          break;
        }
      }
      if (dbEntry == null) {
        throw FileSystemException(
          'No pos_desktop.db found inside zip',
          sourcePath,
        );
      }
      await File(tempDbPath).writeAsBytes(dbEntry.content as List<int>);
      return tempDbPath;
    }

    final dbFile = File(sourcePath);
    if (!await dbFile.exists()) {
      throw FileSystemException('DB file not found', sourcePath);
    }
    try {
      final handle = dbFile.openSync(mode: FileMode.read);
      handle.closeSync();
    } catch (e) {
      _log('Database file is not readable: $sourcePath. Error: $e');
      throw FileSystemException('DB file is not readable', sourcePath);
    }

    await dbFile.copy(tempDbPath);
    return tempDbPath;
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
    try {
      final backupDir = await _resolvedBackupDirectory(destinationPath);
      if (!await backupDir.exists()) return [];
      final files =
          await backupDir
              .list()
              .where((e) => e is File && e.path.endsWith('.zip'))
              .toList();
      files.sort((a, b) => b.path.compareTo(a.path));
      return files;
    } catch (e) {
      _log('Failed to list backups: $e');
      return [];
    }
  }

  Future<void> _pruneBackups(Directory dir) async {
    try {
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
    } catch (e) {
      _log('Failed to prune zip backups: $e');
    }
  }

  Future<void> _pruneAutoDbBackups(Directory dir, {required int keep}) async {
    try {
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
    } catch (e) {
      _log('Failed to prune auto DB backups: $e');
    }
  }
}
