import 'package:cave_pos/core/database/app_database.dart';

/// Provides aggregated analytics queries.
class AnalyticsService {
  final _db = AppDatabase.instance;

  /// Total orders for a date range.
  Future<Map<String, double>> orderTotals({
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT
        COUNT(*)           as order_count,
        COALESCE(SUM(total_amount), 0)  as total_revenue,
        COALESCE(SUM(discount_amount),0) as total_discount,
        COALESCE(SUM(tax_amount), 0)    as total_tax,
        COALESCE(SUM(paid_amount), 0)   as total_paid,
        COALESCE(SUM(due_amount), 0)    as total_due
      FROM orders
      WHERE created_at >= ? AND created_at <= ?
    ''',
      [from.toIso8601String(), to.toIso8601String()],
    );

    final r = rows.first;
    return {
      'order_count': (r['order_count'] as num).toDouble(),
      'total_revenue': (r['total_revenue'] as num).toDouble(),
      'total_discount': (r['total_discount'] as num).toDouble(),
      'total_tax': (r['total_tax'] as num).toDouble(),
      'total_paid': (r['total_paid'] as num).toDouble(),
      'total_due': (r['total_due'] as num).toDouble(),
    };
  }

  /// Daily revenue for a date range (for line chart).
  Future<List<Map<String, dynamic>>> dailyRevenue({
    required DateTime from,
    required DateTime to,
  }) async {
    return await _db.db.rawQuery(
      '''
      SELECT date(created_at) as day, SUM(total_amount) as revenue
      FROM orders
      WHERE created_at >= ? AND created_at <= ?
      GROUP BY date(created_at)
      ORDER BY day
    ''',
      [from.toIso8601String(), to.toIso8601String()],
    );
  }

  /// Top selling products (by quantity).
  Future<List<Map<String, dynamic>>> topProducts({int limit = 10}) async {
    return await _db.db.rawQuery(
      '''
      SELECT product_name, SUM(qty) as total_qty, SUM(line_total) as total_revenue
      FROM order_items oi
      JOIN orders o ON oi.order_id = o.id
      GROUP BY product_id
      ORDER BY total_qty DESC
      LIMIT ?
    ''',
      [limit],
    );
  }

  /// Top customers by spend.
  Future<List<Map<String, dynamic>>> topCustomers({int limit = 10}) async {
    return await _db.db.rawQuery(
      '''
      SELECT c.name, SUM(o.total_amount) as total_spend, SUM(o.due_amount) as total_due
      FROM orders o
      JOIN customers c ON o.customer_id = c.id
      GROUP BY o.customer_id
      ORDER BY total_spend DESC
      LIMIT ?
    ''',
      [limit],
    );
  }

  /// Payment method breakdown.
  Future<List<Map<String, dynamic>>> paymentMethodBreakdown({
    required DateTime from,
    required DateTime to,
  }) async {
    return await _db.db.rawQuery(
      '''
      SELECT payment_method, COUNT(*) as count, SUM(total_amount) as total
      FROM orders
      WHERE created_at >= ? AND created_at <= ?
      GROUP BY payment_method
    ''',
      [from.toIso8601String(), to.toIso8601String()],
    );
  }

  /// Orders by cashier / user.
  Future<List<Map<String, dynamic>>> ordersByUser({
    required DateTime from,
    required DateTime to,
  }) async {
    return await _db.db.rawQuery(
      '''
      SELECT u.display_name, COUNT(*) as order_count, SUM(o.total_amount) as total
      FROM orders o
      JOIN users u ON o.user_id = u.id
      WHERE o.created_at >= ? AND o.created_at <= ?
      GROUP BY o.user_id
      ORDER BY total DESC
    ''',
      [from.toIso8601String(), to.toIso8601String()],
    );
  }
}
