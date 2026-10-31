import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/order_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/print_service.dart';
import 'package:cave_pos/core/utils/firestore_value.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late Map<String, Map<String, Object?>> remote;
  late Set<String> deleted;
  late List<Map<String, dynamic>> requests;
  var revision = 0;
  var losePaymentResponse = false;
  var denyCustomer = false;
  final cloud = CloudSyncService();
  Future<void> till(String name) async {
    if (AppDatabase.instance.isOpen) await AppDatabase.instance.close();
    final dir = Directory('${root.path}/$name');
    await dir.create(recursive: true);
    PathProviderPlatform.instance = _Paths(dir.path);
    await AppDatabase.instance.init();
    final prefs = PreferencesService();
    await prefs.ensureTable();
    await prefs.setString('cloud_sync_shop_id', 'shop');
    await prefs.setString('pos_installation_id', name.padRight(36, name));
    await prefs.setString(
      'cloud_sync_token_expiry',
      DateTime.now().add(const Duration(hours: 1)).toIso8601String(),
    );
    FlutterSecureStorage.setMockInitialValues({
      'cloud_sync_id_token': 'synthetic',
    });
  }

  Map<String, Object?> sale({String status = 'unpaid', double paid = 0}) => {
    'shopId': 'shop',
    'source': 'pos',
    'invoiceId': 'SAME-LABEL',
    'subtotal': 10.0,
    'totalAmount': 10.0,
    'paidAmount': paid,
    'dueAmount': 10 - paid,
    'currency': 'USD',
    'currencyDecimalPlaces': 2,
    'status': status,
    'paymentMethod': 'cash',
    'createdAt': DateTime.utc(2026, 1, 1),
    'updatedAt': DateTime.utc(2026, 1, 1, 0, 0, revision++),
    'payments': <Object>[],
    'items': [
      {
        'productId': 'product',
        'productName': 'Original',
        'quantity': 0.5,
        'unitPrice': 20.0,
        'discount': 0.0,
        'total': 10.0,
        'cost': 2.0,
        'note': 'Keep note',
      },
    ],
    'tenderBreakdown': [
      {
        'kind': 'received',
        'currency': 'USD',
        'amount': paid,
        'amountInBase': paid,
      },
    ],
    'createdBy': 'remote-owner',
  };
  Future<http.Response> server(http.Request req) async {
    if (req.url.path.endsWith(':runQuery')) {
      final query = (jsonDecode(req.body) as Map)['structuredQuery'] as Map;
      final collection = (query['from'] as List).first['collectionId'];
      final records =
          collection == 'deletedOrders'
              ? {
                for (final id in deleted)
                  id: <String, Object?>{'shopId': 'shop'},
              }
              : collection == 'orders'
              ? remote
              : <String, Map<String, Object?>>{};
      return http.Response(
        jsonEncode([
          for (final e in records.entries)
            {
              'document': {
                'name':
                    'projects/test/databases/(default)/documents/$collection/${e.key}',
                'fields': encodeFirestoreFields(e.value),
              },
            },
        ]),
        200,
      );
    }
    if (req.method == 'GET') {
      final id = req.url.pathSegments.last;
      return remote.containsKey(id)
          ? http.Response(
            jsonEncode({'fields': encodeFirestoreFields(remote[id]!)}),
            200,
          )
          : http.Response('{}', 404);
    }
    final data = Map<String, dynamic>.from(
      (jsonDecode(req.body) as Map)['data'] as Map? ?? {},
    );
    requests.add({'function': req.url.pathSegments.last, ...data});
    if (req.url.path.endsWith('mutateCatalogRecord')) {
      return http.Response(
        jsonEncode(
          denyCustomer
              ? {
                'error': {'message': 'CATALOG_LIMIT_REACHED'},
              }
              : {
                'result': {'id': data['id']},
              },
        ),
        denyCustomer ? 400 : 200,
      );
    }
    if (req.url.path.endsWith('createCapacityOrder')) {
      expect(data['clientProtocol'], 'canonical-bookkeeping-v1');
      remote.putIfAbsent(
        data['orderId'],
        () => Map<String, Object?>.from(data['order'] as Map),
      );
      return http.Response(
        jsonEncode({
          'result': {'created': true},
        }),
        200,
      );
    }
    if (req.url.path.endsWith('recordOrderPayment')) {
      expect(data['rejectOverpayment'], true);
      final order = remote[data['orderId']]!;
      final history = order['payments'] as List;
      if (!history.any((p) => (p as Map)['id'] == data['paymentId'])) {
        if ([
              'cancelled',
              'refunded',
              'voided',
              'void',
            ].contains(order['status']) ||
            (data['amount'] as num) > (order['dueAmount'] as num)) {
          return http.Response(
            jsonEncode({
              'error': {'message': 'ORDER_PAYMENT_CONFLICT'},
            }),
            400,
          );
        }
        history.add({
          'id': data['paymentId'],
          'amount': data['amount'],
          'method': data['method'],
        });
        order['paidAmount'] =
            (order['paidAmount'] as num) + (data['amount'] as num);
        order['dueAmount'] = 10 - (order['paidAmount'] as num);
        order['status'] = order['dueAmount'] == 0 ? 'paid' : 'partially_paid';
        order['updatedAt'] = DateTime.utc(2026, 1, 1, 0, 0, revision++);
      }
      if (losePaymentResponse) {
        losePaymentResponse = false;
        throw http.ClientException('synthetic lost response');
      }
      return http.Response(
        jsonEncode({
          'result': {'recorded': true},
        }),
        200,
      );
    }
    return http.Response('{}', 200);
  }

  Future<CloudSyncResult> pull() =>
      http.runWithClient(cloud.syncOrdersFromCloud, () => MockClient(server));
  setUp(() async {
    root = await Directory.systemTemp.createTemp('cave_two_tills_');
    remote = {};
    deleted = {};
    requests = [];
    revision = 0;
    losePaymentResponse = false;
    denyCustomer = false;
    await till('A');
  });
  tearDown(() async {
    await AppDatabase.instance.close();
    await root.delete(recursive: true);
  });
  Future<Map<String, Object?>> order(String id) async =>
      (await AppDatabase.instance.db.query(
        'orders',
        where: 'cloud_id=?',
        whereArgs: [id],
      )).single;
  Future<int> due(int orderId, double amount) =>
      OrderService().recordDuePayment(
        orderId: orderId,
        amount: amount,
        method: 'cash',
        userId: 1,
      );
  Future<bool> push(int orderId, int paymentId) => http.runWithClient(
    () => cloud.pushDuePaymentToCloud(
      orderId: orderId,
      localPaymentId: paymentId,
      amount: 999,
      method: 'ignored',
      userId: 99,
    ),
    () => MockClient(server),
  );

  test(
    'two tills sharing invoice labels import distinct immutable receipts exactly once',
    () async {
      remote = {'sale-A': sale(paid: 2), 'sale-B': sale(paid: 3)};
      for (final name in ['A', 'B', 'A']) {
        await till(name);
        expect((await pull()).success, true);
        expect((await pull()).success, true);
        final db = AppDatabase.instance.db;
        final rows = await db.query('orders');
        expect(rows, hasLength(2));
        expect(rows.map((r) => r['receipt_number']).toSet(), hasLength(2));
        expect(
          rows.map((r) => OrderEntity.fromMap(r).receiptNumber),
          everyElement('SAME-LABEL'),
        );
        expect(await db.query('order_items'), isEmpty);
        for (final row in rows) {
          expect(await OrderService().getItems(row['id'] as int), hasLength(1));
        }
        expect(await db.query('order_tenders'), hasLength(2));
        expect(
          (await OrderService().getItems(rows.first['id'] as int)).single.note,
          'Keep note',
        );
        expect(rows.map((r) => r['currency_decimal_places']), everyElement(2));
      }
    },
  );
  test(
    'two-till settlement overlays only missing local payments and survives lost response plus restart',
    () async {
      remote['sale'] = sale();
      expect((await pull()).success, true);
      final aId = (await order('sale'))['id'] as int;
      final aPayment = await due(aId, 3);
      final historyBefore =
          (await OrderService().getItems(aId)).map((i) => i.toMap()).toList();
      final tendersBefore = await AppDatabase.instance.db.query(
        'order_tenders',
      );
      final staffBefore = await AppDatabase.instance.db.query('users');
      await till('B');
      await pull();
      final bId = (await order('sale'))['id'] as int;
      final bPayment = await due(bId, 4);
      expect(await push(bId, bPayment), true);
      await till('A');
      await pull();
      await pull();
      expect((await order('sale'))['paid_amount'], 7);
      expect((await order('sale'))['due_amount'], 3);
      expect(
        (await AppDatabase.instance.db.query(
          'due_payments',
        )).single['sync_status'],
        'pending',
      );
      losePaymentResponse = true;
      expect(await push(aId, aPayment), false);
      await till('A');
      expect((await pull()).success, true);
      expect((await order('sale'))['paid_amount'], 7);
      expect(
        (await AppDatabase.instance.db.query(
          'due_payments',
        )).single['sync_status'],
        'synced',
      );
      expect(await push(aId, aPayment), true);
      expect(remote['sale']!['payments'] as List, hasLength(2));
      expect(
        (await OrderService().getItems(aId)).map((i) => i.toMap()).toList(),
        historyBefore,
      );
      expect(
        await AppDatabase.instance.db.query('order_tenders'),
        tendersBefore,
      );
      expect(await AppDatabase.instance.db.query('users'), staffBefore);
      await till('B');
      await pull();
      expect((await order('sale'))['paid_amount'], 7);
      final ids =
          (remote['sale']!['payments'] as List)
              .map((p) => (p as Map)['id'])
              .toSet();
      expect(ids, hasLength(2));
    },
  );
  test(
    'remote settlement conflicting with offline money stays pending and blocks further collection',
    () async {
      remote['sale'] = sale();
      await pull();
      final id = (await order('sale'))['id'] as int;
      final paymentId = await due(id, 3);
      remote['sale'] = sale(status: 'paid', paid: 10);
      expect((await pull()).success, false);
      expect((await order('sale'))['paid_amount'], 3);
      expect(await push(id, paymentId), false);
      expect(
        (await AppDatabase.instance.db.query(
          'due_payments',
        )).single['sync_status'],
        'pending',
      );
      expect(await OrderService().listDueOrders(), isEmpty);
      await expectLater(due(id, 1), throwsStateError);
    },
  );
  for (final status in [
    'cancelled',
    'canceled',
    'refunded',
    'voided',
    'void',
  ]) {
    test(
      '$status remains closed on import and rejects local collection',
      () async {
        remote['sale'] = sale(status: status);
        await pull();
        final id = (await order('sale'))['id'] as int;
        expect(await OrderService().listDueOrders(), isEmpty);
        await expectLater(due(id, 1), throwsStateError);
      },
    );
  }
  test(
    'transaction failure cannot leave partial imported receipt history',
    () async {
      final db = AppDatabase.instance.db;
      await db.execute(
        "CREATE TRIGGER fault_tender BEFORE INSERT ON order_tenders BEGIN SELECT RAISE(ABORT, 'synthetic interruption'); END",
      );
      remote['sale'] = sale(paid: 2);
      expect((await pull()).success, false);
      for (final table in [
        'orders',
        'order_items',
        'order_tenders',
        'cloud_order_state',
      ]) {
        expect(await db.query(table), isEmpty);
      }
      await db.execute('DROP TRIGGER fault_tender');
      await till('A');
      expect((await pull()).success, true);
      expect((await pull()).success, true);
      expect(
        await OrderService().getItems((await order('sale'))['id'] as int),
        hasLength(1),
      );
    },
  );
  test(
    'remote deletion quarantines history and pending money instead of deleting it',
    () async {
      remote['sale'] = sale();
      await pull();
      final id = (await order('sale'))['id'] as int;
      await due(id, 3);
      deleted.add('sale');
      remote.clear();
      expect((await pull()).success, false);
      expect(await AppDatabase.instance.db.query('orders'), hasLength(1));
      expect(
        await OrderService().getItems((await order('sale'))['id'] as int),
        hasLength(1),
      );
      expect(await AppDatabase.instance.db.query('due_payments'), hasLength(1));
      expect(await OrderService().listDueOrders(), isEmpty);
    },
  );
  test(
    'fully paid named sale must map its customer before upload and quota failure retains it',
    () async {
      final db = AppDatabase.instance.db;
      final customer = await db.insert('customers', {
        'name': 'Named',
        'sync_status': 'pending',
      });
      final product = await db.insert('products', {
        'name': 'Product',
        'sku': 'P',
        'barcode': '',
        'cloud_id': 'product',
        'sell_price': 10,
        'cost_price': 0,
      });
      final saleOrder = await OrderService().createOrder(
        items: [
          CartItem(
            product: ProductEntity.fromMap(
              (await db.query(
                'products',
                where: 'id=?',
                whereArgs: [product],
              )).single,
            ),
            qty: 1,
            unitPrice: 10,
          ),
        ],
        userId: 1,
        customerId: customer,
        discountAmount: 0,
        taxAmount: 0,
        paidAmount: 10,
        paymentMethod: 'cash',
        currencyCode: 'USD',
        exchangeRate: 1,
      );
      final items = await OrderService().getItems(saleOrder.id);
      denyCustomer = true;
      expect(
        (await http.runWithClient(
          () => cloud.pushOrderToCloud(saleOrder, items),
          () => MockClient(server),
        )).success,
        false,
      );
      expect(remote, isEmpty);
      expect((await order(saleOrder.cloudId!))['sync_status'], 'pending');
      denyCustomer = false;
      expect(
        (await http.runWithClient(
          () => cloud.pushOrderToCloud(saleOrder, items),
          () => MockClient(server),
        )).success,
        true,
      );
      final mapped =
          (await db.query(
            'customers',
            where: 'id=?',
            whereArgs: [customer],
          )).single['cloud_id'];
      expect(remote[saleOrder.cloudId]!['customerId'], mapped);
      expect(remote[saleOrder.cloudId]!['customerName'], 'Named');
    },
  );
  test(
    'missing product snapshot stays immutable through reimport and in-memory receipt rendering',
    () async {
      final db = AppDatabase.instance.db;
      final unrelated = await db.insert('products', {
        'name': 'Different unit',
        'sku': 'OTHER',
        'barcode': '',
        'sell_price': 999,
        'cost_price': 888,
        'stock_qty': 77,
        'currency_code': 'USD',
      });
      final before = await db.query('products');
      remote['sale'] = sale(paid: 2);
      await pull();
      final row = await order('sale');
      final id = row['id'] as int;
      final original = (await OrderService().getItems(id)).single;
      expect(original.productId, 0);
      expect(original.id, isNegative);
      expect(original.productId, isNot(unrelated));
      remote['sale'] = {
        ...sale(paid: 3),
        'items': [
          {
            'productName': 'Changed',
            'quantity': 1,
            'unitPrice': 10,
            'total': 10,
          },
        ],
      };
      await pull();
      final after = (await OrderService().getItems(id)).single;
      expect(after.toMap(), original.toMap());
      final pdf = await PrintService().receiptPdfBytes(
        sale: OrderEntity.fromMap(await order('sale')),
        items: [after],
        shop: ShopProfile.fromMap((await db.query('shop_profile')).single),
      );
      expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      expect(await db.query('products'), before);
    },
  );
  test(
    'stale remote revision cannot undo a settlement and mismatched payment identity stays pending',
    () async {
      remote['sale'] = sale();
      await pull();
      final old = Map<String, Object?>.from(remote['sale']!);
      remote['sale'] = sale(paid: 4);
      await pull();
      remote['sale'] = old;
      await pull();
      expect((await order('sale'))['paid_amount'], 4);
      final id = (await order('sale'))['id'] as int;
      final payment = await due(id, 3);
      final paymentRow =
          (await AppDatabase.instance.db.query(
            'due_payments',
            where: 'id=?',
            whereArgs: [payment],
          )).single;
      remote['sale'] = {
        ...sale(paid: 2),
        'payments': [
          {
            'id': paymentRow['cloud_payment_id'],
            'amount': 2.0,
            'method': 'cash',
          },
        ],
      };
      expect((await pull()).success, false);
      expect(
        (await AppDatabase.instance.db.query(
          'due_payments',
        )).single['sync_status'],
        'pending',
      );
      expect((await order('sale'))['paid_amount'], 7);
    },
  );
  test(
    'JOD initial-zero checkout keeps its later due ID and three-decimal history',
    () async {
      final db = AppDatabase.instance.db;
      await db.insert('currencies', {
        'code': 'JOD',
        'name': 'Dinar',
        'symbol': 'JOD',
        'rate_to_base': 1,
        'decimal_places': 3,
      });
      await db.update('shop_profile', {'base_currency': 'JOD'}, where: 'id=1');
      final customer = await db.insert('customers', {
        'name': 'Named',
        'cloud_id': 'customer',
        'sync_status': 'synced',
      });
      final productId = await db.insert('products', {
        'name': 'Product',
        'sku': 'JOD',
        'barcode': '',
        'cloud_id': 'product',
        'sell_price': 1.001,
        'cost_price': 0,
        'currency_code': 'JOD',
      });
      final product = ProductEntity.fromMap(
        (await db.query(
          'products',
          where: 'id=?',
          whereArgs: [productId],
        )).single,
      );
      final order = await OrderService().createOrder(
        items: [CartItem(product: product, qty: 1, unitPrice: 1.001)],
        userId: 1,
        customerId: customer,
        discountAmount: 0,
        taxAmount: 0,
        paidAmount: 0,
        paymentMethod: 'due',
        currencyCode: 'JOD',
        exchangeRate: 1,
      );
      final paymentId = await due(order.id, 0.001);
      final payment =
          (await db.query(
            'due_payments',
            where: 'id=?',
            whereArgs: [paymentId],
          )).single;
      final items = await OrderService().getItems(order.id);
      expect(
        (await http.runWithClient(
          () => cloud.pushOrderToCloud(order, items),
          () => MockClient(server),
        )).success,
        true,
      );
      final request = requests.singleWhere(
        (r) => r['function'] == 'createCapacityOrder',
      );
      expect(request['initialPaymentId'], isNull);
      expect(request['initialPaidAmount'], 0);
      expect(remote[order.cloudId]!['currencyDecimalPlaces'], 3);
      expect(
        (remote[order.cloudId]!['payments'] as List).single['id'],
        payment['cloud_payment_id'],
      );
      expect(
        (remote[order.cloudId]!['payments'] as List).single['amount'],
        0.001,
      );
    },
  );
  test(
    'cancelled fulfillment closes unpaid collection and retains an offline payment conflict',
    () async {
      remote['sale'] = sale();
      await pull();
      final id = (await order('sale'))['id'] as int;
      await due(id, 3);
      remote['sale'] = {...sale(), 'fulfillmentStatus': 'cancelled'};
      expect((await pull()).success, false);
      expect((await order('sale'))['status'], 'cancelled');
      expect(
        (await AppDatabase.instance.db.query(
          'due_payments',
        )).single['sync_status'],
        'pending',
      );
      expect(await OrderService().listDueOrders(), isEmpty);
      await expectLater(due(id, 1), throwsStateError);
      await AppDatabase.instance.db.update(
        'orders',
        {'status': 'due'},
        where: 'id=?',
        whereArgs: [id],
      );
      await AppDatabase.instance.db.delete('cloud_order_state');
      expect(await OrderService().listDueOrders(), isEmpty);
      await expectLater(due(id, 1), throwsStateError);
    },
  );
  test(
    'a returned paid receipt retains its financial sale when shipment fulfillment is later cancelled',
    () async {
      remote['sale'] = {
        ...sale(status: 'paid', paid: 10),
        'fulfillmentStatus': 'cancelled',
        'returnSummary': {'version': 1},
      };
      expect((await pull()).success, true);
      expect((await order('sale'))['status'], 'completed');
      expect((await order('sale'))['fulfillment_status'], 'cancelled');
    },
  );

  test(
    'known base currency change blocks new collection and retains already collected money',
    () async {
      remote['sale'] = sale();
      await pull();
      final id = (await order('sale'))['id'] as int;
      await due(id, 2);
      await AppDatabase.instance.db.update('shop_profile', {
        'base_currency': 'JOD',
      }, where: 'id=1');
      await expectLater(due(id, 1), throwsStateError);
      expect(
        (await AppDatabase.instance.db.query('due_payments')).single['amount'],
        2,
      );
      expect((await pull()).success, false);
      expect(
        (await AppDatabase.instance.db.query(
          'cloud_order_state',
        )).single['conflict'],
        'CURRENCY_RECONCILIATION_REQUIRED',
      );
      expect(
        (await AppDatabase.instance.db.query(
          'due_payments',
        )).single['sync_status'],
        'pending',
      );
    },
  );
}
