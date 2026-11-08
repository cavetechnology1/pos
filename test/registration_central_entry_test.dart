import 'dart:async';
import 'dart:io';

import 'package:cave_pos/app/desktop_workspace.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/features/dashboard/dashboard_screen.dart';
import 'package:cave_pos/features/settings/settings_screen.dart';
import 'package:cave_pos/features/settings/widgets/account_tab.dart';
import 'package:cave_pos/features/settings/widgets/central_browser_sign_in.dart';
import 'package:cave_pos/features/shared/registration_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

class _NoNetwork extends HttpOverrides {
  int attempts = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    attempts++;
    throw StateError('Real provider/network access is forbidden in this test');
  }
}

class _Cloud extends CloudSyncService {
  int starts = 0, cancels = 0;
  final pending = <Completer<({bool success, String? error})>>[];
  @override
  Future<String?> getLinkedEmail() async => null;
  @override
  Future<String?> getLinkedShopId() async => null;
  @override
  Future<String?> getLinkedShopName() async => null;
  @override
  Stream<String> get accountProfileInvalidations => const Stream.empty();
  @override
  Future<({bool success, String? error})> signInWithAccounts({
    String language = 'en',
  }) {
    starts++;
    final attempt = Completer<({bool success, String? error})>();
    pending.add(attempt);
    return attempt.future;
  }

  @override
  Future<void> cancelAccountsSignIn() async {
    cancels++;
  }

