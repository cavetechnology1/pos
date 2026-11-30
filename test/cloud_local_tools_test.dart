import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/cloud/plan_record.dart';
import 'package:cave_pos/core/cloud/pos_cloud_providers.dart';
import 'package:cave_pos/core/cloud/pos_online.dart';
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
    'without online plans every local tool stays free; with them the plan decides',
    () async {
      final c = ProviderContainer(
        overrides: [
          // A store on the Free plan (no paid record).
          posPlanAccessProvider.overrideWithValue(PlanAccess.free),
        ],
      );
      addTearDown(c.dispose);
      for (final feature in PosOnline.planFeatures.difference({
        'CUSTOMER_DISPLAY',
      })) {
        expect(
          c.read(premiumFeatureAvailableProvider(feature)),
          !PosOnline.enabled,
          reason: feature,
        );
      }
      expect(c.read(premiumFeatureAvailableProvider('DESKTOP_SYNC')), isFalse);
    },
  );

  testWidgets(
    'a paid tool on the Free plan explains the plan, never the old license',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [posPlanAccessProvider.overrideWithValue(PlanAccess.free)],
          child: const MaterialApp(
            localizationsDelegates: [AppLocalizations.delegate],
            supportedLocales: [Locale('en'), Locale('ar')],
            home: Scaffold(
              body: PremiumFeature(
                feature: 'PROFIT_REPORTS',
                child: Text('Fictional local profit'),
              ),
            ),
          ),
        ),
      );
      if (PosOnline.enabled) {
        expect(find.text('Part of Cave POS Pro'), findsOneWidget);
        expect(find.text('Fictional local profit'), findsNothing);
      } else {
        expect(find.text('Fictional local profit'), findsOneWidget);
      }
      expect(find.textContaining('Offline Pro license'), findsNothing);
    },
  );
}
