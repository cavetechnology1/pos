// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders the Profit and Restock screens to PNGs for a visual review (real fonts and
// icons, English and Arabic). Not part of the test suite:
//
//   SCREENS_OUT=/some/dir flutter test tool_screens/reports_screens_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'package:cave_pos/app/theme.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/auth_service.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';
import 'package:cave_pos/features/reports/profit_screen.dart';
import 'package:cave_pos/features/reports/restock_screen.dart';
import 'package:cave_pos/features/restaurant/tables_screen.dart';
import 'package:cave_pos/core/services/table_tab_service.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.basePath);
  final String basePath;
  @override
  Future<String?> getApplicationSupportPath() async => basePath;
}

class _FakeCloud extends CloudSyncService {
  @override
  Future<String?> getLinkedEmail() async => 'rita@example.com';
  @override
  Future<String?> getLinkedShopId() async => 'shop1';
  @override
  Future<bool> isSyncEnabled() async => false;
  @override
  Future<({bool success, String? displayName, String? photoUrl, String? error})>
  fetchAccountProfile() async =>
      (success: true, displayName: 'Rita Haddad', photoUrl: null, error: null);
  @override
  Future<({Map<String, dynamic>? user, String? error})>
  fetchAccountDetails() async => (
    user: <String, dynamic>{
      'displayName': 'Rita Haddad',
      'displayNameAr': 'ريتا حداد',
      'phoneNumber': '+961 70 111 222',
    },
    error: null,
  );
  @override
  Future<({Map<String, dynamic>? shop, String? error})>
  fetchShopDocument() async => (
    shop: <String, dynamic>{
      'translations': {
        'en': {
          'name': 'Corner Shop',
          'description': 'Fresh groceries and daily needs.',
          'address': 'Bliss St, Beirut',
        },
        'ar': {
          'name': 'متجر الزاوية',
          'description': 'مواد غذائية طازجة واحتياجات يومية.',
          'address': 'شارع بليس، بيروت',
        },
      },
      'phoneNumber': '+961 1 234 567',
      'whatsappNumber': '+961 70 999 888',
      'email': 'shop@example.com',
      'taxId': 'TX-99',
      'languageConfig': {
        'supportedLanguages': ['en', 'ar'],
        'defaultLanguage': 'ar',
      },
      'fulfillmentOptions': {'delivery': true, 'takeaway': true},
      'checkoutSettings': {'collectName': true, 'nameRequired': true},
      'openingHours': {'enabled': true},
      'stockTrackingEnabled': true,
      'scaleBarcodeConfig': {'enabled': true, 'prefixes': ['20', '21']},
    },
    error: null,
  );
  @override
  Future<ShopSubscription?> fetchShopSubscription(String shopId) async =>
      ShopSubscription(
        planId: 'p1',
        planName: 'Full',
        status: 'active',
        endDate: DateTime(2026, 12, 31),
        features: const ['DESKTOP_POS', 'DESKTOP_SYNC', 'ONLINE_STORE'],
      );
  @override
  Future<List<ShopPlanOption>> fetchShopPlans(String shopId) async => const [
    ShopPlanOption(
      id: 'p1',
      name: 'Full',
      price: 29.99,
      currency: 'USD',
      billingCycle: 'monthly',
      tier: 'epic',
      features: ['DESKTOP_POS', 'DESKTOP_SYNC'],
    ),
  ];
}

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
      );
    }
    await loader.load();
  }

  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '/opt/homebrew/Caskroom/flutter/3.29.3/flutter';
  await family('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
  await family('NotoSans', [
    'assets/fonts/NotoSans-Regular.ttf',
    'assets/fonts/NotoSans-Bold.ttf',
  ]);
  await family('NotoNaskhArabic', [
    'assets/fonts/NotoNaskhArabic-Regular.ttf',
    'assets/fonts/NotoNaskhArabic-Bold.ttf',
  ]);
}

