// Opt-in subprocess fixture. Only the owning temporary harness may run it.
import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/order_service.dart';
import 'package:cave_pos/core/services/sale_recovery_service.dart';

class _CrashPaths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _CrashPaths(this.root);
  final String root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final env = Platform.environment;
  test(
    'owned temporary process crash fixture',
    () async {
      final root = Directory(env['CAVE_RECOVERY_CRASH_ROOT']!);
      final canonical = await root.resolveSymbolicLinks();
      final temp = await Directory.systemTemp.resolveSymbolicLinks();
      final nonce = env['CAVE_RECOVERY_CRASH_NONCE'] ?? '';
      if (!canonical.startsWith('$temp/') ||
          !root.path.split('/').last.startsWith('cave_pos_powercut_') ||
          canonical != root.path ||
          nonce.length < 32 ||
          await File('$canonical/.fixture-owner').readAsString() != nonce) {
        throw StateError('Not an owned temporary fixture directory');
      }
      final mode = env['CAVE_RECOVERY_CRASH_MODE'];
      if (![
        'write-uncertain',
        'write-committed',
        'verify-uncertain',
        'verify-committed',
      ].contains(mode)) {
        throw StateError('Unknown fixture mode');
      }
      PathProviderPlatform.instance = _CrashPaths(canonical);
      await AppDatabase.instance.init();
      final db = AppDatabase.instance.db;
      final recovery = SaleRecoveryService();
      final orders = OrderService();
      if (mode!.startsWith('write-')) {
        expect(await db.query('products'), isEmpty);
        await db.update('shop_profile', {'track_stock': 1}, where: 'id=1');
        await db.insert('products', {
          'name': 'Synthetic crash item',
          'sku': 'CRASH-ONLY',
          'barcode': 'CRASH-ONLY',
          'stock_qty': 10,
          'sell_price': 5,
          'cost_price': 2,
        });
        await recovery.saveDraft(
          id: 'powercut-sale',
          userId: 1,
          payload: {'synthetic': true},
          revision: 1,
        );
        await recovery.markPaymentUncertain(
          id: 'powercut-sale',
          userId: 1,
          expectedRevision: 1,
        );
      }
      final product = ProductEntity.fromMap(
        (await db.query('products')).single,
      );
      Future<OrderEntity> checkout({bool reviewed = false}) =>
          orders.createOrder(
            items: [CartItem(product: product, qty: 2, unitPrice: 5)],
            userId: 1,
            discountAmount: 0,
            taxAmount: 0,
            paidAmount: 10,
            paymentMethod: 'cash',
            currencyCode: 'USD',
            exchangeRate: 1,
            tenderRows: const [
              OrderTenderEntity(
                id: 0,
                orderId: 0,
                kind: 'tender',
                currencyCode: 'USD',
                amount: 10,
                amountInBase: 10,
              ),
            ],
            recoveryOperationId: 'powercut-sale',
            recoveryRevision: 1,
            recoveryReviewed: reviewed,
          );
      if (mode == 'write-committed') {
        await checkout(reviewed: true);
      }
      if (mode.startsWith('write-')) {
        await File('$canonical/ready').writeAsString(nonce, flush: true);
        // Parent SIGKILLs this owned process group; no graceful SQLite close.
        await Completer<void>().future;
      } else {
        final saved = (await recovery.loadActive(1))!;
        if (mode == 'verify-uncertain') {
          expect(saved.status, 'payment_review');
          await expectLater(checkout(), throwsStateError);
          expect(await orders.listOrders(), isEmpty);
          expect(product.stockQty, 10);
        } else {
          expect(saved.status, 'completed');
          final ledger = await db.query('stock_movements');
          final replay = await checkout();
          expect(replay.id, saved.orderId);
          expect((await orders.listOrders()).length, 1);
          expect(product.stockQty, 8);
          expect(await db.query('stock_movements'), ledger);
          expect((await orders.getTenders(replay.id)).length, 1);
          await recovery.acknowledgeCompleted(id: 'powercut-sale', userId: 1);
          expect(await recovery.loadActive(1), isNull);
        }
        await AppDatabase.instance.close();
      }
    },
    skip: !env.containsKey('CAVE_RECOVERY_CRASH_ROOT'),
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
