import 'package:pos_desktop/core/database/app_database.dart';

/// Provides aggregated analytics queries.
class AnalyticsService {
  final _db = AppDatabase.instance;

  /// Total sales for a date range.
  Future<Map<String, double>> salesTotals({
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await _db.db.rawQuery(
      '''
      SELECT
        COUNT(*)           as sale_count,
        COALESCE(SUM(total_amount), 0)  as total_revenue,
        COALESCE(SUM(discount_amount),0) as total_discount,
        COALESCE(SUM(tax_amount), 0)    as total_tax,
        COALESCE(SUM(paid_amount), 0)   as total_paid,
        COALESCE(SUM(due_amount), 0)    as total_due
      FROM sales
      WHERE created_at >= ? AND created_at <= ?
    ''',
      [from.toIso8601String(), to.toIso8601String()],
    );

    final r = rows.first;
    return {
      'sale_count': (r['sale_count'] as num).toDouble(),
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
      FROM sales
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
      FROM sale_items si
      JOIN sales s ON si.sale_id = s.id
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
      SELECT c.name, SUM(s.total_amount) as total_spend, SUM(s.due_amount) as total_due
      FROM sales s
      JOIN customers c ON s.customer_id = c.id
      GROUP BY s.customer_id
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
      FROM sales
      WHERE created_at >= ? AND created_at <= ?
      GROUP BY payment_method
    ''',
      [from.toIso8601String(), to.toIso8601String()],
    );
  }

  /// Sales by cashier / user.
  Future<List<Map<String, dynamic>>> salesByUser({
    required DateTime from,
    required DateTime to,
  }) async {
    return await _db.db.rawQuery(
      '''
      SELECT u.display_name, COUNT(*) as sale_count, SUM(s.total_amount) as total
      FROM sales s
      JOIN users u ON s.user_id = u.id
      WHERE s.created_at >= ? AND s.created_at <= ?
      GROUP BY s.user_id
      ORDER BY total DESC
    ''',
      [from.toIso8601String(), to.toIso8601String()],
    );
  }
}