void main() {
  final out = Platform.environment['SCREENS_OUT'] ?? Directory.systemTemp.path;
  late Directory temp;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/package_info'),
          (call) async =>
              call.method == 'getAll'
                  ? {
                    'appName': 'Cave POS',
                    'packageName': 'x',
                    'version': '1.0.0',
                    'buildNumber': '1',
                  }
                  : null,
        );
    temp = await Directory.systemTemp.createTemp('cave_screens_');
    PathProviderPlatform.instance = _FakePathProvider(temp.path);
    await AppDatabase.instance.init();
    await PreferencesService().ensureTable();
    await AuthService().completeFirstRunSetup(
      displayName: 'Rita Haddad',
      username: 'rita',
      password: 'correct-horse-1',
      shopName: 'Corner Shop',
    );
    await AuthService().createUser(
      username: 'sami',
      displayName: 'Sami Cashier',
      role: 'cashier',
      password: '1234',
    );
    final db = AppDatabase.instance.db;
    await db.update('shop_profile', {'name_ar': 'متجر الزاوية', 'track_stock': 1});
    final cat = await db.insert('categories', {'name': 'Bakery'});
    final products = <(String, double, double, double)>[
      ('Zaatar Manoushe', 1.5, 0.6, 40),
      ('Cheese Manoushe', 2.5, 1.1, 3),
      ('Lahm Bi Ajeen', 3, 0, 0),
      ('Coffee', 2, 0.5, 4),
    ];
    final ids = <int>[];
    for (final (i, p) in products.indexed) {
      ids.add(await db.insert('products', {
        'name': p.$1, 'sku': 's$i', 'barcode': '', 'sell_price': p.$2,
        'cost_price': p.$3, 'stock_qty': p.$4, 'category_id': cat,
      }));
    }
    await RestaurantSettings.saveLocal(['1', '2', '3', '4', '5', '6', 'Terrace']);
    final prods = [
      for (final r in await db.query('products'))
        ProductEntity.fromMap(r),
    ];
    await TableTabService().save('2', [
      CartItem(product: prods[0], qty: 2, unitPrice: prods[0].sellPrice),
      CartItem(product: prods[3], qty: 2, unitPrice: prods[3].sellPrice),
    ]);
    await TableTabService().save('5', [
      CartItem(product: prods[1], qty: 3, unitPrice: prods[1].sellPrice),
    ]);
    final now = DateTime.now().toUtc();
    for (var o = 0; o < 6; o++) {
      final created = now.subtract(Duration(days: o * 2));
      final orderId = await db.insert('orders', {
        'receipt_number': 'R-$o', 'user_id': 1, 'subtotal': 0,
        'discount_amount': 0, 'tax_amount': 0, 'total_amount': 0,
        'paid_amount': 0, 'due_amount': 0, 'currency_code': 'USD',
        'exchange_rate': 1, 'payment_method': 'cash', 'status': 'completed',
        'created_at': created.toIso8601String(),
      });
      for (final (i, p) in products.indexed) {
        final qty = ((o + i) % 3 + 1).toDouble();
        await db.insert('order_items', {
          'order_id': orderId, 'product_id': ids[i], 'product_name': p.$1,
          'qty': qty, 'unit_price': p.$2, 'discount': 0,
          'line_total': qty * p.$2, 'unit_cost': p.$3,
        });
      }
    }
    await _loadFonts();
  });

  tearDown(() async {
    await AppDatabase.instance.close();
    await temp.delete(recursive: true);
  });

  for (final page in ['profit', 'restock', 'tables']) {
    for (final lang in ['en', 'ar']) {
      testWidgets('$page $lang', (tester) async {
        const size = Size(1440, 1000);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        final theme = PosTheme.light(seedColor: Colors.indigo);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserProvider.overrideWith(
                (ref) => const UserSession(
                  id: 1,
                  username: 'rita',
                  displayName: 'Rita Haddad',
                  role: 'owner',
                ),
              ),
              cloudSyncServiceProvider.overrideWithValue(_FakeCloud()),
              cloudSyncLinkedEmailProvider.overrideWith(
                (_) async => 'rita@example.com',
              ),
              cloudSyncLinkedShopIdProvider.overrideWith((_) async => 'shop1'),
              cloudSyncLinkedShopNameProvider.overrideWith(
                (_) async => 'Corner Shop',
              ),
              cloudSyncEnabledProvider.overrideWith((_) async => false),
              cloudSyncPosSyncEnabledProvider.overrideWith((_) async => true),
              isOnlineProvider.overrideWith((_) => Stream.value(true)),
              silentUpdateCheckProvider.overrideWith((ref) async => null),
              licenseStatusProvider.overrideWith(
                (_) => Stream.value(
                  LicenseStatus(
                    state: LicenseState.active,
                    license: LicensePayload(
                      licenseId: 's',
                      shopId: 'shop1',
                      planId: 'p1',
                      planName: 'Full',
                      tier: 'epic',
                      limits: const {'products': null, 'customers': null},
                      features: const ['DESKTOP_POS', 'DESKTOP_SYNC', 'THEME_COLORS'],
                      expiresAt: DateTime(2026, 12, 31),
                      issuedAt: DateTime(2026, 9, 1),
                    ),
                    clock: ClockHealth.ok(DateTime(2026, 9, 27)),
                  ),
                ),
              ),
              shopPaymentsProvider.overrideWith(
                (_) async => [
                  ShopPayment(
                    id: 'pay1',
                    amount: 29.99,
                    currency: 'USD',
                    status: 'pending',
                    method: 'cash',
                    planId: 'p1',
                    createdAt: DateTime(2026, 9, 26, 14, 5),
                  ),
                  ShopPayment(
                    id: 'pay2',
                    amount: 24.99,
                    originalAmount: 29.99,
                    discountAmount: 5,
                    currency: 'USD',
                    status: 'paid',
                    method: 'whish',
                    planId: 'p1',
                    createdAt: DateTime(2026, 8, 26, 9, 30),
                  ),
                ],
              ),
            ],
            child: RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: theme.copyWith(
                  textTheme: theme.textTheme.apply(
                    fontFamily: 'NotoSans',
                    fontFamilyFallback: const ['NotoNaskhArabic'],
                  ),
                ),
                locale: Locale(lang),
                supportedLocales: supportedLocales,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                home: page == 'profit' ? const ProfitScreen() : page == 'restock' ? const RestockScreen() : const TablesScreen(),
              ),
            ),
          ),
        );
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$out/$page-$lang.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
        });
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
