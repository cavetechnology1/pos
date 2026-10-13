import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/whish_settings.dart';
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
  static int _snapshotSequence = 0;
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

  /// Creates a compressed backup of the database, product images and shop assets.
  /// Returns the path of the created .zip file.
  Future<String> createBackup({String? destinationPath}) async {
    final supportDir = await getApplicationSupportDirectory();

    final archive = Archive();

    // SQLite writes a consistent snapshot, including committed WAL records.
    // Copying the live main file after a checkpoint could race another writer.
    final snapshotDir = await Directory.systemTemp.createTemp(
      'cave_pos_snapshot_',
    );
    try {
      final snapshot = File(p.join(snapshotDir.path, 'pos_desktop.db'));
      await _snapshotDatabase(snapshot.path);
      final bytes = await snapshot.readAsBytes();
      archive.addFile(ArchiveFile('pos_desktop.db', bytes.length, bytes));
    } finally {
      await snapshotDir.delete(recursive: true);
    }

    // Shop logos and payment QR images live in logos/, separately from products.
    for (final folder in ['product_images', 'logos']) {
      final imagesDir = Directory(p.join(supportDir.path, folder));
      if (!await imagesDir.exists()) continue;
      await for (final entity in imagesDir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File) {
          final relPath = p
              .relative(entity.path, from: supportDir.path)
              .replaceAll('\\', '/');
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
    final temporaryZip = File('$zipPath.tmp');
    try {
      await temporaryZip.writeAsBytes(encoded, flush: true);
      await temporaryZip.rename(zipPath);
    } finally {
      if (await temporaryZip.exists()) await temporaryZip.delete();
    }

    // Prune old backups (keep last 10)
    await _pruneBackups(backupDir);

    return zipPath;
  }

  Future<void> _snapshotDatabase(String destination) async {
    final db = AppDatabase.instance.db;
    if (db.isOpen) {
      // Parameters keep chosen disk paths out of SQL text. VACUUM INTO creates
      // a consistent, compact standalone database on the SQLite worker.
      await db.execute('VACUUM INTO ?', [destination]);
    } else {
      await File(await AppDatabase.instance.databasePath).copy(destination);
    }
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

      final stamp =
          '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
      await _writeAutoSnapshot(settings, 'pos_${today}_$stamp.db');
      await preferences.setString(lastAutoBackupDateKey, today);
    } catch (e, st) {
      _log('Auto backup skipped due to error: $e');
      _log(st.toString());
    }
  }

  /// Database-only snapshot taken every time the app window is closed, so
  /// a till that's opened and closed daily always has a same-day backup -
  /// the launch-time scheduled check alone never fires again for a till
  /// left running for days. One file per day (`pos_<date>_close.db`),
  /// overwritten by each later close that day, so closing ten times can't
  /// push older days out of retention. Honors the same auto-backup on/off
  /// switch and destination as the scheduled backup. Returns the file
  /// written, or null if auto backup is off or it failed - never throws,
  /// since a failed backup must never stop the app from closing.
  Future<String?> backupOnClose(PreferencesService preferences) async {
    try {
      final settings = await loadSettings(preferences);
      if (!settings.autoBackupEnabled) return null;

      final today = _dateKey(DateTime.now());
      final path = await _writeAutoSnapshot(settings, 'pos_${today}_close.db');
      await preferences.setString(lastAutoBackupDateKey, today);
      return path;
    } catch (e, st) {
      _log('Close-time backup skipped due to error: $e');
      _log(st.toString());
      return null;
    }
  }

  /// Takes a consistent SQLite snapshot into the auto-backup folder under
  /// [fileName], including committed WAL records, then prunes.
  /// Copies to a temp name first and renames, so a process killed mid-copy
  /// leaves at worst a stray .tmp - never a truncated .db sitting where
  /// the day's good backup used to be.
  Future<String> _writeAutoSnapshot(
    BackupSettings settings,
    String fileName,
  ) async {
    final rootBackupDir = await _resolvedBackupDirectory(
      settings.backupDestinationPath,
    );
    final autoDir = Directory(p.join(rootBackupDir.path, 'auto'));
    if (!await autoDir.exists()) {
      await autoDir.create(recursive: true);
    }

    final backupPath = p.join(autoDir.path, fileName);
    final tempPath =
        '$backupPath.${DateTime.now().microsecondsSinceEpoch}.${++_snapshotSequence}.tmp';
    try {
      await _snapshotDatabase(tempPath);
      await File(tempPath).rename(backupPath);
    } finally {
      if (await File(tempPath).exists()) await File(tempPath).delete();
    }

    await _pruneAutoDbBackups(
      autoDir,
      keepDays: settings.autoBackupRetentionDays,
    );
    return backupPath;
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

  static const _sqliteHeader = 'SQLite format 3\u0000';

  static bool _looksLikeSqlite(List<int> bytes) =>
      bytes.length >= 16 &&
      String.fromCharCodes(bytes.sublist(0, 16)) == _sqliteHeader;

  /// Restores from a manual `.zip` backup or an auto/close-time `.db`
  /// snapshot. The file is validated before anything is touched, and the
  /// current database is saved first as today's `pos_<date>_prerestore.db`
  /// auto backup, so restoring the wrong file can itself be undone from
  /// the same list.
  Future<void> restoreBackup(String backupPath) async {
    final supportDir = await getApplicationSupportDirectory();
    final isZip = backupPath.toLowerCase().endsWith('.zip');

    Archive? archive;
    List<int>? dbBytes;
    if (isZip) {
      archive = ZipDecoder().decodeBytes(await File(backupPath).readAsBytes());
      final dbEntry = archive.files.where(
        (f) => f.isFile && f.name == 'pos_desktop.db',
      );
      if (dbEntry.isEmpty ||
          !_looksLikeSqlite(dbEntry.first.content as List<int>)) {
        throw FileSystemException(
          'No valid pos_desktop.db in backup',
          backupPath,
        );
      }
    } else {
      dbBytes = await File(backupPath).readAsBytes();
      if (!_looksLikeSqlite(dbBytes)) {
        throw FileSystemException('Not a valid database backup', backupPath);
      }
    }

    final prefs = PreferencesService();
    final settings = await loadSettings(prefs);
    await _writeAutoSnapshot(
      settings,
      'pos_${_dateKey(DateTime.now())}_prerestore.db',
    );

    final dbPath = await AppDatabase.instance.databasePath;
    await AppDatabase.instance.close();
    // A leftover -wal from the database being replaced would be replayed
    // onto the restored file on next open, corrupting it.
    for (final suffix in ['-wal', '-shm']) {
      final sidecar = File('$dbPath$suffix');
      if (await sidecar.exists()) await sidecar.delete();
    }

    try {
      if (archive != null) {
        for (final file in archive) {
          if (!file.isFile) continue;
          final outPath = p.normalize(
            p.join(supportDir.path, file.name.replaceAll('\\', '/')),
          );
          // An imported zip is untrusted input: an entry named with
          // "../" must never write outside the app's own data folder.
          if (!p.isWithin(supportDir.path, outPath)) {
            _log('Skipping unsafe zip entry: ${file.name}');
            continue;
          }
          final outFile = File(outPath);
          await outFile.create(recursive: true);
          await outFile.writeAsBytes(file.content as List<int>);
        }
      } else {
        await File(dbPath).writeAsBytes(dbBytes!, flush: true);
      }
    } finally {
      await AppDatabase.instance.init();
    }
    if (isZip) await _rebaseRestoredImagePaths(supportDir.path);
  }

  /// A backup can be restored under another account or on another computer.
  /// Rebase only packaged local assets that actually exist in the destination.
  Future<void> _rebaseRestoredImagePaths(String directory) async {
    Future<String?> rebase(String? original) async {
      if (original == null ||
          RegExp(
            r'^(https?:|data:)',
            caseSensitive: false,
          ).hasMatch(original)) {
        return null;
      }
      final match = RegExp(
        r'(?:^|/)(product_images|logos)/(.+)$',
      ).firstMatch(original.replaceAll('\\', '/'));
      if (match == null) return null;
      final folder = p.join(directory, match.group(1)!);
      final path = p.normalize(p.join(folder, match.group(2)!));
      if (!p.isWithin(folder, path) || !await File(path).exists()) return null;
      return path == original ? null : path;
    }

    final db = AppDatabase.instance.db;
    for (final config in [
      ('products', 'image_path'),
      ('shop_profile', 'logo_path'),
    ]) {
      final rows = await db.query(
        config.$1,
        columns: ['id', config.$2],
        where: '${config.$2} IS NOT NULL',
      );
      for (final row in rows) {
        final path = await rebase(row[config.$2] as String?);
        if (path != null) {
          await db.update(
            config.$1,
            {config.$2: path},
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }
    }
    final prefs = PreferencesService();
    final whish = await WhishSettings.load(prefs);
    final qr = await rebase(whish.qrLocalPath);
    if (qr != null) await whish.copyWith(qrLocalPath: qr).save(prefs);
  }

  /// Manual `.zip` backups and auto/close-time `.db` snapshots, newest
  /// first. Auto snapshots used to be left out entirely, so the daily
  /// safety net was never restorable from the app.
  Future<List<FileSystemEntity>> listBackups({String? destinationPath}) async {
    try {
      final backupDir = await _resolvedBackupDirectory(destinationPath);
      if (!await backupDir.exists()) return [];
      final files = <File>[
        ...await backupDir
            .list()
            .where((e) => e is File && e.path.endsWith('.zip'))
            .cast<File>()
            .toList(),
      ];
      final autoDir = Directory(p.join(backupDir.path, 'auto'));
      if (await autoDir.exists()) {
        files.addAll(
          await autoDir
              .list()
              .where((e) => e is File && e.path.endsWith('.db'))
              .cast<File>()
              .toList(),
        );
      }
      final modified = {for (final f in files) f.path: await f.lastModified()};
      files.sort((a, b) => modified[b.path]!.compareTo(modified[a.path]!));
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

  /// Keeps every auto-backup file from the newest [keepDays] distinct days.
  /// Counted by day, not by file: a day can now hold both a scheduled
  /// snapshot and a close-time one, and counting files would let a busy
  /// day push older days out of retention.
  Future<void> _pruneAutoDbBackups(
    Directory dir, {
    required int keepDays,
  }) async {
    try {
      final datePattern = RegExp(r'^pos_(\d{4}-\d{2}-\d{2})');
      final files =
          await dir
              .list()
              .where((e) => e is File && e.path.endsWith('.db'))
              .toList();
      final byDay = <String, List<FileSystemEntity>>{};
      for (final f in files) {
        final match = datePattern.firstMatch(p.basename(f.path));
        if (match == null) continue;
        byDay.putIfAbsent(match.group(1)!, () => []).add(f);
      }
      final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
      for (final day in days.skip(keepDays)) {
        for (final old in byDay[day]!) {
          await old.delete();
        }
      }
    } catch (e) {
      _log('Failed to prune auto DB backups: $e');
    }
  }
}
