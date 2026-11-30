import 'dart:async';

import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_paid_lease_v3.dart';
import 'package:cave_pos/features/products/products_screen.dart';
import 'package:cave_pos/features/sales/order_history_screen.dart';
import 'package:cave_pos/features/sales/pos_screen.dart';
import 'package:cave_pos/features/shared/premium_feature.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'actual named routes fence advanced tools and preserve operational data',
    () {
      // Each tool is its own Cave Cloud plan feature (registry product `pos`).
      for (final (name, feature) in [
        (Routes.analytics, 'ANALYTICS'),
        (Routes.profit, 'PROFIT_REPORTS'),
        (Routes.dailySummary, 'DAILY_SUMMARY'),
        (Routes.restock, 'RESTOCK'),
      ]) {
        final page = buildRoutePage(RouteSettings(name: name));
        expect(
          page,
          isA<PremiumFeature>().having(
            (widget) => widget.feature,
            'plan capability',
            feature,
          ),
        );
      }
      expect(
        buildRoutePage(const RouteSettings(name: Routes.products)),
        isA<ProductsScreen>(),
      );
      expect(
        buildRoutePage(const RouteSettings(name: Routes.pos)),
        isA<PosScreen>(),
      );
      expect(
        buildRoutePage(const RouteSettings(name: Routes.orderHistory)),
        isA<OrderHistoryScreen>(),
      );
      for (final name in [
        Routes.accounting,
        Routes.expenses,
        Routes.purchases,
      ]) {
        expect(
          buildRoutePage(RouteSettings(name: name)),
          isNot(isA<PremiumFeature>()),
        );
      }
    },
  );

  test(
    'standalone keeps advanced local tools but default customer lane needs activation',
    () async {
      final ordinary = ProviderContainer();
      addTearDown(ordinary.dispose);
      expect(
        ordinary.read(
          premiumFeatureAvailableProvider(cloudFullOfflineCapability),
        ),
        isTrue,
      );

      final cloudCustomer = ProviderContainer(
        overrides: [cloudCustomerLocalPlansProvider.overrideWithValue(true)],
      );
      addTearDown(cloudCustomer.dispose);
      expect(
        cloudCustomer.read(
          premiumFeatureAvailableProvider(cloudFullOfflineCapability),
        ),
        isFalse,
      );
      expect(
        await cloudCustomer.read(cloudOfflineToolsAvailableProvider.future),
        isFalse,
      );
      expect(
        cloudCustomer.read(premiumFeatureAvailableProvider('DESKTOP_SYNC')),
        isFalse,
      );
    },
  );

  testWidgets(
    'the Offline Pro view closes again when signed local access changes',
    (tester) async {
      final changes = StreamController<bool>();
      addTearDown(() => unawaited(changes.close()));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cloudCustomerLocalPlansProvider.overrideWithValue(true),
            cloudOfflineToolsAvailableProvider.overrideWith(
              (ref) => changes.stream,
            ),
          ],
          child: const MaterialApp(
            localizationsDelegates: [AppLocalizations.delegate],
            supportedLocales: [Locale('en'), Locale('ar')],
            home: Scaffold(
              body: PremiumFeature(
                feature: cloudFullOfflineCapability,
                child: Text('Fictional local analytics'),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Offline Pro feature'), findsOneWidget);
      changes.add(true);
      await tester.pumpAndSettle();
      expect(find.text('Fictional local analytics'), findsOneWidget);
      changes.add(false);
      await tester.pumpAndSettle();
      expect(find.text('Offline Pro feature'), findsOneWidget);
      expect(find.text('Fictional local analytics'), findsNothing);
    },
  );
}
