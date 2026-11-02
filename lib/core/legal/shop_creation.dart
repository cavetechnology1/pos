import 'dart:async';
import 'dart:convert';
import 'dart:math';

/// Deliberately inactive. Enable only in a reviewed native release after the
/// approved canonical documents and compatible lifecycle backend are published.
const nativeShopLegalAcceptanceEnabled = false;
const shopLegalKinds = ['terms', 'privacy', 'license'];
const shopLegalUrls = {
  'terms': 'https://cave.technology/terms#shops',
  'privacy': 'https://cave.technology/privacy-policy#shops',
  'license': 'https://cave.technology/license#shops',
};
Uri shopLegalLink(String kind, String locale) => Uri.parse(
  shopLegalUrls[kind]!,
).replace(queryParameters: {'lang': locale == 'ar' ? 'ar' : 'en'});
Object? _ordered(Object? value) =>
    value is Map
        ? {
          for (final key in (value.keys.cast<String>().toList()..sort()))
            key: _ordered(value[key]),
        }
        : value is List
        ? value.map(_ordered).toList()
        : value;
String _canonical(Object? value) => jsonEncode(_ordered(value));
Map<String, dynamic> _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};
String shopCreationErrorCode(Object error) {
  final text = error.toString().toUpperCase();
  for (final code in [
    'ACCOUNT_CHANGED',
    'SIGN_IN_REQUIRED',
    'OWNER_MISMATCH',
    'OWNER_ACCOUNT_REQUIRED',
    'CENTRAL_SIGN_IN_REQUIRED',
    'VERIFIED_OWNER_REQUIRED',
    'SHOP_LIMIT_REACHED',
    'SHOP_QUOTA_REVIEW_REQUIRED',
    'LEGAL_PUBLICATION_PENDING',
    'LEGAL_VERSION_CHANGED',
    'LEGAL_AGREEMENT_REQUIRED',
    'SHOP_OPERATION_RESOLVED',
    'SHOP_OPERATION_PENDING',
    'SHOP_REQUEST_CANCELLED',
    'SHOP_STORAGE_UNAVAILABLE',
    'SHOP_REPLY_UNCERTAIN',
    'SHOP_OPERATION_REVIEW_REQUIRED',
    'SHOP_CREATION_UPGRADE_REQUIRED',
  ]) {
    if (text.contains(code)) return code;
  }
  if (text.contains('UNKNOWN_ACTION') ||
      text.contains('INVALID_ACTION') ||
      text.contains('NOT-FOUND') ||
      text.contains('NOT_FOUND') ||
      text.contains('UNIMPLEMENTED')) {
    return 'SHOP_CREATION_UPGRADE_REQUIRED';
  }
  return 'SHOP_REPLY_UNCERTAIN';
}

Never _fail(String code) => throw StateError(code);
bool _explicitConsent(Map<String, dynamic> value) {
  final versions = _map(value['versions']),
      hashes = _map(value['documentHashes']);
  return value['protocol'] == 'shops-merchant-legal-v1' &&
      value['sharedProtocol'] == 'cave-shared-legal-v1' &&
      value['application'] == 'shops' &&
      value['termsAgreed'] == true &&
      value['licenseAgreed'] == true &&
      value['privacyAcknowledged'] == true &&
      ['en', 'ar'].contains(value['locale']) &&
      value['bundleId'] is String &&
      RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(value['bundleId'] as String) &&
      !RegExp(
        'draft|review',
        caseSensitive: false,
      ).hasMatch(value['bundleId'] as String) &&
      versions.length == 3 &&
      hashes.length == 3 &&
      shopLegalKinds.every(
        (kind) =>
            versions[kind] is String &&
            (versions[kind] as String).isNotEmpty &&
            !RegExp(
              'draft|review',
              caseSensitive: false,
            ).hasMatch(versions[kind] as String) &&
            RegExp(r'^[a-f0-9]{64}$').hasMatch('${hashes[kind]}'),
      );
}

