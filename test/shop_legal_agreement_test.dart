import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/legal/shop_creation.dart';
import 'package:cave_pos/core/legal/shop_legal_agreement.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';

Map<String, dynamic> fixture() => Map<String, dynamic>.from(
  (jsonDecode(File('test/fixtures/shop_legal_contract.json').readAsStringSync())
          as Map)['notice']
      as Map,
);
void main() {
  for (final lang in ['en', 'ar']) {
    testWidgets(
      '$lang: unchecked choices, canonical links and mandatory explicit agreement',
      (tester) async {
        tester.view.physicalSize = const Size(390, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final notice = ShopLegalNotice.fromServer('owner', fixture());
        ShopCreationConsent? consent;
        final opened = <Uri>[];
        String t(String key) => AppLocalizations(Locale(lang)).tr(key);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Directionality(
                  textDirection:
                      lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                  child: StatefulBuilder(
                    builder:
                        (context, setState) => Column(
                          children: [
                            ShopLegalAgreement(
                              notice: notice,
                              locale: lang,
                              text: t,
                              onChanged:
                                  (value) => setState(() => consent = value),
                              openLink: (uri) async {
                                opened.add(uri);
                                return true;
                              },
                            ),
                            FilledButton(
                              key: const ValueKey('create'),
                              onPressed: consent == null ? null : () {},
                              child: const Text('create fixture'),
                            ),
                          ],
                        ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(t('shop_legal_terms'), isNot('shop_legal_terms'));
        expect(
          tester
              .widget<CheckboxListTile>(
                find.byKey(const ValueKey('shop-terms-agreement')),
              )
              .value,
          false,
        );
        expect(
          tester
              .widget<CheckboxListTile>(
                find.byKey(const ValueKey('shop-privacy-acknowledgment')),
              )
              .value,
          false,
        );
        expect(
          tester
              .widget<FilledButton>(find.byKey(const ValueKey('create')))
              .onPressed,
          isNull,
        );
        await tester.tap(find.byKey(const ValueKey('shop-terms-agreement')));
        await tester.pump();
        expect(consent, isNull);
        await tester.tap(
          find.byKey(const ValueKey('shop-privacy-acknowledgment')),
        );
        await tester.pump();
        expect(consent, isNotNull);
        expect(consent!.toJson()['locale'], lang);
        expect(
          tester
              .widget<FilledButton>(find.byKey(const ValueKey('create')))
              .onPressed,
          isNotNull,
        );
        for (final kind in shopLegalKinds) {
          await tester.tap(find.text(t('shop_legal_${kind}_title')));
          await tester.pump();
          expect(opened.last, shopLegalLink(kind, lang));
        }
        expect(consent!.toJson().containsKey('marketing'), false);
        expect(consent!.toJson().containsKey('acceptedAt'), false);
        expect(find.text(t('shop_legal_scope')), findsOneWidget);
      },
    );
    testWidgets(
      '$lang: draft choices do not enable creation and failed links have readable recovery',
      (tester) async {
        ShopCreationConsent? value;
        String t(String key) => AppLocalizations(Locale(lang)).tr(key);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ShopLegalAgreement(
                  notice: ShopLegalNotice.draft('owner'),
                  locale: lang,
                  text: t,
                  onChanged: (v) => value = v,
                  openLink: (_) async => false,
                ),
              ),
            ),
          ),
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('shop-terms-agreement')),
        );
        await tester.tap(find.byKey(const ValueKey('shop-terms-agreement')));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const ValueKey('shop-privacy-acknowledgment')),
        );
        await tester.tap(
          find.byKey(const ValueKey('shop-privacy-acknowledgment')),
        );
        await tester.pump();
        expect(value, isNull);
        expect(find.text(t('shop_legal_pending')), findsOneWidget);
        await tester.ensureVisible(find.text(t('shop_legal_terms_title')));
        await tester.tap(find.text(t('shop_legal_terms_title')));
        await tester.pump();
        expect(find.text(t('shop_legal_link_failed')), findsOneWidget);
      },
    );
  }
  testWidgets(
    'changing actor, release or displayed locale clears choices rather than carrying agreement',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      ShopCreationConsent? consent;
      var notice = ShopLegalNotice.fromServer('owner', fixture());
      var lang = 'en';
      Widget view() => MaterialApp(
        home: Scaffold(
          body: ShopLegalAgreement(
            notice: notice,
            locale: lang,
            text: (key) => AppLocalizations(Locale(lang)).tr(key),
            onChanged: (v) => consent = v,
          ),
        ),
      );
      Future<void> check() async {
        await tester.tap(find.byKey(const ValueKey('shop-terms-agreement')));
        await tester.tap(
          find.byKey(const ValueKey('shop-privacy-acknowledgment')),
        );
        await tester.pump();
        expect(consent, isNotNull);
      }

      await tester.pumpWidget(view());
      await check();
      notice = ShopLegalNotice.fromServer('second', fixture());
      await tester.pumpWidget(view());
      await tester.pump();
      expect(consent, isNull);
      await check();
      final next = fixture();
      (next['versions'] as Map)['terms'] = 'test-terms-v2';
      (((next['sharedPolicy'] as Map)['activeRelease'] as Map)['versions']
              as Map)['terms'] =
          'test-terms-v2';
      notice = ShopLegalNotice.fromServer('second', next);
      await tester.pumpWidget(view());
      await tester.pump();
      expect(consent, isNull);
      await check();
      lang = 'ar';
      await tester.pumpWidget(view());
      await tester.pump();
      expect(consent, isNull);
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey('shop-terms-agreement')),
            )
            .value,
        false,
      );
    },
  );
}
