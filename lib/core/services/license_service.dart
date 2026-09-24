import 'dart:convert';
import 'dart:typed_data';
import 'package:basic_utils/basic_utils.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';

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
    this.shopId,
    this.features = const [],
  });

  final String licenseId;

  /// The shop whose subscription this license came from. null only for
  /// tokens issued before licenses moved from accounts to shops.
  final String? shopId;

  /// The plan's features, e.g. DESKTOP_POS, DESKTOP_SYNC.
  final List<String> features;

  bool hasFeature(String key) => features.contains(key);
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

enum LicenseState {
  /// No license cached - the free tier applies.
  none,
  active,

  /// Active, but ends within [LicenseService.soonDays] days.
  expiringSoon,

  /// Ended, still inside the grace period (everything keeps working).
  inGrace,

  /// Ended and past grace: new products/customers are blocked. Selling,
  /// reports and backups are never blocked.
  expired,

  /// The computer's date could not be trusted for too long without one
  /// online check. Same soft lock as [expired].
  clockVerifyRequired,
}

class LicenseStatus {
  const LicenseStatus({
    required this.state,
    required this.license,
    required this.clock,
    this.daysLeft,
    this.graceDaysLeft,
  });

  final LicenseState state;
  final LicensePayload? license;
  final ClockHealth clock;

  /// Whole days until the subscription ends (active/expiringSoon only).
  final int? daysLeft;

  /// Whole days of grace left (inGrace only).
  final int? graceDaysLeft;

  bool get softLocked =>
      state == LicenseState.expired || state == LicenseState.clockVerifyRequired;

  /// Clock looks wrong but the owner still has time to fix it with one
  /// online check.
  bool get clockWarning =>
      license != null &&
      clock.rollbackDetected &&
      state != LicenseState.clockVerifyRequired;

  bool get needsAttention =>
      clockWarning ||
      const {
        LicenseState.expiringSoon,
        LicenseState.inGrace,
        LicenseState.expired,
        LicenseState.clockVerifyRequired,
      }.contains(state);
}

/// Pure decision: what state is this license in, given a clock reading?
LicenseStatus evaluateLicense(
  LicensePayload? license,
  ClockHealth clock, {
  int graceDays = LicenseService.graceDays,
  int soonDays = LicenseService.soonDays,
}) {
  if (license == null) {
    return LicenseStatus(state: LicenseState.none, license: null, clock: clock);
  }
  if (clock.verifyRequired) {
    return LicenseStatus(
      state: LicenseState.clockVerifyRequired,
      license: license,
      clock: clock,
    );
  }

  final now = clock.effectiveNow;
  int wholeDays(Duration d) => (d.inMinutes / (60 * 24)).ceil();

  if (now.isBefore(license.expiresAt)) {
    final left = wholeDays(license.expiresAt.difference(now));
    return LicenseStatus(
      state: left <= soonDays ? LicenseState.expiringSoon : LicenseState.active,
      license: license,
      clock: clock,
      daysLeft: left,
    );
  }

  final graceEnd = license.expiresAt.add(Duration(days: graceDays));
  if (!now.isAfter(graceEnd)) {
    return LicenseStatus(
      state: LicenseState.inGrace,
      license: license,
      clock: clock,
      graceDaysLeft: wholeDays(graceEnd.difference(now)),
    );
  }
  return LicenseStatus(
    state: LicenseState.expired,
    license: license,
    clock: clock,
  );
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
  static const graceDays = 7;
  static const soonDays = 14;

  LicenseService({TrustedClock? clock}) : _clock = clock ?? TrustedClock.instance;

  final TrustedClock _clock;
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
        shopId: payload['shopId'] as String?,
        features: [
          for (final f in payload['features'] as List? ?? const []) '$f',
        ],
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

  /// The license's state judged against the trusted clock, not the raw OS
  /// date (see [TrustedClock]).
  Future<LicenseStatus> status() async {
    final license = await getCachedLicense();
    final clock = await _clock.observe();
    return evaluateLicense(license, clock);
  }

  /// Whether one more [resourceType] can be created locally right now.
  /// Only meaningful for offline-mode shops - see the class doc comment.
  /// A lapsed license past its grace period, or a clock that stayed
  /// unverifiable too long, blocks *all* new creates (soft lock: existing
  /// sales/POS/reports are untouched by this check, only product/customer
  /// creation goes through it) until renewed or reconnected; otherwise
  /// falls back to the free tier when there's no license at all.
  Future<bool> canCreateLocally(String resourceType, int currentLocalCount) async {
    final s = await status();
    if (s.softLocked) return false;
    final limits = s.license?.limits ?? freeTierLimits;
    final limit = limits[resourceType];
    if (limit == null || limit == 0 || limit == -1) return true;
    return currentLocalCount < limit;
  }
}
