import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';

/// Opportunistic, silent upkeep for a computer linked to a shop: confirms
/// the date against the server and refreshes the shop's license (a plan
/// bought or renewed on mobile or web shows up here) - only when the
/// internet happens to be there. Being offline is normal and never an
/// error, and a computer with no linked shop (free tier) is never contacted.
class LicenseMaintenance {
  LicenseMaintenance({TrustedClock? clock, CloudSyncService? cloud})
    : _clock = clock ?? TrustedClock.instance,
      _cloud = cloud ?? CloudSyncService();

  static const interval = Duration(hours: 6);

  final TrustedClock _clock;
  final CloudSyncService _cloud;
  Timer? _timer;
  bool _running = false;

  void start() {
    if (_timer != null) return;
    Timer(const Duration(seconds: 20), () => unawaited(run()));
    _timer = Timer.periodic(interval, (_) => unawaited(run()));
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Returns true if the license was refreshed from the server.
  Future<bool> run() async {
    if (_running) return false;
    _running = true;
    try {
      final email = await _cloud.getLinkedEmail();
      if (email == null || email.isEmpty) return false;
      await _cloud.refreshRegistration();
      if (await _cloud.getLinkedShopId() == null) return false;
      final reachable = await _clock.verifyOnline();
      if (!reachable) return false;
      return await _cloud.refreshShopLicense();
    } catch (e) {
      debugPrint('[LicenseMaintenance] $e');
      return false;
    } finally {
      _running = false;
    }
  }
}
