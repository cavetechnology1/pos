// listOrders(userId:) and orderListProvider against a real temp database:
// a cashier only ever sees the orders they themselves rang up.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/order_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.basePath);
  final String basePath;

  @override
  Future<String?> getApplicationSupportPath() async => basePath;
}

Future<int> _createUser(String username, String role) => AppDatabase.instance.db.insert(
  'users',
  {
    'username': username,
    'display_name': username,
    'role': role,
    'password_hash': 'x',
    'is_active': 1,
  },
);

int _receiptCounter = 0;

Future<void> _createOrder(int userId) => AppDatabase.instance.db.insert('orders', {
  'receipt_number': 'R-${_receiptCounter++}',
  'user_id': userId,
  'subtotal': 10,
  'discount_amount': 0,
  'tax_amount': 0,
  'total_amount': 10,
  'paid_amount': 10,
  'status': 'completed',
  'payment_method': 'cash',
  'currency_code': 'USD',
});

void main() {
  late Directory tempDir;
  late int ownerId, cashierAId, cashierBId;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('cave_pos_orders_perms_');
    PathProviderPlatform.instance = _FakePathProvider(tempDir.path);
    await AppDatabase.instance.init();
    await PreferencesService().ensureTable();

    ownerId = await _createUser('owner2', 'owner');
    cashierAId = await _createUser('cashierA', 'cashier');
    cashierBId = await _createUser('cashierB', 'cashier');
    await _createOrder(ownerId);
    await _createOrder(cashierAId);
    await _createOrder(cashierAId);
    await _createOrder(cashierBId);
  });

  tearDown(() async {
    await AppDatabase.instance.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('listOrders(userId:) filters to just that user\'s orders', () async {
    final service = OrderService();
    expect(await service.listOrders(), hasLength(4));
    expect(await service.listOrders(userId: cashierAId), hasLength(2));
    expect(await service.listOrders(userId: cashierBId), hasLength(1));
    expect(
      (await service.listOrders(userId: cashierAId)).every((o) => o.userId == cashierAId),
      isTrue,
    );
  });

  test('orderListProvider shows everything to an owner, only own orders to a cashier', () async {
    final ownerContainer = ProviderContainer(
      overrides: [
        currentUserProvider.overrideWith(
          (ref) => UserSession(id: ownerId, username: 'o', displayName: 'o', role: 'owner'),
        ),
      ],
    );
    addTearDown(ownerContainer.dispose);

    final cashierContainer = ProviderContainer(
      overrides: [
        currentUserProvider.overrideWith(
          (ref) => UserSession(id: cashierAId, username: 'a', displayName: 'a', role: 'cashier'),
        ),
      ],
    );
    addTearDown(cashierContainer.dispose);

    final ownerOrders = await ownerContainer.read(orderListProvider.future);
    final cashierOrders = await cashierContainer.read(orderListProvider.future);

    expect(ownerOrders, hasLength(4));
    expect(cashierOrders, hasLength(2));
    expect(cashierOrders.every((o) => o.userId == cashierAId), isTrue);
  });

  test(
    'tied timestamps page stably with full totals and scoped overview reuse',
    () async {
      final db = AppDatabase.instance.db;
      await db.rawInsert(
        '''
      WITH RECURSIVE n(i) AS (
        VALUES(1) UNION ALL SELECT i+1 FROM n WHERE i < 1040
      )
      INSERT INTO orders (
        receipt_number, user_id, subtotal, total_amount, paid_amount,
        currency_decimal_places, created_at
      )
      SELECT printf('TIE-%04d', i), ?, 10, 10, 10, 2, '9998-01-01' FROM n
    ''',
        [cashierAId],
      );

      await db.update(
        'orders',
        {'currency_decimal_places': 2},
        where: 'user_id = ?',
        whereArgs: [cashierAId],
      );

      final service = OrderService();
      final query = (
        search: '',
        from: null as DateTime?,
        method: 'all',
        page: 0,
        size: 25,
        customerReference: 'Customer {id}',
      );
      final overview = await service.loadReceiptHistory(
        query,
        includeArchived: false,
        userId: cashierAId,
        isCancelled: () => false,
      );
      expect(overview.orders.first.receiptNumber, 'TIE-1040');
      expect(overview.count, 1042);
      expect(overview.summary.currencies.single.count, 1042);
      final deep = await service.loadReceiptHistory(
        (
          search: query.search,
          from: query.from,
          method: query.method,
          page: 41,
          size: query.size,
          customerReference: query.customerReference,
        ),
        includeArchived: false,
        userId: cashierAId,
        isCancelled: () => false,
        overview: overview,
      );
      expect(deep.orders.first.receiptNumber, 'TIE-0015');
      expect(deep.orders, hasLength(17));
      expect(deep.summary, same(overview.summary));
      await db.update(
        'orders',
        {'due_amount': 1},
        where: 'id = ?',
        whereArgs: [overview.orders.first.id],
      );
      final afterChange = await service.loadReceiptHistory(
        query,
        includeArchived: false,
        userId: cashierAId,
        isCancelled: () => false,
        overview: overview,
      );
      expect(afterChange.count, overview.count);
      expect(overview.summary.currencies.single.due, '0.00');
      expect(afterChange.summary.currencies.single.due, '1.00');
      expect(afterChange.orders.first.dueAmount, 1);

      final otherCashier = await service.loadReceiptHistory(
        query,
        includeArchived: false,
        userId: cashierBId,
        isCancelled: () => false,
        overview: overview,
      );
      expect(otherCashier.count, 1);
      expect(otherCashier.orders.single.userId, cashierBId);
      expect(otherCashier.summary, isNot(same(overview.summary)));
    },
  );

  test(
    'reopening the database invalidates cached history with equal counters',
    () async {
      final storage = AppDatabase.instance;
      await storage.db.update(
        'orders',
        {'currency_decimal_places': 2},
        where: 'user_id = ?',
        whereArgs: [cashierAId],
      );
      await storage.close();
      await storage.init();

      final service = OrderService();
      final query = (
        search: '',
        from: null as DateTime?,
        method: 'all',
        page: 0,
        size: 25,
        customerReference: 'Customer {id}',
      );
      final overview = await service.loadReceiptHistory(
        query,
        includeArchived: false,
        userId: cashierAId,
        isCancelled: () => false,
      );
      await storage.db.update(
        'orders',
        {'due_amount': 3},
        where: 'id = ?',
        whereArgs: [overview.orders.first.id],
      );
      await storage.close();
      await storage.init();

      final reopened = await service.loadReceiptHistory(
        query,
        includeArchived: false,
        userId: cashierAId,
        isCancelled: () => false,
        overview: overview,
      );
      expect(reopened.count, overview.count);
      expect(
        reopened.databaseRevision!.local,
        overview.databaseRevision!.local,
      );
      expect(
        reopened.databaseRevision!.external,
        overview.databaseRevision!.external,
      );
      expect(
        reopened.databaseRevision!.database,
        isNot(same(overview.databaseRevision!.database)),
      );
      expect(overview.summary.currencies.single.due, '0.00');
      expect(reopened.summary.currencies.single.due, '3.00');
      expect(reopened.orders.first.dueAmount, 3);
    },
  );
}