  void finishLatest() =>
      pending.last.complete((success: false, error: 'synthetic_cancelled'));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Finder _accountPrimary() => find.descendant(
  of: find.byType(AccountTab),
  matching: find.byType(FilledButton),
);
Finder _registrationButtons() => find.descendant(
  of: find.descendant(
    of: find.byType(AccountTab),
    matching: find.byType(RegistrationCard),
  ),
  matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late _Cloud cloud;
  late _NoNetwork network;
  HttpOverrides? priorNetwork;

  setUp(() async {
    root = await Directory.systemTemp.createTemp(
      'synthetic_registration_navigation_',
    );
    PathProviderPlatform.instance = _Paths(root.path);
    await AppDatabase.instance.init();
    await PreferencesService().ensureTable();
    PackageInfo.setMockInitialValues(
      appName: 'Synthetic POS',
      packageName: 'synthetic',
      version: '1',
      buildNumber: '1',
      buildSignature: '',
    );
    cloud = _Cloud();
    priorNetwork = HttpOverrides.current;
    network = _NoNetwork();
    HttpOverrides.global = network;
  });
  tearDown(() async {
    HttpOverrides.global = priorNetwork;
    await AppDatabase.instance.close();
    await root.delete(recursive: true);
  });

  Future<void> host(
    WidgetTester tester,
    Locale locale, {
    required bool workspace,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1400, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cloudSyncServiceProvider.overrideWithValue(cloud),
          currentUserProvider.overrideWith(
            (_) => const UserSession(
              id: 1,
              username: 'synthetic',
              displayName: 'Synthetic',
              role: 'owner',
            ),
          ),
          localCapacityProvider.overrideWith((_) async => {'products': 100}),
          isOnlineProvider.overrideWith((_) => Stream.value(true)),
          shopNotificationsProvider.overrideWith((_) => Stream.value(const [])),
          localStorageHealthProvider.overrideWith((_) => Stream.value(null)),
          licenseStatusProvider.overrideWith((_) => const Stream.empty()),
          silentUpdateCheckProvider.overrideWith((_) async => null),
          cloudSyncEnabledProvider.overrideWith((_) async => false),
          cloudSyncPendingCountProvider.overrideWith((_) async => 0),
          clockVerificationProvider.overrideWith((_) => Stream.value(false)),
          shopProfileProvider.overrideWith(
            (_) async =>
                const ShopProfile(name: 'Synthetic Shop', baseCurrency: 'USD'),
          ),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: supportedLocales,
          onGenerateRoute:
              (settings) => MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => buildRoutePage(settings),
              ),
          home:
              workspace
                  ? const DesktopWorkspace(
                    initialSettings: RouteSettings(name: Routes.dashboard),
                  )
                  : const DashboardScreen(),
        ),
      ),
    );
    await _settle(tester);
  }

  Future<void> enterAccount(WidgetTester tester) async {
    final dashboardCard = find.descendant(
      of: find.byType(DashboardScreen),
      matching: find.byType(RegistrationCard),
    );
    final primary = find.descendant(
      of: dashboardCard,
      matching: find.byType(FilledButton),
    );
    expect(primary, findsOneWidget);
    if (CloudSyncService.useCentralAccounts) {
      await tester.tap(primary);
    } else {
      // Legacy mode is preserved; do not launch its external registration URL.
      await tester.tap(
        find.descendant(
          of: dashboardCard,
          matching: find.byType(OutlinedButton),
        ),
      );
    }
    await _settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(AccountTab), findsOneWidget);
  }

  for (final locale in [const Locale('en'), const Locale('ar')]) {
    testWidgets(
      'real workspace Account has one usable handoff, repeat/cancel/back: $locale',
      (tester) async {
        await host(tester, locale, workspace: true);
        await enterAccount(tester);
        if (!CloudSyncService.useCentralAccounts) {
          expect(_registrationButtons(), findsNWidgets(2));
        } else {
          expect(_registrationButtons(), findsNothing);
          expect(_accountPrimary(), findsOneWidget);
          final accountState = tester.state(find.byType(AccountTab));
          // Both taps reach the real entry, not another Settings/account deep link.
          await tester.tap(_accountPrimary());
          await tester.tap(_accountPrimary());
          await tester.pump();
          expect(cloud.starts, 1);
          expect(tester.state(find.byType(AccountTab)), same(accountState));
          final cancel = find.descendant(
            of: find.byType(CentralBrowserSignIn),
            matching: find.byType(TextButton),
          );
          expect(cancel, findsOneWidget);
          await tester.tap(cancel);
          await tester.pump();
          expect(cloud.cancels, 1);
          cloud.finishLatest();
          await tester.pump();
          expect(
            tester.widget<FilledButton>(_accountPrimary()).onPressed,
            isNotNull,
          );
          final navigator = tester.state<NavigatorState>(
            find.byType(WorkspaceNavigator),
          );
          expect(
            await navigator.maybePop(),
            false,
            reason:
                'Workspace navigation must not accumulate duplicate Account routes.',
          );
          await navigator.pushNamed(Routes.dashboard);
          await _settle(tester);
          await navigator.pushNamed(Routes.settings);
          await _settle(tester);
          expect(tester.state(find.byType(AccountTab)), same(accountState));
          expect(_accountPrimary(), findsOneWidget);
          expect(cloud.starts, 1);
          await tester.tap(_accountPrimary());
          await tester.pump();
          expect(cloud.starts, 2);
          await tester.tap(
            find.descendant(
              of: find.byType(CentralBrowserSignIn),
              matching: find.byType(TextButton),
            ),
          );
          await tester.pump();
          cloud.finishLatest();
          await tester.pump();
          expect(cloud.cancels, 2);
        }
        expect(network.attempts, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await _settle(tester);
      },
    );

    testWidgets(
      'real Account route Back cancels pending handoff and can reopen: $locale',
      (tester) async {
        await host(tester, locale, workspace: false);
        await enterAccount(tester);
        if (CloudSyncService.useCentralAccounts) {
          expect(_accountPrimary(), findsOneWidget);
          await tester.tap(_accountPrimary());
          await tester.pump();
          expect(cloud.starts, 1);
          final navContext = tester.element(find.byType(AccountTab));
          Navigator.of(navContext).pop();
          await tester.pump();
          await tester.pumpAndSettle(
            const Duration(milliseconds: 100),
            EnginePhase.sendSemanticsUpdate,
            const Duration(seconds: 3),
          );
          await _settle(tester);
          expect(find.byType(AccountTab), findsNothing);
          expect(cloud.cancels, 1);
          cloud.finishLatest();
          await tester.pump();
          expect(find.byType(AccountTab), findsNothing);
          await enterAccount(tester);
          expect(_accountPrimary(), findsOneWidget);
          await tester.tap(_accountPrimary());
          await tester.pump();
          expect(cloud.starts, 2);
          Navigator.of(tester.element(find.byType(AccountTab))).pop();
          await tester.pump();
          await tester.pumpAndSettle(
            const Duration(milliseconds: 100),
            EnginePhase.sendSemanticsUpdate,
            const Duration(seconds: 3),
          );
          await _settle(tester);
          cloud.finishLatest();
          await tester.pump();
          expect(cloud.cancels, 2);
        }
        expect(network.attempts, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await _settle(tester);
      },
    );
  }
}
