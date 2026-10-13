import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/product_service.dart';
import 'package:uuid/uuid.dart';

class OrderService {
  final _db = AppDatabase.instance;
  final _uuid = const Uuid();

  String _receiptNumber() =>
      'R-${DateTime.now().millisecondsSinceEpoch}-${_uuid.v4().substring(0, 4).toUpperCase()}';

  /// Creates an order, inserts line items, adjusts stock, returns the full [OrderEntity].
  Future<OrderEntity> createOrder({
    required List<CartItem> items,
    required int userId,
    int? customerId,
    required double discountAmount,
    required double taxAmount,
    required double paidAmount,
    required String paymentMethod,
    required String currencyCode,
    required double exchangeRate,

    /// What was physically handed over and given back, per currency - see
    /// order_tenders' table comment in app_database.dart. Optional: a plain
    /// single-currency sale (the common case, and every due/card sale)
    /// passes none, and no rows are written. Must already net out to
    /// [paidAmount] in base currency - this only persists the breakdown,
    /// it does not recompute paidAmount from it.
    List<OrderTenderEntity> tenderRows = const [],

    /// The customer used a loyalty reward on this sale.
    bool loyaltyRedeemed = false,

    /// The restaurant table this sale was for (a table's bill).
    String? tableNumber,

    /// Dine-in service charge, added to the total, and its rate.
    double serviceCharge = 0,
    double serviceChargePercent = 0,
  }) async {
    if (paymentMethod == 'due' && customerId == null) {
      throw ArgumentError('Guest customer cannot use due payment.');
    }

    final subtotal = items.fold<double>(0, (sum, item) => sum + item.lineTotal);
    final totalAmount = subtotal - discountAmount + taxAmount + serviceCharge;
    final dueAmount = totalAmount - paidAmount;
    final status = dueAmount > 0 ? 'due' : 'completed';
    final receiptNumber = _receiptNumber();

    // Only deduct stock if the linked shop has opted in to inventory
    // tracking (shops/{shopId}.stockTrackingEnabled, synced into
    // shop_profile.track_stock) - otherwise a shop that doesn't manage
    // inventory shouldn't have every sale silently move stock counts.
    final shopRows = await _db.db.query(
      'shop_profile',
      columns: ['track_stock'],
      where: 'id = 1',
    );
    final trackStock =
        shopRows.isNotEmpty && (shopRows.first['track_stock'] as int?) == 1;

    final orderId = await _db.db.transaction<int>((txn) async {
      final id = await txn.insert('orders', {
        'cloud_id': 'pos_${_uuid.v4()}',
        'stock_applied': trackStock ? 1 : 0,
        'receipt_number': receiptNumber,
        'customer_id': customerId,
        'user_id': userId,
        'subtotal': subtotal,
        'discount_amount': discountAmount,
        'tax_amount': taxAmount,
        'total_amount': totalAmount,
        'paid_amount': paidAmount,
        'due_amount': dueAmount,
        'currency_code': currencyCode,
        'exchange_rate': exchangeRate,
        'payment_method': paymentMethod,
        'status': status,
        'loyalty_redeemed': loyaltyRedeemed ? 1 : 0,
        'table_number': tableNumber,
        'service_charge': serviceCharge,
        'service_charge_percent': serviceChargePercent,
      });

      for (final item in items) {
        await txn.insert('order_items', {
          'order_id': id,
          'product_id': item.product.id,
          'product_name': item.product.name,
          'qty': item.qty,
          'unit_price': item.unitPrice,
          'discount': item.discount,
          'line_total': item.lineTotal,
          'unit_cost': item.product.costPrice,
          'note': item.note,
        });
        if (trackStock) {
          await txn.rawUpdate(
            'UPDATE products SET stock_qty = stock_qty - ? WHERE id = ?',
            [item.qty, item.product.id],
          );
        }
      }

      for (final tender in tenderRows) {
        await txn.insert('order_tenders', {
          'order_id': id,
          'kind': tender.kind,
          'currency_code': tender.currencyCode,
          'amount': tender.amount,
          'amount_in_base': tender.amountInBase,
        });
      }

      return id;
    });

    ProductService.invalidateGlobalCache();

    // Return the entity directly — no second round-trip needed.
    final rows = await _db.db.query(
      'orders',
      where: 'id = ?',
      whereArgs: [orderId],
    );
    return OrderEntity.fromMap(rows.first);
  }

  Future<List<OrderEntity>> listOrders({
    String? status,
    DateTime? from,
    DateTime? to,
    int? userId,
    bool includeArchived = true,
  }) async {
    final where = <String>[if (!includeArchived) 'is_archived = 0'];
    final args = <Object>[];

    if (status != null) {
      where.add('status = ?');
      args.add(status);
    }
    if (from != null) {
      where.add('created_at >= ?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      where.add('created_at <= ?');
      args.add(to.toIso8601String());
    }
    if (userId != null) {
      where.add('user_id = ?');
      args.add(userId);
    }

    final rows = await _db.db.query(
      'orders',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
    );
    return rows.map(OrderEntity.fromMap).toList();
  }

  Future<OrderEntity?> getById(int id) async {
    final rows = await _db.db.query('orders', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : OrderEntity.fromMap(rows.first);
  }

  Future<List<OrderItemEntity>> getItems(int orderId) async {
    final rows = await _db.db.query(
      'order_items',
      where: 'order_id = ?',
      whereArgs: [orderId],
    );
    return rows.map(OrderItemEntity.fromMap).toList();
  }

  /// The tender/change breakdown for one order, if it was a mixed-currency
  /// sale (see order_tenders' table comment in app_database.dart) - empty
  /// for a plain single-currency sale.
  Future<List<OrderTenderEntity>> getTenders(int orderId) async {
    final rows = await _db.db.query(
      'order_tenders',
      where: 'order_id = ?',
      whereArgs: [orderId],
    );
    return rows.map(OrderTenderEntity.fromMap).toList();
  }

  /// Record a due payment and update the order. Returns the new
  /// `due_payments` row id, so callers can push the payment to the cloud
  /// (see CloudSyncService.pushDuePaymentToCloud) with a stable reference.
  Future<int> recordDuePayment({
    required int orderId,
    required double amount,
    required String method,
    required int userId,
  }) async {
    late final int paymentId;
    await _db.db.transaction((txn) async {
      paymentId = await txn.insert('due_payments', {
        'order_id': orderId,
        'amount': amount,
        'method': method,
        'user_id': userId,
      });
      await txn.rawUpdate(
        'UPDATE orders SET paid_amount = paid_amount + ?, due_amount = due_amount - ? WHERE id = ?',
        [amount, amount, orderId],
      );
      // Mark completed if fully paid
      await txn.rawUpdate(
        "UPDATE orders SET status = 'completed' WHERE id = ? AND due_amount <= 0",
        [orderId],
      );
    });
    return paymentId;
  }

  /// List orders with outstanding dues.
  Future<List<OrderEntity>> listDueOrders() async {
    final rows = await _db.db.query(
      'orders',
      where: 'due_amount > 0',
      orderBy: 'created_at ASC',
    );
    return rows.map(OrderEntity.fromMap).toList();
  }

  Future<List<DuePaymentEntity>> getDuePayments(int orderId) async {
    final rows = await _db.db.query(
      'due_payments',
      where: 'order_id = ?',
      whereArgs: [orderId],
      orderBy: 'paid_at DESC',
    );
    return rows.map(DuePaymentEntity.fromMap).toList();
  }
}
