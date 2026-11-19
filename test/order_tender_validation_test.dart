import 'package:cave_pos/core/services/sale_recovery_service.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/order_service.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.root);
  final String root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
}

OrderTenderEntity row(
  double amount, {
  double? base,
  String code = 'USD',
  String kind = 'tender',
}) => OrderTenderEntity(
  id: 0,
  orderId: 0,
  kind: kind,
  currencyCode: code,
  amount: amount,
  amountInBase: base ?? amount,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late PathProviderPlatform previous;
  late ProductEntity product;
  late int userId;
  final orders = OrderService();
  setUp(() async {
    previous = PathProviderPlatform.instance;
    root = await Directory.systemTemp.createTemp('fictional-order-tender-');
    PathProviderPlatform.instance = _Paths(root.path);
    await AppDatabase.instance.init();
    final db = AppDatabase.instance.db;
    await db.update('shop_profile', {
      'track_stock': 1,
      'base_currency': 'USD',
    }, where: 'id=1');
    for (final currency in [
      {
        'code': 'JPY',
        'name': 'Fictional zero-place currency',
        'symbol': 'J',
        'rate_to_base': 3,
        'decimal_places': 0,
      },
      {
        'code': 'FXA',
        'name': 'Fictional FX A',
        'symbol': 'A',
        'rate_to_base': 2,
        'decimal_places': 2,
      },
      {
        'code': 'FXB',
        'name': 'Fictional FX B',
        'symbol': 'B',
        'rate_to_base': 2.5,
        'decimal_places': 2,
      },
    ]) {
      await db.insert('currencies', currency);
    }
    userId = (await db.query('users', limit: 1)).single['id'] as int;
    final id = await db.insert('products', {
      'name': 'Fictional coffee',
      'sku': 'TENDER-ONLY',
      'barcode': 'TENDER-ONLY',
      'stock_qty': 10,
      'sell_price': 4.5,
      'cost_price': 1,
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
  Future<OrderEntity> sell({
    double paid = 4.5,
    double price = 4.5,
    List<OrderTenderEntity> rows = const [],
  }) => orders.createOrder(
    items: [CartItem(product: product, qty: 1, unitPrice: price)],
    userId: userId,
    discountAmount: 0,
    taxAmount: 0,
    paidAmount: paid,
    paymentMethod: 'cash',
    currencyCode: 'USD',
    exchangeRate: 1,
    tenderRows: rows,
  );
  Future<Map<String, Object?>> economicRows() async {
    final db = AppDatabase.instance.db;
    final names = (await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name",
        ))
        .map((r) => r['name'] as String)
        .where(
          (name) =>
              {
                'orders',
                'order_items',
                'order_tenders',
                'products',
                'stock_movements',
                'inventory_context',
                'sale_recovery',
              }.contains(name) ||
              name.startsWith('ingredient_') ||
              name.startsWith('restaurant_sale_requests') ||
              name.startsWith('order_stock_'),
        );
    return {
      for (final name in names) name: await db.query(name, orderBy: 'rowid'),
    };
  }

  final invalid = <({String name, double paid, List<OrderTenderEntity> rows})>[
    (
      name: 'raw USD 4.505 is not rounded into a different payment',
      paid: 4.51,
      rows: [row(4.505)],
    ),
    (name: 'negative original tender', paid: 0, rows: [row(-1)]),
    (name: 'NaN original tender', paid: 1, rows: [row(double.nan, base: 1)]),
    (
      name: 'infinite original tender',
      paid: 1,
      rows: [row(double.infinity, base: 1)],
    ),
    (
      name: 'negative converted amount',
      paid: 0,
      rows: [row(1, base: -1, code: 'FXA')],
    ),
    (
      name: 'NaN converted amount',
      paid: 1,
      rows: [row(1, base: double.nan, code: 'FXA')],
    ),
    (
      name: 'infinite converted amount',
      paid: 1,
      rows: [row(1, base: double.infinity, code: 'FXA')],
    ),
    (name: 'unknown tender kind', paid: 1, rows: [row(1, kind: 'refund')]),
    (name: 'unknown currency', paid: 1, rows: [row(1, code: 'BAD')]),
    (
      name: 'own zero-place foreign grid',
      paid: 0.5,
      rows: [row(1.5, base: 0.5, code: 'JPY')],
    ),
    (
      name: 'same-base original and conversion disagree',
      paid: 2,
      rows: [row(1, base: 2)],
    ),
    (
      name: 'same-base converted fraction',
      paid: 1,
      rows: [row(1, base: 1.004)],
    ),
    (
      name: 'net does not equal supplied paid amount',
      paid: 4.5,
      rows: [row(5)],
    ),
    (
      name: 'change exceeds tender',
      paid: 0,
      rows: [row(5), row(6, kind: 'change')],
    ),
    (name: 'paid scalar off-grid without rows', paid: 4.505, rows: []),
    (name: 'NaN paid scalar', paid: double.nan, rows: []),
  ];
  for (final value in invalid) {
    test(
      'rejects NEW ${value.name} with no economic or stock effects',
      () async {
        final before = await economicRows();
        await expectLater(
          sell(paid: value.paid, rows: value.rows),
          throwsArgumentError,
        );
        expect(await economicRows(), before);
      },
    );
  }
  for (final places in [0, 1, 2, 3, 4]) {
    test(
      'configured exponent $places accepts its own smallest increment',
      () async {
        await AppDatabase.instance.db.update(
          'currencies',
          {'decimal_places': places},
          where: 'code=?',
          whereArgs: ['USD'],
        );
        final amount = [2.0, 1.1, 1.01, 1.001, 1.0001][places];
        final order = await sell(
          paid: amount,
          price: amount,
          rows: [row(amount)],
        );
        expect(order.currencyDecimalPlaces, places);
        expect(order.paidAmount, amount);
        expect((await orders.getTenders(order.id)).single.amount, amount);
      },
    );
  }
  for (final invalidPlaces in [-1, 5, 2.5, 'invalid']) {
    test(
      'explicit invalid currency metadata $invalidPlaces is not clamped/fallback',
      () async {
        await AppDatabase.instance.db.update(
          'currencies',
          {'decimal_places': invalidPlaces},
          where: 'code=?',
          whereArgs: ['USD'],
        );
        final before = await economicRows();
        await expectLater(sell(rows: [row(4.5)]), throwsArgumentError);
        expect(await economicRows(), before);
      },
    );
  }
  test(
    'foreign converted fractions retain aggregate rounding and raw rows',
    () async {
      final rows = List.generate(3, (_) => row(1, base: 1 / 3, code: 'JPY'));
      final order = await sell(paid: 1, price: 1, rows: rows);
      expect(order.paidAmount, 1);
      final saved = await orders.getTenders(order.id);
      expect(saved, hasLength(3));
      expect(
        saved.every((r) => r.amountInBase == 1 / 3 && r.amount == 1),
        true,
      );
    },
  );
  test(
    'tender and change aggregates round separately before netting',
    () async {
      final order = await sell(
        paid: 0.01,
        price: 0.01,
        rows: [
          row(0.01, base: 0.005, code: 'FXA'),
          row(0.01, base: 0.004, code: 'FXB', kind: 'change'),
        ],
      );
      expect(order.paidAmount, 0.01);
      final saved = await orders.getTenders(order.id);
      expect(saved.map((r) => r.amountInBase), [0.005, 0.004]);
    },
  );
  test(
    'binary representation noise is accepted without rewriting original tender',
    () async {
      final amount = 0.1 + 0.2;
      final order = await sell(paid: 0.3, price: 0.3, rows: [row(amount)]);
      expect(order.paidAmount, 0.3);
      expect((await orders.getTenders(order.id)).single.amount, amount);
    },
  );
  test('existing coherent overpayment policy is preserved', () async {
    final order = await sell(paid: 5, price: 1, rows: [row(5)]);
    expect(order.paidAmount, 5);
    expect(order.totalAmount, 1);
  });
  test(
    'historical anomalous tender reads are not normalized or migrated',
    () async {
      final order = await sell(rows: [row(4.5)]);
      final db = AppDatabase.instance.db;
      await db.update(
        'order_tenders',
        {'amount': 4.505, 'amount_in_base': 4.505},
        where: 'order_id=?',
        whereArgs: [order.id],
      );
      final before = await economicRows();
      final saved = (await orders.getTenders(order.id)).single;
      expect(saved.amount, 4.505);
      expect(saved.amountInBase, 4.505);
      expect(await economicRows(), before);
    },
  );
  test(
    'invalid reviewed NEW payment retains the recovery review and all rows',
    () async {
      final recovery = SaleRecoveryService();
      await recovery.saveDraft(
        id: 'bad-payment',
        userId: userId,
        payload: {'fictional': true},
        revision: 1,
      );
      await recovery.markPaymentUncertain(
        id: 'bad-payment',
        userId: userId,
        expectedRevision: 1,
      );
      final before = await economicRows();
      await expectLater(
        orders.createOrder(
          items: [CartItem(product: product, qty: 1, unitPrice: 4.5)],
          userId: userId,
          discountAmount: 0,
          taxAmount: 0,
          paidAmount: 4.51,
          paymentMethod: 'cash',
          currencyCode: 'USD',
          exchangeRate: 1,
          tenderRows: [row(4.505)],
          recoveryOperationId: 'bad-payment',
          recoveryRevision: 1,
          recoveryReviewed: true,
        ),
        throwsArgumentError,
      );
      expect(
        (await recovery.load(id: 'bad-payment', userId: userId)).status,
        'payment_review',
      );
      expect(await economicRows(), before);
    },
  );
  test(
    'completed exact replay survives changed/invalid currency without another sale',
    () async {
      final db = AppDatabase.instance.db, recovery = SaleRecoveryService();
      await db.update(
        'currencies',
        {'decimal_places': 3},
        where: 'code=?',
        whereArgs: ['USD'],
      );
      await recovery.saveDraft(
        id: 'historical-payment',
        userId: userId,
        payload: {'fictional': true},
        revision: 1,
      );
      await recovery.markPaymentUncertain(
        id: 'historical-payment',
        userId: userId,
        expectedRevision: 1,
      );
      Future<OrderEntity> retry({
        double amount = 4.505,
        bool reviewed = false,
      }) => orders.createOrder(
        items: [CartItem(product: product, qty: 1, unitPrice: 4.505)],
        userId: userId,
        discountAmount: 0,
        taxAmount: 0,
        paidAmount: amount,
        paymentMethod: 'cash',
        currencyCode: 'USD',
        exchangeRate: 1,
        tenderRows: [row(amount)],
        recoveryOperationId: 'historical-payment',
        recoveryRevision: 1,
        recoveryReviewed: reviewed,
      );
      final original = await retry(reviewed: true);
      await db.update(
        'currencies',
        {'decimal_places': 2},
        where: 'code=?',
        whereArgs: ['USD'],
      );
      await AppDatabase.instance.close();
      await AppDatabase.instance.init();
      final before = await economicRows();
      expect((await retry()).id, original.id);
      expect((await orders.getTenders(original.id)).single.amount, 4.505);
      await expectLater(retry(amount: 4.51), throwsStateError);
      expect(await economicRows(), before);
      await AppDatabase.instance.db.update(
        'currencies',
        {'decimal_places': 'invalid'},
        where: 'code=?',
        whereArgs: ['USD'],
      );
      expect((await retry()).id, original.id);
      expect(await economicRows(), before);
    },
  );
  test('caller cannot mutate tender rows after admission begins', () async {
    final rows = [row(4.5)];
    final pending = sell(rows: rows);
    rows.add(row(4.505));
    final order = await pending;
    expect((await orders.getTenders(order.id)).map((r) => r.amount), [4.5]);
  });
}
