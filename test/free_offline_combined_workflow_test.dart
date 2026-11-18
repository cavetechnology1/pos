// Synthetic service acceptance against a real temporary SQLite database.
// Close/reopen and backup restore are not OS restart, power-cut, installer,
// hardware-printer or live payment acceptance.
import 'dart:convert';
import 'dart:io';

import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/app_info_service.dart';
import 'package:cave_pos/core/services/auth_service.dart';
import 'package:cave_pos/core/services/backup_service.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/cloud_typed_entitlement.dart';
import 'package:cave_pos/core/services/customer_service.dart';
import 'package:cave_pos/core/services/inventory_service.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/order_service.dart';
import 'package:cave_pos/core/services/pos_product_boundary.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/print_service.dart';
import 'package:cave_pos/core/services/product_service.dart';
import 'package:cave_pos/core/services/receipt_settings_service.dart';
import 'package:cave_pos/core/services/sale_return_service.dart';
import 'package:cave_pos/core/services/shop_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.root);
  final String root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
}

class _NoHttp extends HttpOverrides {
  int attempts = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    attempts++;
    throw StateError('The free offline workflow must not construct HttpClient');
  }
}

class _LicenseState implements CloudLicenseStateStore {
  CloudLicenseState? value;
  @override
  Future<CloudLicenseState?> load(String scope) async => value;
  @override
  Future<bool> compareAndSwap(
    String scope,
    CloudLicenseState expected,
    CloudLicenseState next,
  ) async {
    if (!identical(value, expected) || value?.scope != scope) return false;
    value = next;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late PathProviderPlatform previousPaths;
  late HttpOverrides? previousHttp;
  late _NoHttp noHttp;
  setUp(() async {
    previousPaths = PathProviderPlatform.instance;
    previousHttp = HttpOverrides.current;
    root = await Directory.systemTemp.createTemp('free_offline_combined_');
    PathProviderPlatform.instance = _Paths(root.path);
    noHttp = _NoHttp();
    HttpOverrides.global = noHttp;
    expect(() => HttpClient(), throwsStateError);
    expect(
      noHttp.attempts,
      1,
      reason: 'The network guard must actually intercept',
    );
    noHttp.attempts = 0;
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Cave POS',
      packageName: 'technology.cave.pos',
      version: '1.2.1',
      buildNumber: '5',
      buildSignature: '',
    );
    await AppInfoService.initialize();
    await AppDatabase.instance.init();
    await PreferencesService().ensureTable();
    ProductService.invalidateGlobalCache();
  });
  tearDown(() async {
    try {
      await AppDatabase.instance.close();
      ProductService.invalidateGlobalCache();
    } finally {
      PathProviderPlatform.instance = previousPaths;
      HttpOverrides.global = previousHttp;
      await root.delete(recursive: true);
    }
  });

  Future<void> reopen() async {
    await AppDatabase.instance.close();
    await AppDatabase.instance.init();
    await PreferencesService().ensureTable();
  }

  Future<Map<String, List<Map<String, Object?>>>> capture() async => {
    for (final table in [
      'users',
      'customers',
      'products',
      'orders',
      'order_items',
      'order_tenders',
      'sale_returns',
      'sale_return_items',
      'stock_movements',
    ])
      table: await AppDatabase.instance.db.query(
        table,
        orderBy:
            table == 'sale_return_items' ? 'return_id, order_item_id' : 'id',
      ),
  };

