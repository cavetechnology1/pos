import 'dart:async';
import 'package:image/image.dart' as image;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cave_pos/app/pos_app.dart';
import 'package:cave_pos/core/services/auth_service.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cave_pos/app/desktop_workspace.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/features/auth/pin_switch_dialog.dart';
import 'package:cave_pos/features/customers/customer_form_screen.dart';
import 'package:cave_pos/app/theme.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/print_service.dart';
import 'package:cave_pos/core/services/product_service.dart';
import 'package:cave_pos/core/services/receipt_settings_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';
import 'package:cave_pos/features/sales/pos_screen.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.root);
  final String root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
  @override
  Future<String?> getApplicationDocumentsPath() async => root;
  @override
  Future<String?> getTemporaryPath() async => root;
}

class _NoPrint extends PrintService {
  int calls = 0;
  @override
  Future<bool> printReceipt({
    required OrderEntity sale,
    required List<OrderItemEntity> items,
    required ShopProfile shop,
    List<OrderTenderEntity> tenders = const [],
    String? customerName,
    ReceiptSettings? receiptSettings,
    ReceiptTexts? receiptTexts,
    String? preferredPrinterName,
  }) async {
    calls++;
    return false; // Record the request without invoking any physical/native printer.
  }
}

class _ExportPrinter extends _NoPrint {
  _ExportPrinter(this.preview);
  final String preview;
  @override
  Future<bool> printReceipt({
    required OrderEntity sale,
    required List<OrderItemEntity> items,
    required ShopProfile shop,
    List<OrderTenderEntity> tenders = const [],
    String? customerName,
    ReceiptSettings? receiptSettings,
    ReceiptTexts? receiptTexts,
    String? preferredPrinterName,
  }) async {
    calls++;
    lastUsedFallback = true;
    lastFallbackImagePath = preview;
    return true;
  }
}

class _NoRemote extends CloudSyncService {
  int pushes = 0;
  @override
  Future<CloudSyncResult> pushOrderToCloud(
    OrderEntity order,
    List<OrderItemEntity> items, [
    List<OrderTenderEntity> tenders = const [],
  ]) async {
    pushes++;
    return const CloudSyncResult(success: false);
  }
}

Future<void> _until(WidgetTester tester, bool Function() ready) async {
  final timer = Stopwatch()..start();
  while (!ready() && timer.elapsed < const Duration(seconds: 8)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(
    ready(),
    true,
    reason: 'Actual widget/temporary SQLite operation completes',
  );
  expect(tester.takeException(), isNull);
}

class _NoPreloginHttp extends HttpOverrides {
  int calls = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    calls++;
    throw StateError('Prelogin network forbidden');
  }
}

class _WaitingAuth extends AuthService {
  final ready = Completer<bool>();
  int calls = 0;
  @override
  Future<bool> isFirstRunSetupRequired() {
    calls++;
    return ready.future;
  }
}

