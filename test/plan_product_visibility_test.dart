// Products over the linked shop's plan product limit (cloud `planHidden`,
// pulled into the local `plan_hidden` column): kept, badged, not sold.
import 'dart:io';

import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/l10n/translations_ar.dart';
import 'package:cave_pos/core/l10n/translations_en.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/features/products/products_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.root);
  final String root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
}

Map<String, Object?> _row(int id, {Object? hidden}) => {
  'id': id,
  'name': 'P$id',
  'sku': 'sku$id',
  'barcode': '',
  'cost_price': 0,
  'sell_price': 1,
  'stock_qty': 0,
  'low_stock_threshold': 5,
  'currency_code': 'USD',
  'is_active': 1,
  if (hidden != null) 'plan_hidden': hidden,
};

Widget _app(Locale locale, Widget child) => MaterialApp(
  locale: locale,
  supportedLocales: const [Locale('en'), Locale('ar')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: child),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ProductEntity reads plan_hidden and never writes it back', () {
    expect(ProductEntity.fromMap(_row(1, hidden: 1)).planHidden, isTrue);
    expect(ProductEntity.fromMap(_row(2, hidden: 0)).planHidden, isFalse);
    expect(ProductEntity.fromMap(_row(3)).planHidden, isFalse);
    final hidden = ProductEntity.fromMap(_row(4, hidden: 1));
    expect(hidden.toMap().containsKey('plan_hidden'), isFalse);
    expect(hidden.copyWith(name: 'Renamed').planHidden, isTrue);
  });

  test(
    'schema v35 adds plan_hidden (default 0) to an upgraded database',
    () async {
      final previous = PathProviderPlatform.instance;
      final root = await Directory.systemTemp.createTemp('plan_hidden_');
      PathProviderPlatform.instance = _Paths(root.path);
      final database = AppDatabase.instance;
      try {
        await database.init();
        Future<Set<Object?>> columns() async =>
            (await database.db.rawQuery(
              'PRAGMA table_info(products)',
            )).map((r) => r['name']).toSet();
        expect(await columns(), contains('plan_hidden'));
        await database.db.execute(
          'ALTER TABLE products DROP COLUMN plan_hidden',
        );
        await database.db.setVersion(34);
        await database.close();
        await database.init();
        expect(await database.db.getVersion(), AppDatabase.schemaVersion);
        expect(await columns(), contains('plan_hidden'));
      } finally {
        await database.close();
        PathProviderPlatform.instance = previous;
        await root.delete(recursive: true);
      }
    },
  );

  test('EN and AR strings exist; Arabic never says POS', () {
    for (final key in [
      'planHiddenBadge',
      'planHiddenBanner',
      'planHiddenSeePlans',
      'planHiddenCannotSell',
    ]) {
      expect(translationsEn[key], isNotNull, reason: key);
      expect(translationsAr[key], isNotNull, reason: key);
      expect(translationsAr[key], isNot(contains('POS')), reason: key);
    }
  });

  final products = [
    for (var i = 0; i < 34; i++)
      ProductEntity.fromMap(_row(i + 1, hidden: i >= 5 ? 1 : 0)),
  ];

  testWidgets('owner banner: 29 of 34 hidden, 5 sellable (EN)', (tester) async {
    await tester.pumpWidget(
      _app(const Locale('en'), PlanHiddenBanner(products: products)),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('29 of your 34 products are hidden'),
      findsOneWidget,
    );
    expect(find.textContaining('only your 5 oldest'), findsOneWidget);
    expect(find.text('See plans'), findsOneWidget);
  });

  testWidgets('owner banner in Arabic', (tester) async {
    await tester.pumpWidget(
      _app(const Locale('ar'), PlanHiddenBanner(products: products)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('29 من أصل 34'), findsOneWidget);
    expect(find.text('عرض الخطط'), findsOneWidget);
  });

  testWidgets('no banner when nothing is hidden', (tester) async {
    await tester.pumpWidget(
      _app(
        const Locale('en'),
        PlanHiddenBanner(products: [ProductEntity.fromMap(_row(1))]),
      ),
    );
    expect(find.byKey(const Key('plan-hidden-banner')), findsNothing);
  });
}
