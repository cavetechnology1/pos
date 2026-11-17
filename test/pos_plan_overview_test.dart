import 'package:cave_pos/features/settings/widgets/cloud_commercial_status_card.dart';
import 'package:cave_pos/features/settings/widgets/cloud_accounts_connection_card.dart';
import 'package:cave_pos/features/settings/widgets/cloud_plan_journey_card.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/services/pos_plan_overview.dart';
import 'package:cave_pos/features/settings/widgets/pos_services_page.dart';

class _Source implements PosPlanOverviewSource {
  _Source(this.loader);
  final Future<PosPlanOverview> Function() loader;
  @override
  Future<PosPlanOverview> loadOverview() => loader();
}

const plan = PosPlanDisplay(
  id: 'fixture',
  nameEn: 'Synthetic plan',
  nameAr: 'خطة تجريبية',
  descriptionEn: 'Test catalog only',
  descriptionAr: 'كتالوج تجريبي فقط',
);
Widget app({
  PosPlanOverviewSource? source,
  String locale = 'en',
  DateTime Function()? now,
}) => MaterialApp(
  locale: Locale(locale),
  supportedLocales: supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: PosServicesPage(source: source, now: now)),
);
void main() {
  testWidgets(
    'standalone services show unconfigured Cloud without enrollment',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text('Cave Cloud'), findsOneWidget);
      expect(
        find.text('Cloud connection is not configured yet.'),
        findsOneWidget,
      );
      expect(find.text('Refresh Cloud status'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test('overview validates matching activation and expired means offline', () {
    final now = DateTime.now();
    final expired = PosPlanOverview(
      catalog: [plan],
      activePlanId: plan.id,
      expiresAt: now,
    );
    expired.validate();
    expect(expired.activeAt(now), isNull);
    expect(
      () =>
          PosPlanOverview(
            catalog: [plan],
            activePlanId: 'foreign',
            expiresAt: now,
          ).validate(),
      throwsStateError,
    );
    expect(
      () => PosPlanOverview(catalog: [plan, plan]).validate(),
      throwsStateError,
    );
  });
  testWidgets('activation expires on screen and loading times out', (
    tester,
  ) async {
    var time = DateTime(2026, 1, 1);
    final source = _Source(
      () async => PosPlanOverview(
        catalog: [plan],
        activePlanId: plan.id,
        expiresAt: time.add(const Duration(seconds: 2)),
      ),
    );
    await tester.pumpWidget(app(source: source, now: () => time));
    await tester.pumpAndSettle();
    expect(find.textContaining('Active plan:'), findsOneWidget);
    time = time.add(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.textContaining('Active plan:'), findsNothing);
    expect(find.textContaining('No current online activation'), findsOneWidget);
    await tester.pumpWidget(
      app(source: _Source(() => Completer<PosPlanOverview>().future)),
    );
    await tester.pump(const Duration(seconds: 16));
    await tester.pump();
    expect(find.textContaining('could not be checked'), findsOneWidget);
  });
  testWidgets(
    'default preserves unavailable services plus Cloud card without activation controls',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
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
        find.text('Free offline • No Cave account required'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Online plans will be available after a secure Cave Accounts connection is configured.',
        ),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.text('Check activation'), findsNothing);
    },
  );
  testWidgets('loading then active and failed refresh clears stale status', (
    tester,
  ) async {
    final pending = Completer<PosPlanOverview>();
    int calls = 0;
    final source = _Source(() {
      calls++;
      return calls == 1
          ? pending.future
          : Future.error(StateError('synthetic'));
    });
    await tester.pumpWidget(app(source: source));
    await tester.pump();
    expect(find.text('Checking activation…'), findsOneWidget);
    pending.complete(
      PosPlanOverview(
        catalog: [plan],
        activePlanId: plan.id,
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Active plan:'), findsOneWidget);
    await tester.ensureVisible(find.text('Check activation'));
    await tester.tap(find.text('Check activation'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Active plan:'), findsNothing);
    expect(find.textContaining('could not be checked'), findsOneWidget);
    expect(calls, 2);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('empty and mismatched trusted source are honest', (tester) async {
    await tester.pumpWidget(
      app(source: _Source(() async => PosPlanOverview(catalog: []))),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('No online plans'), findsOneWidget);
    await tester.pumpWidget(
      app(
        source: _Source(
          () async => PosPlanOverview(
            catalog: [plan],
            activePlanId: 'foreign',
            expiresAt: DateTime.now().add(const Duration(hours: 1)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('could not be checked'), findsOneWidget);
  });
  testWidgets('narrow Arabic is RTL and does not overflow', (tester) async {
    tester.view.physicalSize = const Size(340, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      app(
        locale: 'ar',
        source: _Source(() async => PosPlanOverview(catalog: [plan])),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      Directionality.of(tester.element(find.byType(PosServicesPage))),
      TextDirection.rtl,
    );
    expect(find.text('التحقق من التفعيل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('changed source and disposed widget ignore stale completions', (
    tester,
  ) async {
    final old = Completer<PosPlanOverview>();
    await tester.pumpWidget(app(source: _Source(() => old.future)));
    await tester.pump();
    await tester.pumpWidget(
      app(source: _Source(() async => PosPlanOverview(catalog: []))),
    );
    await tester.pumpAndSettle();
    old.complete(PosPlanOverview(catalog: [plan]));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic plan'), findsNothing);
    final abandoned = Completer<PosPlanOverview>();
    await tester.pumpWidget(app(source: _Source(() => abandoned.future)));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    abandoned.complete(PosPlanOverview(catalog: [plan]));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'stale observation and observation beyond plan expiry are unavailable',
    (tester) async {
      final now = DateTime(2026, 1, 1);
      for (final valid in [now, now.add(const Duration(seconds: 30))]) {
        await tester.pumpWidget(
          app(
            now: () => now,
            source: _Source(
              () async => PosPlanOverview(
                catalog: [plan],
                activePlanId: plan.id,
                expiresAt: now.add(const Duration(seconds: 10)),
                validUntil: valid,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Activation could not be checked'),
          findsOneWidget,
        );
        expect(find.textContaining('Active plan:'), findsNothing);
      }
    },
  );
  testWidgets(
    'observation expires earlier than subscription and becomes unavailable',
    (tester) async {
      var now = DateTime(2026, 1, 1);
      final start = now;
      await tester.pumpWidget(
        app(
          now: () => now,
          source: _Source(
            () async => PosPlanOverview(
              catalog: [plan],
              activePlanId: plan.id,
              expiresAt: start.add(const Duration(hours: 1)),
              validUntil: start.add(const Duration(seconds: 5)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Active plan:'), findsOneWidget);
      now = start.add(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 6));
      expect(
        find.textContaining('Activation could not be checked'),
        findsOneWidget,
      );
      expect(find.textContaining('Active plan:'), findsNothing);
    },
  );
}
