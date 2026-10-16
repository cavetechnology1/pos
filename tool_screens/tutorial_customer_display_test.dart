// ignore_for_file: invalid_use_of_visible_for_testing_member
// Frames for the customer display tutorial video: the till (cart growing item by
// item), the customer display (idle, selling, paying, thank you) and the
// Settings > Customer display page, all at 1920x1080 (the settings page is
// taller, for the video to scroll). Not part of the test suite:
//
//   SCREENS_OUT=/dir IMAGES=/dir-with-cafe flutter test tool_screens/tutorial_customer_display_test.dart
//   (LANG=ar for Arabic names and layout)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'package:cave_pos/app/theme.dart';
import 'package:cave_pos/features/sales/pos_screen.dart';
import 'package:cave_pos/features/customer_display/display_models.dart';
import 'package:cave_pos/features/customer_display/customer_display_service.dart';
import 'package:cave_pos/features/customer_display/ui/customer_display_host.dart';
import 'package:cave_pos/features/customer_display/ui/customer_display_screen.dart';
import 'package:cave_pos/features/settings/settings_screen.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/auth_service.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';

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
  fetchAccountProfile() async => (
    success: true,
    displayName: 'Rita Haddad',
    photoUrl: null,
    error: null,
  );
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
      'scaleBarcodeConfig': {
        'enabled': true,
        'prefixes': ['20', '21'],
      },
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

  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      '/opt/homebrew/Caskroom/flutter/3.29.3/flutter';
  await family('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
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
  await family('Hero', ['assets/fonts/Hero.otf']);
  await family('NotoNaskhArabic', [
    'assets/fonts/NotoNaskhArabic-Regular.ttf',
    'assets/fonts/NotoNaskhArabic-Bold.ttf',
  ]);
}

/// A test that runs with the desktop look (no touch selection handles).
void desktopTest(String name, Future<void> Function(WidgetTester) body) =>
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