/// Server-authoritative policy, bound to the actor for whom it was displayed.
/// A shared login does not grant a POS product licence or merchant authority.
class ShopLegalNotice {
  ShopLegalNotice._(this.actorUid, this._data, this.available);
  final String actorUid;
  final Map<String, dynamic> _data;
  final bool available;
  factory ShopLegalNotice.draft(String actor) => ShopLegalNotice._(actor, {
    'versions': {
      for (final kind in shopLegalKinds) kind: 'cave-$kind-2026-11-02-draft.1',
    },
  }, false);
  factory ShopLegalNotice.fromServer(String actor, Map<String, dynamic> data) {
    if (data['protocol'] != 'shop-lifecycle-v1' ||
        data['legalProtocol'] != 'shops-merchant-legal-v1') {
      _fail('SHOP_CREATION_UPGRADE_REQUIRED');
    }
    if (data['publicationStatus'] != 'published' ||
        data['canonicalPublicationStatus'] != 'published') {
      _fail('LEGAL_PUBLICATION_PENDING');
    }
    final shared = _map(data['sharedPolicy']),
        release = _map(shared['activeRelease']);
    final bundle = release['bundleId'];
    if (shared['protocol'] != 'cave-shared-legal-v1' ||
        shared['application'] != 'shops' ||
        shared['acceptanceEnabled'] != true ||
        bundle is! String ||
        !RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(bundle) ||
        RegExp('draft|review', caseSensitive: false).hasMatch(bundle)) {
      _fail('LEGAL_PUBLICATION_PENDING');
    }
    final versions = _map(data['versions']),
        hashes = _map(release['documentHashes']),
        archives = _map(release['archiveUrls']);
    if ([
      versions,
      hashes,
      archives,
      _map(release['versions']),
      _map(data['documentUrls']),
    ].any((v) => v.length != 3)) {
      _fail('SHOP_CREATION_UPGRADE_REQUIRED');
    }
    for (final kind in shopLegalKinds) {
      final version = versions[kind];
      if (version is! String ||
          version.isEmpty ||
          RegExp('draft|review', caseSensitive: false).hasMatch(version) ||
          _map(release['versions'])[kind] != version ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch('${hashes[kind]}') ||
          archives[kind] !=
              'https://cave.technology/legal/releases/$bundle/$kind' ||
          _map(data['documentUrls'])[kind] != shopLegalUrls[kind]) {
        _fail('SHOP_CREATION_UPGRADE_REQUIRED');
      }
    }
    return ShopLegalNotice._(actor, _map(jsonDecode(jsonEncode(data))), true);
  }
  Map<String, dynamic> get versions =>
      Map.unmodifiable(_map(_data['versions']));
  Map<String, dynamic> get release => _map(
    jsonDecode(jsonEncode(_map(_data['sharedPolicy'])['activeRelease'])),
  );
  String get contextKey => '$actorUid:${_canonical(_data)}';
  ShopCreationConsent consent({
    required String locale,
    required bool terms,
    required bool privacy,
  }) {
    if (!available) _fail('LEGAL_PUBLICATION_PENDING');
    if (!terms || !privacy || !['en', 'ar'].contains(locale)) {
      _fail('LEGAL_AGREEMENT_REQUIRED');
    }
    return ShopCreationConsent._(actorUid, {
      'protocol': 'shops-merchant-legal-v1',
      'sharedProtocol': 'cave-shared-legal-v1',
      'application': 'shops',
      'bundleId': release['bundleId'],
      'versions': versions,
      'documentHashes': release['documentHashes'],
      'locale': locale,
      'termsAgreed': true,
      'licenseAgreed': true,
      'privacyAcknowledged': true,
    });
  }
}

class ShopCreationConsent {
  ShopCreationConsent._(this.actorUid, Map<String, dynamic> data)
    : _json = jsonEncode(data);
  final String actorUid, _json;
  Map<String, dynamic> toJson() => _map(jsonDecode(_json));
}

