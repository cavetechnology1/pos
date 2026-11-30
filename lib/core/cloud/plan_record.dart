import 'dart:convert';
import 'dart:math' as math;

import 'package:cryptography/cryptography.dart';

/// The Cave Cloud plan record for one POS store (cave-cloud
/// `src/core/domain/entitlement.ts`), as the till stores and checks it.
///
/// A token is `base64url(canonical JSON) "." base64url(Ed25519 signature)`.
/// The till trusts only a record whose signature matches a public key shipped
/// in `assets/cave-registry/entitlement-keys.json`, for its own store. An
/// unsigned or unknown record is never a paid plan.
class PlanRecord {
  const PlanRecord({
    required this.storeId,
    required this.plan,
    required this.planNameEn,
    required this.planNameAr,
    required this.status,
    required this.features,
    required this.limits,
    required this.periodEnd,
    required this.validUntil,
    required this.offlineUntil,
    required this.generation,
    required this.issuedAt,
  });

  final String storeId;
  final String plan;
  final String planNameEn;
  final String planNameAr;

  /// free | trial | active | ending | grace
  final String status;
  final Set<String> features;

  /// `null` value = unlimited; a missing key = not part of the plan.
  final Map<String, int?> limits;
  final DateTime? periodEnd;
  final DateTime? validUntil;
  final DateTime? offlineUntil;
  final int generation;
  final DateTime issuedAt;

  bool get isFree => status == 'free';

  /// The last moment this record unlocks its plan without a new check-in:
  /// the earlier of the paid period (with grace) and the offline window.
  DateTime? get usableUntil {
    if (isFree) return null;
    final valid = validUntil, offline = offlineUntil;
    if (valid == null) return offline;
    if (offline == null) return valid;
    return valid.isBefore(offline) ? valid : offline;
  }

  static DateTime? _date(Object? v) =>
      v == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(v as int, isUtc: true);

  static PlanRecord fromPayload(Map<String, dynamic> p) {
    final name = p['planName'] as Map<String, dynamic>;
    final limits = <String, int?>{};
    (p['limits'] as Map<String, dynamic>).forEach((k, v) {
      if (v != null && (v is! int || v < 0)) {
        throw const FormatException('limit');
      }
      limits[k] = v as int?;
    });
    const statuses = {'free', 'trial', 'active', 'ending', 'grace'};
    final status = p['status'] as String;
    if (!statuses.contains(status)) throw const FormatException('status');
    return PlanRecord(
      storeId: p['productRef'] as String,
      plan: p['plan'] as String,
      planNameEn: name['en'] as String,
      planNameAr: name['ar'] as String,
      status: status,
      features: {for (final f in p['features'] as List) f as String},
      limits: Map.unmodifiable(limits),
      periodEnd: _date(p['periodEnd']),
      validUntil: _date(p['validUntil']),
      offlineUntil: _date(p['offlineUntil']),
      generation: p['generation'] as int,
      issuedAt: _date(p['issuedAt'])!,
    );
  }
}

/// What the till may use right now.
enum PlanAccessState {
  /// No linked store, no record, or the Free plan.
  free,

  /// A paid plan, inside its offline window.
  active,

  /// A paid plan whose offline window ended: check in to continue. Data is kept.
  checkInNeeded,

  /// The paid period (and grace) ended.
  ended,
}

class PlanAccess {
  const PlanAccess._(this.state, this.record, this.until);

  /// Free plan of Cave POS: owner plus one more person, no paid tools
  /// (cave-cloud `pos-free`). Used whenever no valid paid record applies.
  static const freeStaff = 2;
  static const free = PlanAccess._(PlanAccessState.free, null, null);

  factory PlanAccess.of(PlanRecord? record, DateTime now) {
    if (record == null || record.isFree) {
      return PlanAccess._(PlanAccessState.free, record, null);
    }
    final until = record.usableUntil;
    if (until == null || now.isBefore(until)) {
      return PlanAccess._(PlanAccessState.active, record, until);
    }
    final valid = record.validUntil;
    final paidPeriodLeft = valid == null || now.isBefore(valid);
    return PlanAccess._(
      paidPeriodLeft ? PlanAccessState.checkInNeeded : PlanAccessState.ended,
      record,
      until,
    );
  }

  final PlanAccessState state;
  final PlanRecord? record;

  /// When the current access ends without a check-in (paid plans only).
  final DateTime? until;

  bool get paid => state == PlanAccessState.active;

