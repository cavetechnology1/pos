// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders the main screens (dashboard, selling, products, orders) to PNGs
// for a visual review. Was: renders the Settings pages to PNGs for a visual review (real fonts and
// icons, English and Arabic). Not part of the test suite:
//
//   SCREENS_OUT=/some/dir flutter test tool_screens/main_screens_test.dart
//   (NAMES=ar for an Arabic catalogue; IMAGES=/dir with cafe/*.jpg for pictures;
//   --name '^pos en' for one screen)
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
import 'package:cave_pos/features/dashboard/dashboard_screen.dart';
import 'package:cave_pos/features/sales/pos_screen.dart';
import 'package:cave_pos/features/products/products_screen.dart';
import 'package:cave_pos/features/sales/order_history_screen.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/auth_service.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';
import 'package:cave_pos/features/sales/online_orders_panel.dart';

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
  // Load current default fonts plus the owner's optional legacy choices.
  for (final name in ['IBMPlexSans', 'IBMPlexSansArabic']) {
    await family(name, [
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold'])
        'assets/fonts/$name-$weight.ttf',
    ]);
  }
  // The app's own bundled fonts: Poppins for Latin, Almarai for Arabic.
  await family('Poppins', [
    'assets/fonts/Poppins-Light.ttf',
    'assets/fonts/Poppins-Regular.ttf',
    'assets/fonts/Poppins-Medium.ttf',
    'assets/fonts/Poppins-SemiBold.ttf',
    'assets/fonts/Poppins-Bold.ttf',
  ]);
  await family('Almarai', [
    'assets/fonts/Almarai-Light.ttf',
    'assets/fonts/Almarai-Regular.ttf',
    'assets/fonts/Almarai-Bold.ttf',
  ]);
  await family('NotoNaskhArabic', [
    'assets/fonts/NotoNaskhArabic-Regular.ttf',
    'assets/fonts/NotoNaskhArabic-Bold.ttf',
  ]);
}

