// Real end-to-end coverage of BackupService against a temp SQLite database
// (no prior test file covered this at all): does createBackup() actually
// produce a zip with the real data in it, does the scheduled auto-backup
// actually run and write a usable .db file, does restoreBackup() really
// bring data back, and does previewDatabase() actually work against a real
// backup. Two real bugs were found and fixed while writing these tests
// (both in backup_service.dart): createBackup() didn't checkpoint the WAL
// before copying the live db file, so a lightly-used database's backup
// could be missing whole tables, not just recent rows; and
// previewDatabase() opened its (always-standalone, sidecar-less) copy
// readOnly, which SQLite cannot do for a WAL-mode file at all - every real
// backup would fail to preview.
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/backup_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.basePath);
  final String basePath;

  @override
  Future<String?> getApplicationSupportPath() async => basePath;
}

// Deliberately NOT opened readOnly: a standalone copy of a WAL-mode
// database file (no accompanying -wal/-shm sidecars, which is exactly
// what a zip/file-copy backup produces) cannot be opened read-only by
// SQLite at all - see the previewDatabase() fix below, which hit this
// for real. Opening it writable here is fine since these are always
// throwaway extracted copies, never the live database.
Future<bool> _dbFileContainsCurrency(String dbPath, String code) async {
  sqfliteFfiInit();
  final db = await databaseFactoryFfi.openDatabase(dbPath);
  try {
    final rows = await db.query(
      'currencies',
      where: 'code = ?',
      whereArgs: [code],
    );
    return rows.isNotEmpty;
  } finally {
    await db.close();
  }
}