  bool hasFeature(String feature) => paid && record!.features.contains(feature);

  /// People allowed on the till, owner included; `null` = unlimited.
  /// The signed record's number applies while it is in force (the Free plan's
  /// own record included, so the owner can change Free in Cloud admin).
  int? get staff {
    final r = record;
    if (r != null && (paid || r.isFree) && r.limits.containsKey('staff')) {
      return r.limits['staff'];
    }
    return freeStaff;
  }
}

class PlanRecordException implements Exception {
  const PlanRecordException(this.code);
  final String code;
  @override
  String toString() => 'PlanRecordException($code)';
}

/// Verifies signed plan records against Cave Cloud's published keys
/// (`{ "version": 1, "issuer": "cloud.cave.technology", "keys": { kid: SPKI PEM } }`).
class PlanRecordVerifier {
  PlanRecordVerifier(Map<String, String> publicKeysPem)
    : _keys = {
        for (final e in publicKeysPem.entries) e.key: _ed25519FromPem(e.value),
      };

  factory PlanRecordVerifier.fromKeysJson(String json) {
    final d = jsonDecode(json) as Map<String, dynamic>;
    if (d['version'] != 1 || d['issuer'] != 'cloud.cave.technology') {
      throw const PlanRecordException('invalid_keys');
    }
    return PlanRecordVerifier(
      (d['keys'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, v as String),
      ),
    );
  }

  final Map<String, List<int>> _keys;
  bool get hasKeys => _keys.isNotEmpty;

  /// SPKI DER of an Ed25519 key is a fixed 12-byte header and the 32-byte key.
  static const _spkiHeader = [
    0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x03, 0x21, 0x00, //
  ];

  static List<int> _ed25519FromPem(String pem) {
    final body = pem
        .replaceAll(RegExp(r'-----(BEGIN|END) PUBLIC KEY-----'), '')
        .replaceAll(RegExp(r'\s'), '');
    final der = base64Decode(body);
    if (der.length != 44) throw const PlanRecordException('invalid_keys');
    for (var i = 0; i < _spkiHeader.length; i++) {
      if (der[i] != _spkiHeader[i]) {
        throw const PlanRecordException('invalid_keys');
      }
    }
    return der.sublist(12);
  }

  static List<int> _b64(String s) =>
      base64Url.decode(s.padRight(s.length + (4 - s.length % 4) % 4, '='));

  /// The record inside [token] when it is genuine, from Cloud, for Cave POS
  /// and for [storeId]. Throws [PlanRecordException] otherwise.
  Future<PlanRecord> verify(
    String token, {
    required String storeId,
    required DateTime now,
  }) async {
    final parts = token.split('.');
    if (parts.length != 2 || token.length > 16384) {
      throw const PlanRecordException('invalid_record');
    }
    final List<int> body, signature;
    final Map<String, dynamic> payload;
    try {
      body = _b64(parts[0]);
      signature = _b64(parts[1]);
      payload = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
    } catch (_) {
      throw const PlanRecordException('invalid_record');
    }
    final key = _keys[payload['kid']];
    if (key == null) throw const PlanRecordException('unknown_key');
    final ok = await Ed25519().verify(
      body,
      signature: Signature(
        signature,
        publicKey: SimplePublicKey(key, type: KeyPairType.ed25519),
      ),
    );
    if (!ok) throw const PlanRecordException('bad_signature');
    if (payload['v'] != 1 ||
        payload['iss'] != 'cloud.cave.technology' ||
        payload['product'] != 'pos' ||
        payload['productRef'] != storeId ||
        payload['business'] != 'pos_$storeId') {
      throw const PlanRecordException('wrong_record');
    }
    final PlanRecord record;
    try {
      record = PlanRecord.fromPayload(payload);
    } catch (_) {
      throw const PlanRecordException('invalid_record');
    }
    // A record issued in the future means the computer's clock is behind.
    if (record.issuedAt.isAfter(now.add(const Duration(minutes: 5)))) {
      throw const PlanRecordException('clock_behind');
    }
    return record;
  }
}

/// The time plan checks use: never earlier than the newest time already seen
/// (a later record's issue time, or an earlier reading of the clock), so
/// setting the computer's clock back cannot stretch a plan.
DateTime planClock(DateTime now, int highWaterMs) =>
    DateTime.fromMillisecondsSinceEpoch(
      math.max(now.millisecondsSinceEpoch, highWaterMs),
      isUtc: true,
    );
