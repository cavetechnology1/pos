part of 'cloud_sync_service.dart';

/// A product with its batches, for the Expiry screen.
class ExpiryProduct {
  const ExpiryProduct({
    required this.id,
    required this.name,
    required this.stock,
    required this.batches,
  });
  final String id;
  final String name;
  final double stock;
  final List<dynamic> batches;
}

/// Expiry dates and batches live on the shop's products in the cloud
/// (product.batches, as on the web and phone), so this screen needs the
/// till linked and online.
extension CloudSyncExpiry on CloudSyncService {
  Future<List<ExpiryProduct>?> fetchExpiryProducts({
    required bool arabic,
  }) async {
    final token = await _getValidToken();
    final shopId = await getLinkedShopId();
    if (token == null || shopId == null) return null;
    try {
      final docs = await _runQuery({
        'from': [
          {'collectionId': 'products'},
        ],
        'where': CloudSyncService._whereEquals('shopId', shopId),
      }, token: token);
      return [
        for (final d in docs)
          () {
            final f = decodeFirestoreFields(
              d['fields'] as Map<String, dynamic>?,
            );
            final t = f['translations'];
            String? pick(String l) =>
                t is Map && t[l] is Map
                    ? (t[l] as Map)['name'] as String?
                    : null;
            final name =
                (arabic
                    ? pick('ar') ?? pick('en')
                    : pick('en') ?? pick('ar')) ??
                '${f['name'] ?? ''}';
            return ExpiryProduct(
              id: (d['name'] as String).split('/').last,
              name: name,
              stock: (f['stockQuantity'] as num?)?.toDouble() ?? 0,
              batches: (f['batches'] as List?) ?? const [],
            );
          }(),
      ];
    } catch (_) {
      return null;
    }
  }

  /// Receives a batch: adds it to the product's batches and its quantity to
  /// the product's stock (read, then written: a till is the one writer).
  Future<bool> receiveBatch({
    required String productId,
    required String lot,
    required double qty,
    required String expiresAt,
  }) async {
    final token = await _getValidToken();
    if (token == null) return false;
    final doc = await _getDoc('products/$productId', token);
    if (doc == null) return false;
    final current = decodeFirestoreFields(doc);
    final batches = cleanBatches([
      ...((current['batches'] as List?) ?? const []),
      {'lot': lot, 'qty': qty, 'expiresAt': expiresAt},
    ]);
    final stock = ((current['stockQuantity'] as num?)?.toDouble() ?? 0) + qty;
    final res = await _patch(
      Uri.parse(
        '${CloudSyncService._firestoreBase}/products/$productId?'
        '${firestoreUpdateMask(['batches', 'stockQuantity', 'inStock', 'updatedAt'])}',
      ),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'fields': encodeFirestoreFields({
          'batches': batches,
          'stockQuantity': stock,
          'inStock': true,
          'updatedAt': DateTime.now(),
        }),
      }),
    );
    return res.statusCode == 200;
  }
}
