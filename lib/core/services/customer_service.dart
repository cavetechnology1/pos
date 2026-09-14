import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/license_service.dart';

/// Result of creating a customer - see [ProductCreateResult] in
/// product_service.dart for the same shape/reasoning.
class CustomerCreateResult {
  const CustomerCreateResult._(this.id, this.limitReached);
  const CustomerCreateResult.ok(int id) : this._(id, false);
  const CustomerCreateResult.limitReached() : this._(null, true);
  final int? id;
  final bool limitReached;
}

class CustomerService {
  CustomerService(this._cloudSync, [LicenseService? licenseService])
    : _licenseService = licenseService ?? LicenseService();

  final CloudSyncService _cloudSync;
  final LicenseService _licenseService;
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

  /// Creates a customer locally, then - if this shop is linked (online
  /// mode) - immediately pushes it to Firestore before returning. See
  /// ProductService.create's doc comment for the full reasoning (same
  /// pattern): a plan-limit block rolls the local row back entirely and
  /// creates nothing anywhere; any other push failure leaves it locally
  /// pending for the next background sync.
  Future<CustomerCreateResult> create(CustomerEntity c) async {
    final online = await _cloudSync.isSyncEnabled();

    // See ProductService.create's matching comment - the desktop POS
    // license's own local, offline-verifiable limit for offline-mode
    // shops, checked before inserting since there's nothing to roll back
    // to check against here.
    if (!online) {
      final countRows = await _db.db.rawQuery(
        'SELECT COUNT(*) as cnt FROM customers',
      );
      final currentCount = (countRows.first['cnt'] as int?) ?? 0;
      if (!await _licenseService.canCreateLocally('customers', currentCount)) {
        return const CustomerCreateResult.limitReached();
      }
    }

    final map = c.toMap()..remove('id');
    map['sync_status'] = 'pending';
    map['updated_at'] = DateTime.now().toUtc().toIso8601String();
    final id = await _db.db.insert('customers', map);

    if (online) {
      final result = await _cloudSync.pushCustomerToCloud(id);
      if (result.limitReached) {
        await _db.db.delete('customers', where: 'id = ?', whereArgs: [id]);
        return const CustomerCreateResult.limitReached();
      }
    }
    return CustomerCreateResult.ok(id);
  }

  Future<void> update(CustomerEntity c) async {
    final map = c.toMap()..remove('id');
    map['sync_status'] = 'pending';
    map['updated_at'] = DateTime.now().toUtc().toIso8601String();
    await _db.db.update('customers', map, where: 'id = ?', whereArgs: [c.id]);

    if (await _cloudSync.isSyncEnabled()) {
      await _cloudSync.pushCustomerToCloud(c.id);
    }
  }

  Future<void> delete(int id) async {
    String? cloudId;
    if (await _cloudSync.isSyncEnabled()) {
      final rows = await _db.db.query(
        'customers',
        columns: ['cloud_id'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isNotEmpty) cloudId = rows.first['cloud_id'] as String?;
    }

    await _db.db.delete('customers', where: 'id = ?', whereArgs: [id]);

    if (cloudId != null && cloudId.isNotEmpty) {
      final shopId = await _cloudSync.getLinkedShopId();
      if (shopId != null) {
        await _cloudSync.deleteCustomerFromCloud(cloudId, shopId);
      }
    }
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
