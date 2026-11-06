import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Non-wired building block: callers must install this schema and enroll only
/// new, provably unsent records in the same transaction as the financial row.
/// Historical/migrated rows must never be enrolled by inference.
class ExactWireIntentStore {
  static const protocol = 'exact-wire-v2';
  static const schema = '''CREATE TABLE IF NOT EXISTS exact_wire_intents (
    kind TEXT NOT NULL, local_id INTEGER NOT NULL, actor_uid TEXT NOT NULL,
    shop_id TEXT NOT NULL, payload TEXT, snapshot TEXT, fingerprint TEXT,
    PRIMARY KEY (kind, local_id)
  )''';

  static void _checkKind(String kind) {
    if (kind != 'order-create' && kind != 'order-payment') {
      throw StateError('EXACT_INTENT_RECONCILIATION_REQUIRED');
    }
  }

  static String fingerprint(String kind, String actor, String payload) {
    _checkKind(kind);
    final builder = BytesBuilder(copy: false);
    for (final part in [protocol, kind, actor, payload]) {
      final bytes = utf8.encode(part);
      final length = ByteData(4)..setUint32(0, bytes.length, Endian.big);
      builder.add(length.buffer.asUint8List());
      builder.add(bytes);
    }
    return sha256.convert(builder.takeBytes()).toString();
  }

  /// Must be called only when the local operation is first created, within
  /// that operation's database transaction. A missing context remains held.
  static Future<void> enrollNew(
    DatabaseExecutor tx, {
    required String kind,
    required int localId,
    required String? actor,
    required String? shop,
  }) async {
    _checkKind(kind);
    if (actor == null || actor.isEmpty || shop == null || shop.isEmpty) return;
    await tx.insert('exact_wire_intents', {
      'kind': kind,
      'local_id': localId,
      'actor_uid': actor,
      'shop_id': shop,
    });
  }

  /// Snapshot must cover all local financial inputs and their resolved IDs.
  /// The surrounding transaction must also verify the snapshot against the
  /// financial rows. Commit it before sending any request.
  static Future<FrozenWireIntent> freeze(
    DatabaseExecutor tx, {
    required String kind,
    required int localId,
    required String actor,
    required String shop,
    required Map<String, dynamic> request,
    required String snapshot,
  }) async {
    _checkKind(kind);
    final rows = await tx.query(
      'exact_wire_intents',
      where: 'kind=? AND local_id=?',
      whereArgs: [kind, localId],
    );
    if (rows.length != 1 ||
        rows.single['actor_uid'] != actor ||
        rows.single['shop_id'] != shop ||
        request['expectedActorUid'] != actor ||
        request.containsKey('idempotencyProtocol')) {
      throw StateError('EXACT_INTENT_RECONCILIATION_REQUIRED');
    }
    final row = rows.single;
    final payload = jsonEncode(request);
    final hash = fingerprint(kind, actor, payload);
    if (row['payload'] != null) {
      if (row['payload'] != payload ||
          row['snapshot'] != snapshot ||
          row['fingerprint'] != hash) {
        throw StateError('EXACT_INTENT_RECONCILIATION_REQUIRED');
      }
    } else {
      await tx.update(
        'exact_wire_intents',
        {'payload': payload, 'snapshot': snapshot, 'fingerprint': hash},
        where: 'kind=? AND local_id=? AND payload IS NULL',
        whereArgs: [kind, localId],
      );
    }
    return FrozenWireIntent(payload: payload, fingerprint: hash);
  }

  /// Reuse the committed bytes after a lost answer; never reconstruct them
  /// from mutable order fields. The caller must read and compare its full
  /// financial snapshot in this same transaction.
  static Future<FrozenWireIntent> loadFrozen(
    DatabaseExecutor tx, {
    required String kind,
    required int localId,
    required String actor,
    required String shop,
    required String snapshot,
  }) async {
    _checkKind(kind);
    final rows = await tx.query(
      'exact_wire_intents',
      where: 'kind=? AND local_id=?',
      whereArgs: [kind, localId],
    );
    if (rows.length != 1) {
      throw StateError('EXACT_INTENT_RECONCILIATION_REQUIRED');
    }
    final row = rows.single;
    final payload = row['payload'];
    final hash = row['fingerprint'];
    if (row['actor_uid'] != actor ||
        row['shop_id'] != shop ||
        row['snapshot'] != snapshot ||
        payload is! String ||
        hash is! String ||
        fingerprint(kind, actor, payload) != hash) {
      throw StateError('EXACT_INTENT_RECONCILIATION_REQUIRED');
    }
    return FrozenWireIntent(payload: payload, fingerprint: hash);
  }

  /// Call only after a fresh actor/shop check. Caller must also check that the
  /// financial snapshot is unchanged before acknowledging in a transaction.
  static bool verifyResponse(
    FrozenWireIntent intent,
    Map<String, dynamic> response,
  ) {
    final receipt = response['intentReceipt'];
    return receipt is Map &&
        receipt['protocol'] == protocol &&
        receipt['fingerprint'] == intent.fingerprint;
  }
}

class FrozenWireIntent {
  const FrozenWireIntent({required this.payload, required this.fingerprint});
  final String payload;
  final String fingerprint;
  Map<String, dynamic> get envelope => {
    'idempotencyProtocol': ExactWireIntentStore.protocol,
    'payload': payload,
  };
}
