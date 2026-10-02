part of 'cloud_sync_service.dart';

/// An open order still to print in the kitchen.
class KitchenOrderToPrint {
  const KitchenOrderToPrint({
    required this.id,
    required this.updateTime,
    required this.createdAt,
    required this.items,
    this.table,
    this.orderType,
    this.customerName,
    this.note,
  });
  final String id;

  /// The document's version, so only one computer can claim it.
  final String updateTime;
  final DateTime createdAt;
  final List<
    ({String productId, String name, String nameAr, double qty, String? note})
  >
  items;
  final String? table;
  final String? orderType;
  final String? customerName;
  final String? note;
}

/// Kitchen printing for print-station tills: new orders (table QR,
/// waiters' phones, online) are claimed with kitchenPrintedAt - a write
/// that only succeeds on the version just read - so each prints once even
/// with several print stations.
extension CloudSyncKitchen on CloudSyncService {
  /// Open orders placed since [since] that no till has printed yet.
  Future<List<KitchenOrderToPrint>> fetchOrdersToPrint(DateTime since) async {
    final token = await _getValidToken();
    final shopId = await getLinkedShopId();
    if (token == null || shopId == null) return const [];
    final docs = await _runQuery({
      'from': [
        {'collectionId': 'orders'},
      ],
      'where': {
        'compositeFilter': {
          'op': 'AND',
          'filters': [
            CloudSyncService._whereEquals('shopId', shopId),
            {
              'fieldFilter': {
                'field': {'fieldPath': 'fulfillmentStatus'},
                'op': 'IN',
                'value': {
                  'arrayValue': {
                    'values': [
                      {'stringValue': 'pending'},
                      {'stringValue': 'confirmed'},
                    ],
                  },
                },
              },
            },
          ],
        },
      },
    }, token: token);
    final out = <KitchenOrderToPrint>[];
    for (final d in docs) {
      final f = decodeFirestoreFields(d['fields'] as Map<String, dynamic>?);
      if (f['kitchenPrintedAt'] != null) continue;
      final created =
          (f['createdAt'] as DateTime?) ??
          (f['saleDate'] as DateTime?) ??
          DateTime.now();
      if (created.isBefore(since)) continue;
      out.add(
        KitchenOrderToPrint(
          id: (d['name'] as String).split('/').last,
          updateTime: d['updateTime'] as String? ?? '',
          createdAt: created.toLocal(),
          table: f['tableNumber'] as String?,
          orderType: f['orderType'] as String?,
          customerName: f['customerName'] as String?,
          note: f['notes'] as String?,
          items: [
            for (final raw in (f['items'] as List? ?? const []))
              () {
                final it = Map<String, dynamic>.from(raw as Map);
                return (
                  productId: it['productId'] as String? ?? '',
                  name: it['productName'] as String? ?? '',
                  nameAr: it['productNameAr'] as String? ?? '',
                  qty: (it['quantity'] as num?)?.toDouble() ?? 0,
                  note: it['note'] as String?,
                );
              }(),
          ],
        ),
      );
    }
    out.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return out;
  }

  /// Claims [order] for this till. False when another till got it first
  /// (or the order changed since it was read).
  Future<bool> claimKitchenPrint(KitchenOrderToPrint order, String by) async {
    final token = await _getValidToken();
    if (token == null || order.updateTime.isEmpty) return false;
    final mask = firestoreUpdateMask(['kitchenPrintedAt', 'kitchenPrintedBy']);
    final res = await _patch(
      Uri.parse(
        '${CloudSyncService._firestoreBase}/orders/${order.id}?$mask'
        '&currentDocument.updateTime=${Uri.encodeQueryComponent(order.updateTime)}',
      ),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'fields': encodeFirestoreFields({
          'kitchenPrintedAt': DateTime.now(),
          'kitchenPrintedBy': by,
        }),
      }),
    );
    if (res.statusCode != 200) {
      debugPrint(
        '[CloudSync] claimKitchenPrint: ${res.statusCode} ${res.body}',
      );
    }
    return res.statusCode == 200;
  }

  /// Gives back a claim when printing failed, so it's tried again.
  Future<void> releaseKitchenPrint(String orderId) async {
    final token = await _getValidToken();
    if (token == null) return;
    await _patch(
      Uri.parse(
        '${CloudSyncService._firestoreBase}/orders/$orderId?'
        '${firestoreUpdateMask(['kitchenPrintedAt', 'kitchenPrintedBy'])}',
      ),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'fields': <String, dynamic>{}}),
    );
  }
}

/// The daily summary (web/phone setting; made by the server each day).
extension CloudSyncDailySummary on CloudSyncService {
  /// Today so far, worked out now by the server. Needs internet.
  Future<Map<String, dynamic>> previewDailySummary() async {
    final shopId = await getLinkedShopId();
    if (shopId == null) throw Exception('Not linked.');
    return _callFunction('previewDailySummary', {'shopId': shopId});
  }

  /// The last 30 days' summaries, newest first. Needs internet.
  Future<List<Map<String, dynamic>>> fetchDailySummaries() async {
    final token = await _getValidToken();
    final shopId = await getLinkedShopId();
    if (token == null || shopId == null) return const [];
    final docs = await _runQuery({
      'from': [
        {'collectionId': 'dailySummaries'},
      ],
      'where': CloudSyncService._whereEquals('shopId', shopId),
      'orderBy': [
        {
          'field': {'fieldPath': 'date'},
          'direction': 'DESCENDING',
        },
      ],
      'limit': 30,
    }, token: token);
    return [
      for (final d in docs)
        decodeFirestoreFields(d['fields'] as Map<String, dynamic>?),
    ];
  }
}