void main() {
  final out = Platform.environment['SCREENS_OUT'] ?? Directory.systemTemp.path;
  final version = RegExp(r'^version:\s*(\S+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1)!.split('+');
  late Directory temp;

  setUp(() async {
    TrustedClock.instanceOverride = TrustedClock();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/package_info'),
          (call) async =>
              call.method == 'getAll'
                  ? {
                    'appName': 'Cave POS',
                    'packageName': 'x',
                    'version': version.first,
                    'buildNumber': version.length > 1 ? version[1] : '0',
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
    await AppDatabase.instance.db.update('shop_profile', {
      'name_ar': 'متجر الزاوية',
    });
    final db = AppDatabase.instance.db;
    final owner = (await db.query('users', where: 'role = ?', whereArgs: ['owner'])).first['id'];
    for (var day = 0; day < 7; day++) {
      for (var sale = 0; sale < 4; sale++) {
        final total = 8.5 + day * 2 + sale * 3;
        await db.insert('orders', {
          'receipt_number': 'DEMO-$day-$sale', 'user_id': owner,
          'subtotal': total, 'total_amount': total, 'paid_amount': total,
          'currency_code': 'USD', 'currency_decimal_places': 2, 'status': 'completed',
          'sync_status': 'synced',
          'created_at': DateTime.now().subtract(Duration(days: day, hours: sale)).toIso8601String(),
        });
      }
    }
    await PreferencesService().setBool('setup_checklist_dismissed', true);
    // With IMAGES (a folder holding cafe/*.jpg) the product cards show pictures;
    // without it, text cards avoid empty picture placeholders.
    await PreferencesService().setBool('product_images_enabled', Platform.environment['IMAGES'] != null);
    final cats = <int>[];
    // NAMES=ar: an Arabic shop's catalogue (names are typed in one language).
    final arabic = Platform.environment['NAMES'] == 'ar';
    for (final c in arabic ? ['قهوة', 'معجنات', 'مشروبات باردة'] : ['Coffee', 'Pastries', 'Cold drinks']) {
      cats.add(await db.insert('categories', {'name': c, 'display_order': cats.length, 'is_active': 1}));
    }
    final items = [
      ['Espresso', 2.5, 0], ['Flat White', 3.5, 0], ['Spanish Latte', 4.0, 0], ['Cappuccino', 3.5, 0],
      ['Butter Croissant', 2.5, 1], ["Za'atar Croissant", 3.0, 1], ['Cinnamon Roll', 3.0, 1],
      ['Iced Latte', 4.0, 2], ['Lemon & Mint', 3.5, 2], ['Caramel Iced Latte', 4.5, 2],
    ];
    const pictures = [
      'cafe/espresso.jpg', 'cafe/flat-white.jpg', 'cafe/spanish-latte.jpg', 'cafe/flat-white.jpg',
      'cafe/croissant.jpg', 'cafe/zaatar-croissant.jpg', 'cafe/cinnamon-roll.jpg',
      'cafe/iced-latte.jpg', 'cafe/lemon-mint.jpg', 'cafe/iced-latte.jpg',
    ];
    const arabicNames = [
      'إسبريسو', 'فلات وايت', 'سبانيش لاتيه', 'كابتشينو', 'كرواسون بالزبدة', 'كرواسون بالزعتر',
      'سينامون رول', 'آيس لاتيه', 'ليمون ونعناع', 'آيس لاتيه بالكراميل',
    ];
    for (var i = 0; i < items.length; i++) {
      await db.insert('products', {
        'name': arabic ? arabicNames[i] : items[i][0], 'sku': 'SKU$i', 'barcode': '100$i', 'sell_price': items[i][1],
        'cost_price': (items[i][1] as double) * 0.4, 'stock_qty': 12 + i * 3, 'category_id': cats[items[i][2] as int],
        // Real pictures when IMAGES points at the demo shops' pictures.
        if (Platform.environment['IMAGES'] != null)
          'image_path': '${Platform.environment['IMAGES']}/${pictures[i]}',
      });
    }
    await _loadFonts();
  });

  tearDown(() async {
    TrustedClock.instance.stop();
    TrustedClock.instanceOverride = null;
    await AppDatabase.instance.close();
    await temp.delete(recursive: true);
  });

  for (final page in ['dashboard', 'pos', 'products', 'orders']) {
    for (final lang in ['en', 'ar', 'en-dark', 'ar-dark', 'en-black', 'ar-black']) {
      testWidgets('$page $lang', (tester) async {
        const size = Size(1440, 900);
        tester.view.devicePixelRatio = double.tryParse(Platform.environment['DPR'] ?? '') ?? 1;
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        final theme = lang.endsWith('black')
            ? PosTheme.black()
            : lang.endsWith('dark')
                ? PosTheme.dark()
                : PosTheme.light();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localCapacityProvider.overrideWith((_) async => {'products': 0, 'customers': 0, 'cashiers': 3}),
              localeProvider.overrideWith((_) => Locale(lang.split('-').first)),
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
              // ONLINE=1: a linked shop with online orders waiting.
              cloudSyncEnabledProvider.overrideWith(
                (_) async => Platform.environment['ONLINE'] == '1',
              ),
              onlineOrdersLoaderProvider.overrideWithValue(
                () async => [
                  OnlineOrder(
                    id: 'o1',
                    number: 'INV-2026-00041',
                    status: 'pending',
                    orderType: 'delivery',
                    customerName: 'Rana Haddad',
                    createdAt: DateTime(2026, 10, 8, 12, 5),
                    total: 12.5,
                    currency: 'USD',
                    note: 'Delivery • Location: Achrafieh, near the church',
                    items: [
                      (productId: '', name: 'Caramel Iced Latte', nameAr: 'آيس لاتيه بالكراميل', qty: 2, total: 9, note: null),
                      (productId: '', name: 'Butter Croissant', nameAr: 'كرواسون بالزبدة', qty: 1, total: 2.5, note: null),
                    ],
                  ),
                  OnlineOrder(
                    id: 'o2',
                    number: 'INV-2026-00040',
                    status: 'preparing',
                    orderType: 'takeaway',
                    customerName: 'Karim',
                    createdAt: DateTime(2026, 10, 8, 11, 50),
                    total: 7,
                    currency: 'USD',
                    paid: true,
                    items: [
                      (productId: '', name: 'Flat White', nameAr: 'فلات وايت', qty: 2, total: 7, note: null),
                    ],
                  ),
                ],
              ),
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
                theme: theme,
                locale: Locale(lang.split('-').first),
                supportedLocales: supportedLocales,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                home: switch (page) {
                  'dashboard' => const DashboardScreen(),
                  'pos' => const PosScreen(),
                  'products' => const ProductsScreen(),
                  _ => const OrderHistoryScreen(),
                },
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
        if (page == 'pos') {
          final arabicNames = Platform.environment['NAMES'] == 'ar';
          await tester.runAsync(() async { await tester.tap(find.text(arabicNames ? 'إسبريسو' : 'Butter Croissant').first); await Future<void>.delayed(const Duration(milliseconds: 150)); });
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(() async { await tester.tap(find.text(arabicNames ? 'آيس لاتيه بالكراميل' : 'Cappuccino').first); await Future<void>.delayed(const Duration(milliseconds: 150)); });
          await tester.pump(const Duration(seconds: 1));
        }
        for (var i = 0; i < 20; i++) { await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50))); await tester.pump(const Duration(milliseconds: 100)); }
        expect(tester.takeException(), isNull);
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$out/$page-$lang.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox());
        for (var i = 0; i < 20; i++) { await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50))); await tester.pump(const Duration(milliseconds: 100)); }
      });
    }
  }
}
