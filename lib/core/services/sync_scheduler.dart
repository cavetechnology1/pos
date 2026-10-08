import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/connectivity_service.dart';

/// Makes cloud sync behave like an always-on app instead of something that
/// only happens when a cashier remembers to click "Retry"/"Full Sync" in
/// Settings. Two cadences:
///  - a cheap **push sweep** (every [pushInterval]) that just re-pushes
///    whatever's sitting `sync_status = 'pending'` locally - normally an
///    empty or tiny set, so this is cheap even run often.
///  - a pricier **pull sweep** (every [pullInterval]) that runs the same
///    full pull+push pass the manual "Full Sync" button already does
///    ([CloudSyncService.fullSync]).
/// Also listens for connectivity coming back and immediately runs a push
/// sweep instead of waiting for the next tick - this is the actual
/// "recovers on its own" behavior, not just periodic polling.
///
/// A shop that's never linked to the cloud (`isSyncEnabled() == false`)
/// sees zero behavior change: every tick bails out immediately after that
/// one cheap local check, so nothing here ever touches the network for an
/// offline-only shop.
class SyncScheduler {
  SyncScheduler(this._cloudSync);

  final CloudSyncService _cloudSync;

  static const pushInterval = Duration(seconds: 25);
  static const pullInterval = Duration(minutes: 4);

  Timer? _pushTimer;
  Timer? _pullTimer;
  StreamSubscription<bool>? _connectivitySub;
  bool _pushInFlight = false;
  bool _pullInFlight = false;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;

    // The sweeps skip while offline, so the connection check has to run
    // from launch - not only once some screen happens to watch it.
    ConnectivityService.instance.start();
    _pushTimer = Timer.periodic(pushInterval, (_) => runPushSweep());
    _pullTimer = Timer.periodic(pullInterval, (_) => runPullSweep());

    // Recover the moment the network comes back, rather than waiting up to
    // pushInterval for the next tick.
    _connectivitySub = ConnectivityService.instance.onStatusChanged.listen((
      online,
    ) {
      if (online) runPushSweep();
    });
  }

  void dispose() {
    _pushTimer?.cancel();
    _pullTimer?.cancel();
    _connectivitySub?.cancel();
    _started = false;
  }

  Future<void> runPushSweep() async {
    if (_pushInFlight) return;
    if (!ConnectivityService.instance.lastKnownOnline) return;
    if (!await _cloudSync.isSyncEnabled()) return;

    _pushInFlight = true;
    try {
      await _cloudSync.retryPendingOrders();
      await _cloudSync.retryPendingDuePayments();
      await _cloudSync.pushAllLocalProductEdits();
      await _cloudSync.pushAllLocalCustomerEdits();
      await _cloudSync.pushAllLocalCategoryEdits();
      await _cloudSync.pushAllLocalBrandEdits();
      await _cloudSync.pushAllLocalCurrencyEdits();
      await _cloudSync.pushAllLocalExpenseEdits();
      await _cloudSync.pushAllLocalPurchases();
    } catch (e) {
      debugPrint('[SyncScheduler] push sweep error: $e');
    } finally {
      _pushInFlight = false;
    }
  }

  Future<void> runPullSweep() async {
    if (_pullInFlight) return;
    if (!ConnectivityService.instance.lastKnownOnline) return;
    if (!await _cloudSync.isSyncEnabled()) return;

    _pullInFlight = true;
    try {
      await _cloudSync.fullSync();
    } catch (e) {
      debugPrint('[SyncScheduler] pull sweep error: $e');
    } finally {
      _pullInFlight = false;
    }
  }
}
