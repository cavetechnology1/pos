import 'dart:ui' show Locale;
import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/features/settings/account_cloud_state.dart';

SyncCardKind _kind({
  bool signedIn = true,
  bool shopLinked = true,
  bool posSync = true,
  bool online = true,
  int pending = 0,
}) => computeSyncCardKind(
  signedIn: signedIn,
  shopLinked: shopLinked,
  posSyncEnabled: posSync,
  online: online,
  pendingCount: pending,
);

void main() {
  group('computeSyncCardKind', () {
    test('no account is offline mode, whatever else is true', () {
      expect(
        _kind(signedIn: false, online: false, pending: 9),
        SyncCardKind.offlineMode,
      );
    });

    test('signed in without a shop says so', () {
      expect(_kind(shopLinked: false), SyncCardKind.signedInNoShop);
    });

    test('a plan without POS sync outranks connectivity', () {
      expect(_kind(posSync: false, online: false), SyncCardKind.planLacksSync);
    });

    test('offline with a linked shop is noInternet', () {
      expect(_kind(online: false, pending: 3), SyncCardKind.noInternet);
    });

    test('online with waiting changes is uploading, otherwise synced', () {
      expect(_kind(pending: 2), SyncCardKind.uploading);
      expect(_kind(), SyncCardKind.synced);
    });

    test('Sync now is offered only when a sync can actually run', () {
      expect(canSyncNow(SyncCardKind.synced), isTrue);
      expect(canSyncNow(SyncCardKind.uploading), isTrue);
      for (final k in [
        SyncCardKind.offlineMode,
        SyncCardKind.signedInNoShop,
        SyncCardKind.planLacksSync,
        SyncCardKind.noInternet,
      ]) {
        expect(canSyncNow(k), isFalse, reason: '$k');
      }
    });
  });

  group('computeAccountSteps', () {
    test('signed out: sign in is current, the rest are locked', () {
      final s = computeAccountSteps(
        signedIn: false,
        hasLicense: false,
        shopLinked: false,
      );
      expect(s.signIn, AccountStepState.current);
      expect(s.subscription, AccountStepState.locked);
      expect(s.cloud, AccountStepState.locked);
      expect(firstCurrentStep(s), 0);
    });

    test('signed in without a license: subscription is next, cloud waits', () {
      final s = computeAccountSteps(
        signedIn: true,
        hasLicense: false,
        shopLinked: false,
      );
      expect(s.signIn, AccountStepState.done);
      expect(s.subscription, AccountStepState.current);
      expect(s.cloud, AccountStepState.todo);
      expect(firstCurrentStep(s), 1);
    });

    test(
      'licensed but not connected: cloud becomes the optional next step',
      () {
        final s = computeAccountSteps(
          signedIn: true,
          hasLicense: true,
          shopLinked: false,
        );
        expect(s.cloud, AccountStepState.current);
        expect(firstCurrentStep(s), 2);
      },
    );

    test('everything done opens nothing', () {
      final s = computeAccountSteps(
        signedIn: true,
        hasLicense: true,
        shopLinked: true,
      );
      expect(s.cloud, AccountStepState.done);
      expect(firstCurrentStep(s), isNull);
    });
  });

  group('latestSync / formatSyncAgo', () {
    test('picks the newest timestamp across all entity types', () {
      final newest = DateTime(2026, 9, 19, 12);
      final status = CloudSyncStatus(
        lastProductSync: DateTime(2026, 9, 18),
        lastOrderPush: newest,
        lastBrandSync: DateTime(2026, 9, 1),
      );
      expect(latestSync(status), newest);
      expect(latestSync(const CloudSyncStatus()), isNull);
      expect(latestSync(null), isNull);
    });

    test('reads naturally at each scale', () async {
      final t = AppLocalizations(const Locale('en'));
      await t.load();
      final now = DateTime(2026, 9, 19, 12);
      expect(formatSyncAgo(t, null, now), 'not yet');
      expect(
        formatSyncAgo(t, now.subtract(const Duration(seconds: 20)), now),
        'just now',
      );
      expect(
        formatSyncAgo(t, now.subtract(const Duration(minutes: 7)), now),
        '7 min ago',
      );
      expect(
        formatSyncAgo(t, now.subtract(const Duration(hours: 3)), now),
        '3 h ago',
      );
      expect(
        formatSyncAgo(t, now.subtract(const Duration(days: 2)), now),
        '2 d ago',
      );
    });
  });
}
