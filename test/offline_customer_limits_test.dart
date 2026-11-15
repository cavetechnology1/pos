import 'package:cave_pos/core/accounts/identity_build_policy.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';
import 'package:flutter_test/flutter_test.dart';

class _CachedLicense extends LicenseService {
  _CachedLicense(this.cached);
  final LicenseStatus cached;
  int reads = 0;
  @override
  Future<LicenseStatus> status() async {
    reads++;
    return cached;
  }

  @override
  Future<bool> isRegistered() async {
    reads++;
    return true;
  }
}

void main() {
  final now = DateTime.utc(2026, 11, 15);
  for (final expired in [false, true]) {
    for (final cashiers in [null, 0, -1, 100]) {
      final payload = LicensePayload(
        licenseId: 'synthetic-legacy',
        planId: 'synthetic',
        planName: 'Fake',
        tier: 'paid',
        limits: {'cashiers': cashiers},
        features: ['DESKTOP_SYNC', 'CUSTOMER_DISPLAY'],
        issuedAt: now.subtract(const Duration(days: 60)),
        expiresAt: now.add(Duration(days: expired ? -30 : 30)),
      );
      final status = evaluateLicense(payload, ClockHealth.ok(now));
      test(
        'cached legacy expiry=$expired allowance=$cashiers obeys build lane',
        () async {
          final service = _CachedLicense(status);
          final actual = await service.localLimits();
          if (IdentityBuildPolicy.standaloneOfflineCustomer) {
            expect(actual, LicenseService.freeTierLimits);
            expect(
              service.reads,
              0,
              reason: 'Do not read or reinterpret cached grants',
            );
            expect(
              effectiveLocalLimits(status, registered: true),
              LicenseService.freeTierLimits,
            );
            expect(
              effectiveLocalLimits(status, registered: false),
              LicenseService.freeTierLimits,
            );
            expect(() => actual['cashiers'] = 999, throwsUnsupportedError);
          } else {
            expect(actual, effectiveLocalLimits(status, registered: true));
            expect(
              service.reads,
              2,
              reason: 'Legacy semantics remain unchanged',
            );
          }
        },
      );
    }
  }
}
