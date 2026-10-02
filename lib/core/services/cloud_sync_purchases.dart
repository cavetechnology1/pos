part of 'cloud_sync_service.dart';

/// Purchases between this computer and the cloud `purchases` collection.
///
/// A purchase received here goes up in one commit that also writes
/// stockReceipts/{id} (which must not exist yet), adds each item to the
/// product's stock and saves its cost - so its stock is added online
/// exactly once, even if it was received on another device too (the
/// web, phone and receivePurchase use the same receipt).
extension CloudSyncPurchases on CloudSyncService {
  static const _fields = [
    'shopId',
    'status',
    'supplierName',
    'supplierPhone',
    'branchId',
    'items',
    'total',
    'note',
    'source',
    'createdAt',
    'orderedAt',
    'updatedAt',
  ];

  String _docName(String path) =>
      'projects/${CloudSyncService._projectId}/databases/(default)/documents/$path';

  Map<String, dynamic> _purchaseFields(String shopId, LocalPurchase p) =>
      encodeFirestoreFields({
        'shopId': shopId,
        'status': p.status,
        'supplierName': p.supplierName,
        'supplierPhone': p.supplierPhone,
        'branchId': p.branchId,
        'items': [for (final it in p.items) it.toMap()],
        'total': p.total,
        'note': p.note,
        'source': p.source,
        'createdAt': p.createdAt,
        'orderedAt': p.createdAt,
        'updatedAt': DateTime.now(),
      });

