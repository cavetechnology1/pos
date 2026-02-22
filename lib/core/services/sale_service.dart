import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/product_service.dart';
import 'package:uuid/uuid.dart';

class SaleService {
  final _db = AppDatabase.instance;
  final _uuid = const Uuid();

  String _receiptNumber() =>
      'R-${DateTime.now().millisecondsSinceEpoch}-${_uuid.v4().substring(0, 4).toUpperCase()}';

  /// Creates a sale, inserts line items, adjusts stock, returns the full [SaleEntity].
  Future<SaleEntity> createSale({
    required List<CartItem> items,
    required int userId,
    int? customerId,
    required double discountAmount,
    required double taxAmount,
    required double paidAmount,
    required String paymentMethod,
    required String currencyCode,
    required double exchangeRate,
  }) async {
    if (paymentMethod == 'due' && customerId == null) {
      throw ArgumentError('Guest customer cannot use due payment.');
    }

    final subtotal = items.fold<double>(0, (sum, item) => sum + item.lineTotal);
    final totalAmount = subtotal - discountAmount + taxAmount;
    final dueAmount = totalAmount - paidAmount;
    final status = dueAmount > 0 ? 'due' : 'completed';
    final receiptNumber = _receiptNumber();

    final saleId = await _db.db.transaction<int>((txn) async {
      final id = await txn.insert('sales', {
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
      });

      for (final item in items) {
        await txn.insert('sale_items', {
          'sale_id': id,
          'product_id': item.product.id,
          'product_name': item.product.name,
          'qty': item.qty,
          'unit_price': item.unitPrice,
          'discount': item.discount,
          'line_total': item.lineTotal,
        });
        // Deduct stock
        await txn.rawUpdate(
          'UPDATE products SET stock_qty = stock_qty - ? WHERE id = ?',
          [item.qty, item.product.id],
        );
      }

      return id;
    });

    ProductService.invalidateGlobalCache();

    // Return the entity directly — no second round-trip needed.
    final rows = await _db.db.query(
      'sales',
      where: 'id = ?',
      whereArgs: [saleId],
    );
    return SaleEntity.fromMap(rows.first);
  }

  Future<List<SaleEntity>> listSales({
    String? status,
    DateTime? from,
    DateTime? to,
  }) async {
    final where = <String>[];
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

    final rows = await _db.db.query(
      'sales',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
    );
    return rows.map(SaleEntity.fromMap).toList();
  }

  Future<SaleEntity?> getById(int id) async {
    final rows = await _db.db.query('sales', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : SaleEntity.fromMap(rows.first);
  }

  Future<List<SaleItemEntity>> getItems(int saleId) async {
    final rows = await _db.db.query(
      'sale_items',
      where: 'sale_id = ?',
      whereArgs: [saleId],
    );
    return rows.map(SaleItemEntity.fromMap).toList();
  }

  /// Record a due payment and update the sale.
  Future<void> recordDuePayment({
    required int saleId,
    required double amount,
    required String method,
    required int userId,
  }) async {
    await _db.db.transaction((txn) async {
      await txn.insert('due_payments', {
        'sale_id': saleId,
        'amount': amount,
        'method': method,
        'user_id': userId,
      });
      await txn.rawUpdate(
        'UPDATE sales SET paid_amount = paid_amount + ?, due_amount = due_amount - ? WHERE id = ?',
        [amount, amount, saleId],
      );
      // Mark completed if fully paid
      await txn.rawUpdate(
        "UPDATE sales SET status = 'completed' WHERE id = ? AND due_amount <= 0",
        [saleId],
      );
    });
  }

  /// List sales with outstanding dues.
  Future<List<SaleEntity>> listDueSales() async {
    final rows = await _db.db.query(
      'sales',
      where: 'due_amount > 0',
      orderBy: 'created_at ASC',
    );
    return rows.map(SaleEntity.fromMap).toList();
  }

  Future<List<DuePaymentEntity>> getDuePayments(int saleId) async {
    final rows = await _db.db.query(
      'due_payments',
      where: 'sale_id = ?',
      whereArgs: [saleId],
      orderBy: 'paid_at DESC',
    );
    return rows.map(DuePaymentEntity.fromMap).toList();
  }
}
