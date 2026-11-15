// Settings > Shop using fake services only. Retail masks persisted legacy
// links and stays locally editable; the explicit legacy matrix retains chooser
// and connected/offline coverage. Saving preserves fields absent from the form.
import 'package:flutter/material.dart';
import 'package:cave_pos/core/services/pos_product_boundary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/shop_service.dart';
import 'package:cave_pos/core/services/whish_settings.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/features/settings/widgets/shop_page.dart';

class _FakeShopService extends ShopService {
  _FakeShopService(this.profile);
  ShopProfile profile;

  @override
  Future<ShopProfile> getProfile() async => profile;

  @override
  Future<void> updateProfile(ShopProfile profile) async =>
      this.profile = profile;
}

class _Cloud extends CloudSyncService {
  int linkedReads = 0, discoveries = 0, fetches = 0, syncs = 0;
  @override
  Future<String?> getLinkedShopId() async {
    linkedReads++;
    return 'persisted-legacy-shop';
  }

  @override
  Future<Never> fetchShopDocument() async {
    fetches++;
    throw StateError('Unexpected cloud fetch');
  }

  @override
  Future<Never> syncShopProfile() async {
    syncs++;
    throw StateError('Unexpected cloud sync');
  }

  @override
  Future<CloudSyncLinkResult> discoverShopsForSignedInAccount() async {
    discoveries++;
    return const CloudSyncLinkResult(
      success: true,
      shops: [
        CloudSyncShop(
          shopId: 'one',
          name: 'Cedar Pharmacy',
          logoUrl: 'https://example.test/cedar.png',
        ),
        CloudSyncShop(shopId: 'two', name: 'Corner Shop'),
      ],
    );
  }
}

const _profile = ShopProfile(
  name: 'Corner Shop',
  address: 'Hamra',
  phone: '+961 70 123 456',
  taxId: '123',
  baseCurrency: 'LBP',
  receiptFooter: 'Thanks!',
  trackStock: true,
);

Widget _host(
  _FakeShopService shops, {
  String? email,
  String? shopId,
  bool online = true,
  String locale = 'en',
  _Cloud? cloud,
}) {
  return ProviderScope(
    overrides: [
      shopServiceProvider.overrideWithValue(shops),
      cloudSyncServiceProvider.overrideWithValue(cloud ?? _Cloud()),
      whishSettingsProvider.overrideWith(
        (ref) async =>
            const WhishSettings(enabled: true, phone: '+961 70 123 456'),
      ),
      currentUserProvider.overrideWith(
        (ref) => const UserSession(
          id: 1,
          username: 'owner',
          displayName: 'Owner',
          role: 'owner',
        ),
      ),
      cloudSyncLinkedEmailProvider.overrideWith((_) async => email),
      if (PosProductBoundary.legacyShopsEnabled)
        cloudSyncLinkedShopIdProvider.overrideWith((_) async => shopId),
      cloudSyncLinkedShopNameProvider.overrideWith((_) async => 'Corner Shop'),
      isOnlineProvider.overrideWith((_) => Stream.value(online)),
    ],
    child: MaterialApp(
      locale: Locale(locale),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: supportedLocales,
      home: const Scaffold(body: ShopPage()),
    ),
  );
}

void main() {
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'Shop chooser follows product boundary; local details remain separate ($locale)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1000, 1400));
        await tester.pumpWidget(
          _host(
            _FakeShopService(_profile),
            email: 'owner@example.test',
            locale: locale,
          ),
        );
        await tester.pumpAndSettle();
        final t = AppLocalizations.of(tester.element(find.byType(ShopPage)));
        expect(
          find.text(locale == 'en' ? 'Cave Shops' : 'متاجر كهف'),
          PosProductBoundary.legacyShopsEnabled ? findsOneWidget : findsNothing,
        );
        expect(
          find.text(
            locale == 'en' ? 'Local Shop Details' : 'تفاصيل المتجر المحلي',
          ),
          findsOneWidget,
        );
        if (PosProductBoundary.legacyShopsEnabled) {
          await tester.tap(find.text(t.tr('shopChooseOrCreate')));
          await tester.pumpAndSettle();
          expect(find.text('Cedar Pharmacy'), findsOneWidget);
          expect(find.widgetWithText(ListTile, 'Corner Shop'), findsOneWidget);
          final image = tester.widget<Image>(find.byType(Image).first);
          expect((image.image as NetworkImage).url, contains('cedar.png'));
          expect(image.errorBuilder, isNotNull);
          expect(find.text('CO'), findsOneWidget);
        } else {
          expect(find.text(t.tr('shopChooseOrCreate')), findsNothing);
          expect(find.widgetWithText(TextField, 'Corner Shop'), findsOneWidget);
          expect(find.text('Go to Account'), findsNothing);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.binding.setSurfaceSize(null);
      },
    );
  }
  testWidgets('not connected: edited here, and saving keeps hidden settings', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1400));
    final shops = _FakeShopService(_profile);
    final cloud = _Cloud();
    await tester.pumpWidget(_host(shops, cloud: cloud));
    await tester.pumpAndSettle();

    expect(
      find.text('This computer only'),
      PosProductBoundary.legacyShopsEnabled ? findsOneWidget : findsNothing,
    );
    expect(
      find.text('Go to Account'),
      PosProductBoundary.legacyShopsEnabled ? findsOneWidget : findsNothing,
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Corner Shop'),
      'Corner Shop 2',
    );
    await tester.tap(find.text('Save Shop Profile'));
    await tester.pumpAndSettle();

    expect(shops.profile.name, 'Corner Shop 2');
    expect(shops.profile.baseCurrency, 'LBP');
    expect(shops.profile.receiptFooter, 'Thanks!');
    expect(shops.profile.trackStock, isTrue);
    expect(shops.profile.phone, '+961 70 123 456');
    expect(
      cloud.linkedReads,
      0,
      reason:
          'Retail provider masks persisted legacy links; legacy fixture is explicitly unlinked',
    );
    expect(cloud.discoveries, 0);
    expect(cloud.fetches, 0);
    expect(cloud.syncs, 0);
  });

  testWidgets('offline linked fixture is read-only only in explicit legacy mode', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1400));
    await tester.pumpWidget(
      _host(
        _FakeShopService(_profile),
        email: 'rita@example.com',
        shopId: 'shop1',
        online: false,
      ),
    );
    await tester.pumpAndSettle();

    if (PosProductBoundary.legacyShopsEnabled) {
      expect(find.text('Connected'), findsOneWidget);
      expect(
        find.textContaining('Editing your shop needs the internet'),
        findsOneWidget,
      );
      expect(find.text('Corner Shop'), findsWidgets);
      expect(find.byType(TextField), findsNothing);
    } else {
      expect(find.text('Connected'), findsNothing);
      expect(
        find.textContaining('Editing your shop needs the internet'),
        findsNothing,
      );
      expect(find.widgetWithText(TextField, 'Corner Shop'), findsOneWidget);
      expect(find.text('Save Shop Profile'), findsOneWidget);
    }
  });
}