  /// Pushes one pending purchase. True when the cloud has it.
  Future<bool> pushPurchaseToCloud(int localId) async {
    try {
      final token = await _getValidToken();
      if (token == null) return false;
      final shopId = await getLinkedShopId();
      if (shopId == null) return false;
      final p = await PurchaseService().byId(localId);
      if (p == null || p.syncStatus != 'pending') return p != null;
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };
      final docPath = 'purchases/${p.cloudId}';

      if (p.status != 'received') {
        // An order (or a cancelled one): never undo a receipt made
        // elsewhere in the meantime.
        final current = await _get(
          Uri.parse('${CloudSyncService._firestoreBase}/$docPath'),
          headers: headers,
        );
        if (current.statusCode == 200) {
          final f = decodeFirestoreFields(
            (jsonDecode(current.body) as Map)['fields']
                as Map<String, dynamic>?,
          );
          if (f['status'] == 'received') {
            await _markPurchase(localId, {'status': 'received'});
            return true;
          }
        }
        final res = await _patch(
          Uri.parse(
            '${CloudSyncService._firestoreBase}/$docPath?${firestoreUpdateMask(_fields)}',
          ),
          headers: headers,
          body: jsonEncode({'fields': _purchaseFields(shopId, p)}),
        );
        if (res.statusCode != 200) return false;
        await _markPurchase(localId, {});
        return true;
      }

      // Received: the purchase, its receipt, the stock and the costs, at once.
      final trackStock =
          ((await _db.db.query(
                'shop_profile',
                columns: ['track_stock'],
                where: 'id = 1',
              )).firstOrNull?['track_stock']
              as int?) ==
          1;
      final stockBranchId = await StockPerBranch.activeBranchId();
      final fields = _purchaseFields(shopId, p)
        ..['receivedAt'] = encodeFirestoreValue(p.receivedAt ?? DateTime.now());
      final writes = <Map<String, dynamic>>[
        {
          'update': {'name': _docName(docPath), 'fields': fields},
          'updateMask': {
            'fieldPaths': [..._fields, 'receivedAt'],
          },
        },
        {
          'update': {
            'name': _docName('stockReceipts/${p.cloudId}'),
            'fields': encodeFirestoreFields({
              'shopId': shopId,
              'purchaseId': p.cloudId,
              'at': DateTime.now(),
              'source': 'desktop',
            }),
          },
          'currentDocument': {'exists': false},
        },
        for (final it in p.items)
          if (it.productId.isNotEmpty) ...[
            if (trackStock)
              {
                'transform': {
                  'document': _docName('products/${it.productId}'),
                  'fieldTransforms': [
                    {
                      'fieldPath': 'stockQuantity',
                      'increment': {'doubleValue': it.qty},
                    },
                    if (stockBranchId != null)
                      {
                        'fieldPath': 'branchStock.$stockBranchId',
                        'increment': {'doubleValue': it.qty},
                      },
                  ],
                },
              },
            if (it.unitCost > 0)
              {
                'update': {
                  'name': _docName('productCosts/${it.productId}'),
                  'fields': encodeFirestoreFields({
                    'shopId': shopId,
                    'costPrice': it.unitCost,
                    'updatedAt': DateTime.now(),
                  }),
                },
                'updateMask': {
                  'fieldPaths': ['shopId', 'costPrice', 'updatedAt'],
                },
              },
          ],
      ];
      final res = await _post(
        Uri.parse('${CloudSyncService._firestoreBase}:commit'),
        headers: headers,
        body: jsonEncode({'writes': writes}),
      );
      if (res.statusCode == 200) {
        await _markPurchase(localId, {});
        return true;
      }
      // The receipt is already there: received on another device. Its
      // stock is online already; the next product pull brings it here.
      if (res.statusCode == 409 || res.body.contains('ALREADY_EXISTS')) {
        await _markPurchase(localId, {});
        return true;
      }
      debugPrint(
        '[CloudSync] pushPurchaseToCloud: ${res.statusCode} ${res.body}',
      );
      return false;
    } catch (e) {
      debugPrint('[CloudSync] pushPurchaseToCloud: error $e');
      return false;
    }
  }

  Future<void> _markPurchase(int id, Map<String, Object?> extra) =>
      _db.db.update(
        'purchases',
        {...extra, 'sync_status': 'synced'},
        where: 'id = ?',
        whereArgs: [id],
      );

  Future<CloudSyncResult> pushAllLocalPurchases() async {
    try {
      final pending = await _db.db.rawQuery(
        "SELECT id FROM purchases WHERE sync_status = 'pending'",
      );
      var count = 0;
      for (final row in pending) {
        if (await pushPurchaseToCloud(row['id'] as int)) count++;
      }
      return CloudSyncResult(success: true, count: count);
    } catch (e) {
      debugPrint('[CloudSync] pushAllLocalPurchases: error $e');
      return CloudSyncResult(success: false, error: e.toString());
    }
  }

  /// Pulls the shop's latest purchases (orders made on the web or phone
  /// to receive here, and what was received elsewhere). Ones changed here
  /// and not pushed yet are kept as they are.
  Future<CloudSyncResult> syncPurchasesFromCloud() async {
    try {
      final token = await _getValidToken();
      if (token == null) {
        return const CloudSyncResult(success: false, error: 'Not signed in.');
      }
      final shopId = await getLinkedShopId();
      if (shopId == null) {
        return const CloudSyncResult(success: false, error: 'Not linked.');
      }
      final docs = await _runQuery({
        'from': [
          {'collectionId': 'purchases'},
        ],
        'where': CloudSyncService._whereEquals('shopId', shopId),
        'orderBy': [
          {
            'field': {'fieldPath': 'createdAt'},
            'direction': 'DESCENDING',
          },
        ],
        'limit': 200,
      }, token: token);
      var count = 0;
      for (final doc in docs) {
        final id = (doc['name'] as String).split('/').last;
        final f = decodeFirestoreFields(doc['fields'] as Map<String, dynamic>?);
        final local = await _db.db.query(
          'purchases',
          columns: ['id', 'sync_status'],
          where: 'cloud_id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (local.isNotEmpty && local.first['sync_status'] != 'synced') {
          continue;
        }
        final created =
            (f['createdAt'] as DateTime?) ??
            (f['orderedAt'] as DateTime?) ??
            DateTime.now();
        final values = <String, Object?>{
          'cloud_id': id,
          'status': f['status'] as String? ?? 'ordered',
          'supplier_name': f['supplierName'] as String? ?? '',
          'supplier_phone': f['supplierPhone'] as String? ?? '',
          'branch_id': f['branchId'] as String?,
          'items': jsonEncode([
            for (final it in (f['items'] as List? ?? const []))
              PurchaseItem.fromMap(
                Map<String, dynamic>.from(it as Map),
              ).toLocalMap(),
          ]),
          'total': (f['total'] as num?)?.toDouble() ?? 0,
          'note': f['note'] as String? ?? '',
          'source': f['source'] as String? ?? 'web',
          'created_at': created.toLocal().toIso8601String(),
          'received_at':
              (f['receivedAt'] as DateTime?)?.toLocal().toIso8601String(),
          'sync_status': 'synced',
        };
        if (local.isEmpty) {
          await _db.db.insert('purchases', values);
        } else {
          await _db.db.update(
            'purchases',
            values,
            where: 'id = ?',
            whereArgs: [local.first['id']],
          );
        }
        count++;
      }
      return CloudSyncResult(success: true, count: count);
    } catch (e) {
      debugPrint('[CloudSync] syncPurchasesFromCloud: error $e');
      return CloudSyncResult(success: false, error: e.toString());
    }
  }
}
