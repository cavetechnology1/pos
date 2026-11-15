import 'package:cave_pos/core/services/pos_product_boundary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';

void main() {
  test('standalone paid gates never read cached legacy license state', () {
    if (PosProductBoundary.legacyShopsEnabled) return;
    final container = ProviderContainer(
      overrides: [
        licenseStatusProvider.overrideWith(
          (ref) => throw StateError('Legacy license accessed'),
        ),
      ],
    );
    addTearDown(container.dispose);
    for (final feature in [
      'LOYALTY',
      'DESKTOP_SYNC',
      'CUSTOMER_DISPLAY',
      'UNKNOWN',
    ]) {
      expect(container.read(premiumFeatureAvailableProvider(feature)), isFalse);
    }
    expect(container.read(premiumFeatureAvailableProvider('EXPORT')), isTrue);
  });
  Future<ProviderContainer> status(
    int version,
    List<String> features, {
    bool expired = false,
  }) async {
    final now = DateTime.utc(2026, 10, 13);
    final license = LicensePayload(
      licenseId: 'license',
      planId: 'plan',
      planName: 'Plan',
      tier: 'common',
      limits: const {},
      entitlementVersion: version,
      features: features,
      issuedAt: now.subtract(const Duration(days: 60)),
      expiresAt: now.add(Duration(days: expired ? -10 : 30)),
    );
    final result = evaluateLicense(license, ClockHealth.ok(now));
    final container = ProviderContainer(
      overrides: [
        licenseStatusProvider.overrideWith((ref) => Stream.value(result)),
      ],
    );
    addTearDown(container.dispose);
    await container.read(licenseStatusProvider.future);
    return container;
  }

  test(
    'new licenses need explicit cloud sync; legacy POS contracts retain sync',
    () async {
      final legacy = await status(1, ['POS']);
      final modern = await status(2, ['POS']);
      final explicit = await status(2, ['DESKTOP_SYNC']);
      expect(
        legacy.read(premiumFeatureAvailableProvider('DESKTOP_SYNC')),
        PosProductBoundary.legacyShopsEnabled,
      );
      expect(
        modern.read(premiumFeatureAvailableProvider('DESKTOP_SYNC')),
        isFalse,
      );
      expect(
        explicit.read(premiumFeatureAvailableProvider('DESKTOP_SYNC')),
        PosProductBoundary.legacyShopsEnabled,
      );
    },
  );
  test(
    'expiry stops premium loyalty and sync while local reporting and raw export remain available',
    () async {
      final active = await status(2, ['LOYALTY', 'DESKTOP_SYNC']);
      final expired = await status(2, [
        'LOYALTY',
        'DESKTOP_SYNC',
      ], expired: true);
      expect(
        active.read(premiumFeatureAvailableProvider('LOYALTY')),
        PosProductBoundary.legacyShopsEnabled,
      );
      expect(expired.read(premiumFeatureAvailableProvider('LOYALTY')), isFalse);
      expect(
        expired.read(premiumFeatureAvailableProvider('DESKTOP_SYNC')),
        isFalse,
      );
      for (final feature in [
        'ANALYTICS',
        'EXPORT',
        'MULTI_CURRENCY',
        'BRANDS',
      ]) {
        expect(expired.read(premiumFeatureAvailableProvider(feature)), isTrue);
      }
    },
  );
}
