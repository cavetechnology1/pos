import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';

void main() {
  final fixture =
      jsonDecode(File('test/fixtures/registration.json').readAsStringSync())
          as Map<String, dynamic>;
  final service = LicenseService(
    verificationKey: fixture['publicKey'] as String,
  );
  final installation = fixture['installationId'] as String;
  test(
    'permanent registration verifies offline and belongs to this installation',
    () {
      expect(
        service.verifyRegistration(
          fixture['token'],
          installation,
        )?['accountId'],
        'owner',
      );
      expect(
        service.verifyRegistration(fixture['token'], 'other-installation'),
        isNull,
      );
      expect(service.verifyAndParse(fixture['token']), isNull);
    },
  );
  test('tampering, wrong purpose, audience and expiry fail closed', () {
    for (final key in ['wrongAudience', 'wrongPurpose', 'expiring']) {
      expect(service.verifyRegistration(fixture[key], installation), isNull);
    }
    expect(
      service.verifyRegistration('${fixture['token']}x', installation),
      isNull,
    );
  });
  test('paid expiry keeps the registered baseline and existing records', () {
    final status = evaluateLicense(
      LicensePayload(
        licenseId: 'l',
        planId: 'p',
        planName: 'Growth',
        tier: 'common',
        limits: const {'products': 5000},
        expiresAt: DateTime.utc(2020),
        issuedAt: DateTime.utc(2019),
      ),
      ClockHealth.ok(DateTime.utc(2026)),
    );
    final limits = effectiveLocalLimits(status, registered: true);
    expect(limits['products'], 0);
    expect(limitAllowsCreation(limits['products'], 499), isTrue);
    expect(limitAllowsCreation(limits['products'], 500), isTrue);
    expect(limitAllowsCreation(limits['products'], 2000), isTrue);
  });
  test(
    'Guest has caps while registration unlocks unlimited local customers and cashiers',
    () {
      final status = evaluateLicense(null, ClockHealth.ok(DateTime.utc(2026)));
      expect(effectiveLocalLimits(status, registered: false)['customers'], 100);
      expect(effectiveLocalLimits(status, registered: true)['customers'], 0);
      expect(effectiveLocalLimits(status, registered: false)['cashiers'], 1);
      expect(effectiveLocalLimits(status, registered: true)['cashiers'], 0);
    },
  );
}