void main() {
  late Directory tempDir;
  late BackupService backups;
  late PreferencesService prefs;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('cave_pos_backup_');
    PathProviderPlatform.instance = _FakePathProvider(tempDir.path);
    await AppDatabase.instance.init();
    prefs = PreferencesService();
    await prefs.ensureTable();
    backups = BackupService();
  });

  tearDown(() async {
    if (AppDatabase.instance.db.isOpen) {
      await AppDatabase.instance.close();
    }
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('createBackup() produces a real zip containing the live database', () async {
    await AppDatabase.instance.db.insert('currencies', {
      'code': 'EUR',
      'name': 'Euro',
      'symbol': '€',
      'rate_to_base': 0.9,
    });
    // Force a WAL checkpoint first so this test isolates the zip/archive
    // mechanics - the WAL-gap itself is covered separately below.
    await AppDatabase.instance.db.execute('PRAGMA wal_checkpoint(TRUNCATE)');

    final zipPath = await backups.createBackup();
    expect(await File(zipPath).exists(), isTrue);

    final archive = ZipDecoder().decodeBytes(await File(zipPath).readAsBytes());
    final dbEntry = archive.files.firstWhere((f) => f.name == 'pos_desktop.db');
    final extractedPath = p.join(tempDir.path, 'extracted.db');
    await File(extractedPath).writeAsBytes(dbEntry.content as List<int>);

    expect(await _dbFileContainsCurrency(extractedPath, 'EUR'), isTrue);
  });

  test(
    'a write never explicitly checkpointed is still in createBackup() - proves it checkpoints itself',
    () async {
      // No checkpoint anywhere in this test before or around the insert -
      // on a fresh temp database, even the CREATE TABLE statements from
      // AppDatabase's own onCreate can still be sitting unflushed in the
      // WAL file at this point. Before the fix, this reproduced with
      // "no such table: currencies" - not just a missing row, a missing
      // table, since nothing had ever been checkpointed into the main
      // pos_desktop.db file createBackup() reads raw bytes from.
      await AppDatabase.instance.db.insert('currencies', {
        'code': 'GBP',
        'name': 'British Pound',
        'symbol': '£',
        'rate_to_base': 0.79,
      });

      final zipPath = await backups.createBackup();
      final archive = ZipDecoder().decodeBytes(await File(zipPath).readAsBytes());
      final dbEntry = archive.files.firstWhere((f) => f.name == 'pos_desktop.db');
      final extractedPath = p.join(tempDir.path, 'extracted_gbp.db');
      await File(extractedPath).writeAsBytes(dbEntry.content as List<int>);

      expect(await _dbFileContainsCurrency(extractedPath, 'GBP'), isTrue);
    },
  );

  test(
    'previewDatabase() can actually open a real backup zip (it could not before this fix)',
    () async {
      await AppDatabase.instance.db.insert('currencies', {
        'code': 'CHF',
        'name': 'Swiss Franc',
        'symbol': 'CHF',
        'rate_to_base': 0.88,
      });
      final zipPath = await backups.createBackup();

      final preview = await backups.previewDatabase(zipPath);

      expect(preview.missingTables, isEmpty);
      expect(preview.tableCounts['currencies'], greaterThanOrEqualTo(1));
    },
  );

  test('the scheduled auto backup checkpoints first, so its .db copy is always current', () async {
    await AppDatabase.instance.db.insert('currencies', {
      'code': 'JPY',
      'name': 'Japanese Yen',
      'symbol': '¥',
      'rate_to_base': 150,
    });

    await prefs.setBool(BackupService.autoBackupEnabledKey, true);
    // A time in the past today, so ensureScheduledAutoBackup treats it as due.
    await prefs.setString(BackupService.autoBackupTimeKey, '00:00');

    await backups.ensureScheduledAutoBackup(prefs);

    final autoDir = await backups.resolveAutoBackupDirectory(ensureExists: false);
    final files = await autoDir.list().where((e) => e.path.endsWith('.db')).toList();
    expect(files, isNotEmpty, reason: 'ensureScheduledAutoBackup should have written a .db file');

    expect(await _dbFileContainsCurrency(files.first.path, 'JPY'), isTrue);
  });

  test('ensureScheduledAutoBackup does not run twice on the same day', () async {
    await prefs.setBool(BackupService.autoBackupEnabledKey, true);
    await prefs.setString(BackupService.autoBackupTimeKey, '00:00');

    await backups.ensureScheduledAutoBackup(prefs);
    final autoDir = await backups.resolveAutoBackupDirectory(ensureExists: false);
    final firstRun = await autoDir.list().where((e) => e.path.endsWith('.db')).toList();
    expect(firstRun, hasLength(1));

    await backups.ensureScheduledAutoBackup(prefs);
    final secondRun = await autoDir.list().where((e) => e.path.endsWith('.db')).toList();
    expect(secondRun, hasLength(1), reason: 'already ran today - should be a no-op');
  });

  test('disabling auto backup means ensureScheduledAutoBackup does nothing', () async {
    await prefs.setBool(BackupService.autoBackupEnabledKey, false);
    await prefs.setString(BackupService.autoBackupTimeKey, '00:00');

    await backups.ensureScheduledAutoBackup(prefs);

    final autoDir = await backups.resolveAutoBackupDirectory(ensureExists: false);
    expect(await autoDir.exists(), isFalse);
  });

  test('restoreBackup() brings back data that was captured in the backup', () async {
    await AppDatabase.instance.db.insert('currencies', {
      'code': 'CAD',
      'name': 'Canadian Dollar',
      'symbol': r'C$',
      'rate_to_base': 1.35,
    });
    await AppDatabase.instance.db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
    final zipPath = await backups.createBackup();

    // Simulate data changing after the backup was taken.
    await AppDatabase.instance.db.delete(
      'currencies',
      where: 'code = ?',
      whereArgs: ['CAD'],
    );
    expect(
      await AppDatabase.instance.db.query(
        'currencies',
        where: 'code = ?',
        whereArgs: ['CAD'],
      ),
      isEmpty,
    );

    await backups.restoreBackup(zipPath);

    final restored = await AppDatabase.instance.db.query(
      'currencies',
      where: 'code = ?',
      whereArgs: ['CAD'],
    );
    expect(restored, isNotEmpty, reason: 'CAD should be back after restoring the earlier backup');
  });
}
