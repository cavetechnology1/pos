import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:cave_pos/core/cloud/plan_record.dart';
import 'package:cave_pos/core/cloud/pos_backend_client.dart';
import 'package:cave_pos/core/cloud/pos_cloud_api.dart';
import 'package:cave_pos/core/services/cloud_paid_authority.dart'
    show CloudEmployeeAllowance;
import 'package:cave_pos/core/services/preferences_service.dart';

/// Where the till keeps its store link and signed plan record (the app's
/// settings table). Nothing secret: the record is signed and bound to the
/// store, so a copied or restored database can never raise a plan.
abstract interface class PlanStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class PreferencesPlanStorage implements PlanStorage {
  PreferencesPlanStorage(this.prefs);
  final PreferencesService prefs;
  @override
  Future<String?> read(String key) async {
    final v = await prefs.getString(key);
    return v == null || v.isEmpty ? null : v;
  }

  @override
  Future<void> write(String key, String value) => prefs.setString(key, value);
}

class MemoryPlanStorage implements PlanStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async {
    final v = values[key];
    return v == null || v.isEmpty ? null : v;
  }

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

/// The store this till is linked to and its plan. Listeners are told when the
/// link, the record or the access changes (including when an offline window
/// ends while the app is open).
class PosPlanService extends ChangeNotifier implements CloudEmployeeAllowance {
  PosPlanService({
    required this.storage,
    required Future<PlanRecordVerifier> verifier,
    DateTime Function()? clock,
  }) : _verifier = verifier,
       _clock = clock ?? (() => DateTime.now().toUtc());

  static const _kStoreId = 'pos_cloud_store_id';
  static const _kStoreName = 'pos_cloud_store_name';
  static const _kToken = 'pos_cloud_plan_token';
  static const _kSeen = 'pos_cloud_plan_seen_ms';
  static const _kCheckedIn = 'pos_cloud_checked_in_ms';

  final PlanStorage storage;
  final Future<PlanRecordVerifier> _verifier;
  final DateTime Function() _clock;

  String? _storeId, _storeName;
  PlanRecord? _record;
  int _seen = 0;
  DateTime? _checkedIn;
  bool _loaded = false;
  Timer? _timer;
  PlanAccess _access = PlanAccess.free;

  String? get storeId => _storeId;
  String? get storeName => _storeName;
  PlanRecord? get record => _record;
  DateTime? get lastCheckIn => _checkedIn;
  bool get loaded => _loaded;
  bool get linked => _storeId != null;

  /// Access as of the last evaluation (kept current by a timer).
  PlanAccess get access => _access;

  /// Access evaluated right now: for decisions at the moment of an action.
  PlanAccess accessNow() => PlanAccess.of(_record, _now());

  DateTime _now() => planClock(_clock(), _seen);

  Future<void> load() async {
    _storeId = await storage.read(_kStoreId);
    _storeName = await storage.read(_kStoreName);
    _seen = int.tryParse(await storage.read(_kSeen) ?? '') ?? 0;
    final checked = int.tryParse(await storage.read(_kCheckedIn) ?? '');
    _checkedIn =
        checked == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(checked, isUtc: true);
    _record = null;
    final token = await storage.read(_kToken);
    if (_storeId != null && token != null) {
      try {
        _record = await (await _verifier).verify(
          token,
          storeId: _storeId!,
          now: _now(),
        );
      } on PlanRecordException {
        _record = null; // edited, foreign or from an unknown key: Free
      }
    }
    _loaded = true;
    await _remember();
    _evaluate();
  }

  /// Link this till to a store (after the owner signed in and chose or created it).
  Future<void> link(PosStore store) async {
    if (_storeId != store.storeId) {
      await storage.write(_kToken, '');
      _record = null;
    }
    _storeId = store.storeId;
    _storeName = store.name;
    await storage.write(_kStoreId, store.storeId);
    await storage.write(_kStoreName, store.name);
    _evaluate();
  }

  /// Forget the store and its plan; the till goes back to Free. Sales, stock
  /// and every other local record stay as they are.
  Future<void> unlink() async {
    _storeId = null;
    _storeName = null;
    _record = null;
    _checkedIn = null;
    for (final k in [_kStoreId, _kStoreName, _kToken, _kCheckedIn]) {
      await storage.write(k, '');
    }
    _evaluate();
  }

  /// Ask Cave Cloud (through the POS backend) for the newest signed record.
  /// Returns false when the answer was the last record the backend kept
  /// because Cloud could not be reached.
  Future<bool> checkIn(PosCloudApi api) async {
    final id = _storeId;
    if (id == null) throw const PosBackendException('not_linked');
    final answer = await api.plan(id);
    final token = answer.token;
    if (token == null) {
      // Signing is not switched on in Cloud yet: no paid record exists.
      throw const PosBackendException('plan_unavailable');
    }
    final verifier = await _verifier;
    final PlanRecord next;
    try {
      next = await verifier.verify(token, storeId: id, now: _now());
    } on PlanRecordException catch (e) {
      throw PosBackendException('plan_${e.code}');
    }
    if (_storeId != id) return false; // unlinked meanwhile
    final current = _record;
    final newer =
        current == null ||
        next.generation > current.generation ||
        (next.generation == current.generation &&
            !next.issuedAt.isBefore(current.issuedAt));
    if (newer) {
      _record = next;
      await storage.write(_kToken, token);
    }
    _seen = math.max(_seen, next.issuedAt.millisecondsSinceEpoch);
    if (!answer.stale) {
      _checkedIn = _clock();
      await storage.write(_kCheckedIn, '${_checkedIn!.millisecondsSinceEpoch}');
    }
    await _remember();
    _evaluate();
    return !answer.stale;
  }

  Future<void> _remember() async {
    _seen = math.max(_seen, _clock().millisecondsSinceEpoch);
    await storage.write(_kSeen, '$_seen');
  }

  void _evaluate() {
    _timer?.cancel();
    final next = PlanAccess.of(_record, _now());
    final changed =
        next.state != _access.state ||
        !identical(next.record, _access.record) ||
        next.until != _access.until;
    _access = next;
    final until = next.until;
    if (next.paid && until != null) {
      final wait = until.difference(_now());
      // Re-evaluate when the window ends (capped so long waits stay accurate).
      _timer = Timer(
        wait > const Duration(hours: 6)
            ? const Duration(hours: 6)
            : wait + const Duration(seconds: 1),
        _evaluate,
      );
    }
    if (changed) notifyListeners();
  }

  bool hasFeature(String feature) => accessNow().hasFeature(feature);

  /// Local employees besides the main owner (LicenseService's `cashiers`).
  @override
  Future<bool> allowsEmployeeAddition(int currentActiveEmployees) async {
    final staff = accessNow().staff;
    return staff == null || currentActiveEmployees < staff - 1;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
