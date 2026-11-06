part of 'cloud_sync_service.dart';

const _closedOrderStatuses = {
  'cancelled',
  'canceled',
  'refunded',
  'voided',
  'void',
};

/// The same SQLite transaction must capture and compare every local input.
Future<String> _wireOrderSnapshot(DatabaseExecutor tx, int id) async {
  final orders = await tx.query('orders', where: 'id=?', whereArgs: [id]);
  if (orders.length != 1) throw StateError('ORDER_RECONCILIATION_REQUIRED');
  final items = await tx.query(
    'order_items',
    where: 'order_id=?',
    whereArgs: [id],
    orderBy: 'id',
  );
  final tenders = await tx.query(
    'order_tenders',
    where: 'order_id=?',
    whereArgs: [id],
    orderBy: 'id',
  );
  final payments = await tx.query(
    'due_payments',
    where: 'order_id=?',
    whereArgs: [id],
    orderBy: 'id',
  );
  final products = <Map<String, Object?>>[];
  for (final productId
      in items.map((i) => i['product_id']).toSet().toList()
        ..sort((a, b) => (a as int).compareTo(b as int))) {
    products.addAll(
      await tx.query('products', where: 'id=?', whereArgs: [productId]),
    );
  }
  final customerId = orders.single['customer_id'];
  final customer =
      customerId == null
          ? []
          : await tx.query('customers', where: 'id=?', whereArgs: [customerId]);
  final shop = await tx.query('shop_profile', where: 'id=1');
  final currencies = await tx.query(
    'currencies',
    where: 'code=?',
    whereArgs: [orders.single['currency_code']],
  );
  return jsonEncode({
    'order': orders.single,
    'items': items,
    'tenders': tenders,
    'payments': payments,
    'products': products,
    'customer': customer,
    'shop': shop,
    'currencies': currencies,
  });
}

Future<String> _wirePaymentSnapshot(DatabaseExecutor tx, int paymentId) async {
  final payments = await tx.query(
    'due_payments',
    where: 'id=?',
    whereArgs: [paymentId],
  );
  if (payments.length != 1) throw StateError('ORDER_RECONCILIATION_REQUIRED');
  final orders = await tx.query(
    'orders',
    where: 'id=?',
    whereArgs: [payments.single['order_id']],
  );
  if (orders.length != 1) throw StateError('ORDER_RECONCILIATION_REQUIRED');
  return jsonEncode({'payment': payments.single, 'order': orders.single});
}

Future<String> _wireSessionSnapshot(DatabaseExecutor tx) async => jsonEncode(
  await tx.query(
    'app_settings',
    where: 'key IN (?,?,?,?)',
    whereArgs: [
      SecretStore.credentialRevisionKey,
      SecretStore.sessionDisabledKey,
      SecretStore.activeSessionKey,
      'cloud_sync_shop_id',
    ],
    orderBy: 'key',
  ),
);

String _cloudStatus(String status, double paid, double due) =>
    _closedOrderStatuses.contains(status)
        ? (status == 'canceled'
            ? 'cancelled'
            : status == 'void'
            ? 'voided'
            : status)
        : due > 0
        ? 'due'
        : 'completed';

Future<String> _persistPaymentIdentity(
  DatabaseExecutor tx,
  Map<String, Object?> payment,
  String installation,
) async {
  final saved = payment['cloud_payment_id'] as String?;
  if (saved != null && saved.isNotEmpty) return saved;
  final id =
      CloudSyncService.duePaymentRequest(
            orderDocId: '',
            installationId: installation,
            localPaymentId: payment['id'] as int,
            amount: (payment['amount'] as num).toDouble(),
            method: payment['method'] as String,
            userId: payment['user_id'] as int,
          )['paymentId']
          as String;
  await tx.update(
    'due_payments',
    {'cloud_payment_id': id},
    where: "id=? AND (cloud_payment_id IS NULL OR cloud_payment_id='')",
    whereArgs: [payment['id']],
  );
  return id;
}

