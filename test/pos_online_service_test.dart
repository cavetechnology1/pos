import 'package:cave_pos/features/settings/widgets/cloud_commercial_status_card.dart';
import 'package:cave_pos/features/settings/widgets/cloud_accounts_connection_card.dart';
import 'package:cave_pos/features/settings/widgets/cloud_plan_journey_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cave_pos/core/services/pos_online_service.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/features/settings/widgets/pos_services_page.dart';
import 'package:cave_pos/features/settings/settings_screen.dart';

void main() {
  test(
    'unprovisioned POS cannot enable online capabilities or call HTTP',
    () async {
      var requests = 0;
      await http.runWithClient(
        () async {
          final status = await const UnavailablePosOnlineService().status();
          expect(status.productId, 'cave-pos');
          expect(status.planId, 'free_offline');
          expect(status.requiresAccount, isFalse);
          expect(status.requiresShop, isFalse);
          expect(status.accountsAvailable, isFalse);
          expect(status.plansAvailable, isFalse);
        },
        () => MockClient((_) async {
          requests++;
          return http.Response('{}', 200);
        }),
      );
      expect(requests, 0);
      expect(
        resolveSettingsPage(SettingsPages.posServices).page,
        SettingsPages.posServices,
      );
    },
  );

  for (final language in ['en', 'ar']) {
    testWidgets(
      'POS availability page is readable at narrow width ($language)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            supportedLocales: supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const Scaffold(body: PosServicesPage()),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(CloudCommercialStatusCard), findsOneWidget);
        expect(find.byType(CloudAccountsConnectionCard), findsOneWidget);
        expect(find.byType(CloudPlanJourneyCard), findsOneWidget);
        expect(
          tester
              .widget<CloudAccountsConnectionCard>(
                find.byType(CloudAccountsConnectionCard),
              )
              .access,
          isNull,
        );
        expect(
          tester
              .widget<CloudPlanJourneyCard>(find.byType(CloudPlanJourneyCard))
              .journey,
          isNull,
        );
        expect(find.byKey(const Key('cloud-account-action')), findsNothing);
        expect(find.byType(OutlinedButton), findsNothing);
        expect(
          find.text(
            language == 'ar'
                ? 'مجاني دون اتصال • لا يتطلب حساب كهف'
                : 'Free offline • No Cave account required',
          ),
          findsOneWidget,
        );
        final t = AppLocalizations.of(
          tester.element(find.byType(PosServicesPage)),
        );
        expect(find.text(t.tr('posOfflineTitle')), findsOneWidget);
        expect(find.text(t.tr('posOfflineBody')), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.byType(PosServicesPage))),
          language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(find.byType(ElevatedButton), findsNothing);
        expect(find.byType(TextField), findsNothing);
      },
    );
  }
}