class _ActualWorkspace extends ConsumerWidget {
  const _ActualWorkspace();
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    theme: PosTheme.light(seedColor: Colors.indigo),
    locale: ref.watch(localeProvider),
    supportedLocales: supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    onGenerateRoute: generateRoute,
    initialRoute: Routes.login,
    onGenerateInitialRoutes: generateInitialRoutes,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => TrustedClock.instanceOverride = TrustedClock());
  tearDown(() => TrustedClock.instanceOverride = null);
  for (final language in ['en', 'ar']) {
    testWidgets(
      'actual PosApp prelogin $language mounts no hidden operational workspace or data readers',
      (tester) async {
        final previous = PathProviderPlatform.instance;
        late Directory temp;
        await tester.runAsync(() async {
          temp = await Directory.systemTemp.createTemp(
            'fictional-login-stack-',
          );
          PathProviderPlatform.instance = _Paths(temp.path);
          await AppDatabase.instance.init();
        });
        PackageInfo.setMockInitialValues(
          appName: 'Fictional POS',
          packageName: 'fictional.pos',
          version: '1',
          buildNumber: '1',
          buildSignature: '',
        );
        const window = MethodChannel('window_manager');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(window, (_) async => null);
        final auth = _WaitingAuth();
        final previousHttp = HttpOverrides.current;
        final network = _NoPreloginHttp();
        HttpOverrides.global = network;
        var reads = 0;
        final container = ProviderContainer(
          overrides: [
            authServiceProvider.overrideWithValue(auth),
            currentUserProvider.overrideWith((ref) => null),
            localeProvider.overrideWith((ref) => Locale(language)),
            platformDarkThemeRefreshProvider.overrideWith((ref) async {}),
            productListProvider.overrideWith((ref) async {
              reads++;
              return const [];
            }),
            customerListProvider.overrideWith((ref) async {
              reads++;
              return const [];
            }),
            orderListProvider.overrideWith((ref) async {
              reads++;
              return const [];
            }),
            cartProvider.overrideWith((ref) {
              reads++;
              return CartNotifier();
            }),
            cloudSyncServiceProvider.overrideWithValue(_NoRemote()),
            licenseStatusProvider.overrideWith((ref) => const Stream.empty()),
          ],
        );
        try {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const PosApp(),
            ),
          );
          for (var i = 0; i < 10; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 20));
          }
          expect(
            tester
                .widget<MaterialApp>(find.byType(MaterialApp))
                .onGenerateInitialRoutes,
            isNotNull,
          );
          expect(auth.calls, 1);
          expect(
            find.byType(DesktopWorkspace, skipOffstage: false),
            findsNothing,
          );
          expect(find.byType(PosScreen, skipOffstage: false), findsNothing);
          expect(reads, 0);
          container.read(localeProvider.notifier).state = Locale(
            language == 'en' ? 'ar' : 'en',
          );
          await tester.pump();
          expect(auth.calls, 1);
          expect(reads, 0);
          expect(network.calls, 0);
          expect(
            await tester.runAsync(
              () => AppDatabase.instance.db.query('sale_recovery'),
            ),
            isEmpty,
          );
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          auth.ready.complete(true);
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          container.dispose();
          HttpOverrides.global = previousHttp;
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(window, null);
          await tester.runAsync(() async {
            await AppDatabase.instance.close();
            PathProviderPlatform.instance = previous;
            await temp.delete(recursive: true);
          });
        }
      },
    );
  }

  testWidgets(
    'actual owner switch, Settings language, new customer and first item retain one writable cashier draft',
    (tester) async {
      final previous = PathProviderPlatform.instance;
      late Directory root;
      late ProductEntity product;
      late int cashier;
      await tester.runAsync(() async {
        root = await Directory.systemTemp.createTemp(
          'fictional-cashier-draft-',
        );
        PathProviderPlatform.instance = _Paths(root.path);
        await AppDatabase.instance.init();
        await PreferencesService().ensureTable();
        await PreferencesService().setString('local_sign_in_mode', 'open');
        final db = AppDatabase.instance.db;
        await db.update('shop_profile', {
          'track_stock': 1,
          'base_currency': 'USD',
        }, where: 'id=1');
        await db.update('users', {'username': 'qa-owner'}, where: 'id=1');
        final owner = (await db.query('users', where: 'id=1')).single;
        cashier = await db.insert('users', {
          'username': 'qa-cashier',
          'display_name': 'QA Cashier',
          'role': 'cashier',
          'password_hash': owner['password_hash'],
          'is_active': 1,
        });
        final id = await db.insert('products', {
          'name': 'Fictional Tea',
          'sku': 'DRAFT-TEA',
          'barcode': 'DRAFT-TEA',
          'sell_price': 3,
          'cost_price': 1,
          'stock_qty': 10,
        });
        product = ProductEntity.fromMap(
          (await db.query('products', where: 'id=?', whereArgs: [id])).single,
        );
        await db.insert('products', {
          'name': 'Fictional Coffee',
          'sku': 'DRAFT-COFFEE',
          'barcode': 'DRAFT-COFFEE',
          'sell_price': 4.5,
          'cost_price': 1,
          'stock_qty': 10,
        });
        await File(
          '${root.path}/fictional-preview.png',
        ).writeAsBytes(image.encodePng(image.Image(width: 2, height: 2)));
        ProductService.invalidateGlobalCache();
      });
      PackageInfo.setMockInitialValues(
        appName: 'Fictional POS',
        packageName: 'fictional.pos',
        version: '1',
        buildNumber: '1',
        buildSignature: '',
      );
      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWith((ref) => null),
          localeProvider.overrideWith((ref) => const Locale('ar')),
          printServiceProvider.overrideWithValue(
            _ExportPrinter('${root.path}/fictional-preview.png'),
          ),
          cloudSyncServiceProvider.overrideWithValue(_NoRemote()),
          localStorageHealthProvider.overrideWith((ref) => Stream.value(null)),
          silentUpdateCheckProvider.overrideWith((ref) async => null),
          isOnlineProvider.overrideWith((ref) => Stream.value(false)),
          shopPaymentsProvider.overrideWith((ref) async => const []),
          shopNotificationsProvider.overrideWith(
            (ref) => Stream.value(const []),
          ),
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
      );
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1;
      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(tester.takeException(), isNull);
      }

      Future<List<Map<String, Object?>>> drafts() async =>
          (await tester.runAsync(
            () => AppDatabase.instance.db.query('sale_recovery'),
          ))!;
      try {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const _ActualWorkspace(),
          ),
        );
        await settle();
        await tester.pump(const Duration(seconds: 1));
        await settle();
        expect(container.read(currentUserProvider)?.id, 1);
        final ownerNav = tester.state<NavigatorState>(
          find.byType(WorkspaceNavigator),
        );
        await ownerNav.pushReplacementNamed(Routes.pos);
        await settle();
        expect(find.text('Fictional Tea'), findsOneWidget);
        final ar = AppLocalizations(const Locale('ar'));
        await tester.tap(find.text('Fictional Coffee'));
        await settle();
        await tester.ensureVisible(find.text(ar.tr('checkout')));
        final checkoutButton = find.ancestor(
          of: find.text(ar.tr('checkout')),
          matching: find.byWidgetPredicate((widget) => widget is FilledButton),
        );
        expect(
          tester.widget<FilledButton>(checkoutButton).onPressed,
          isNotNull,
        );
        await tester.tap(find.text(ar.tr('checkout')));
        await _until(
          tester,
          () => find.byType(AlertDialog).evaluate().isNotEmpty,
        );
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.enterText(find.byType(TextField).last, '5');
        await tester.pump();
        await tester.tap(find.widgetWithText(FilledButton, ar.tr('confirm')));
        await _until(
          tester,
          () => find.text(ar.tr('receiptGeneratedTitle')).evaluate().isNotEmpty,
        );
        await tester.tap(find.text(ar.tr('preview')));
        await settle();
        expect(find.text(ar.tr('receiptPreviewTitle')), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close).last);
        await settle();
        await tester.tap(find.widgetWithText(FilledButton, ar.tr('ok')));
        await settle();
        final ownerRows = await drafts();
        expect(ownerRows.single['status'], 'acknowledged');
        expect(container.read(cartProvider), isEmpty);
        // Real switch dialog and local authentication, not a synthetic state assignment.
        await tester.tap(find.byIcon(Icons.switch_account_outlined).first);
        await settle();
        expect(find.byType(PinSwitchDialog), findsOneWidget);
        await tester.tap(
          find.ancestor(
            of: find.textContaining('QA Cashier'),
            matching: find.byType(ChoiceChip),
          ),
        );
        await tester.pump();
        await tester.tap(
          find.text(AppLocalizations(const Locale('ar')).tr('localSelectUser')),
        );
        await settle();
        expect(container.read(currentUserProvider)?.id, cashier);
        await tester.pump(const Duration(seconds: 1));
        await settle();
        // Actual retained settings page and language control.
        final nav = tester.state<NavigatorState>(
          find.byType(WorkspaceNavigator),
        );
        await nav.pushReplacementNamed(Routes.settings, arguments: 'language');
        await settle();
        await tester.tap(find.text('English').first);
        await settle();
        expect(container.read(localeProvider).languageCode, 'en');
        // The visible language-change toast can cover the form's bottom Save button.
        await tester.pump(const Duration(seconds: 9));
        await settle();
        await nav.pushReplacementNamed(Routes.pos);
        await settle();
        final t = AppLocalizations(const Locale('en'));
        await tester.ensureVisible(find.byIcon(Icons.person_add));
        await tester.tap(find.byIcon(Icons.person_add));
        await settle();
        expect(find.byType(CustomerFormScreen), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, t.tr('name')),
          'QA Credit Customer',
        );
        await tester.ensureVisible(find.text(t.tr('save')));
        await tester.tap(find.text(t.tr('save')));
        await _until(
          tester,
          () => find.byType(CustomerFormScreen).evaluate().isEmpty,
        );
        await settle();
        expect(find.byType(CustomerFormScreen), findsNothing);
        expect(
          tester
              .widget<DropdownMenu<int?>>(find.byType(DropdownMenu<int?>))
              .initialSelection,
          1,
        );
        await tester.tap(find.text('Fictional Tea'));
        await settle();
        expect(
          find.textContaining('Draft could not be saved', skipOffstage: false),
          findsNothing,
        );
        final picker = find.widgetWithText(
          DropdownButtonFormField<String>,
          t.tr('paymentMethod'),
        );
        expect(picker, findsOneWidget);
        await tester.ensureVisible(picker);
        await tester.tap(picker);
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.tr('due')).last);
        await settle();
        expect(
          find.textContaining('Draft could not be saved', skipOffstage: false),
          findsNothing,
        );
        expect(find.byType(PosScreen, skipOffstage: false), findsOneWidget);
        var rows = await drafts();
        expect(rows, hasLength(2));
        expect(rows.first['status'], 'acknowledged');
        rows = rows.where((row) => row['user_id'] == cashier).toList();
        expect(rows, hasLength(1));
        expect(rows.single['user_id'], cashier);
        expect(rows.single['status'], 'draft');
        final payload = rows.single['payload_json'] as String;
        expect(payload, contains('"method":"due"'));
        expect(payload, contains('"customerId":1'));
        expect(
          (await tester.runAsync(
            () => AppDatabase.instance.db.query('orders'),
          )),
          hasLength(1),
        );
        expect(
          (await tester.runAsync(
            () => AppDatabase.instance.db.query(
              'products',
              where: 'id=?',
              whereArgs: [product.id],
            ),
          ))!.single['stock_qty'],
          10,
        );
        // Credit checkout must keep the selected customer and collect no money.
        // Transient queued sale/navigation toasts can cover this bottom button.
        // Dismiss that non-financial overlay before the real hit-tested action.
        ScaffoldMessenger.of(
          tester.element(find.byType(PosScreen)),
        ).clearSnackBars();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(t.tr('checkout')));
        await tester.tap(find.text(t.tr('checkout')));
        await _until(
          tester,
          () => find.text(t.tr('receiptGeneratedTitle')).evaluate().isNotEmpty,
        );
        expect(find.text(t.tr('completeOrder')), findsNothing);
        final saved =
            (await tester.runAsync(
              () => AppDatabase.instance.db.query('orders', orderBy: 'id'),
            ))!;
        expect(saved, hasLength(2));
        expect(saved.last['user_id'], cashier);
        expect(saved.last['customer_id'], 1);
        expect(saved.last['payment_method'], 'due');
        expect(saved.last['paid_amount'], 0);
        expect(saved.last['due_amount'], 3);
        expect(
          (await tester.runAsync(
            () => AppDatabase.instance.db.query(
              'order_tenders',
              where: 'order_id=?',
              whereArgs: [saved.last['id']],
            ),
          )),
          isEmpty,
        );
        await tester.tap(find.widgetWithText(FilledButton, t.tr('ok')));
        await settle();
        final closed =
            (await drafts()).where((row) => row['user_id'] == cashier).single;
        expect(closed['id'], rows.single['id']);
        expect(closed['status'], 'acknowledged');
        expect(
          (await tester.runAsync(
            () => AppDatabase.instance.db.query(
              'products',
              where: 'id=?',
              whereArgs: [product.id],
            ),
          ))!.single['stock_qty'],
          9,
        );
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await settle();
        container.dispose();
        await tester.runAsync(() async {
          await AppDatabase.instance.close();
          PathProviderPlatform.instance = previous;
          ProductService.invalidateGlobalCache();
          await root.delete(recursive: true);
        });
        tester.view.reset();
      }
    },
  );
}