extension CloudOrderReconciliation on CloudSyncService {
  Future<void> _savePaymentConflict(
    int orderId,
    String cloudId,
    Map<String, dynamic> fields, {
    String reason = 'ORDER_PAYMENT_CONFLICT',
  }) async {
    final existing = await _db.db.query(
      'cloud_order_state',
      where: 'cloud_id=?',
      whereArgs: [cloudId],
    );
    await _db.db.insert('cloud_order_state', {
      'cloud_id': cloudId,
      'order_id': orderId,
      'snapshot_json': jsonEncode(fields),
      'conflict': reason,
      'remote_updated_at': fields['updatedAt']?['timestampValue'],
      'receipt_json':
          existing.firstOrNull?['receipt_json'] ?? jsonEncode(fields),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// A network acknowledgement belongs only to the exact uploaded snapshot.
  /// Identity mapping survives a concurrent edit; its dirty marker must too.
  Future<bool> _ackCatalogSnapshot(
    String table,
    Object id,
    Map<String, Object?> snapshot, {
    String key = 'id',
  }) => _db.db.transaction((tx) async {
    final current = await tx.query(table, where: '$key=?', whereArgs: [id]);
    if (current.isEmpty) return false;
    final matches = snapshot.entries.every(
      (e) => e.key == 'cloud_id' || current.single[e.key] == e.value,
    );
    if (!matches) return false;
    await tx.update(
      table,
      {'sync_status': 'synced'},
      where: '$key=?',
      whereArgs: [id],
    );
    return true;
  });

  /// A cloud ID identifies one sale across tills. Receipt labels, local row IDs
  /// and local cashier IDs are never used to merge two different sales.
  Future<bool> _reconcileCloudOrder(
    String cloudId,
    Map<String, dynamic> fields,
    String shopId,
    String installation,
    String? expectedActor,
  ) async {
    if (_getString(fields['shopId']) != shopId) {
      throw StateError('ORDER_RECONCILIATION_REQUIRED');
    }
    return _db.db.transaction((tx) async {
      var existing = await tx.query(
        'orders',
        where: 'cloud_id=?',
        whereArgs: [cloudId],
      );
      if (existing.isEmpty) {
        // Bind only an exact historical cloud ID derivation. Never adopt by
        // receipt number, customer email or a coincident local numeric ID.
        final legacy = await tx.query(
          'orders',
          where: "cloud_id IS NULL AND source='pos'",
        );
        final matches =
            legacy
                .where(
                  (r) =>
                      ReviewLink.cloudOrderId(
                        r['id'] as int,
                        r['created_at'] as String,
                      ) ==
                      cloudId,
                )
                .toList();
        if (matches.length == 1) {
          await tx.update(
            'orders',
            {'cloud_id': cloudId},
            where: 'id=?',
            whereArgs: [matches.single['id']],
          );
          existing = [
            {...matches.single, 'cloud_id': cloudId},
          ];
        }
      }
      final oldState = await tx.query(
        'cloud_order_state',
        where: 'cloud_id=?',
        whereArgs: [cloudId],
      );
      if (oldState.firstOrNull?['conflict'] ==
          'ORDER_DELETED_RECONCILIATION_REQUIRED') {
        return false;
      }
      final updated =
          _getString(fields['updatedAt']) ??
          fields['updatedAt']?['timestampValue'] as String?;
      final previousDate = DateTime.tryParse(
        oldState.firstOrNull?['remote_updated_at'] as String? ?? '',
      );
      final incomingDate = DateTime.tryParse(updated ?? '');
      if (previousDate != null &&
          incomingDate != null &&
          incomingDate.isBefore(previousDate)) {
        return true;
      }

      final total = _fDouble(fields['totalAmount']);
      final paid = _fDouble(fields['paidAmount']);
      final due = _fDouble(fields['dueAmount']);
      final currency = _getString(fields['currency']) ?? 'USD';
      final places = _getInt(fields['currencyDecimalPlaces']);
      final precision = MoneyPrecision(
        places ?? currencyPreset(currency)?.decimalPlaces ?? 2,
      );
      final fulfillment = _getString(fields['fulfillmentStatus']);
      final hasReturns =
          (_getInt(
                fields['returnSummary']?['mapValue']?['fields']?['version'],
              ) ??
              0) >
          0;
      final status =
          !hasReturns && ['cancelled', 'canceled'].contains(fulfillment)
              ? 'cancelled'
              : _cloudStatus(
                _getString(fields['status']) ?? 'unpaid',
                paid,
                due,
              );
      final rawStatus = _getString(fields['status']) ?? 'unpaid';
      final source = _getString(fields['source']) ?? 'web';
      final snapshot = jsonEncode(fields);
      Future<bool> saveState(int? id, String? conflict) async {
        await tx.insert('cloud_order_state', {
          'cloud_id': cloudId,
          'order_id': id,
          'snapshot_json': snapshot,
          'receipt_json':
              oldState.firstOrNull?['receipt_json'] ??
              (id == null ? null : snapshot),
          'remote_updated_at': updated,
          'conflict': conflict,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        return conflict == null;
      }

      if (existing.length > 1 ||
          (!{
            'unpaid',
            'partially_paid',
            'paid',
            'due',
            'completed',
            ..._closedOrderStatuses,
          }.contains(rawStatus)) ||
          ({'paid', 'completed'}.contains(rawStatus) &&
              precision.units(due) > 0) ||
          [total, paid, due].any((n) => !n.isFinite || n < 0) ||
          (places != null && (places < 0 || places > 4)) ||
          precision.units(due) !=
              (precision.units(total) - precision.units(paid)).clamp(
                0,
                9007199254740991,
              )) {
        return saveState(
          existing.firstOrNull?['id'] as int?,
          'ORDER_RECONCILIATION_REQUIRED',
        );
      }

      int localId;
      if (existing.isEmpty) {
        final saleDate =
            fields['saleDate']?['timestampValue'] as String? ??
            fields['createdAt']?['timestampValue'] as String? ??
            DateTime.now().toUtc().toIso8601String();
        final customerCloudId = _getString(fields['customerId']);
        final customer =
            customerCloudId == null
                ? <Map<String, Object?>>[]
                : await tx.query(
                  'customers',
                  where: 'cloud_id=?',
                  whereArgs: [customerCloudId],
                );
        localId = await tx.insert('orders', {
          'receipt_number': 'CLOUD-$cloudId',
          'remote_receipt_number': _getString(fields['invoiceId']) ?? cloudId,
          'customer_id': customer.firstOrNull?['id'],
          'customer_name': _getString(fields['customerName']),
          'customer_phone': _getString(fields['customerPhone']),
          'user_id': 1,
          'subtotal': _fDouble(fields['subtotal']),
          'discount_amount': _fDouble(fields['discountAmount']),
          'tax_amount': _fDouble(fields['tax']),
          'total_amount': total,
          'paid_amount': paid,
          'due_amount': due,
          'currency_code': currency,
          'currency_decimal_places': places,
          'exchange_rate': _fDouble(fields['exchangeRate'], fallback: 1),
          'payment_method': _getString(fields['paymentMethod']) ?? 'cash',
          'status': status,
          'notes': _getString(fields['notes']),
          'sync_status': 'synced',
          'cloud_id': cloudId,
          'source': 'web',
          'origin': source,
          'stock_applied': 0,
          'branch_id': _getString(fields['branchId']),
          'branch_name': _getString(fields['branchName']),
          'created_at': saleDate,
          'updated_at': updated,
          'table_number': _getString(fields['tableNumber']),
          'service_charge': _fDouble(fields['serviceCharge']),
          'delivery_fee': _fDouble(fields['deliveryFee']),
          'service_charge_percent': _fDouble(fields['serviceChargePercent']),
          'fulfillment_status': _getString(fields['fulfillmentStatus']),
          'order_type': _getString(fields['orderType']),
          'review_token': _getString(fields['reviewToken']),
        });
        // Imported historical lines live in the immutable receipt snapshot.
        // No fake product IDs or catalog rows are created for retired products.
        final tenders =
            fields['tenderBreakdown']?['arrayValue']?['values'] as List? ?? [];
        for (final tender in tenders) {
          final f =
              (tender as Map)['mapValue']['fields'] as Map<String, dynamic>;
          await tx.insert('order_tenders', {
            'order_id': localId,
            'kind': _getString(f['kind']) ?? 'cash',
            'currency_code': _getString(f['currency']) ?? currency,
            'amount': _fDouble(f['amount']),
            'amount_in_base': _fDouble(f['amountInBase']),
          });
        }
      } else {
        final local = existing.single;
        localId = local['id'] as int;
        // A cloud ID alone cannot acknowledge a pending local sale.
        if (local['sync_status'] == 'pending') {
          return saveState(localId, 'ORDER_RECONCILIATION_REQUIRED');
        }
        if (local['currency_code'] != currency ||
            (places != null &&
                local['currency_decimal_places'] != null &&
                places != local['currency_decimal_places']) ||
            precision.units((local['total_amount'] as num).toDouble()) !=
                precision.units(total)) {
          return saveState(localId, 'ORDER_RECONCILIATION_REQUIRED');
        }
      }

      final remotePayments = <String, Map<String, dynamic>>{};
      final paymentValues =
          fields['payments']?['arrayValue']?['values'] as List? ?? [];
      for (final value in paymentValues) {
        final f = (value as Map)['mapValue']['fields'] as Map<String, dynamic>;
        final id = _getString(f['id']);
        if (id == null || remotePayments.containsKey(id)) {
          return saveState(localId, 'ORDER_PAYMENT_CONFLICT');
        }
        remotePayments[id] = f;
      }
      final pending = await tx.query(
        'due_payments',
        where: "order_id=? AND sync_status='pending'",
        whereArgs: [localId],
      );
      var pendingUnits = 0;
      for (final payment in pending) {
        if (expectedActor == null ||
            !CloudSyncService._orderIntentBoundTo(
              payment,
              expectedActor,
              shopId,
            )) {
          return saveState(localId, 'ORDER_ACTOR_RECONCILIATION_REQUIRED');
        }
        final journal = await tx.query(
          'exact_wire_intents',
          where: 'kind=? AND local_id=?',
          whereArgs: ['order-payment', payment['id']],
        );
        if (journal.length != 1) {
          return saveState(localId, 'ORDER_RECONCILIATION_REQUIRED');
        }
        final id = await _persistPaymentIdentity(tx, payment, installation);
        final remote = remotePayments[id];
        if (remote == null) {
          pendingUnits += precision.units(
            (payment['amount'] as num).toDouble(),
          );
        } else {
          final method =
              CloudSyncService.duePaymentRequest(
                orderDocId: cloudId,
                installationId: installation,
                localPaymentId: payment['id'] as int,
                amount: (payment['amount'] as num).toDouble(),
                method: payment['method'] as String,
                userId: payment['user_id'] as int,
              )['method'];
          if (precision.units(_fDouble(remote['amount'])) !=
                  precision.units((payment['amount'] as num).toDouble()) ||
              _getString(remote['method']) != method ||
              _getString(remote['recordedBy']) != expectedActor) {
            return saveState(localId, 'ORDER_PAYMENT_CONFLICT');
          }
          // The callable receipt, not a partial payment-field comparison,
          // is the only acknowledgement of a local pending payment.
          return saveState(localId, 'ORDER_RECONCILIATION_REQUIRED');
        }
      }
      if (pendingUnits > 0 &&
          (_closedOrderStatuses.contains(status) ||
              precision.units(paid) + pendingUnits > precision.units(total))) {
        if (_closedOrderStatuses.contains(status)) {
          await tx.update(
            'orders',
            {
              'status': status,
              'fulfillment_status': _getString(fields['fulfillmentStatus']),
            },
            where: 'id=?',
            whereArgs: [localId],
          );
        }
        return saveState(localId, 'ORDER_PAYMENT_CONFLICT');
      }
      final shop =
          (await tx.query(
            'shop_profile',
            columns: ['base_currency'],
            where: 'id=1',
          )).firstOrNull;
      if (pendingUnits > 0 &&
          (shop?['base_currency'] != currency ||
              oldState.firstOrNull?['conflict'] ==
                  'CURRENCY_RECONCILIATION_REQUIRED')) {
        return saveState(localId, 'CURRENCY_RECONCILIATION_REQUIRED');
      }
      if (existing.isNotEmpty &&
          _closedOrderStatuses.contains(existing.single['status']) &&
          !_closedOrderStatuses.contains(status)) {
        return saveState(localId, 'ORDER_RECONCILIATION_REQUIRED');
      }
      final localPaid = precision.units(paid) + pendingUnits;
      final localDue = (precision.units(total) - localPaid).clamp(
        0,
        9007199254740991,
      );
      await tx.update(
        'orders',
        {
          'sync_status': 'synced',
          'paid_amount': precision.value(localPaid),
          'due_amount': precision.value(localDue),
          'status':
              _closedOrderStatuses.contains(status)
                  ? status
                  : localDue > 0
                  ? 'due'
                  : 'completed',
          'updated_at': updated,
          'fulfillment_status': _getString(fields['fulfillmentStatus']),
        },
        where: 'id=?',
        whereArgs: [localId],
      );
      return saveState(localId, null);
    });
  }
}
