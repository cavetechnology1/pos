import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';

/// Opportunistic, silent upkeep for shops that own a subscription: confirms
/// the date against the server and renews an expiring license - but only
/// when the internet happens to be there. Being offline is normal and never
/// an error, and a shop with no license (free tier) is never contacted.
class LicenseMaintenance {
  LicenseMaintenance({
    LicenseService? license,
    TrustedClock? clock,
    CloudSyncService? cloud,
  }) : _license = license ?? LicenseService(),
       _clock = clock ?? TrustedClock.instance,
       _cloud = cloud ?? CloudSyncService();

  static const interval = Duration(hours: 6);

  final LicenseService _license;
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

  /// Returns true if a renewed license was cached.
  Future<bool> run() async {
    if (_running) return false;
    _running = true;
    try {
      final status = await _license.status();
      if (status.license == null && !status.clock.rollbackDetected) {
        return false;
      }

      final reachable = await _clock.verifyOnline();
      if (!reachable) return false;

      final fresh = await _license.status();
      final wantsRenewal = fresh.needsAttention;
      if (!wantsRenewal) return false;

      final email = await _cloud.getLinkedEmail();
      if (email == null || email.isEmpty) return false;

      final result = await _cloud.fetchPosLicenseToken();
      if (result.hasLicense && result.token != null) {
        return _license.cacheToken(result.token!);
      }
      return false;
    } catch (e) {
      debugPrint('[LicenseMaintenance] $e');
      return false;
    } finally {
      _running = false;
    }
  }
}
