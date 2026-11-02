import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/legal/shop_creation.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/shop_service.dart';
import 'package:cave_pos/features/settings/widgets/shop_section.dart';
import 'shop_creation_legal_test.dart' show Fixture;

class ShopFixture extends ShopService {
  @override
  Future<ShopProfile> getProfile() async =>
      const ShopProfile(name: 'Synthetic shop', baseCurrency: 'USD');
}

class CloudFixture extends CloudSyncService {
  CloudFixture(ShopCreationClient client) : super(shopCreationClient: client);
  int creates = 0;
  ShopCreationConsent? received;
  Completer<CloudSyncLinkResult>? hold;
  @override
  Future<String?> getLinkedEmail() async => 'synthetic@example.test';
  @override
  Future<String?> getLinkedShopId() async => null;
  @override
  Future<CloudSyncLinkResult> discoverShopsForSignedInAccount() async =>
      const CloudSyncLinkResult(success: true, shops: []);
  @override
  Future<CloudSyncLinkResult> createShop({
    required String name,
    String? nameAr,
    String? phone,
    required String baseCurrency,
    String? inviteCode,
    ShopCreationConsent? consent,
  }) async {
    creates++;
    received = consent;
    return hold?.future ??
        Future.value(
          const CloudSyncLinkResult(
            success: false,
            error: 'SHOP_REPLY_UNCERTAIN',
          ),
        );
  }
}

Widget host(CloudFixture cloud, String lang) => ProviderScope(
  overrides: [
    cloudSyncServiceProvider.overrideWithValue(cloud),
    shopServiceProvider.overrideWithValue(ShopFixture()),
    currentUserProvider.overrideWith(
      (_) => const UserSession(
        id: 1,
        username: 'owner',
        displayName: 'Synthetic owner',
        role: 'owner',
      ),
    ),
    isOnlineProvider.overrideWith((_) => Stream.value(true)),
  ],
  child: MaterialApp(
    locale: Locale(lang),
    supportedLocales: const [Locale('en'), Locale('ar')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: const Scaffold(
      body: SingleChildScrollView(child: ShopConnectionCard()),
    ),
  ),
);
void main() {
  for (final lang in ['en', 'ar']) {
    testWidgets(
      '$lang actual POS dialog: unpublished checkbox preview remains disabled and cancel is read-only',
      (tester) async {
        tester.view.physicalSize = const Size(900, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final f = Fixture(),
            cloud = CloudFixture(f.client(enabled: false)),
            t = AppLocalizations(Locale(lang));
        await tester.pumpWidget(host(cloud, lang));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.tr('shopChooseOrCreate')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.tr('shopCreateNew')));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        for (final key in [
          'shop-terms-agreement',
          'shop-privacy-acknowledgment',
        ]) {
          final control = find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(Checkbox),
          );
          await tester.ensureVisible(control);
          await tester.pumpAndSettle();
          await tester.tap(control);
          await tester.pump();
          expect(tester.widget<Checkbox>(control).value, true);
        }
        final button = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, t.tr('shopCreateNew')),
        );
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        expect(cloud.creates, 0);
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(t.tr('cancel')),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(f.requests, isEmpty);
        expect(f.storage, isEmpty);
      },
    );
    testWidgets(
      '$lang actual POS dialog: explicit consent is transported once on rapid confirm',
      (tester) async {
        tester.view.physicalSize = const Size(900, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final f = Fixture(),
            cloud = CloudFixture(f.client())
              ..hold = Completer<CloudSyncLinkResult>();
        final t = AppLocalizations(Locale(lang));
        await tester.pumpWidget(host(cloud, lang));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.tr('shopChooseOrCreate')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.tr('shopCreateNew')));
        await tester.pumpAndSettle();
        for (final key in [
          'shop-terms-agreement',
          'shop-privacy-acknowledgment',
        ]) {
          final control = find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(Checkbox),
          );
          await tester.ensureVisible(control);
          await tester.pumpAndSettle();
          await tester.tap(control);
          await tester.pump();
          expect(tester.widget<Checkbox>(control).value, true);
        }
        final button = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, t.tr('shopCreateNew')),
        );
        final confirm = tester.widget<FilledButton>(button).onPressed!;
        confirm();
        confirm();
        await tester.pump(const Duration(milliseconds: 300));
        expect(cloud.creates, 1);
        expect(cloud.received?.toJson()['locale'], lang);
        cloud.hold!.complete(
          const CloudSyncLinkResult(
            success: false,
            error: 'SHOP_REPLY_UNCERTAIN',
          ),
        );
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 4));
      },
    );
  }
}
