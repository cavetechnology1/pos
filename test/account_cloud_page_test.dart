// The Account & Cloud hub with every provider overridden (no database): each
// state the owner can be in shows the right plain-language card and steps.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/features/settings/widgets/account_cloud_page.dart';

LicensePayload _license() => LicensePayload(
  licenseId: 'l1',
  planId: 'p1',
  planName: 'Pro',
  tier: 'pro',
  limits: const {},
  expiresAt: DateTime(2027, 1, 31),
  issuedAt: DateTime(2026, 1, 31),
);

Widget _host({
  String? email,
  String? shopId,
  String? shopName,
  bool posSync = true,
  bool online = true,
  int pending = 0,
  LicensePayload? license,
  CloudSyncStatus status = const CloudSyncStatus(),
}) {
  return ProviderScope(
    overrides: [
      cloudSyncLinkedEmailProvider.overrideWith((_) async => email),
      cloudSyncLinkedShopIdProvider.overrideWith((_) async => shopId),
      cloudSyncLinkedShopNameProvider.overrideWith((_) async => shopName),
      cloudSyncPosSyncEnabledProvider.overrideWith((_) async => posSync),
      cloudSyncPendingCountProvider.overrideWith((_) async => pending),
      cloudSyncSyncStatusProvider.overrideWith((_) async => status),
      isOnlineProvider.overrideWith((_) => Stream.value(online)),
      posLicenseProvider.overrideWith((_) async => license),
    ],
    child: const MaterialApp(
      localizationsDelegates: [AppLocalizations.delegate],
      supportedLocales: supportedLocales,
      home: Scaffold(body: AccountCloudPage(autoExpand: false)),
    ),
  );
}

void main() {
  setUp(() => TestWidgetsFlutterBinding.ensureInitialized());

  testWidgets('signed out: offline mode, steps 2 and 3 locked, no Sync now', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    expect(find.text('Working offline'), findsOneWidget);
    expect(find.text('Not signed in'), findsOneWidget);
    expect(find.text('Sign in first'), findsNWidgets(2));
    expect(find.text('Sync now'), findsNothing);
  });

  testWidgets('signed in, no license, no shop', (tester) async {
    await tester.pumpWidget(_host(email: 'rita@example.com'));
    await tester.pumpAndSettle();

    expect(find.text('Signed in as rita@example.com'), findsOneWidget);
    expect(find.text('No active subscription'), findsOneWidget);
    expect(find.textContaining('Not connected'), findsOneWidget);
    expect(find.text('Sync now'), findsNothing);
  });

  testWidgets('fully connected and synced shows shop, plan and Sync now', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        email: 'rita@example.com',
        shopId: 's1',
        shopName: 'Rita Market',
        license: _license(),
        status: CloudSyncStatus(
          lastOrderPush: DateTime.now().subtract(const Duration(minutes: 5)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Everything is synced'), findsOneWidget);
    expect(find.textContaining('Rita Market'), findsWidgets);
    expect(find.textContaining('5 min ago'), findsOneWidget);
    expect(find.text('Pro - valid until 2027-01-31'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
  });

  testWidgets('offline with waiting changes reassures and hides Sync now', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        email: 'rita@example.com',
        shopId: 's1',
        shopName: 'Rita Market',
        license: _license(),
        online: false,
        pending: 4,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No internet connection'), findsOneWidget);
    expect(
      find.textContaining('Changes waiting: 4'),
      findsOneWidget,
    );
    expect(find.text('Sync now'), findsNothing);
  });

  testWidgets('online with waiting changes says how many are uploading', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        email: 'rita@example.com',
        shopId: 's1',
        shopName: 'Rita Market',
        license: _license(),
        pending: 3,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Waiting to upload: 3'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
  });

  testWidgets('a plan without POS sync is called out', (tester) async {
    await tester.pumpWidget(
      _host(
        email: 'rita@example.com',
        shopId: 's1',
        shopName: 'Rita Market',
        posSync: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your plan does not include POS sync'), findsOneWidget);
    expect(find.text('Sync now'), findsNothing);
  });
}
