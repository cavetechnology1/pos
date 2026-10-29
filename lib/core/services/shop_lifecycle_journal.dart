import 'dart:async';
import 'dart:convert';

/// Nonsecret, actor-bound shop commands survive unknown replies and restarts.
/// The server owns shop IDs, eligibility, quota and canonical receipts.
class ShopLifecycleJournal {
  ShopLifecycleJournal({
    required this.read,
    required this.write,
    required this.actor,
    required this.call,
    required this.newRequestId,
  });
  static const protocol = 'shop-lifecycle-v1';
  final Future<String?> Function(String) read;
  final Future<void> Function(String, String?) write;
  final Future<String?> Function() actor;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>) call;
  final String Function() newRequestId;
  static final _running =
      <String, ({String body, Future<Map<String, dynamic>> result})>{};
  static final _locks = <String, Future<void>>{};
  Future<T> _locked<T>(String key, Future<T> Function() work) async {
    final prior = _locks[key] ?? Future<void>.value();
    final gate = Completer<void>();
    _locks[key] = gate.future;
    await prior;
    try {
      return await work();
    } finally {
      gate.complete();
      if (identical(_locks[key], gate.future)) _locks.remove(key);
    }
  }

  Future<void> _clearCurrent(String key, String uid, String requestId) =>
      _locked(key, () async {
        final raw = await read(key);
        await requireActor(uid);
        if (raw == null || raw.isEmpty) return;
        final current = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        if (current['requestId'] != requestId || current['actorUid'] != uid) {
          return;
        }
        await write(key, null);
        try {
          await requireActor(uid);
        } catch (_) {
          await write(key, raw);
          rethrow;
        }
      });

  static Object? _stable(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((key) => key.toString()).toList()..sort();
      return {for (final key in keys) key: _stable(value[key])};
    }
    if (value is List) return value.map(_stable).toList();
    return value;
  }

  static String canonical(Map<String, dynamic> body) =>
      jsonEncode(_stable(body));
  static String _part(String value) => base64Url.encode(utf8.encode(value));
  String _key(String uid, String action, Map<String, dynamic> body) {
    final target = switch (action) {
      'create' => body['ownerId'] ?? uid,
      'delete' => body['shopId'],
      'setQuota' => body['userId'],
      _ => throw ArgumentError.value(action, 'action'),
    };
    if (target is! String || target.isEmpty) {
      throw StateError('INVALID_SHOP_DATA');
    }
    return 'cave.shop.lifecycle.v1.${_part(uid)}.$action.${_part(target)}';
  }

  Future<String> requireActor([String? expected]) async {
    final uid = await actor();
    if (uid == null || uid.isEmpty) throw StateError('SIGN_IN_REQUIRED');
    if (expected != null && expected != uid) {
      throw StateError('ACCOUNT_CHANGED');
    }
    return uid;
  }

  Future<Map<String, dynamic>?> pendingCreate() async {
    final uid = await requireActor();
    return pending('create', {'ownerId': uid});
  }

  Future<Map<String, dynamic>?> pending(
    String action,
    Map<String, dynamic> target,
  ) async {
    final uid = await requireActor();
    final raw = await read(_key(uid, action, target));
    await requireActor(uid);
    if (raw == null || raw.isEmpty) return null;
    final saved = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    if (saved['actorUid'] != uid || saved['action'] != action) {
      throw StateError('OPERATION_STORAGE_UNAVAILABLE');
    }
    return Map<String, dynamic>.from(saved['body'] as Map);
  }

  Future<Map<String, dynamic>> perform(
    String action,
    Map<String, dynamic> body, {
    String? expectedActorUid,
    bool completeOnSuccess = true,
  }) async {
    final uid = await requireActor(expectedActorUid);
    final key = _key(uid, action, body), canonicalBody = canonical(body);
    final running = _running[key];
    if (running != null) {
      if (running.body != canonicalBody) {
        throw StateError('PENDING_SHOP_CREATION_REVIEW_REQUIRED');
      }
      return running.result;
    }
    final result = _perform(uid, key, action, body, completeOnSuccess);
    _running[key] = (body: canonicalBody, result: result);
    try {
      return await result;
    } finally {
      if (identical(_running[key]?.result, result)) _running.remove(key);
    }
  }

  Future<Map<String, dynamic>> _perform(
    String uid,
    String key,
    String action,
    Map<String, dynamic> body,
    bool completeOnSuccess,
  ) async {
    final saved = await _locked(key, () async {
      final raw = await read(key);
      await requireActor(uid);
      Map<String, dynamic> saved;
      if (raw == null || raw.isEmpty) {
        saved = {
          'actorUid': uid,
          'action': action,
          'requestId': newRequestId(),
          'body': jsonDecode(canonical(body)),
        };
        await write(key, jsonEncode(saved));
      } else {
        saved = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        if (saved['actorUid'] != uid ||
            saved['action'] != action ||
            canonical(Map<String, dynamic>.from(saved['body'] as Map)) !=
                canonical(body)) {
          throw StateError('PENDING_SHOP_CREATION_REVIEW_REQUIRED');
        }
      }
      return saved;
    });
    await requireActor(uid);
    final request = saved['requestId'];
    if (request is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{16,128}$').hasMatch(request)) {
      throw StateError('OPERATION_STORAGE_UNAVAILABLE');
    }
    final reply = await call({
      ...Map<String, dynamic>.from(saved['body'] as Map),
      'action': action,
      'requestId': request,
      'expectedActorUid': uid,
    });
    await requireActor(uid);
    if (!validReply(
      reply,
      action: action,
      requestId: request,
      uid: uid,
      body: body,
    )) {
      throw StateError('SHOP_RECEIPT_REVIEW_REQUIRED');
    }
    if (completeOnSuccess) await _clearCurrent(key, uid, request);
    await requireActor(uid);
    return reply;
  }

  static bool validReply(
    Map<String, dynamic> reply, {
    required String action,
    required String requestId,
    required String uid,
    required Map<String, dynamic> body,
  }) {
    if (reply['protocol'] != protocol ||
        reply['action'] != action ||
        reply['requestId'] != requestId ||
        reply['actorUid'] != uid) {
      return false;
    }
    if (action == 'create') {
      final shop = reply['shop'];
      return reply['id'] is String &&
          (reply['id'] as String).isNotEmpty &&
          shop is Map &&
          shop['id'] == reply['id'] &&
          shop['ownerId'] == (body['ownerId'] ?? uid);
    }
    if (action == 'delete') {
      return reply['id'] == body['shopId'] && reply['deleted'] == true;
    }
    final version = reply['quotaVersion'];
    return reply['userId'] == body['userId'] &&
        reply.containsKey('shopLimit') &&
        reply['shopLimit'] == body['limit'] &&
        version is num &&
        version.isFinite &&
        version > 0 &&
        version == version.roundToDouble() &&
        (!body.containsKey('role') || reply['role'] == body['role']);
  }

  /// A cancellation is an explicit server tombstone, never an inference from
  /// an absent status. If creation already committed, the caller must resume it.
  Future<Map<String, dynamic>> cancelPending(
    String action,
    Map<String, dynamic> target, {
    String? expectedActorUid,
  }) async {
    final uid = await requireActor(expectedActorUid);
    final key = _key(uid, action, target);
    final runningAtStart = _running[key];
    final raw = await read(key);
    await requireActor(uid);
    if (raw == null || raw.isEmpty) {
      throw StateError('NO_PENDING_SHOP_OPERATION');
    }
    final saved = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    if (saved['actorUid'] != uid ||
        saved['action'] != action ||
        saved['requestId'] is! String) {
      throw StateError('OPERATION_STORAGE_UNAVAILABLE');
    }
    final reply = await call({
      'action': 'cancelPending',
      'requestId': saved['requestId'],
      'expectedAction': action,
      'expectedActorUid': uid,
    });
    await requireActor(uid);
    if (reply['protocol'] != protocol ||
        reply['action'] != action ||
        reply['requestId'] != saved['requestId'] ||
        reply['actorUid'] != uid) {
      throw StateError('SHOP_RECEIPT_REVIEW_REQUIRED');
    }
    if (reply['operationStatus'] == 'cancelled') {
      await _clearCurrent(key, uid, saved['requestId'] as String);
      if (runningAtStart != null &&
          identical(_running[key]?.result, runningAtStart.result)) {
        _running.remove(key);
      }
      return reply;
    }
    if (reply['operationStatus'] == 'completed' &&
        validReply(
          reply,
          action: action,
          requestId: saved['requestId'] as String,
          uid: uid,
          body: Map<String, dynamic>.from(saved['body'] as Map),
        )) {
      return reply;
    }
    throw StateError('SHOP_RECEIPT_REVIEW_REQUIRED');
  }

  /// Called only after the consumer durably linked the confirmed server shop.
  Future<void> complete(
    String action,
    Map<String, dynamic> body,
    Map<String, dynamic> reply,
  ) async {
    final uid = await requireActor(reply['actorUid'] as String?);
    final key = _key(uid, action, body), raw = await read(key);
    await requireActor(uid);
    if (raw == null || raw.isEmpty) return;
    final saved = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    if (saved['requestId'] != reply['requestId'] ||
        canonical(Map<String, dynamic>.from(saved['body'] as Map)) !=
            canonical(body) ||
        !validReply(
          reply,
          action: action,
          requestId: saved['requestId'] as String,
          uid: uid,
          body: body,
        )) {
      throw StateError('SHOP_RECEIPT_REVIEW_REQUIRED');
    }
    await _clearCurrent(key, uid, saved['requestId'] as String);
  }
}
