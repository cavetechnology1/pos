import 'package:cave_pos/core/services/web_order_projection_store.dart';

/// A future authenticated adapter performs claim then record/replay. No concrete
/// adapter is shipped: backend endpoints and production activation remain off.
abstract interface class WebOrderProjectionTransport {
  Future<Map<String, Object?>> claimAndRecord(Map<String, Object?> serverInput);
}

/// Isolated orchestration only. It never calls staffCheckout or changes any
/// economic ledger. A reconnect uses the stored original request; source changes
/// need explicit review instead of silently issuing a different operation.
class WebOrderProjectionClient {
  const WebOrderProjectionClient({
    required this.store,
    required this.transport,
    required this.isCurrentContext,
  });
  final WebOrderProjectionStore store;
  final WebOrderProjectionTransport transport;

  /// Must check authenticated actor, linked shop, enrolled register and branch.
  /// The real adapter must serialize context switches with this operation.
  final Future<bool> Function(WebOrderProjectionRequest) isCurrentContext;

  Future<WebOrderReceiptProjection> record(
    WebOrderProjectionRequest request,
  ) async {
    if (!await isCurrentContext(request)) {
      throw StateError('WEB_ORDER_PROJECTION_CONTEXT_CHANGED');
    }
    await store.prepare(request);
    final result = await transport.claimAndRecord(request.toServerInput());
    if (!await isCurrentContext(request)) {
      throw StateError('WEB_ORDER_PROJECTION_CONTEXT_CHANGED');
    }
    if (result['replay'] is! bool ||
        result['receipt'] is! Map<String, Object?>) {
      throw StateError('WEB_ORDER_PROJECTION_INVALID_RESPONSE');
    }
    return store.recordAcknowledgement(
      request,
      result['receipt'] as Map<String, Object?>,
    );
  }
}
