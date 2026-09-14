import 'dart:convert';
import 'dart:typed_data';
import 'package:basic_utils/basic_utils.dart';
import 'package:cave_pos/core/services/preferences_service.dart';

/// A verified desktop POS license, decoded from a signed token issued by
/// getPosLicenseToken (see functions/posLicense/posLicenseFunctions.js).
class LicensePayload {
  const LicensePayload({
    required this.licenseId,
    required this.planId,
    required this.planName,
    required this.tier,
    required this.limits,
    required this.expiresAt,
    required this.issuedAt,
  });

  final String licenseId;
  final String planId;
  final String planName;
  final String tier;

  /// resourceType ('products'/'categories'/'brands'/'customers') -> limit.
  /// null means unlimited (matches EntitlementService.checkLimit's own
  /// 0/null/-1 = unlimited convention).
  final Map<String, int?> limits;
  final DateTime expiresAt;
  final DateTime issuedAt;
}

/// Verifies, caches, and locally enforces a signed desktop POS license -
/// the whole point being that once a token is cached, entitlement checks
/// need zero connectivity: the signature is verified against a public key
/// embedded in the app, not by calling the backend. See
/// CloudSyncService.fetchPosLicenseToken for how a fresh token is fetched
/// (needs connectivity, but only occasionally - not for every check).
///
/// This is only consulted for OFFLINE-mode shops. A linked (online-mode)
/// shop keeps using the existing shopCounters/plan-limit enforcement
/// (CloudSyncService._canCreateResource) - the two are separate
/// subscriptions (a shop's online storefront plan vs. the owner's own
/// desktop POS license) that happen to draw from the same `plans`
/// catalog, not the same entitlement.
class LicenseService {
  // Public half of the RSA-2048 key pair generated for POS license
  // signing (private key lives only in Firebase Secret Manager as
  // POS_LICENSE_PRIVATE_KEY - see posLicenseFunctions.js). Safe to embed:
  // this can only ever verify signatures, never create them.
  static const _publicKeyPem = '''-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAmsOvsd7xJc7gJ0hqQB3z
zDA6VNkPTXDQsF8fQYRSZYD3bWdgVqufcw105fFDGzswgshUvBzzT9IVpdn6A/h+
KP9v5wcKupbXc9PFcDZTaiCtmAnfXeTEfZF/YwcvKwSiHQ669hHpNz78nU9WEVeQ
bUOcResVPayg0+qv8A0LazxyNLEdeJJkqlqTrEaPZ/jylhOBD4g+Wi6w0jvgEtVB
jNjmOnukG4o5uypuC1d/d5vEOxIaOt3icQIqSZCyEaaqpyQT7HIaUG1LebA569GE
TTPRBEzT+ZK4qrEXv4u8ULGmF+VovREtmDV3eZRTrLGeYo3KUopLpKdqNfNlsiCr
bQIDAQAB
-----END PUBLIC KEY-----''';

  /// Generous default so a brand-new install works immediately with no
  /// activation friction - mirrors web's DEFAULT_ENTITLEMENTS free tier.
  static const Map<String, int?> freeTierLimits = {
    'products': 5,
    'categories': 2,
    'brands': 0,
    'customers': 0,
  };

  static const _kCachedToken = 'pos_license_cached_token';
  static const _graceDays = 7;

  final _prefs = PreferencesService();

  /// Verifies a raw token's signature and parses it. Never throws -
  /// returns null for anything malformed, tampered, or unparseable, so a
  /// corrupted cache entry degrades to "no license" (free tier) rather
  /// than crashing.
  LicensePayload? verifyAndParse(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 2) return null;
      final payloadB64 = parts[0];
      final signatureB64 = parts[1];

      final publicKey = CryptoUtils.rsaPublicKeyFromPem(_publicKeyPem);
      final signedData = Uint8List.fromList(utf8.encode(payloadB64));
      final signature = base64Url.decode(base64Url.normalize(signatureB64));
      final valid = CryptoUtils.rsaVerify(
        publicKey,
        signedData,
        signature,
        algorithm: 'SHA-256/RSA',
      );
      if (!valid) return null;

      final payloadJson = utf8.decode(
        base64Url.decode(base64Url.normalize(payloadB64)),
      );
      final payload = jsonDecode(payloadJson) as Map<String, dynamic>;
      final rawLimits = payload['limits'] as Map<String, dynamic>? ?? {};

      return LicensePayload(
        licenseId: payload['licenseId'] as String,
        planId: payload['planId'] as String,
        planName: payload['planName'] as String? ?? '',
        tier: payload['tier'] as String? ?? 'common',
        limits: rawLimits.map((k, v) => MapEntry(k, v as int?)),
        expiresAt: DateTime.parse(payload['expiresAt'] as String),
        issuedAt: DateTime.parse(payload['issuedAt'] as String),
      );
    } catch (e) {
      return null;
    }
  }

  /// Caches [token] locally, but only if it actually verifies - never
  /// stores something that wouldn't later parse back out.
  Future<bool> cacheToken(String token) async {
    if (verifyAndParse(token) == null) return false;
    await _prefs.setString(_kCachedToken, token);
    return true;
  }

  Future<void> clearCachedLicense() async {
    await _prefs.setString(_kCachedToken, '');
  }

  Future<LicensePayload?> getCachedLicense() async {
    final token = await _prefs.getString(_kCachedToken);
    if (token == null || token.isEmpty) return null;
    return verifyAndParse(token);
  }

  bool isPastGrace(LicensePayload license) {
    final graceEnd = license.expiresAt.add(const Duration(days: _graceDays));
    return DateTime.now().isAfter(graceEnd);
  }

  /// Whether one more [resourceType] can be created locally right now.
  /// Only meaningful for offline-mode shops - see the class doc comment.
  /// A lapsed license past its grace period blocks *all* new creates
  /// (soft lock: existing sales/POS/reports are untouched by this check,
  /// only product/category/brand/customer creation goes through it) until
  /// renewed or reconnected; otherwise falls back to the free tier when
  /// there's no license at all.
  Future<bool> canCreateLocally(String resourceType, int currentLocalCount) async {
    final license = await getCachedLicense();
    if (license != null && isPastGrace(license)) {
      return false;
    }
    final limits = license?.limits ?? freeTierLimits;
    final limit = limits[resourceType];
    if (limit == null || limit == 0 || limit == -1) return true;
    return currentLocalCount < limit;
  }
}
