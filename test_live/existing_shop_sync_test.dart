// Opt-in live check using a consistent snapshot of the user's local database.
// The snapshot must have no pending uploads; this test creates no cloud records.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/api_route.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';

class _SnapshotPaths extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _SnapshotPaths(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  final sourcePath = Platform.environment['CAVE_POS_TEST_DB'];
  test(
    'live shop imports all currencies/products and clears startup clock warning',
    () async {
      final workspace = await Directory.current.resolveSymbolicLinks();
      final root = await Directory(
        p.join(workspace, '.dart_tool', 'live_shop_checks'),
      ).create(recursive: true);
      final snapshot = await root.createTemp('sync_');
      sqfliteFfiInit();
      final source = await databaseFactoryFfi.openDatabase(
        sourcePath!,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      try {
        // VACUUM INTO creates a consistent SQLite snapshot, including WAL data.
        await source.execute('VACUUM INTO ?', [
          p.join(snapshot.path, 'pos_desktop.db'),
        ]);
      } finally {
        await source.close();
      }
      PathProviderPlatform.instance = _SnapshotPaths(snapshot.path);
      await AppDatabase.instance.init();
      final container = ProviderContainer();
      addTearDown(() async {
        container.dispose();
        await AppDatabase.instance.close();
        final resolved = await snapshot.resolveSymbolicLinks();
        if (!p.isWithin(workspace, resolved)) {
          throw StateError('Unsafe snapshot cleanup');
        }
        await snapshot.delete(recursive: true);
      });
      final cloud = CloudSyncService();
      final prefs = PreferencesService();
      await ApiRoute.load(prefs);
      expect(
        await cloud.getTotalPendingCount(),
        0,
        reason: 'Live test refuses a snapshot with pending uploads.',
      );
      // Simulate the retained startup false alarm only in the isolated copy.
      await prefs.setString('tc_hwm', '2099-01-01T00:00:00Z');
      final initial = await container.read(licenseStatusProvider.future);
      expect(initial.clock.rollbackDetected, isTrue);
      await TrustedClock.instance.verifyAtStartup();
      for (
        var i = 0;
        i < 100 &&
            container
                    .read(licenseStatusProvider)
                    .valueOrNull
                    ?.clock
                    .rollbackDetected !=
                false;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(TrustedClock.instance.lastHealth.rollbackDetected, isFalse);
      expect(
        container
            .read(licenseStatusProvider)
            .valueOrNull
            ?.clock
            .rollbackDetected,
        isFalse,
        reason: 'Banner state must refresh without a manual sync.',
      );
      final result = await cloud.fullSync();
      if (!result.success) {
        // A failed remote photo must be reported without blocking catalogue data.
        expect(result.failures.keys, [
          'products',
        ], reason: '${result.failures}');
        expect(result.failures['products'], contains('product image'));
        expect(await cloud.getSyncFailures(), isNotEmpty);
      }
      expect(await cloud.getTotalPendingCount(), 0);
      final currencies = await AppDatabase.instance.db.query('currencies');
      final products = await AppDatabase.instance.db.query('products');
      expect(currencies.length, greaterThan(1));
      expect(
        currencies.any(
          (row) => row['code'] == 'LBP' && (row['rate_to_base'] as num) > 0,
        ),
        isTrue,
      );
      expect(products.length, greaterThanOrEqualTo(7));
      expect(
        await AppDatabase.instance.db.rawQuery('PRAGMA foreign_key_check'),
        isEmpty,
      );
      final choices = await container.read(activeCurrencyListProvider.future);
      expect(choices.map((currency) => currency.code), ['USD']);
      stdout.writeln(
        'Live sync verified: ${products.length} products, ${currencies.length} currencies, '
        'selected=${choices.map((currency) => currency.code).join(',')}, '
        'clockHealthy=${!TrustedClock.instance.lastHealth.rollbackDetected}, '
        'mediaComplete=${result.success}.',
      );
    },
    skip:
        sourcePath == null
            ? 'Set CAVE_POS_TEST_DB for an authorized live shop check.'
            : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