  for (final denial in ['unavailable', 'invalid', 'expired']) {
    test(
      'free till sells, receipts, returns, reopens and restores with Cloud $denial',
      () async {
        expect(PosProductBoundary.legacyShopsEnabled, false);
        final fixture =
            jsonDecode(
                  await File(
                    'test/fixtures/cloud-offline-v2-node.json',
                  ).readAsString(),
                )
                as Map<String, dynamic>;
        expect(fixture['fixtureOnly'], true);
        expect(fixture['noPaymentEvidence'], true);
        final decoded = fixture['decoded'] as Map<String, dynamic>;
        final envelope = Map<String, dynamic>.from(fixture['envelope'] as Map);
        if (denial == 'invalid') {
          final signature = envelope['signature'] as String;
          envelope['signature'] =
              (signature.startsWith('A') ? 'B' : 'A') + signature.substring(1);
        }
        var envelopeReads = 0;
        final state = _LicenseState();
        final adapter = CloudTypedEntitlement(
          publicKey: base64Url.decode(
            base64Url.normalize(fixture['publicKeyRawBase64Url'] as String),
          ),
          keyId: envelope['keyId'] as String,
          issuer: decoded['issuer'] as String,
          expected: {
            for (final k in ['organization', 'product', 'instance', 'device'])
              k: decoded[k] as String,
          },
          maxLeaseMs: 3000,
          maxGraceMs: 1000,
          knownFeatures: {'reports'},
          knownQuantities: {'cashiers', 'products'},
          state: state,
          readEnvelope: () async {
            envelopeReads++;
            if (denial == 'unavailable') {
              throw StateError('Synthetic missing Cloud state');
            }
            return envelope;
          },
          now: () => denial == 'expired' ? 5000 : 2000,
          isCurrent: () => true,
        );
        state.value = CloudLicenseState(
          scope: adapter.scope,
          version: 0,
          highestRevision: null,
          payloadDigest: null,
          lastSeenAt: 1000,
          revoked: false,
        );
        final license = LicenseService(cloudEntitlement: adapter);
        final auth = AuthService(license: license);
        final owner = await auth.completeFirstRunSetup(
          displayName: 'Synthetic owner',
          username: 'offline-owner',
          password: '',
          signInMode: 'open',
          shopName: 'Synthetic Market متجر',
        );
        await auth.createUser(
          username: 'offline-cashier',
          displayName: 'Synthetic cashier',
          role: 'cashier',
          password: '',
        );
        final cashier = (await auth.listUsers()).singleWhere(
          (u) => u.role == 'cashier',
        );
        final cloud = CloudSyncService();
        final products = ProductService(cloud, license);
        final profile = await ShopService().getProfile();
        await InventoryService(cloud).configureLocalTracking(
          actorId: owner.id,
          enabled: true,
          reviewed: true,
        );
        await products.create(
          ProductEntity(
            id: 0,
            name: 'Synthetic Tea شاي',
            sku: 'OFFLINE-TEA',
            barcode: 'OFFLINE-TEA',
            costPrice: 2,
            sellPrice: 5,
            stockQty: 10,
            lowStockThreshold: 1,
            currencyCode: profile.baseCurrency,
          ),
          actorId: owner.id,
        );
        await CustomerService(
          cloud,
          license,
        ).create(const CustomerEntity(id: 0, name: 'Synthetic customer زبون'));
        expect(
          envelopeReads,
          0,
          reason: 'The free owner, cashier and catalog need no Cloud evidence',
        );
        expect(await license.canUseCloudPaidFeature('reports'), false);
        expect(await license.localLimits(), LicenseService.freeTierLimits);
        await expectLater(
          auth.createUser(
            username: 'extra-cashier',
            displayName: 'Extra',
            role: 'cashier',
            password: '',
          ),
          throwsStateError,
        );
        expect(
          (await auth.listUsers()).where((u) => u.isActive),
          hasLength(2),
          reason: 'Retain the owner plus one free employee policy',
        );
        final item = (await products.findBySku('OFFLINE-TEA'))!;
        final orders = OrderService();
        Future<OrderEntity> sell(int quantity) => orders.createOrder(
          items: [
            CartItem(product: item, qty: quantity.toDouble(), unitPrice: 5),
          ],
          userId: cashier.id,
          discountAmount: 0,
          taxAmount: 0,
          paidAmount: quantity * 5.0,
          paymentMethod: 'cash',
          currencyCode: profile.baseCurrency,
          exchangeRate: 1,
        );
        final sale = await sell(2);
        final original = (await AppDatabase.instance.db.query('orders')).single;
        expect(sale.totalAmount, 10);
        final items = await orders.getItems(sale.id),
            tenders = await orders.getTenders(sale.id);
        for (final rtl in [false, true]) {
          final receipt = await PrintService().receiptPdfBytes(
            sale: sale,
            items: items,
            tenders: tenders,
            shop: profile,
            receiptSettings: const ReceiptSettings(),
            receiptTexts: ReceiptTexts(isRtl: rtl),
          );
          expect(ascii.decode(receipt.take(5).toList()), '%PDF-');
          expect(receipt.length, greaterThan(1000));
        }
        final returns = SaleReturnService();
        final lines = [ReturnLine(items.single.id, 1, restock: true)];
        await expectLater(
          returns.quote(actorId: cashier.id, orderId: sale.id, lines: lines),
          throwsStateError,
        );
        final quote = await returns.quote(
          actorId: owner.id,
          orderId: sale.id,
          lines: lines,
        );
        expect(quote.amount, 5);
        Future<Map<String, Object?>> returnOnce() => returns.record(
          operationId: 'offline-return',
          actorId: owner.id,
          orderId: sale.id,
          lines: lines,
          reason: 'Synthetic item returned',
          method: 'cash',
          expectedAmount: quote.amount,
        );
        final credit = await returnOnce();
        expect((await returnOnce())['id'], credit['id']);
        expect(
          (await AppDatabase.instance.db.query('orders')).single,
          original,
        );
        expect(
          (await AppDatabase.instance.db.query('products')).single['stock_qty'],
          9,
        );
        final before = await capture();
        await reopen();
        expect(await capture(), before);
        final backups = BackupService();
        final backup = await backups.createBackup();
        expect(await File(backup).exists(), true);
        await sell(1);
        expect(await AppDatabase.instance.db.query('orders'), hasLength(2));
        await backups.restoreBackup(backup);
        expect(
          await capture(),
          before,
          reason:
              'Restore all sale, tender, credit, staff and inventory rows exactly',
        );
        await reopen();
        expect(await capture(), before);
        expect(
          (await AuthService().loginWithoutAuthentication(
            userId: cashier.id,
          ))?.id,
          cashier.id,
        );
        expect(await cloud.getLinkedShopId(), isNull);
        expect(await cloud.getLinkedEmail(), isNull);
        expect(await cloud.isSyncEnabled(), false);
        expect(
          noHttp.attempts,
          0,
          reason:
              'No HttpClient was constructed during any free local operation',
        );
      },
    );
  }
}
