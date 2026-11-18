import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/order_service.dart';
import 'package:cave_pos/core/services/sale_recovery_service.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.root);
  final String root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late PathProviderPlatform previous;
  late ProductEntity product;
  final recovery = SaleRecoveryService();
  final orders = OrderService();
  final payload = <String, dynamic>{
    'items': [
      {'productId': 1, 'qty': 2, 'price': 5},
    ],
    'customer': null,
  };
  setUp(() async {
    previous = PathProviderPlatform.instance;
    root = await Directory.systemTemp.createTemp('sale_recovery_');
    PathProviderPlatform.instance = _Paths(root.path);
    await AppDatabase.instance.init();
    final db = AppDatabase.instance.db;
    await db.update('shop_profile', {'track_stock': 1}, where: 'id=1');
    final id = await db.insert('products', {
      'name': 'Synthetic recovery item',
      'sku': 'RECOVERY-ONLY',
      'barcode': 'RECOVERY-ONLY',
      'stock_qty': 10,
      'sell_price': 5,
      'cost_price': 2,
    });
    product = ProductEntity.fromMap(
      (await db.query('products', where: 'id=?', whereArgs: [id])).single,
    );
  });
  tearDown(() async {
    await AppDatabase.instance.close();
    PathProviderPlatform.instance = previous;
    await root.delete(recursive: true);
  });
  Future<void> restart() async {
    await AppDatabase.instance.close();
    await AppDatabase.instance.init();
  }

  Future<void> prepare({String id = 'stable-sale'}) async {
    await recovery.saveDraft(id: id, userId: 1, payload: payload, revision: 1);
    await recovery.markPaymentUncertain(id: id, userId: 1, expectedRevision: 1);
  }

  Future<OrderEntity> checkout({
    String id = 'stable-sale',
    double paid = 10,
    bool reviewed = true,
    int userId = 1,
    int revision = 1,
  }) => orders.createOrder(
    items: [CartItem(product: product, qty: 2, unitPrice: 5)],
    userId: userId,
    discountAmount: 0,
    taxAmount: 0,
    paidAmount: paid,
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
    recoveryOperationId: id,
    recoveryRevision: revision,
    recoveryReviewed: reviewed,
  );
  Future<double> stock() async =>
      ((await AppDatabase.instance.db.query(
                'products',
                where: 'id=?',
                whereArgs: [product.id],
              )).single['stock_qty']
              as num)
          .toDouble();

  test(
    'draft survives reopen and revision rejects delayed overwrites',
    () async {
      await recovery.saveDraft(
        id: 'draft',
        userId: 1,
        payload: payload,
        revision: 2,
      );
      await recovery.saveDraft(
        id: 'draft',
        userId: 1,
        payload: {'stale': true},
        revision: 1,
      );
      await restart();
      final saved = (await recovery.loadActive(1))!;
      expect(saved.payload, payload);
      expect(saved.revision, 2);
      expect(saved.status, 'draft');
      await expectLater(
        recovery.saveDraft(
          id: 'draft',
          userId: 1,
          payload: {'different': true},
          revision: 2,
        ),
        throwsStateError,
      );
      expect(await recovery.loadActive(2), isNull);
      await expectLater(
        recovery.load(id: 'draft', userId: 2),
        throwsStateError,
      );
    },
  );
  test(
    'uncertain payment survives reopen and cannot auto-retry or discard',
    () async {
      await prepare();
      await restart();
      expect((await recovery.loadActive(1))!.status, 'payment_review');
      await expectLater(checkout(reviewed: false), throwsStateError);
      await expectLater(
        recovery.discardDraft(id: 'stable-sale', userId: 1),
        throwsStateError,
      );
      await expectLater(
        recovery.resumeAfterReview(
          id: 'stable-sale',
          userId: 1,
          confirmedNotPaid: false,
        ),
        throwsStateError,
      );
      expect(await stock(), 10);
      expect(await orders.listOrders(), isEmpty);
      final resumed = await recovery.resumeAfterReview(
        id: 'stable-sale',
        userId: 1,
        confirmedNotPaid: true,
      );
      expect(resumed.status, 'draft');
      expect(resumed.revision, 2);
      await expectLater(checkout(), throwsStateError);
    },
  );
  test(
    'commit before lost response replays one sale stock ledger and tender',
    () async {
      await prepare();
      final first = await checkout();
      final before = await AppDatabase.instance.db.query('stock_movements');
      await restart();
      final recovered = (await recovery.loadActive(1))!;
      expect(recovered.status, 'completed');
      expect(recovered.orderId, first.id);
      final replay = await checkout(reviewed: false);
      expect(replay.id, first.id);
      expect(replay.receiptNumber, first.receiptNumber);
      expect((await orders.listOrders()).length, 1);
      expect(await stock(), 8);
      expect(await AppDatabase.instance.db.query('stock_movements'), before);
      expect((await orders.getTenders(first.id)).length, 1);
      await expectLater(checkout(paid: 9), throwsStateError);
      await expectLater(checkout(userId: 2), throwsStateError);
      await recovery.acknowledgeCompleted(id: 'stable-sale', userId: 1);
      expect(await recovery.loadActive(1), isNull);
      expect((await checkout()).id, first.id);
      final late = await recovery.saveDraft(
        id: 'stable-sale',
        userId: 1,
        payload: {'stale': true},
        revision: 999,
      );
      expect(late.status, 'acknowledged');
      expect(late.orderId, first.id);
      expect(await recovery.loadActive(1), isNull);
    },
  );
  test(
    'concurrent checkout repeats are idempotent across transaction entry',
    () async {
      await prepare();
      final results = await Future.wait([checkout(), checkout()]);
      expect(results[0].id, results[1].id);
      expect(await stock(), 8);
      expect((await orders.listOrders()).length, 1);
    },
  );
  test(
    'failure binding completion rolls back order stock and tenders together',
    () async {
      await prepare();
      final db = AppDatabase.instance.db;
      await db.execute(
        "CREATE TRIGGER recovery_fault BEFORE UPDATE ON sale_recovery WHEN NEW.status='completed' BEGIN SELECT RAISE(ABORT, 'synthetic power boundary'); END",
      );
      await expectLater(checkout(), throwsA(anything));
      await restart();
      expect(await orders.listOrders(), isEmpty);
      expect(await stock(), 10);
      expect(await AppDatabase.instance.db.query('order_tenders'), isEmpty);
      expect((await recovery.loadActive(1))!.status, 'payment_review');
      await AppDatabase.instance.db.execute('DROP TRIGGER recovery_fault');
      await expectLater(checkout(reviewed: false), throwsStateError);
      await checkout();
      expect(await stock(), 8);
    },
  );
  test(
    'only one active journal per user and discarded id cannot resurrect',
    () async {
      await recovery.saveDraft(
        id: 'one',
        userId: 1,
        payload: payload,
        revision: 1,
      );
      await expectLater(
        recovery.saveDraft(id: 'two', userId: 1, payload: payload, revision: 1),
        throwsStateError,
      );
      await recovery.discardDraft(id: 'one', userId: 1);
      expect(
        (await recovery.saveDraft(
          id: 'one',
          userId: 1,
          payload: payload,
          revision: 100,
        )).status,
        'discarded',
      );
      await recovery.saveDraft(
        id: 'two',
        userId: 1,
        payload: payload,
        revision: 1,
      );
      expect((await recovery.loadActive(1))!.id, 'two');
    },
  );
  test(
    'v31 migration installs empty journal without changing existing data',
    () async {
      final db = AppDatabase.instance.db;
      final before = await db.query('products');
      await db.execute('DROP TABLE sale_recovery');
      await db.execute('PRAGMA user_version=31');
      await restart();
      expect(await AppDatabase.instance.db.query('products'), before);
      expect(await recovery.loadActive(1), isNull);
      expect(
        (await AppDatabase.instance.db.rawQuery(
          'PRAGMA user_version',
        )).single.values.single,
        AppDatabase.schemaVersion,
      );
      await prepare();
    },
  );
}
