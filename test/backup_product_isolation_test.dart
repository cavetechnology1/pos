import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/backup_service.dart';
import 'package:cave_pos/core/services/backup_history_service.dart';
import 'package:cave_pos/core/services/backup_product_identity.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late BackupService backups;
  late PathProviderPlatform previousPaths;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('pos_product_isolation_');
    previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(root.path);
    await AppDatabase.instance.init();
    await AppDatabase.instance.db.update('shop_profile', {'name': 'Owned POS'});
    backups = BackupService();
  });
  tearDown(() async {
    if (AppDatabase.instance.isOpen) await AppDatabase.instance.close();
    PathProviderPlatform.instance = previousPaths;
    await root.delete(recursive: true);
  });

  Future<String> snapshot(Map<String, Object?>? metadata) async {
    final path = '${root.path}/candidate.db';
    await AppDatabase.instance.db.execute('VACUUM INTO ?', [path]);
    final copy = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    try {
      await copy.execute('DROP TABLE IF EXISTS backup_metadata');
      if (metadata != null) {
        await copy.execute(
          'CREATE TABLE backup_metadata (id INTEGER PRIMARY KEY, metadata_json TEXT NOT NULL)',
        );
        await copy.insert('backup_metadata', {
          'id': 1,
          'metadata_json': jsonEncode(metadata),
        });
      }
    } finally {
      await copy.close();
    }
    return path;
  }

  const own = <String, Object?>{
    'format': 'cave-pos-backup-metadata',
    'version': 1,
    'appName': 'Cave POS',
    'appId': 'technology.cave.pos',
  };
  test(
    'foreign raw DB is rejected before verification or live replacement',
    () async {
      final path = await snapshot({
        ...own,
        'appId': 'technology.cave.restaurants',
      });
      final digest = sha256.convert(await File(path).readAsBytes());
      await expectLater(backups.verifyBackup(path), throwsFormatException);
      await expectLater(backups.restoreBackup(path), throwsFormatException);
      await expectLater(backups.previewDatabase(path), throwsFormatException);
      await expectLater(BackupHistorySession.open(path), throwsFormatException);
      await expectLater(
        backups.validateDatabaseFile(path, stampMetadata: true),
        throwsFormatException,
      );
      expect(
        (await AppDatabase.instance.db.query('shop_profile')).single['name'],
        'Owned POS',
      );
      expect(sha256.convert(await File(path).readAsBytes()), digest);
      expect(File('${root.path}/.restore-state.json').existsSync(), isFalse);
    },
  );
  for (final entry
      in {
        'format': 'cave-restaurants-backup-metadata',
        'appName': 'Cave Restaurants',
        'appId': 'cave_restaurants',
      }.entries) {
    test('each explicit foreign identity claim fails: ${entry.key}', () async {
      final path = await snapshot({...own, entry.key: entry.value});
      await expectLater(backups.verifyBackup(path), throwsFormatException);
    });
  }

  for (final id in [
    null,
    'technology.cave.pos',
    'cave_pos',
    'com.example.pos_desktop',
    'com.example.posDesktop',
  ]) {
    test('current and historical POS identity remains usable: $id', () async {
      final metadata = {...own};
      if (id == null) {
        metadata.remove('appId');
      } else {
        metadata['appId'] = id;
      }
      final path = await snapshot(metadata);
      expect((await backups.verifyBackup(path))['sha256'], isA<String>());
      expect((await backups.previewDatabase(path)).missingTables, isEmpty);
      final history = await BackupHistorySession.open(path);
      try {
        expect(history.metadata['appName'], 'Cave POS');
      } finally {
        await history.close();
      }
    });
  }

  test('unmarked legacy raw POS backup still restores owned records', () async {
    final path = await snapshot(null);
    await AppDatabase.instance.db.update('shop_profile', {'name': 'Later POS'});
    expect((await backups.verifyBackup(path))['sha256'], isA<String>());
    await backups.restoreBackup(path);
    expect(
      (await AppDatabase.instance.db.query('shop_profile')).single['name'],
      'Owned POS',
    );
  });

  Future<String> archive(
    String database, {
    String name = 'cave_pos.db',
    Map<String, Object?>? outer,
    int version = 2,
    bool stripOuter = false,
  }) async {
    final bytes = await File(database).readAsBytes();
    final zip = Archive()..addFile(ArchiveFile(name, bytes.length, bytes));
    if (outer != null) {
      zip.addFile(
        ArchiveFile.string(
          'backup-manifest.json',
          jsonEncode({
            'format': 'cave-pos-backup',
            'version': version,
            if (!stripOuter) 'metadata': outer,
            'files': [
              {
                'path': name,
                'bytes': bytes.length,
                'sha256': sha256.convert(bytes).toString(),
              },
            ],
          }),
        ),
      );
    }
    final path = '${root.path}/candidate.zip';
    await File(path).writeAsBytes(ZipEncoder().encode(zip));
    return path;
  }

  for (final name in ['cave_pos.db', 'pos_desktop.db']) {
    test('foreign embedded identity is rejected in ZIP alias $name', () async {
      final raw = await snapshot({
        ...own,
        'appId': 'technology.cave.restaurants',
      });
      final path = await archive(raw, name: name);
      await expectLater(backups.verifyBackup(path), throwsFormatException);
      await expectLater(backups.restoreBackup(path), throwsFormatException);
      expect(
        (await AppDatabase.instance.db.query('shop_profile')).single['name'],
        'Owned POS',
      );
    });
  }

  test('unmarked legacy ZIP with old database name still restores', () async {
    final raw = await snapshot(null);
    final path = await archive(raw, name: 'pos_desktop.db');
    await AppDatabase.instance.db.update('shop_profile', {'name': 'Later POS'});
    await backups.restoreBackup(path);
    expect(
      (await AppDatabase.instance.db.query('shop_profile')).single['name'],
      'Owned POS',
    );
  });

  test('conflicting outer manifest cannot wrap a valid POS database', () async {
    final raw = await snapshot(own);
    final path = await archive(
      raw,
      outer: {...own, 'appId': 'technology.cave.restaurants'},
    );
    final rejected = throwsA(
      predicate<Object>(
        (error) => error.toString().contains(BackupProductIdentity.mismatch),
      ),
    );
    await expectLater(backups.verifyBackup(path), rejected);
    await expectLater(backups.restoreBackup(path), rejected);
    await expectLater(BackupHistorySession.open(path), rejected);
    expect(
      (await AppDatabase.instance.db.query('shop_profile')).single['name'],
      'Owned POS',
    );
  });

  test('product markers are exact and malformed claims fail closed', () {
    for (final value in [
      null,
      {},
      {...own, 'version': '1'},
      {...own, 'appId': null},
      {...own, 'appName': 'Cave POS QA'},
    ]) {
      expect(
        () => BackupProductIdentity.requireMatching(value),
        throwsFormatException,
      );
    }
  });
  test(
    'rejected raw preview preserves previous preview and leaves none when absent',
    () async {
      final raw = await snapshot({
        ...own,
        'appId': 'technology.cave.restaurants',
      });
      final preview = File('${root.path}/backups/preview/preview_cave_pos.db');
      await expectLater(backups.previewDatabase(raw), throwsFormatException);
      expect(preview.existsSync(), false);
      await preview.parent.create(recursive: true);
      await preview.writeAsString('previous owned preview sentinel');
      final before = await preview.readAsBytes();
      await expectLater(backups.previewDatabase(raw), throwsFormatException);
      expect(await preview.readAsBytes(), before);
    },
  );

  test(
    'two database aliases are rejected before extraction or restore',
    () async {
      final raw = await snapshot(own);
      final bytes = await File(raw).readAsBytes();
      final zip =
          Archive()
            ..addFile(ArchiveFile('cave_pos.db', bytes.length, bytes))
            ..addFile(ArchiveFile('pos_desktop.db', bytes.length, bytes));
      final path = '${root.path}/ambiguous.zip';
      await File(path).writeAsBytes(ZipEncoder().encode(zip));
      final rejected = throwsA(
        predicate<Object>(
          (error) => error.toString().contains('Ambiguous database entries'),
        ),
      );
      await expectLater(backups.verifyBackup(path), rejected);
      await expectLater(backups.previewDatabase(path), rejected);
      await expectLater(BackupHistorySession.open(path), rejected);
      await expectLater(backups.restoreBackup(path), rejected);
      expect(
        (await AppDatabase.instance.db.query('shop_profile')).single['name'],
        'Owned POS',
      );
      expect(
        File('${root.path}/backups/preview/preview_cave_pos.db').existsSync(),
        false,
      );
      expect(File('${root.path}/.restore-state.json').existsSync(), false);
    },
  );
  test('version3 cannot omit the identity metadata it promises', () async {
    final raw = await snapshot(own);
    final path = await archive(raw, outer: own, version: 3, stripOuter: true);
    final rejected = throwsA(
      predicate<Object>(
        (error) => error.toString().contains(BackupProductIdentity.mismatch),
      ),
    );
    await expectLater(backups.verifyBackup(path), rejected);
    await expectLater(backups.previewDatabase(path), rejected);
    await expectLater(BackupHistorySession.open(path), rejected);
    await expectLater(backups.restoreBackup(path), rejected);
    expect(
      (await AppDatabase.instance.db.query('shop_profile')).single['name'],
      'Owned POS',
    );
  });
  test(
    'rejected foreign restore never initializes an already closed POS',
    () async {
      final raw = await snapshot({
        ...own,
        'appId': 'technology.cave.restaurants',
      });
      final live = File(await AppDatabase.instance.databasePath);
      await AppDatabase.instance.close();
      final before = await live.readAsBytes();
      await expectLater(backups.restoreBackup(raw), throwsFormatException);
      expect(AppDatabase.instance.isOpen, false);
      expect(await live.readAsBytes(), before);
      expect(File('${root.path}/.restore-state.json').existsSync(), false);
    },
  );
  test(
    'successful ZIP restore preserves retired and foreign database neighbors',
    () async {
      final zip = await backups.createBackup();
      final sentinels = <File>[];
      for (final name in ['pos_desktop.db', 'cave_restaurants.db']) {
        for (final suffix in ['', '-wal', '-shm']) {
          final f = File('${root.path}/$name$suffix');
          await f.writeAsString('preserve $name$suffix');
          sentinels.add(f);
        }
      }
      final before = {for (final f in sentinels) f.path: await f.readAsBytes()};
      await backups.restoreBackup(zip);
      for (final f in sentinels) {
        expect(await f.readAsBytes(), before[f.path]);
      }
      expect(
        (await AppDatabase.instance.db.query('shop_profile')).single['name'],
        'Owned POS',
      );
    },
  );
}
