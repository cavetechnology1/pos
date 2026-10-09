part of 'cloud_sync_service.dart';

/// The shop's notifications (shops/{id}/notifications), made by the server
/// when something needs the owner: a customer's order, low stock, a review,
/// a subscription ending. Read here for the bell; the owner marks them read
/// or clears them. Needs internet.
extension CloudSyncNotifications on CloudSyncService {
  /// The latest 30, newest first; null when they can't be reached.
  Future<List<ShopNotification>?> fetchNotifications() async {
    final token = await _getValidToken();
    final shopId = await getLinkedShopId();
    if (token == null || shopId == null) return null;
    try {
      final res = await _post(
        Uri.parse('${CloudSyncService._firestoreBase}/shops/$shopId:runQuery'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'structuredQuery': {
            'from': [
              {'collectionId': 'notifications'},
            ],
            'orderBy': [
              {
                'field': {'fieldPath': 'createdAt'},
                'direction': 'DESCENDING',
              },
            ],
            'limit': 30,
          },
        }),
      );
      if (res.statusCode != 200) return null;
      return [
        for (final entry in jsonDecode(res.body) as List<dynamic>)
          if ((entry as Map<String, dynamic>)['document'] != null)
            ShopNotification.fromFields(
              (entry['document']['name'] as String).split('/').last,
              decodeFirestoreFields(
                entry['document']['fields'] as Map<String, dynamic>?,
              ),
            ),
      ];
    } catch (_) {
      return null;
    }
  }

  Future<void> markNotificationsRead(Iterable<String> ids) async {
    final token = await _getValidToken();
    final shopId = await getLinkedShopId();
    if (token == null || shopId == null) return;
    for (final id in ids) {
      await _patch(
        Uri.parse(
          '${CloudSyncService._firestoreBase}/shops/$shopId/notifications/$id?'
          '${firestoreUpdateMask(['readAt'])}',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'fields': encodeFirestoreFields({'readAt': DateTime.now()}),
        }),
      );
    }
  }

  Future<void> clearNotifications(Iterable<String> ids) async {
    final token = await _getValidToken();
    final shopId = await getLinkedShopId();
    if (token == null || shopId == null) return;
    for (final id in ids) {
      await _delete(
        Uri.parse(
          '${CloudSyncService._firestoreBase}/shops/$shopId/notifications/$id',
        ),
        headers: {'Authorization': 'Bearer $token'},
      );
    }
  }
}
