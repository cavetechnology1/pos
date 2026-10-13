// The Settings sidebar/dropdown against every role, against a real temp
// SQLite database (the default landing page - Account, or the
// first page a role can see - genuinely initializes CloudSyncService /
// PreferencesService, same as the app does).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/features/settings/settings_screen.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.basePath);
  final String basePath;

  @override
  Future<String?> getApplicationSupportPath() async => basePath;
}

Widget _host(String role) {
  return ProviderScope(
    overrides: [
      localStorageHealthProvider.overrideWith((_) => Stream.value(null)),
      currentUserProvider.overrideWith(
        (ref) =>
            UserSession(id: 1, username: role, displayName: role, role: role),
      ),
      // AppShell (wrapping every settings page) watches these unconditionally;
      // left un-overridden they hit the real network / an infinite polling
      // loop and leave timers pending after the test ends.
      silentUpdateCheckProvider.overrideWith((ref) async => null),
      isOnlineProvider.overrideWith((ref) => Stream.value(true)),
      licenseStatusProvider.overrideWith(
        (ref) => Stream.value(
          LicenseStatus(
            state: LicenseState.none,
            license: null,
            clock: ClockHealth.ok(DateTime.now()),
          ),
        ),
      ),
    ],
    child: const MaterialApp(
      localizationsDelegates: [AppLocalizations.delegate],
      supportedLocales: supportedLocales,
      home: SettingsScreen(),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  // Real DB/service calls inside AppShell's providers don't resolve on
  // flutter_test's fake clock (see widget_test.dart's own doc comment) -
  // pump with real delays instead of pumpAndSettle.
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    // AppSidebar reads the app version via package_info_plus, which has no
    // test-environment implementation; stub the channel so it resolves
    // instead of throwing an uncaught MissingPluginException.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/package_info'),
          (call) async =>
              call.method == 'getAll'
                  ? {
                    'appName': 'Cave POS',
                    'packageName': 'technology.cave.pos',
                    'version': '1.0.0',
                    'buildNumber': '1',
                  }
                  : null,
        );
    tempDir = await Directory.systemTemp.createTemp('cave_pos_settings_perms_');
    PathProviderPlatform.instance = _FakePathProvider(tempDir.path);
    await AppDatabase.instance.init();
    await PreferencesService().ensureTable();
  });

  tearDown(() async {
    await AppDatabase.instance.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  testWidgets('owner sees every settings section', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    await tester.pumpWidget(_host('owner'));
    await _settle(tester);

    // Account, Subscription and Cloud Sync are now three separate pages.
    expect(find.text('Subscription'), findsWidgets);
    expect(find.text('Cloud Sync'), findsWidgets);
    for (final label in [
      'Shop',
      'Currencies',
      'Local Users & Roles',
      'Hardware',
      'Language',
      'Security & Access',
      'Archive and optimize',
      'Backup & Restore',
    ]) {
      if (find.text(label).evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          find.text(label),
          150,
          scrollable: find.descendant(
            of: find.byKey(const ValueKey('settings-pages-list')),
            matching: find.byType(Scrollable),
          ),
        );
      }
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('manager runs the shop but not users, backup, or account/cloud', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    await tester.pumpWidget(_host('manager'));
    await _settle(tester);

    expect(find.text('Shop'), findsOneWidget);
    expect(find.text('Hardware'), findsOneWidget);
    expect(find.text('Subscription'), findsNothing);
    expect(find.text('Cloud Sync'), findsNothing);
    expect(find.text('Local Users & Roles'), findsNothing);
    expect(find.text('Backup & Restore'), findsNothing);
    // Lands on the first page it's allowed to see, not a blank screen.
    expect(find.text('Shop details'), findsWidgets);
    // Connecting the shop to a Cave account is the owner's call.
    expect(find.text('Go to Account'), findsNothing);
  });

  testWidgets('cashier only gets Look & language, and lands there directly', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    await tester.pumpWidget(_host('cashier'));
    await _settle(tester);

    expect(find.text('Subscription'), findsNothing);
    expect(find.text('Cloud Sync'), findsNothing);
    expect(find.text('Shop'), findsNothing);
    expect(find.text('Local Users & Roles'), findsNothing);
    expect(find.text('Backup & Restore'), findsNothing);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
  });

  testWidgets('narrow window: the dropdown offers only permitted pages', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(700, 900));
    await tester.pumpWidget(_host('cashier'));
    await _settle(tester);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pump();
    expect(find.text('Shop'), findsNothing);
    expect(find.text('Language'), findsWidgets);
  });
}
