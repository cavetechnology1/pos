// Settings > Subscription with providers overridden (no database/network):
// signed out asks to sign in; signed in shows the POS license, the online
// store section, and one payment history covering both.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/features/settings/widgets/subscription_page.dart';

Widget _host({String? email, String? shopId, List<AccountPayment>? payments}) {
  return ProviderScope(
    overrides: [
      cloudSyncLinkedEmailProvider.overrideWith((_) async => email),
      cloudSyncLinkedShopIdProvider.overrideWith((_) async => shopId),
      cloudSyncLinkedShopNameProvider.overrideWith((_) async => 'Rita Market'),
      accountPaymentsProvider.overrideWith((_) async => payments ?? const []),
    ],
    child: const MaterialApp(
      localizationsDelegates: [AppLocalizations.delegate],
      supportedLocales: supportedLocales,
      home: Scaffold(body: SubscriptionPage(showLicense: false)),
    ),
  );
}

void main() {
  testWidgets('signed out asks to sign in and shows nothing to buy', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    expect(find.text('Sign in first'), findsOneWidget);
    expect(find.text('Payment history'), findsNothing);
  });

  testWidgets('signed in without a shop: license + store prompt to connect + history', (
    tester,
  ) async {
    await tester.pumpWidget(_host(email: 'rita@example.com'));
    await tester.pumpAndSettle();

    expect(find.text('POS license'), findsWidgets);
    expect(find.text('Online store'), findsWidgets);
    expect(find.text('Connect shop'), findsOneWidget);
    expect(find.text('No payments yet.'), findsOneWidget);
  });

  testWidgets('payment history lists POS license and store payments together, formatted', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    await tester.pumpWidget(
      _host(
        email: 'rita@example.com',
        payments: [
          AccountPayment(
            id: 'a',
            forPosLicense: true,
            amount: 15,
            currency: 'USD',
            status: 'paid',
            method: 'whish',
            description: 'Pro monthly',
            createdAt: DateTime(2026, 9, 1, 10, 30),
          ),
          AccountPayment(
            id: 'b',
            forPosLicense: false,
            amount: 900000,
            currency: 'LBP',
            status: 'pending',
            method: 'whish',
            createdAt: DateTime(2026, 8, 1, 9, 0),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pro monthly'), findsOneWidget);
    expect(find.text(r'$15.00'), findsOneWidget);
    expect(find.text('900,000 ل.ل'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
  });
}
