// Settings > Subscription with providers overridden (no database/network):
// the shop's one plan. Signed out asks to sign in; no shop points to
// Shop; offline shows what the saved license allows plus "needs
// internet"; online lists the shop's payments.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';
import 'package:cave_pos/features/settings/widgets/subscription_page.dart';

LicenseStatus _status(LicensePayload? license) => evaluateLicense(
  license,
  ClockHealth(
    effectiveNow: DateTime(2026, 9, 24),
    rollbackDetected: false,
    tampered: false,
    rollbackRuntime: Duration.zero,
  ),
);

final _license = LicensePayload(
  licenseId: 'sub1',
  shopId: 'shop1',
  planId: 'p1',
  planName: 'POS Pro',
  tier: 'epic',
  limits: const {'products': 5000, 'customers': null},
  features: const ['DESKTOP_POS', 'DESKTOP_SYNC'],
  expiresAt: DateTime(2027, 1, 1),
  issuedAt: DateTime(2026, 9, 1),
);

Widget _host({
  String? email,
  String? shopId,
  bool online = true,
  LicensePayload? license,
  List<ShopPayment> payments = const [],
}) {
  return ProviderScope(
    overrides: [
      cloudSyncLinkedEmailProvider.overrideWith((_) async => email),
      cloudSyncLinkedShopIdProvider.overrideWith((_) async => shopId),
      isOnlineProvider.overrideWith((_) => Stream.value(online)),
      licenseStatusProvider.overrideWith((_) => Stream.value(_status(license))),
      shopPaymentsProvider.overrideWith((_) async => payments),
    ],
    child: const MaterialApp(
      localizationsDelegates: [AppLocalizations.delegate],
      supportedLocales: supportedLocales,
      home: Scaffold(body: SubscriptionPage()),
    ),
  );
}

void main() {
  testWidgets('signed out: free tier summary and a sign-in prompt', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    expect(find.textContaining('Free'), findsWidgets);
    expect(find.text('Sign in first'), findsOneWidget);
    expect(find.text('Payment history'), findsNothing);
  });

  testWidgets('signed in without a shop points to the Shop page', (tester) async {
    await tester.pumpWidget(_host(email: 'rita@example.com'));
    await tester.pumpAndSettle();

    expect(find.text('Open shop settings'), findsOneWidget);
  });

  testWidgets('offline: the saved license still shows what is allowed', (tester) async {
    await tester.pumpWidget(
      _host(
        email: 'rita@example.com',
        shopId: 'shop1',
        online: false,
        license: _license,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('POS Pro'), findsOneWidget);
    expect(find.textContaining('5000'), findsOneWidget);
    expect(find.textContaining('Unlimited'), findsOneWidget);
    expect(find.text('Connect to the internet to see this.'), findsOneWidget);
  });

  testWidgets('online: the shop payment history is listed, formatted', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1600));
    await tester.pumpWidget(
      _host(
        email: 'rita@example.com',
        shopId: 'shop1',
        license: _license,
        payments: [
          ShopPayment(
            id: 'a',
            amount: 29.99,
            currency: 'USD',
            status: 'paid',
            method: 'whish',
            description: 'POS Pro',
            createdAt: DateTime(2026, 9, 1, 10, 30),
          ),
          ShopPayment(
            id: 'b',
            amount: 900000,
            currency: 'LBP',
            status: 'pending',
            method: 'cash',
            createdAt: DateTime(2026, 8, 1),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Payment history'), findsOneWidget);
    expect(find.text(r'$29.99'), findsOneWidget);
    expect(find.text('900,000 ل.ل'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
  });
}