void main() {
  final out = Platform.environment['SCREENS_OUT'] ?? Directory.systemTemp.path;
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
                    'version': '1.2.0',
                    'buildNumber': '3',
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
    final owner =
        (await db.query(
          'users',
          where: 'role = ?',
          whereArgs: ['owner'],
        )).first['id'];
    for (var day = 0; day < 7; day++) {
      for (var sale = 0; sale < 4; sale++) {
        final total = 8.5 + day * 2 + sale * 3;
        await db.insert('orders', {
          'receipt_number': 'DEMO-$day-$sale',
          'user_id': owner,
          'subtotal': total,
          'total_amount': total,
          'paid_amount': total,
          'sync_status': 'synced',
          'created_at':
              DateTime.now()
                  .subtract(Duration(days: day, hours: sale))
                  .toIso8601String(),
        });
      }
    }
    await PreferencesService().setBool('setup_checklist_dismissed', true);
    // A café's till: no locked restaurant entries in the menu.
    await PreferencesService().setBool('show_premium_features', false);
    // With IMAGES (a folder holding cafe/*.jpg) the product cards show pictures;
    // without it, text cards avoid empty picture placeholders.
    await PreferencesService().setBool(
      'product_images_enabled',
      Platform.environment['IMAGES'] != null,
    );
    final cats = <int>[];
    // NAMES=ar: an Arabic shop's catalogue (names are typed in one language).
    final arabic = Platform.environment['NAMES'] == 'ar';
    for (final c
        in arabic
            ? ['قهوة', 'معجنات', 'مشروبات باردة']
            : ['Coffee', 'Pastries', 'Cold drinks']) {
      cats.add(
        await db.insert('categories', {
          'name': c,
          'display_order': cats.length,
          'is_active': 1,
        }),
      );
    }
    final items = [
      ['Espresso', 2.5, 0],
      ['Flat White', 3.5, 0],
      ['Spanish Latte', 4.0, 0],
      ['Cappuccino', 3.5, 0],
      ['Butter Croissant', 2.5, 1],
      ["Za'atar Croissant", 3.0, 1],
      ['Cinnamon Roll', 3.0, 1],
      ['Iced Latte', 4.0, 2],
      ['Lemon & Mint', 3.5, 2],
      ['Caramel Iced Latte', 4.5, 2],
    ];
    const pictures = [
      'cafe/espresso.jpg',
      'cafe/flat-white.jpg',
      'cafe/spanish-latte.jpg',
      'cafe/flat-white.jpg',
      'cafe/croissant.jpg',
      'cafe/zaatar-croissant.jpg',
      'cafe/cinnamon-roll.jpg',
      'cafe/iced-latte.jpg',
      'cafe/lemon-mint.jpg',
      'cafe/iced-latte.jpg',
    ];
    const arabicNames = [
      'إسبريسو',
      'فلات وايت',
      'سبانيش لاتيه',
      'كابتشينو',
      'كرواسون بالزبدة',
      'كرواسون بالزعتر',
      'سينامون رول',
      'آيس لاتيه',
      'ليمون ونعناع',
      'آيس لاتيه بالكراميل',
    ];
    for (var i = 0; i < items.length; i++) {
      await db.insert('products', {
        'name': arabic ? arabicNames[i] : items[i][0],
        'sku': 'SKU$i',
        'barcode': '100$i',
        'sell_price': items[i][1],
        'cost_price': (items[i][1] as double) * 0.4,
        'stock_qty': 12 + i * 3,
        'category_id': cats[items[i][2] as int],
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

  final images = Platform.environment['IMAGES'];
  final arabic = (Platform.environment['TUT_LANG'] ?? 'en') == 'ar';
  final lang = arabic ? 'ar' : 'en';
  String? pic(String name) => images == null ? null : '$images/cafe/$name.jpg';

  List<Override> shopOverrides() => [
    localCapacityProvider.overrideWith(
      (_) async => {'products': 0, 'customers': 0, 'cashiers': 3},
    ),
    currentUserProvider.overrideWith(
      (ref) => const UserSession(
        id: 1,
        username: 'rita',
        displayName: 'Rita Haddad',
        role: 'owner',
      ),
    ),
    cloudSyncServiceProvider.overrideWithValue(_FakeCloud()),
    cloudSyncLinkedEmailProvider.overrideWith((_) async => 'rita@example.com'),
    cloudSyncLinkedShopIdProvider.overrideWith((_) async => 'shop1'),
    cloudSyncLinkedShopNameProvider.overrideWith((_) async => 'Corner Shop'),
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
            planName: 'POS',
            tier: 'epic',
            limits: const {'products': null, 'customers': null},
            features: const [
              'DESKTOP_POS',
              'DESKTOP_SYNC',
              'THEME_COLORS',
              'CUSTOMER_DISPLAY',
            ],
            expiresAt: DateTime(2027, 6, 30),
            issuedAt: DateTime(2026, 9, 1),
          ),
          clock: ClockHealth.ok(DateTime(2026, 9, 27)),
        ),
      ),
    ),
    shopPaymentsProvider.overrideWith((_) async => const []),
  ];

  Widget app(Key key, Widget home) => RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: PosTheme.light(),
      locale: Locale(lang),
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    ),
  );

  Future<void> settle(WidgetTester tester, [int n = 14]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester tester, GlobalKey key, String name) async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(
        pixelRatio: tester.view.devicePixelRatio,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File(
        '$out/$name-$lang.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  desktopTest('till: the cart grows item by item', (tester) async {
    tester.view.devicePixelRatio = 4 / 3;
    tester.view.physicalSize = const Size(1920, 1080);
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: shopOverrides(),
        child: app(key, const PosScreen()),
      ),
    );
    await settle(tester, 20);
    await shot(tester, key, 'till-0');
    Future<void> add(String en, String ar, String name) async {
      await tester.tap(find.text(arabic ? ar : en).first);
      await tester.pump(const Duration(milliseconds: 300));
      await settle(tester, 4);
      await shot(tester, key, name);
    }

    await add('Butter Croissant', 'كرواسون بالزبدة', 'till-1a');
    await tester.tap(
      find.text(arabic ? 'كرواسون بالزبدة' : 'Butter Croissant').first,
    );
    await settle(tester, 3);
    await shot(tester, key, 'till-1');
    await add('Cappuccino', 'كابتشينو', 'till-2');
    await add('Caramel Iced Latte', 'آيس لاتيه بالكراميل', 'till-3');
    await add('Cinnamon Roll', 'سينامون رول', 'till-4');
    await tester.tap(find.text(arabic ? 'الدفع' : 'Checkout').first);
    await settle(tester, 10);
    // The customer hands over $20: the display shows the change as it is typed.
    await tester.enterText(
      find
          .descendant(of: find.byType(Dialog), matching: find.byType(TextField))
          .first,
      '20.00',
    );
    await settle(tester, 6);
    await shot(tester, key, 'till-checkout');
    await tester.pumpWidget(const SizedBox());
  });

  desktopTest('settings: customer display page', (tester) async {
    tester.view.devicePixelRatio = 4 / 3;
    tester.view.physicalSize = const Size(1920, 1700);
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: shopOverrides(),
        child: app(key, const SettingsScreen(initialPage: 'customerDisplay')),
      ),
    );
    await settle(tester, 20);
    await shot(tester, key, 'settings-off');
    final toggle = find.byType(SwitchListTile).first;
    await tester.tap(toggle);
    await settle(tester, 10);
    // As it looks on a computer with a second monitor connected.
    CustomerDisplayService.instance.monitorName = 'LG UltraFine (1920x1080)';
    CustomerDisplayService.instance.status.value = DisplayStatus.showing;
    await settle(tester, 6);
    await shot(tester, key, 'settings-on');
    await tester.pumpWidget(const SizedBox());
  });

  DisplayLine line(
    String en,
    String ar,
    String qty,
    String unit,
    String total,
    String image, {
    String? note,
    String? noteAr,
  }) => DisplayLine(
    name: arabic ? ar : en,
    qtyText: qty,
    unitText: unit,
    totalText: total,
    imagePath: pic(image),
    note: arabic ? noteAr : note,
  );
  final lines = [
    line(
      'Butter Croissant',
      'كرواسون بالزبدة',
      '2',
      r'$2.50',
      r'$5.00',
      'croissant',
    ),
    line('Cappuccino', 'كابتشينو', '1', r'$3.50', r'$3.50', 'flat-white'),
    line(
      'Caramel Iced Latte',
      'آيس لاتيه بالكراميل',
      '1',
      r'$4.50',
      r'$4.50',
      'iced-latte',
      note: 'No sugar',
      noteAr: 'بدون سكر',
    ),
    line(
      'Cinnamon Roll',
      'سينامون رول',
      '1',
      r'$3.00',
      r'$3.00',
      'cinnamon-roll',
    ),
  ];
  final totals = [r'$5.00', r'$8.50', r'$13.00', r'$16.00'];
  final counts = [2, 3, 4, 5];

  final displayShots = <String, DisplaySnapshot>{
    'display-idle': DisplaySnapshot.idle,
    for (var n = 1; n <= 4; n++)
      'display-sell-$n': DisplaySnapshot(
        stage: DisplayStage.selling,
        lines: lines.sublist(0, n),
        changedIndex: n - 1,
        itemCount: counts[n - 1],
        subtotalText: totals[n - 1],
        totalText: totals[n - 1],
      ),
    'display-paying': DisplaySnapshot(
      stage: DisplayStage.paying,
      lines: lines,
      totalText: r'$16.00',
      payment: DisplayPayment.cash,
      tenderedText: r'$20.00',
      changeText: r'$4.00',
    ),
    'display-thanks': const DisplaySnapshot(
      stage: DisplayStage.thanks,
      changeText: r'$4.00',
      receiptNumber: 'INV-2026-00042',
      pointsText: '4/10',
      reviewUrl: 'https://shops.cave.technology/review/sample',
    ),
  };
  for (final entry in displayShots.entries) {
    desktopTest('display ${entry.key}', (tester) async {
      tester.view.devicePixelRatio = 4 / 3;
      tester.view.physicalSize = const Size(1920, 1080);
      addTearDown(tester.view.reset);
      final config = DisplayConfig(
        language: lang,
        theme: 'light',
        shopName: 'Corner Shop',
        shopNameAr: 'متجر الزاوية',
        logoPath: images == null ? null : '$images/cafe/logo.jpg',
        welcomeEn: 'Fresh bread and coffee, every morning',
        welcomeAr: 'خبز وقهوة طازجة كل صباح',
        shopUrl: 'https://shops.cave.technology/shops/corner-shop',
      );
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: customerDisplayTheme(config),
            home: CustomerDisplayScreen(config: config, snapshot: entry.value),
          ),
        ),
      );
      await settle(tester, 12);
      await shot(tester, key, entry.key);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
