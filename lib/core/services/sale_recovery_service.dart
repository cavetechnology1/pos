import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:cave_pos/core/database/app_database.dart';

/// Local recovery only: no payment execution, cloud sync or automatic retry.
class SaleRecoveryRecord {
  SaleRecoveryRecord.fromMap(Map<String, Object?> row)
    : id = row['id'] as String,
      userId = row['user_id'] as int,
      revision = row['revision'] as int,
      status = row['status'] as String,
      payload = Map<String, dynamic>.from(
        jsonDecode(row['payload_json'] as String) as Map,
      ),
      orderId = row['order_id'] as int?;
  final String id;
  final int userId;
  final int revision;
  final String status;
  final Map<String, dynamic> payload;
  final int? orderId;
}

class SaleRecoveryService {
  static const table = 'sale_recovery';
  Database get _db => AppDatabase.instance.db;
  static Never _fail(String reason) =>
      throw StateError('SALE_RECOVERY_$reason');
  static void _identity(String id, int userId) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id) || userId < 1) {
      _fail('INVALID_IDENTITY');
    }
  }

  static String canonicalJson(Object? value) {
    Object? sorted(Object? v) {
      if (v is Map) {
        if (v.keys.any((k) => k is! String)) _fail('INVALID_PAYLOAD');
        final keys = v.keys.cast<String>().toList()..sort();
        return {for (final key in keys) key: sorted(v[key])};
      }
      if (v is List) return v.map(sorted).toList();
      return v;
    }

    final encoded = jsonEncode(sorted(value));
    if (utf8.encode(encoded).length > 4 * 1024 * 1024) {
      _fail('PAYLOAD_TOO_LARGE');
    }
    return encoded;
  }

  static String fingerprint(Map<String, Object?> payload) =>
      sha256.convert(utf8.encode(canonicalJson(payload))).toString();

  static Future<Map<String, Object?>> _row(
    DatabaseExecutor db,
    String id,
    int userId,
  ) async {
    _identity(id, userId);
    final rows = await db.query(table, where: 'id=?', whereArgs: [id]);
    if (rows.isEmpty) _fail('NOT_FOUND');
    final row = rows.single;
    if (row['user_id'] != userId) _fail('ACTOR_MISMATCH');
    return row;
  }

  Future<SaleRecoveryRecord?> loadActive(int userId) async {
    final rows = await _db.query(
      table,
      where: "user_id=? AND status IN ('draft','payment_review','completed')",
      whereArgs: [userId],
      orderBy: 'created_at ASC',
      limit: 1,
    );
    return rows.isEmpty ? null : SaleRecoveryRecord.fromMap(rows.single);
  }

  Future<SaleRecoveryRecord> load({
    required String id,
    required int userId,
  }) async => SaleRecoveryRecord.fromMap(await _row(_db, id, userId));

  /// Monotonic revisions fence delayed UI saves. Closed journals are never
  /// recreated; a new sale always needs a newly generated id.
  Future<SaleRecoveryRecord> saveDraft({
    required String id,
    required int userId,
    required Map<String, dynamic> payload,
    required int revision,
  }) async {
    _identity(id, userId);
    if (revision < 0 || revision > 9007199254740991) _fail('INVALID_REVISION');
    final encoded = canonicalJson(payload);
    return _db.transaction((tx) async {
      final rows = await tx.query(table, where: 'id=?', whereArgs: [id]);
      final now = DateTime.now().toUtc().toIso8601String();
      if (rows.isEmpty) {
        final active = await tx.query(
          table,
          where:
              "user_id=? AND status IN ('draft','payment_review','completed')",
          whereArgs: [userId],
          limit: 1,
        );
        if (active.isNotEmpty) _fail('ACTIVE_EXISTS');
        await tx.insert(table, {
          'id': id,
          'user_id': userId,
          'revision': revision,
          'status': 'draft',
          'payload_json': encoded,
          'created_at': now,
          'updated_at': now,
        });
      } else {
        final row = rows.single;
        if (row['user_id'] != userId) _fail('ACTOR_MISMATCH');
        // Return the durable state instead of letting an old save reopen it.
        if (row['status'] != 'draft' || revision < (row['revision'] as int)) {
          return SaleRecoveryRecord.fromMap(row);
        }
        if (revision == row['revision']) {
          if (encoded != row['payload_json']) _fail('REVISION_CONFLICT');
          return SaleRecoveryRecord.fromMap(row);
        }
        await tx.update(
          table,
          {'revision': revision, 'payload_json': encoded, 'updated_at': now},
          where: 'id=?',
          whereArgs: [id],
        );
      }
      return SaleRecoveryRecord.fromMap(await _row(tx, id, userId));
    });
  }

  /// Must complete BEFORE presenting any payment dialog/instructions. A restart
  /// sees review-required, never an instruction to charge or assume receipt.
  Future<SaleRecoveryRecord> markPaymentUncertain({
    required String id,
    required int userId,
    required int expectedRevision,
  }) => _db.transaction((tx) async {
    final row = await _row(tx, id, userId);
    if (row['revision'] != expectedRevision) _fail('REVISION_CONFLICT');
    if (row['status'] != 'draft' && row['status'] != 'payment_review') {
      _fail('CLOSED');
    }
    await tx.update(
      table,
      {
        'status': 'payment_review',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id=?',
      whereArgs: [id],
    );
    return SaleRecoveryRecord.fromMap(await _row(tx, id, userId));
  });

  /// Only after the operator has checked that no payment was received. Never
  /// invoke automatically on cancel/error or as a blind startup retry.
  Future<SaleRecoveryRecord> resumeAfterReview({
    required String id,
    required int userId,
    required bool confirmedNotPaid,
  }) => _db.transaction((tx) async {
    if (!confirmedNotPaid) _fail('PAYMENT_REVIEW_REQUIRED');
    final row = await _row(tx, id, userId);
    if (row['status'] != 'payment_review') _fail('NOT_UNCERTAIN');
    await tx.update(
      table,
      {
        'status': 'draft',
        'revision': (row['revision'] as int) + 1,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id=?',
      whereArgs: [id],
    );
    return SaleRecoveryRecord.fromMap(await _row(tx, id, userId));
  });

  Future<void> acknowledgeCompleted({
    required String id,
    required int userId,
  }) => _db.transaction((tx) async {
    final row = await _row(tx, id, userId);
    if (row['status'] == 'acknowledged') return;
    if (row['status'] != 'completed' || row['order_id'] == null) {
      _fail('NOT_COMPLETED');
    }
    await tx.update(
      table,
      {
        'status': 'acknowledged',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id=?',
      whereArgs: [id],
    );
  });

  Future<void> discardDraft({required String id, required int userId}) =>
      _db.transaction((tx) async {
        final row = await _row(tx, id, userId);
        if (row['status'] == 'discarded') return;
        if (row['status'] != 'draft') _fail('PAYMENT_REVIEW_REQUIRED');
        await tx.update(
          table,
          {
            'status': 'discarded',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          where: 'id=?',
          whereArgs: [id],
        );
      });

  /// Returns an existing committed sale only for the exact same actor/revision
  /// and checkout payload. Called again INSIDE the order transaction.
  static Future<int?> checkoutOrder(
    DatabaseExecutor db, {
    required String id,
    required int userId,
    required int? revision,
    required String fingerprint,
    required bool reviewed,
  }) async {
    final row = await _row(db, id, userId);
    if (revision == null || row['revision'] != revision) {
      _fail('REVISION_CONFLICT');
    }
    if (row['status'] == 'completed' || row['status'] == 'acknowledged') {
      if (row['checkout_fingerprint'] != fingerprint) {
        _fail('PAYLOAD_MISMATCH');
      }
      final orderId = row['order_id'] as int?;
      if (orderId == null ||
          (await db.query(
            'orders',
            columns: ['id'],
            where: 'id=?',
            whereArgs: [orderId],
          )).isEmpty) {
        _fail('COMMITTED_ORDER_MISSING');
      }
      return orderId;
    }
    if (row['status'] != 'payment_review' || !reviewed) {
      _fail('PAYMENT_REVIEW_REQUIRED');
    }
    return null;
  }

  static Future<void> completeInTransaction(
    Transaction tx, {
    required String id,
    required int userId,
    required int orderId,
    required String fingerprint,
  }) async {
    final count = await tx.update(
      table,
      {
        'status': 'completed',
        'order_id': orderId,
        'checkout_fingerprint': fingerprint,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: "id=? AND user_id=? AND status='payment_review'",
      whereArgs: [id, userId],
    );
    if (count != 1) _fail('COMPLETION_CONFLICT');
  }
}