class ShopCreationResult {
  ShopCreationResult._(
    this.actorUid,
    this.requestId,
    this.shopId,
    this.name,
    this._intent,
  );
  final String actorUid, requestId, shopId, name;
  final Map<String, dynamic> _intent;
}

/// No Firestore fallback. Unknown outcomes retain the original actor-scoped
/// durable request. Status recovery/cancellation never infer new acceptance.
class ShopCreationClient {
  ShopCreationClient({
    required this.actor,
    required this.call,
    required this.read,
    required this.write,
    required this.remove,
    this.enabled = nativeShopLegalAcceptanceEnabled,
    String Function()? requestId,
  }) : _requestId = requestId ?? _randomId;
  final Future<String?> Function() actor;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>) call;
  final Future<String?> Function(String) read;
  final Future<void> Function(String, String) write;
  final Future<void> Function(String) remove;
  final bool enabled;
  final String Function() _requestId;
  // Shared per process across adapters; never serialized into public shop data.
  static final Map<String, ({String body, Future<ShopCreationResult> future})>
  _running = {};
  static String _randomId() =>
      'shop_${base64UrlEncode(List.generate(24, (_) => Random.secure().nextInt(256))).replaceAll('=', '')}';
  Future<String> currentActor() async {
    final uid = await actor();
    if (uid == null || uid.isEmpty || uid.contains('/')) {
      _fail('SIGN_IN_REQUIRED');
    }
    return uid;
  }

  Future<void> assertActor(String uid) async {
    if (await currentActor() != uid) _fail('ACCOUNT_CHANGED');
  }

  String _key(String uid) =>
      'cave.shopLifecycle.native.v1:${base64UrlEncode(utf8.encode(uid))}:create';
  Future<Map<String, dynamic>?> _pending(String uid) async {
    final raw = await read(_key(uid));
    await assertActor(uid);
    if (raw == null) return null;
    try {
      if (raw.length > 131072) _fail('SHOP_OPERATION_REVIEW_REQUIRED');
      final value = _map(jsonDecode(raw));
      if (value['version'] != 1 ||
          value['actorUid'] != uid ||
          value['requestId'] is! String ||
          !RegExp(r'^[A-Za-z0-9_-]{8,180}$').hasMatch(value['requestId']) ||
          value['draft'] is! Map ||
          !_explicitConsent(_map(_map(value['draft'])['legalConsent'])) ||
          _map(value['draft'])['ownerId'] != uid) {
        _fail('SHOP_OPERATION_REVIEW_REQUIRED');
      }
      return value;
    } catch (_) {
      _fail('SHOP_OPERATION_REVIEW_REQUIRED');
    }
  }

  Future<bool> hasPending() async {
    final uid = await currentActor();
    return await _pending(uid) != null;
  }

  Future<Map<String, dynamic>> _send(
    String uid,
    Map<String, dynamic> data,
  ) async {
    await assertActor(uid);
    final result = await call({...data, 'expectedActorUid': uid});
    await assertActor(uid);
    return result;
  }

  Future<ShopLegalNotice> loadNotice() async {
    final uid = await currentActor();
    if (!enabled) return ShopLegalNotice.draft(uid);
    try {
      return ShopLegalNotice.fromServer(
        uid,
        await _send(uid, {'action': 'legalPolicy'}),
      );
    } catch (e) {
      _fail(shopCreationErrorCode(e));
    }
  }

  Future<ShopCreationResult> create({
    required Map<String, dynamic> shopData,
    ShopCreationConsent? consent,
    String? ownerId,
  }) async {
    final uid = await currentActor();
    if (!enabled) _fail('LEGAL_PUBLICATION_PENDING');
    if (consent == null) _fail('LEGAL_AGREEMENT_REQUIRED');
    if (consent.actorUid != uid || (ownerId != null && ownerId != uid)) {
      _fail('ACCOUNT_CHANGED');
    }
    final body = _map(
      jsonDecode(
        jsonEncode({
          'ownerId': uid,
          'shopData': shopData,
          'legalConsent': consent.toJson(),
        }),
      ),
    );
    return _dedupe(uid, body, () => _execute(uid, body));
  }

  Future<ShopCreationResult> _dedupe(
    String uid,
    Map<String, dynamic> body,
    Future<ShopCreationResult> Function() work,
  ) {
    final key = _key(uid),
        fingerprint = _canonical(body),
        current = _running[key];
    if (current != null) {
      if (current.body != fingerprint) _fail('SHOP_OPERATION_PENDING');
      return current.future;
    }
    final completer = Completer<ShopCreationResult>();
    _running[key] = (body: fingerprint, future: completer.future);
    () async {
      try {
        completer.complete(await work());
      } catch (e, s) {
        completer.completeError(e, s);
      } finally {
        _running.remove(key);
      }
    }();
    return completer.future;
  }

  Future<ShopCreationResult> _execute(
    String uid,
    Map<String, dynamic> body,
  ) async {
    var pending = await _pending(uid);
    if (pending != null) {
      final result = await _status(uid, pending);
      if (result['operationStatus'] == 'completed') {
        final recovered = _validate(uid, pending, result);
        if (_canonical(pending['draft']) != _canonical(body)) {
          _fail('SHOP_OPERATION_RESOLVED');
        }
        return recovered;
      }
      if (result['operationStatus'] == 'cancelled') {
        _fail('SHOP_REQUEST_CANCELLED');
      }
      if (result['operationStatus'] != 'absent') _fail('SHOP_REPLY_UNCERTAIN');
      if (_canonical(pending['draft']) != _canonical(body)) {
        _fail('SHOP_OPERATION_PENDING');
      }
    }
    if (!enabled) _fail('LEGAL_PUBLICATION_PENDING');
    final notice = await loadNotice();
    await assertActor(uid);
    final asked = _map(body['legalConsent']);
    if (!notice.available ||
        _canonical(asked['versions']) != _canonical(notice.versions) ||
        asked['bundleId'] != notice.release['bundleId'] ||
        _canonical(asked['documentHashes']) !=
            _canonical(notice.release['documentHashes'])) {
      _fail('LEGAL_VERSION_CHANGED');
    }
    if (pending == null) {
      final id = _requestId();
      if (!RegExp(r'^[A-Za-z0-9_-]{8,180}$').hasMatch(id)) {
        _fail('SHOP_STORAGE_UNAVAILABLE');
      }
      pending = {'version': 1, 'actorUid': uid, 'requestId': id, 'draft': body};
      final encoded = jsonEncode(pending);
      await write(_key(uid), encoded);
      await assertActor(uid);
      if (await read(_key(uid)) != encoded) _fail('SHOP_STORAGE_UNAVAILABLE');
    }
    final result = await _send(uid, {
      ...body,
      'action': 'create',
      'requestId': pending['requestId'],
    });
    return _validate(uid, pending, result);
  }

  void _envelope(
    String uid,
    Map<String, dynamic> pending,
    Map<String, dynamic> result,
  ) {
    if (result['protocol'] != 'shop-lifecycle-v1' ||
        result['action'] != 'create' ||
        result['actorUid'] != uid ||
        result['requestId'] != pending['requestId']) {
      _fail('SHOP_REPLY_UNCERTAIN');
    }
  }

  Future<Map<String, dynamic>> _status(
    String uid,
    Map<String, dynamic> pending,
  ) async {
    final result = await _send(uid, {
      'action': 'status',
      'expectedAction': 'create',
      'requestId': pending['requestId'],
    });
    _envelope(uid, pending, result);
    return result;
  }

  ShopCreationResult _validate(
    String uid,
    Map<String, dynamic> pending,
    Map<String, dynamic> result,
  ) {
    _envelope(uid, pending, result);
    final shop = _map(result['shop']),
        receipt = _map(result['legalAcceptance']),
        asked = _map(_map(pending['draft'])['legalConsent']);
    final id = result['id'];
    if (id is! String ||
        id.isEmpty ||
        id.contains('/') ||
        shop['id'] != id ||
        shop['ownerId'] != uid ||
        receipt['protocol'] != 'shops-merchant-legal-v1' ||
        receipt['sharedProtocol'] != 'cave-shared-legal-v1' ||
        receipt['application'] != 'shops' ||
        receipt['actorUid'] != uid ||
        receipt['action'] != 'create-shop' ||
        receipt['bundleId'] != asked['bundleId'] ||
        receipt['termsAgreed'] != true ||
        receipt['licenseAgreed'] != true ||
        receipt['privacyAcknowledged'] != true ||
        receipt['locale'] != asked['locale'] ||
        receipt['acceptedAt'] is! String ||
        DateTime.tryParse(receipt['acceptedAt']) == null ||
        _canonical(receipt['versions']) != _canonical(asked['versions']) ||
        _canonical(receipt['documentHashes']) !=
            _canonical(asked['documentHashes']) ||
        _canonical(receipt['documentUrls']) != _canonical(shopLegalUrls) ||
        _map(receipt['archiveUrls']).length != 3) {
      _fail('SHOP_REPLY_UNCERTAIN');
    }
    for (final kind in shopLegalKinds) {
      if (_map(receipt['archiveUrls'])[kind] !=
          'https://cave.technology/legal/releases/${asked['bundleId']}/$kind') {
        _fail('SHOP_REPLY_UNCERTAIN');
      }
    }
    final translations = _map(shop['translations']);
    final name = _map(translations['en'])['name'];
    return ShopCreationResult._(
      uid,
      pending['requestId'],
      id,
      name is String ? name : id,
      pending,
    );
  }

  /// Caller acknowledges only after any required linking/profile stage succeeds.
  Future<void> acknowledge(ShopCreationResult result) async {
    final uid = result.actorUid;
    await assertActor(uid);
    final saved = await _pending(uid);
    if (saved == null) return;
    if (_canonical(saved) != _canonical(result._intent)) {
      _fail('SHOP_OPERATION_PENDING');
    }
    final encoded = jsonEncode(saved);
    try {
      await remove(_key(uid));
      await assertActor(uid);
      if (await read(_key(uid)) != null) _fail('SHOP_STORAGE_UNAVAILABLE');
    } catch (_) {
      await write(_key(uid), encoded);
      _fail('SHOP_STORAGE_UNAVAILABLE');
    }
  }

  /// Read-only recovery when a post-create link stage is already in progress.
  Future<ShopCreationResult> checkPending() async {
    final uid = await currentActor();
    final pending = await _pending(uid);
    if (pending == null) _fail('SHOP_OPERATION_REVIEW_REQUIRED');
    final result = await _status(uid, pending);
    if (result['operationStatus'] != 'completed') {
      _fail('SHOP_OPERATION_PENDING');
    }
    return _validate(uid, pending, result);
  }

  Future<ShopCreationResult> retryPending() async {
    final uid = await currentActor();
    final pending = await _pending(uid);
    if (pending == null) _fail('SHOP_OPERATION_REVIEW_REQUIRED');
    final body = _map(pending['draft']);
    return _dedupe(uid, body, () => _execute(uid, body));
  }

  Future<ShopCreationResult?> cancelPending() async {
    final uid = await currentActor();
    if (_running.containsKey(_key(uid))) {
      _fail('SHOP_OPERATION_PENDING');
    }
    final pending = await _pending(uid);
    if (_running.containsKey(_key(uid))) {
      _fail('SHOP_OPERATION_PENDING');
    }
    if (pending == null) return null;
    if (_running.containsKey(_key(uid))) _fail('SHOP_OPERATION_PENDING');
    final result = await _send(uid, {
      'action': 'cancelPending',
      'expectedAction': 'create',
      'requestId': pending['requestId'],
    });
    _envelope(uid, pending, result);
    if (result['operationStatus'] == 'completed') {
      return _validate(uid, pending, result);
    }
    if (result['operationStatus'] != 'cancelled') _fail('SHOP_REPLY_UNCERTAIN');
    await acknowledge(
      ShopCreationResult._(uid, pending['requestId'], '', '', pending),
    );
    return null;
  }
}
