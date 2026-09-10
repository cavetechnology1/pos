import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';

class CustomerService {
  final _db = AppDatabase.instance;

  Future<List<CustomerEntity>> listCustomers() async {
    final rows = await _db.db.query('customers', orderBy: 'name');
    return rows.map(CustomerEntity.fromMap).toList();
  }

  Future<CustomerEntity?> getById(int id) async {
    final rows = await _db.db.query(
      'customers',
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : CustomerEntity.fromMap(rows.first);
  }

  Future<List<CustomerEntity>> search(String query) async {
    final rows = await _db.db.query(
      'customers',
      where: 'name LIKE ? OR phone LIKE ?',
      whereArgs: ['%$query%', '%$query%'],
    );
    return rows.map(CustomerEntity.fromMap).toList();
  }

  Future<int> create(CustomerEntity c) async {
    final map = c.toMap()..remove('id');
    map['sync_status'] = 'pending';
    map['updated_at'] = DateTime.now().toUtc().toIso8601String();
    return await _db.db.insert('customers', map);
  }

  Future<void> update(CustomerEntity c) async {
    final map = c.toMap()..remove('id');
    map['sync_status'] = 'pending';
    map['updated_at'] = DateTime.now().toUtc().toIso8601String();
    await _db.db.update('customers', map, where: 'id = ?', whereArgs: [c.id]);
  }

  Future<void> delete(int id) async {
    await _db.db.delete('customers', where: 'id = ?', whereArgs: [id]);
  }

  /// Total outstanding dues for a customer.
  Future<double> totalDue(int customerId) async {
    final result = await _db.db.rawQuery(
      'SELECT COALESCE(SUM(due_amount), 0) as total FROM orders WHERE customer_id = ? AND due_amount > 0',
      [customerId],
    );
    return (result.first['total'] as num).toDouble();
  }
}
