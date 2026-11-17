import 'package:cave_pos/core/services/print_service.dart';
import 'package:cave_pos/core/services/receipt_settings_service.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/services/sale_recovery_service.dart';
import 'package:cave_pos/core/services/order_service.dart';
import 'package:cave_pos/features/sales/pos_screen.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.root);
  final String root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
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
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final mode in [
    'uncertain',
    'completed',
    'draft',
    'unpaid',
    'checkout',
  ]) {
    final completed = mode == 'completed';
    testWidgets('recovery UI: $mode', (tester) async {
      final previous = PathProviderPlatform.instance;
      late Directory root;
      late ProductEntity product;
      final recovery = SaleRecoveryService();
      await tester.runAsync(() async {
        root = await Directory.systemTemp.createTemp('pos_recovery_ui_');
        PathProviderPlatform.instance = _Paths(root.path);
        await AppDatabase.instance.init();
        final db = AppDatabase.instance.db;
        final id = await db.insert('products', {
          'name': 'Fake recovery product',
          'sku': 'TEST',
          'barcode': 'TEST',
          'sell_price': 5,
          'cost_price': 2,
          'stock_qty': 10,
        });
        product = ProductEntity.fromMap(
          (await db.query('products', where: 'id=?', whereArgs: [id])).single,
        );
        final base = (await db.query('shop_profile')).first['base_currency'];
        await recovery.saveDraft(
          id: 'test-sale',
          userId: 1,
          revision: 1,
          payload: {
            'items': [
              {
                'product': product.toMap(),
                'qty': 2,
                'unitPrice': 5,
                'discount': 0,
                'note': null,
              },
            ],
            'customerId': null,
            'discount': 0,
            'tax': 0,
            'method': 'cash',
            'currency': base,
          },
        );
        if (mode != 'draft' && mode != 'checkout') {
          await recovery.markPaymentUncertain(
            id: 'test-sale',
            userId: 1,
            expectedRevision: 1,
          );
        }
        await db.update(
          'products',
          {'sell_price': 9},
          where: 'id=?',
          whereArgs: [id],
        );
        if (completed) {
          await OrderService().createOrder(
            items: [CartItem(product: product, qty: 2, unitPrice: 5)],
            userId: 1,
            discountAmount: 0,
            taxAmount: 0,
            paidAmount: 10,
            paymentMethod: 'cash',
            currencyCode: base as String,
            exchangeRate: 1,
            recoveryOperationId: 'test-sale',
            recoveryRevision: 1,
            recoveryReviewed: true,
          );
        }
      });
      PackageInfo.setMockInitialValues(
        appName: 'QA',
        packageName: 'qa',
        version: '1',
        buildNumber: '1',
        buildSignature: '',
      );
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      final printer = _NoPrint();
      final container = ProviderContainer(
        overrides: [
          printServiceProvider.overrideWithValue(printer),
          currentUserProvider.overrideWith(
            (ref) => const UserSession(
              id: 1,
              username: 'fake',
              displayName: 'Fake',
              role: 'owner',
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('en'),
            supportedLocales: supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const PosScreen(),
          ),
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 15; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump(const Duration(milliseconds: 30));
        }
      }

      await settle();
      if (completed) {
        expect(find.text('Sale already completed'), findsOneWidget);
        await tester.tap(find.text('Understood'));
        await settle();
        await tester.runAsync(() async {
          expect(
            (await recovery.load(id: 'test-sale', userId: 1)).status,
            'acknowledged',
          );
          expect((await AppDatabase.instance.db.query('orders')).length, 1);
        });
        expect(container.read(cartProvider), isEmpty);
      } else if (mode == 'draft' || mode == 'unpaid' || mode == 'checkout') {
        if (mode == 'unpaid') {
          expect(find.text('Check the payment first'), findsOneWidget);
          await tester.tap(find.text('Checked: no payment received'));
          await settle();
        }
        final cart = container.read(cartProvider);
        expect(cart.single.unitPrice, 5);
        expect(cart.single.qty, 2);
        expect(cart.single.product.sellPrice, 9);
        container.read(cartProvider.notifier).updateQty(product.id, 3);
        await settle();
        await tester.runAsync(() async {
          final record = await recovery.load(id: 'test-sale', userId: 1);
          expect(record.status, 'draft');
          expect((record.payload['items'] as List).single['qty'], 3);
          expect(await AppDatabase.instance.db.query('orders'), isEmpty);
        });
      } else {
        expect(find.text('Check the payment first'), findsOneWidget);
        await tester.tap(find.text('Keep blocked'));
        await settle();
        expect(find.text('Review again'), findsOneWidget);
        await tester.runAsync(() async {
          expect(
            (await recovery.load(id: 'test-sale', userId: 1)).status,
            'payment_review',
          );
          expect(await AppDatabase.instance.db.query('orders'), isEmpty);
        });
      }
      if (mode == 'checkout') {
        final t = AppLocalizations(const Locale('en'));
        await tester.ensureVisible(find.text(t.tr('checkout')));
        await tester.tap(find.text(t.tr('checkout')));
        await settle();
        expect(find.text(t.tr('completeOrder')), findsOneWidget);
        await tester.runAsync(() async {
          expect(
            (await recovery.load(id: 'test-sale', userId: 1)).status,
            'payment_review',
          );
        });
        await tester.tap(find.text(t.tr('confirm')));
        // Real SQLite work is outside the fake widget clock. The receipt can
        // be committed before createOrder returns to acknowledge it and clear
        // the cart, especially while the full matrix shares the host. Wait
        // for those actual outcomes without re-tapping or relaxing assertions.
        for (var attempt = 0; attempt < 80; attempt++) {
          final acknowledged = await tester.runAsync(() async {
            final record = await recovery.load(id: 'test-sale', userId: 1);
            return record.status == 'acknowledged';
          });
          if (acknowledged == true &&
              container.read(cartProvider).isEmpty &&
              printer.calls == 1) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.runAsync(() async {
          expect(
            (await recovery.load(id: 'test-sale', userId: 1)).status,
            'acknowledged',
          );
          expect((await AppDatabase.instance.db.query('orders')).length, 1);
        });
        expect(container.read(cartProvider), isEmpty);
        expect(printer.calls, 1);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await tester.runAsync(() async {
        await AppDatabase.instance.close();
        PathProviderPlatform.instance = previous;
        await root.delete(recursive: true);
      });
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }
}
