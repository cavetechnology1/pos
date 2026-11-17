import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';
import 'package:cave_pos/features/settings/widgets/account_tab.dart';
import 'package:cave_pos/features/shared/profile_ui.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

class _Cloud extends CloudSyncService {
  final first = Completer<String?>();
  int reads = 0;
  @override
  Future<String?> getLinkedEmail() async =>
      ++reads == 1 ? first.future : 'owner@example.test';
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() ready, {
  required String reason,
}) async {
  final elapsed = Stopwatch()..start();
  while (!ready()) {
    if (elapsed.elapsed > const Duration(seconds: 5)) {
      fail(reason);
    }
    // Real SQLite work needs an event-loop turn; a pump alone only advances
    // fake-async work. Stop on completed state, not an assumed I/O duration.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('cave_account_refresh_');
    PathProviderPlatform.instance = _Paths(root.path);
    await AppDatabase.instance.init();
    // Do not leave a clock operation from this fake-async test in the shared
    // clock's queue. Initialize the real clock against this fixture's database
    // before the license provider subscribes to its first health-change event.
    TrustedClock.instanceOverride = TrustedClock();
    await TrustedClock.instance.observe();
  });
  tearDown(() async {
    TrustedClock.instanceOverride?.stop();
    TrustedClock.instanceOverride = null;
    await AppDatabase.instance.close();
    await root.delete(recursive: true);
  });
  testWidgets(
    'browser return queued during an old refresh updates sign-in without a legacy profile',
    (tester) async {
      final cloud = _Cloud();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cloudSyncServiceProvider.overrideWithValue(cloud),
            currentUserProvider.overrideWith(
              (_) => const UserSession(
                id: 1,
                username: 'owner',
                displayName: 'Owner',
                role: 'owner',
              ),
            ),
            isOnlineProvider.overrideWith((_) => Stream.value(false)),
          ],
          child: const MaterialApp(
            localizationsDelegates: [AppLocalizations.delegate],
            supportedLocales: supportedLocales,
            home: Scaffold(body: AccountTab()),
          ),
        ),
      );
      await _pumpUntil(
        tester,
        () => cloud.reads > 0,
        reason: 'The initial account refresh did not start.',
      );
      expect(cloud.reads, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      cloud.first.complete(null);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AccountTab)),
        listen: false,
      );
      await _pumpUntil(
        tester,
        () {
          if (cloud.reads < 2 ||
              find.byType(ProfileHeader).evaluate().isEmpty) {
            return false;
          }
          final states = <AsyncValue<Object?>>[
            container.read(posLicenseProvider),
            container.read(localCapacityProvider),
            container.read(licenseStatusProvider),
            container.read(shopProfileProvider),
            container.read(cloudSyncLinkedShopIdProvider),
            container.read(cloudSyncLinkedShopNameProvider),
          ];
          for (final state in states) {
            if (state.hasError) fail('Account provider failed: $state');
          }
          return states.every((state) => state.hasValue && !state.isLoading) &&
              !tester.widget<ProfileHeader>(find.byType(ProfileHeader)).busy &&
              !tester.binding.hasScheduledFrame;
        },
        reason:
            'The queued account refresh and its real providers did not finish.',
      );
      expect(cloud.reads, greaterThanOrEqualTo(2));
      expect(find.text('owner@example.test'), findsNothing);
      expect(find.text('Cave Account'), findsOneWidget);
      expect(
        find.text('Your personal profile is managed in Cave Accounts.'),
        findsOneWidget,
      );
      expect(cloud.reads, greaterThanOrEqualTo(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
