// Cloud sign-in tokens must live in the operating system's secret storage,
// never in the SQLite database that backups copy and users share.
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/backup_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/secret_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.basePath);
  final String basePath;

  @override
  Future<String?> getApplicationSupportPath() async => basePath;
}

class _MemoryBackend implements SecretBackend {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _BrokenBackend implements SecretBackend {
  @override
  Future<String?> read(String key) => throw StateError('no keychain');

  @override
  Future<void> write(String key, String value) =>
      throw StateError('no keychain');

  @override
  Future<void> delete(String key) => throw StateError('no keychain');
}

const _idToken = 'cloud_sync_id_token';
const _refreshToken = 'cloud_sync_refresh_token';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late PreferencesService prefs;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('cave_pos_secrets_');
    PathProviderPlatform.instance = _FakePathProvider(tempDir.path);
    await AppDatabase.instance.init();
    prefs = PreferencesService();
    await prefs.ensureTable();
  });

  tearDown(() async {
    if (AppDatabase.instance.isOpen) await AppDatabase.instance.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test(
    'tokens go to secure storage and leave nothing in the database',
    () async {
      final backend = _MemoryBackend();
      final store = SecretStore(backend: backend, prefs: prefs);
      await store.set(_idToken, 'id-1');
      await store.set(_refreshToken, 'refresh-1');
      expect(backend.values, {_idToken: 'id-1', _refreshToken: 'refresh-1'});
      expect(await prefs.getString(_idToken), isNull);
      expect(await prefs.getString(_refreshToken), isNull);
      expect(await store.get(_idToken), 'id-1');
      await store.set(_idToken, 'id-2');
      expect(await store.get(_idToken), 'id-2');
    },
  );

  test(
    'legacy SQLite tokens remain untouched and are never used without migration approval',
    () async {
      await prefs.setString(_refreshToken, 'old-refresh');
      final backend = _MemoryBackend();
      final store = SecretStore(backend: backend, prefs: prefs);
      expect(await store.get(_refreshToken), isNull);
      expect(backend.values, isEmpty);
      expect(await prefs.getString(_refreshToken), 'old-refresh');
      await store.set(_refreshToken, 'new-vault-token');
      expect(await store.get(_refreshToken), 'new-vault-token');
      expect(await prefs.getString(_refreshToken), 'old-refresh');
    },
  );

  test(
    'without a usable vault new cloud sign-in fails and writes no SQLite token',
    () async {
      final store = SecretStore(backend: _BrokenBackend(), prefs: prefs);
      await expectLater(
        store.set(_idToken, 'fallback-token'),
        throwsStateError,
      );
      expect(await prefs.getString(_idToken), isNull);
      expect(await store.get(_idToken), isNull);
    },
  );

  test(
    'explicit off-rollout compatibility retains legacy sessions without moving or deleting tokens',
    () async {
      await prefs.setString(_refreshToken, 'legacy-refresh');
      final backend = _MemoryBackend();
      final compatible = SecretStore(
        backend: backend,
        prefs: prefs,
        allowLegacyFallback: true,
      );
      expect(await compatible.get(_refreshToken), 'legacy-refresh');
      expect(backend.values, isEmpty);
      expect(await prefs.getString(_refreshToken), 'legacy-refresh');
      final unavailable = SecretStore(
        backend: _BrokenBackend(),
        prefs: prefs,
        allowLegacyFallback: true,
      );
      await unavailable.set(_idToken, 'legacy-off-mode');
      expect(await unavailable.get(_idToken), 'legacy-off-mode');
      final strict = SecretStore(backend: _BrokenBackend(), prefs: prefs);
      expect(await strict.get(_idToken), isNull);
      await expectLater(strict.set(_idToken, 'central'), throwsStateError);
      expect(await prefs.getString(_idToken), 'legacy-off-mode');
    },
  );

  test('clearing the session removes both tokens everywhere', () async {
    final backend = _MemoryBackend();
    final store = SecretStore(backend: backend, prefs: prefs);
    await store.set(_idToken, 'a');
    await store.set(_refreshToken, 'b');
    await prefs.setString(_idToken, 'stale');
    await store.clearSession();
    expect(backend.values, isEmpty);
    expect(await store.get(_idToken), isNull);
    expect(await store.get(_refreshToken), isNull);
  });

  test(
    'backups never contain the cloud sign-in, even one left by an older version',
    () async {
      await prefs.setString(_idToken, 'secret-id-token');
      await prefs.setString(_refreshToken, 'secret-refresh-token');
      await prefs.setString('cloud_sync_email', 'owner@example.com');
      final zip = await BackupService().createBackup();
      final archive = ZipDecoder().decodeBytes(await File(zip).readAsBytes());
      final database = archive.files.firstWhere((f) => f.name.endsWith('.db'));
      final copy = File(p.join(tempDir.path, 'extracted.db'));
      await copy.writeAsBytes(database.content as List<int>);
      sqfliteFfiInit();
      final db = await databaseFactoryFfi.openDatabase(copy.path);
      try {
        final rows = await db.query('app_settings');
        final keys = {for (final row in rows) row['key']: row['value']};
        expect(keys.containsKey(_idToken), isFalse);
        expect(keys.containsKey(_refreshToken), isFalse);
        expect(keys['cloud_sync_email'], 'owner@example.com');
      } finally {
        await db.close();
      }
      for (final file in archive.files.where((f) => f.isFile)) {
        final bytes = file.content as List<int>;
        final text = String.fromCharCodes(bytes);
        expect(
          text.contains('secret-refresh-token'),
          isFalse,
          reason: file.name,
        );
        expect(text.contains('secret-id-token'), isFalse, reason: file.name);
      }
      expect(await prefs.getString(_idToken), 'secret-id-token');
    },
  );
}
