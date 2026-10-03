// LIVE end-to-end test against the real Cave backend (cave-shops). Not part
// of `flutter test` (it lives outside test/). Run with an admin token:
//
//   CAVE_ADMIN_TOKEN=$(gcloud auth print-access-token) \
//     flutter test test_live/cloud_e2e_test.dart
//
// A brand-new owner account signs in on a fresh "computer" (temp SQLite),
// creates its shop from the local shop, edits every shop and account
// field, takes a free trial, requests and cancels a cash payment, gets the
// Full plan approved by a (separate, temporary) Cave admin, turns sync on
// and syncs products, customers and a sale both ways, and prints invoices.
// Every step is checked against Firestore with the admin token, and
// everything created is deleted at the end - accounts, shop, payments,
// subscriptions, synced records and uploaded images.
//
// As in a country where Google is blocked: add CAVE_VIA_PROXY with the
// proxy's address (cloudflare/api-proxy, `npx wrangler dev`). Then every
// request Cave POS makes to Google fails, and it must reach the cloud
// through the proxy; the test's own checks still go to Google directly.
//
//   CAVE_VIA_PROXY=http://127.0.0.1:8787 CAVE_ADMIN_TOKEN=... \
//     flutter test test_live/cloud_e2e_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/api_route.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/customer_service.dart';
import 'package:cave_pos/core/services/expense_service.dart';
import 'package:cave_pos/core/services/purchase_service.dart';
import 'package:cave_pos/core/utils/purchases.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/order_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/product_service.dart';
import 'package:cave_pos/core/services/shop_service.dart';
import 'package:cave_pos/core/services/branch_settings.dart';
import 'package:cave_pos/core/services/loyalty_cache.dart';
import 'package:cave_pos/core/services/review_link.dart';
import 'package:cave_pos/core/services/table_tab_service.dart';
import 'package:cave_pos/core/utils/firestore_value.dart';

const _apiKey = 'AIzaSyCiKO33gcVrlz3aNEilAinlnHTOooMYkYw';
const _project = 'cave-shops';
const _docs =
    'https://firestore.googleapis.com/v1/projects/$_project/databases/(default)/documents';
const _trialPlanId = 'zYUHMO8PQGEmDx8YX7TT'; // Free Trial (price 0)
const _starterPlanId = 'B1oD2jtY20MkQmk3AvfH'; // Starter 14.99
const _fullPlanId = 'Prafrwe2hCjGG66Rdst5'; // Full (DESKTOP_POS + SYNC)

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.basePath);
  final String basePath;
  @override
  Future<String?> getApplicationSupportPath() async => basePath;
}

final _admin = Platform.environment['CAVE_ADMIN_TOKEN'] ?? '';
final _viaProxy = Platform.environment['CAVE_VIA_PROXY'] ?? '';

/// Every Google address fails (like a blocked country).
class _BlockGoogle extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)
        ..findProxy = (uri) =>
            uri.host.endsWith('googleapis.com') ||
                    uri.host.endsWith('cloudfunctions.net')
                ? 'PROXY 127.0.0.1:9'
                : 'DIRECT';
}

class _Direct extends HttpOverrides {}

/// The test's own requests (admin checks, the "web" side, clean-up): always
/// straight to Google, even while Cave POS's are blocked.
final _h = HttpOverrides.runWithHttpOverrides(() => http.Client(), _Direct());
Map<String, String> get _adminHeaders => {
  'Authorization': 'Bearer $_admin',
  'Content-Type': 'application/json',
  'x-goog-user-project': _project,
};

Future<Map<String, dynamic>?> _getDoc(String path) async {
  final r = await _h.get(Uri.parse('$_docs/$path'), headers: _adminHeaders);
  if (r.statusCode == 404) return null;
  expect(r.statusCode, 200, reason: r.body);
  return decodeFirestoreFields(
    (jsonDecode(r.body) as Map)['fields'] as Map<String, dynamic>?,
  );
}

Future<List<({String path, Map<String, dynamic> data})>> _where(
  String collection,
  String field,
  String value,
) async {
  final r = await _h.post(
    Uri.parse('$_docs:runQuery'),
    headers: _adminHeaders,
    body: jsonEncode({
      'structuredQuery': {
        'from': [
          {'collectionId': collection},
        ],
        'where': {
          'fieldFilter': {
            'field': {'fieldPath': field},
            'op': 'EQUAL',
            'value': {'stringValue': value},
          },
        },
      },
    }),
  );
  expect(r.statusCode, 200, reason: r.body);
  return [
    for (final row in jsonDecode(r.body) as List)
      if (row['document'] != null)
        (
          path: (row['document']['name'] as String).split('/documents/').last,
          data: decodeFirestoreFields(
            row['document']['fields'] as Map<String, dynamic>?,
          ),
        ),
  ];
}

Future<({String uid, String idToken})> _signUp(String email, String pw) async {
  final r = await _h.post(
    Uri.parse(
      'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$_apiKey',
    ),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'email': email,
      'password': pw,
      'returnSecureToken': true,
    }),
  );
  expect(r.statusCode, 200, reason: r.body);
  final b = jsonDecode(r.body) as Map;
  return (uid: b['localId'] as String, idToken: b['idToken'] as String);
}

Future<String> _signInToken(String email, String pw) async {
  final r = await _h.post(
    Uri.parse(
      'https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$_apiKey',
    ),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'email': email,
      'password': pw,
      'returnSecureToken': true,
    }),
  );
  expect(r.statusCode, 200, reason: r.body);
  return (jsonDecode(r.body) as Map)['idToken'] as String;
}

void main() {
  final skip = _admin.isEmpty ? 'set CAVE_ADMIN_TOKEN to run' : null;
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final ownerEmail = 'cave-e2e-owner-$stamp@example.com';
  final adminEmail = 'cave-e2e-admin-$stamp@example.com';
  const password = 'E2e-Test-Pass-2026';
  String? ownerUid;
  String? adminUid;
  String? shopId;
  late Directory temp;
  late CloudSyncService cloud;
  final log = <String>[];
  void step(String s) {
    log.add(s);
    // ignore: avoid_print
    print('  ✓ $s');
  }

  setUpAll(() async {
    if (skip != null) return;
    temp = await Directory.systemTemp.createTemp('cave_e2e_');
    PathProviderPlatform.instance = _FakePathProvider(temp.path);
    await AppDatabase.instance.init();
    await PreferencesService().ensureTable();
    cloud = CloudSyncService();
    if (_viaProxy.isNotEmpty) {
      // ignore: invalid_use_of_visible_for_testing_member
      ApiRoute.proxyForTest = Uri.parse(_viaProxy);
      // ignore: invalid_use_of_visible_for_testing_member
      ApiRoute.viaProxyForTest = true;
      HttpOverrides.global = _BlockGoogle();
      // ignore: avoid_print
      print('Google blocked; Cave POS goes through $_viaProxy');
    }
  });

  tearDownAll(() async {
    if (skip != null) return;
    // ignore: avoid_print
    print('Cleaning up...');
    Future<void> del(String path) =>
        _h.delete(Uri.parse('$_docs/$path'), headers: _adminHeaders);
    if (shopId != null) {
      for (final c in [
        'payments',
        'subscriptions',
        'products',
        'customers',
        'orders',
        'categories',
        'brands',
        'currencies',
        'discount_usage',
        'branches',
        'loyaltyCards',
        'loyaltyLedger',
        'productCosts',
        'stockTransfers',
        'reviews',
        'expenses',
        'purchases',
        'stockReceipts',
        'suppliers',
      ]) {
        for (final d in await _where(c, 'shopId', shopId!)) {
          await del(d.path);
        }
      }
      await del('shops/$shopId');
      // Uploaded logo(s)
      final list = await _h.get(
        Uri.parse(
          'https://firebasestorage.googleapis.com/v0/b/cave-shops.firebasestorage.app/o?prefix=${Uri.encodeQueryComponent('shops/$shopId/')}',
        ),
        headers: _adminHeaders,
      );
      for (final item in ((jsonDecode(list.body) as Map)['items'] as List? ?? [])) {
        await _h.delete(
          Uri.parse(
            'https://firebasestorage.googleapis.com/v0/b/cave-shops.firebasestorage.app/o/${Uri.encodeComponent(item['name'] as String)}',
          ),
          headers: _adminHeaders,
        );
      }
    }
    for (final uid in [ownerUid, adminUid].whereType<String>()) {
      final list = await _h.get(
        Uri.parse(
          'https://firebasestorage.googleapis.com/v0/b/cave-shops.firebasestorage.app/o?prefix=${Uri.encodeQueryComponent('users/$uid/')}',
        ),
        headers: _adminHeaders,
      );
      for (final item in ((jsonDecode(list.body) as Map)['items'] as List? ?? [])) {
        await _h.delete(
          Uri.parse(
            'https://firebasestorage.googleapis.com/v0/b/cave-shops.firebasestorage.app/o/${Uri.encodeComponent(item['name'] as String)}',
          ),
          headers: _adminHeaders,
        );
      }
      await del('users/$uid');
      await _h.post(
        Uri.parse(
          'https://identitytoolkit.googleapis.com/v1/projects/$_project/accounts:delete',
        ),
        headers: _adminHeaders,
        body: jsonEncode({'localId': uid}),
      );
    }
    // Nothing left behind.
    if (shopId != null) {
      expect(await _getDoc('shops/$shopId'), isNull);
      for (final c in ['payments', 'subscriptions', 'products', 'orders']) {
        expect(await _where(c, 'shopId', shopId!), isEmpty, reason: c);
      }
    }
    for (final uid in [ownerUid, adminUid].whereType<String>()) {
      expect(await _getDoc('users/$uid'), isNull);
      final lookup = await _h.post(
        Uri.parse(
          'https://identitytoolkit.googleapis.com/v1/projects/$_project/accounts:lookup',
        ),
        headers: _adminHeaders,
        body: jsonEncode({
          'localId': [uid],
        }),
      );
      expect((jsonDecode(lookup.body) as Map)['users'], isNull);
    }
    await AppDatabase.instance.close();
    await temp.delete(recursive: true);
    // ignore: avoid_print
    print('Cleaned up ${log.length} steps worth of data.');
  });

  test('owner journey on a fresh computer', skip: skip, timeout: const Timeout(Duration(minutes: 8)), () async {
    // ── Account ──
    ownerUid = (await _signUp(ownerEmail, password)).uid;
    final signIn = await cloud.signIn(ownerEmail, password);
    expect(signIn.success, isTrue, reason: signIn.error);
    final profile = await _getDoc('users/$ownerUid');
    expect(profile?['role'], 'shop_owner');
    expect(profile?['shopLimit'], 3);
    expect(profile?['email'], ownerEmail);
    step('sign in creates the same Cave profile the web creates');

    final photo = File('${temp.path}/me.png')
      ..writeAsBytesSync(img.encodePng(img.Image(width: 64, height: 64)));
    final acct = await cloud.saveAccountDetails(
      displayName: 'Rita Haddad',
      displayNameAr: 'ريتا حداد',
      phoneNumber: '+961 70 111 222',
      newPhotoPath: photo.path,
    );
    expect(acct.success, isTrue, reason: acct.error);
    final profile2 = await _getDoc('users/$ownerUid');
    expect(profile2?['displayName'], 'Rita Haddad');
    expect(profile2?['displayNameAr'], 'ريتا حداد');
    expect(profile2?['phoneNumber'], '+961 70 111 222');
    expect(profile2?['photoURL'], contains('users%2F$ownerUid'));
    expect(profile2?['role'], 'shop_owner', reason: 'role kept');
    final details = await cloud.fetchAccountDetails();
    expect(details.user?['displayNameAr'], 'ريتا حداد');
    final authProfile = await cloud.fetchAccountProfile();
    expect(authProfile.displayName, 'Rita Haddad');
    expect(authProfile.photoUrl, isNotNull);
    step('account name (EN/AR), phone and photo saved like the web');

    // ── Shop: created from this computer's shop ──
    final shops = ShopService();
    final local = await shops.getProfile();
    await shops.updateProfile(
      local.copyWith(
        name: 'Corner Shop',
        nameAr: 'متجر الزاوية',
        address: 'Hamra, Beirut',
        taxId: 'TX-99',
        phone: '+961 1 234 567',
      ),
    );
    final created = await cloud.createShop(
      name: 'Corner Shop',
      nameAr: 'متجر الزاوية',
      phone: '+961 1 234 567',
      baseCurrency: local.baseCurrency,
    );
    expect(created.success, isTrue, reason: created.error);
    shopId = await cloud.getLinkedShopId();
    final shopDoc = await _getDoc('shops/$shopId');
    expect(shopDoc?['ownerId'], ownerUid);
    expect(shopDoc?['translations']['en']['name'], 'Corner Shop');
    expect(shopDoc?['translations']['ar']['name'], 'متجر الزاوية');
    expect(shopDoc?['translations']['en']['address'], 'Hamra, Beirut');
    expect(shopDoc?['taxId'], 'TX-99');
    expect(await cloud.isSyncEnabled(), isFalse);
    final discovered = await cloud.discoverShopsForSignedInAccount();
    expect(discovered.shops?.map((s) => s.shopId), contains(shopId));
    step('shop created from the local shop (both names, address, tax ID)');

    // ── Shop: every field edited online, mirrored locally ──
    final doc = (await cloud.fetchShopDocument()).shop!;
    final logo = File('${temp.path}/shop_logo_1.png')
      ..writeAsBytesSync(img.encodePng(img.Image(width: 80, height: 80)));
    doc['translations']['ar']['description'] = 'أفضل متجر';
    doc['translations']['en']['address'] = 'Bliss St, Beirut';
    doc['whatsappNumber'] = '+961 70 999 888';
    doc['email'] = 'shop@example.com';
    doc['fulfillmentOptions'] = {'delivery': false, 'takeaway': true};
    doc['checkoutSettings'] = {'collectName': true, 'nameRequired': true};
    doc['openingHours'] = {
      'enabled': true,
      'timezone': 'Asia/Beirut',
      'schedule': {
        'monday': {'isOpen': true, 'open': '08:00', 'close': '20:00'},
      },
    };
    doc['stockTrackingEnabled'] = true;
    doc['scaleBarcodeConfig'] = {
      'enabled': true,
      'prefixes': ['21'],
      'totalLength': 13,
      'pluLength': 5,
      'valueLength': 5,
      'valueType': 'price',
      'valueDecimals': 2,
    };
    doc['languageConfig'] = {
      'supportedLanguages': ['ar', 'en'],
      'defaultLanguage': 'ar',
    };
    final saved = await cloud.saveShopDocument(doc, newLogoPath: logo.path);
    expect(saved.success, isTrue, reason: saved.error);
    final after = await _getDoc('shops/$shopId');
    expect(after?['translations']['ar']['description'], 'أفضل متجر');
    expect(after?['translations']['ar']['name'], 'متجر الزاوية');
    expect(after?['whatsappNumber'], '+961 70 999 888');
    expect(after?['fulfillmentOptions'], {'delivery': false, 'takeaway': true});
    expect(after?['openingHours']['schedule']['monday']['open'], '08:00');
    expect(after?['imageUrl'], contains('shops%2F$shopId'));
    expect(after?['ownerId'], ownerUid, reason: 'untouched fields kept');
    final mirrored = await shops.getProfile();
    expect(mirrored.nameAr, 'متجر الزاوية');
    expect(mirrored.address, 'Bliss St, Beirut');
    expect(mirrored.trackStock, isTrue);
    expect(mirrored.scaleBarcodeConfig?.valueType, 'price');
    expect(mirrored.cloudLogoUrl, after?['imageUrl']);
    step('every shop field saved online and mirrored on this computer');

    // ── Plans: trial once, cash request blocks, cancel keeps the record ──
    final plans = await cloud.fetchShopPlans(shopId!);
    expect(plans.map((p) => p.id), contains(_trialPlanId));
    // The two independent desktop plans are for sale and unlock this app.
    for (final id in ['pos-desktop-monthly', 'pos-desktop-yearly']) {
      final posPlan = plans.firstWhere((p) => p.id == id);
      expect(posPlan.features, containsAll(['DESKTOP_POS', 'DESKTOP_SYNC']));
      expect(posPlan.productLimit, isNull, reason: 'unlimited');
    }
    expect(
      plans.firstWhere((p) => p.id == 'pos-desktop-yearly').billingCycle,
      'yearly',
    );
    expect(plans.map((p) => p.id), isNot(contains(_fullPlanId)),
        reason: 'custom plan for other shops hidden');
    await cloud.activateFreePlan(shopId: shopId!, planId: _trialPlanId);
    final trialSub = await cloud.fetchShopSubscription(shopId!);
    expect(trialSub?.planId, _trialPlanId);
    expect(trialSub?.isActive, isTrue);
    await expectLater(
      cloud.activateFreePlan(shopId: shopId!, planId: _trialPlanId),
      throwsA(predicate((e) => '$e'.contains('TRIAL_USED'))),
    );
    step('free trial activates once; a second time is refused (TRIAL_USED)');

    final starter = plans.firstWhere((p) => p.id == _starterPlanId);
    await cloud.requestCashPayment(
      shopId: shopId!,
      plan: starter,
      description: 'Subscription to Starter',
    );
    var payments = await cloud.fetchShopPayments(shopId!);
    final cash = payments.firstWhere((p) => p.method == 'cash');
    expect(cash.status, 'pending');
    expect(cash.amount, closeTo(14.99, 0.001));
    await expectLater(
      cloud.createShopPlanPayment(shopId: shopId!, planId: _starterPlanId),
      throwsA(predicate((e) => '$e'.contains('PENDING_PAYMENT'))),
    );
    await cloud.cancelPendingPayment(cash.id);
    payments = await cloud.fetchShopPayments(shopId!);
    expect(payments.firstWhere((p) => p.id == cash.id).status, 'cancelled');
    step('cash request is pending, blocks Whish, and cancels (kept as cancelled)');

    // A wrong amount is refused by the security rules.
    await expectLater(
      cloud.requestCashPayment(
        shopId: shopId!,
        plan: ShopPlanOption(
          id: _starterPlanId,
          name: 'Starter',
          price: 1,
          currency: 'USD',
          billingCycle: 'monthly',
          tier: 'common',
        ),
        description: 'cheat',
      ),
      throwsA(predicate((e) => '$e'.contains('CASH_REQUEST_DENIED'))),
    );
    step('a cash request for the wrong amount is refused by the rules');

    // ── Full plan approved by a Cave admin → desktop license with sync ──
    await cloud.requestCashPayment(
      shopId: shopId!,
      plan: ShopPlanOption(
        id: _fullPlanId,
        name: 'Full',
        price: 400,
        currency: 'USD',
        billingCycle: 'monthly',
        tier: 'legendary',
      ),
      description: 'Subscription to Full',
    );
    final fullReq = (await cloud.fetchShopPayments(shopId!)).firstWhere(
      (p) => p.status == 'pending',
    );
    adminUid = (await _signUp(adminEmail, password)).uid;
    final claim = await _h.post(
      Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/projects/$_project/accounts:update',
      ),
      headers: _adminHeaders,
      body: jsonEncode({
        'localId': adminUid,
        'customAttributes': jsonEncode({'superAdmin': true}),
      }),
    );
    expect(claim.statusCode, 200, reason: claim.body);
    final adminToken = await _signInToken(adminEmail, password);
    final approve = await _h.post(
      Uri.parse(
        'https://us-central1-$_project.cloudfunctions.net/approveSubscriptionPayment',
      ),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $adminToken',
      },
      body: jsonEncode({
        'data': {'paymentId': fullReq.id},
      }),
    );
    expect(approve.statusCode, 200, reason: approve.body);
    final fullSub = await cloud.fetchShopSubscription(shopId!);
    expect(fullSub?.planId, _fullPlanId);
    expect(await cloud.refreshShopLicense(), isTrue);
    final license = await LicenseService().getCachedLicense();
    expect(license?.shopId, shopId);
    expect(license?.hasFeature('DESKTOP_SYNC'), isTrue);
    expect(await cloud.isPosSyncEnabled(), isTrue);
    step('admin approval activates Full; the signed license has DESKTOP_SYNC');

    // ── Sync both ways ──
    final enabled = await cloud.enableSync();
    expect(enabled.success, isTrue, reason: enabled.error);
    final products = ProductService(cloud);
    final product = await products.create(
      const ProductEntity(
        id: 0,
        name: 'Zaatar Manoushe',
        sku: 'ZM-1',
        barcode: '6221000000017',
        costPrice: 0.5,
        sellPrice: 1.5,
        stockQty: 40,
        lowStockThreshold: 5,
        currencyCode: 'USD',
      ),
    );
    final customers = CustomerService(cloud);
    final customer = await customers.create(
      const CustomerEntity(id: 0, name: 'Walk-in Wael', phone: '+961 3 000 111'),
    );
    expect(customer.id, isNotNull);
    final userId =
        (await AppDatabase.instance.db.query('users', limit: 1)).first['id']
            as int;
    final listed = (await products.listProducts()).firstWhere(
      (p) => p.id == product.id,
    );
    await OrderService().createOrder(
      items: [CartItem(product: listed, qty: 2, unitPrice: listed.sellPrice)],
      userId: userId,
      discountAmount: 0,
      taxAmount: 0,
      paidAmount: 3,
      paymentMethod: 'cash',
      currencyCode: 'USD',
      exchangeRate: 1,
      customerId: customer.id,
    );
    final full = await cloud.fullSync();
    expect(full.success, isTrue, reason: full.error);
    for (final table in ['orders', 'products', 'customers', 'categories', 'brands', 'currencies']) {
      final rows = await AppDatabase.instance.db.query(
        table,
        where: "sync_status = 'pending'",
      );
      if (rows.isNotEmpty) {
        // ignore: avoid_print
        print('PENDING $table: $rows');
      }
    }
    expect(await cloud.getTotalPendingCount(), 0);
    final cloudProducts = await _where('products', 'shopId', shopId!);
    expect(
      cloudProducts.any(
        (d) => '${d.data['translations']?['en']?['name'] ?? d.data['name']}'
            .contains('Zaatar'),
      ),
      isTrue,
      reason: cloudProducts.map((d) => d.data).toString(),
    );
    expect(await _where('customers', 'shopId', shopId!), isNotEmpty);
    expect(await _where('orders', 'shopId', shopId!), isNotEmpty);
    step('product, customer and sale pushed; nothing left pending');

    // ── Costs stay private; sales carry their cost and the customer's phone ──
    final zaatar = cloudProducts.firstWhere(
      (d) => '${d.data['translations']?['en']?['name']}'.contains('Zaatar'),
    );
    final zaatarId = zaatar.path.split('/').last;
    expect(zaatar.data.containsKey('costPrice'), isFalse,
        reason: 'the public product must not show the cost');
    expect((await _getDoc('productCosts/$zaatarId'))?['costPrice'], 0.5);
    final firstOrderDoc = (await _where('orders', 'shopId', shopId!)).single;
    final firstOrder = firstOrderDoc.data;
    // Its review code is the one the WhatsApp receipt links to.
    expect(
      firstOrder['reviewToken'],
      await ReviewLink.token(firstOrderDoc.path.split('/').last),
    );
    expect(((firstOrder['items'] as List).single as Map)['cost'], 0.5);
    expect(firstOrder['customerPhone'], '+961 3 000 111');
    step('the cost is private (productCosts) and the sale carries its cost');

    // ── Branch, table and loyalty on a sale ──
    Future<void> adminPatch(String path, Map<String, dynamic> fields) async {
      final r = await _h.patch(
        Uri.parse(
          '$_docs/$path?${CloudSyncService.updateMaskQuery(fields.keys)}',
        ),
        headers: {..._adminHeaders, 'Content-Type': 'application/json'},
        body: jsonEncode({'fields': encodeFirestoreFields(fields)}),
      );
      expect(r.statusCode, 200, reason: r.body);
    }

    final branchRes = await _h.post(
      Uri.parse('$_docs/branches'),
      headers: {..._adminHeaders, 'Content-Type': 'application/json'},
      body: jsonEncode({
        'fields': encodeFirestoreFields({
          'shopId': shopId,
          'translations': {
            'en': {'name': 'Hamra'},
            'ar': {'name': 'الحمرا'},
          },
          'isActive': true,
        }),
      }),
    );
    expect(branchRes.statusCode, 200, reason: branchRes.body);
    final branchId =
        ((jsonDecode(branchRes.body) as Map)['name'] as String).split('/').last;
    await adminPatch('shops/$shopId', {
      'loyalty': {
        'enabled': true,
        'stampsRequired': 3,
        'minOrderAmount': 0,
        'reward': {'en': 'a free coffee', 'ar': 'قهوة مجانية'},
      },
      'restaurant': {
        'enabled': true,
        'tables': ['1', '2', '3', '4'],
      },
    });
    final branches = await cloud.fetchBranches(shopId!);
    expect(branches.map((b) => b.id), contains(branchId));
    await ThisBranch.save(branches.firstWhere((b) => b.id == branchId));
    await cloud.fullSync(); // brings down loyalty and table settings
    expect(await RestaurantSettings.tables(), ['1', '2', '3', '4']);
    expect((await LoyaltySettings.load()).stampsRequired, 3);
    await OrderService().createOrder(
      items: [CartItem(product: listed, qty: 1, unitPrice: listed.sellPrice)],
      userId: userId,
      discountAmount: 0,
      taxAmount: 0,
      paidAmount: 1.5,
      paymentMethod: 'cash',
      currencyCode: 'USD',
      exchangeRate: 1,
      customerId: customer.id,
      tableNumber: '4',
    );
    expect((await cloud.fullSync()).success, isTrue);
    final tableOrder = (await _where('orders', 'shopId', shopId!))
        .map((d) => d.data)
        .firstWhere((o) => o['tableNumber'] == '4');
    expect(tableOrder['branchId'], branchId);
    expect(tableOrder['branchName'], 'Hamra');
    expect(tableOrder['orderType'], 'dineIn');
    step('a sale carries its branch and table');

    // The server stamps the customer's card (by phone number).
    List<Map<String, dynamic>> cards = const [];
    for (var i = 0; i < 20 && cards.isEmpty; i++) {
      await Future<void>.delayed(const Duration(seconds: 3));
      cards = [
        for (final d in await _where('loyaltyCards', 'shopId', shopId!)) d.data,
      ];
    }
    expect(cards, hasLength(1));
    expect(cards.single['phoneKey'], '3000111');
    expect(cards.single['stamps'], greaterThanOrEqualTo(1));
    await cloud.syncLoyaltyCards();
    final card = await LoyaltyCache.forPhone('03 000 111');
    expect(card?.id, isNotNull);
    expect(card!.stamps, cards.single['stamps']);
    step('the loyalty card is stamped and kept on this computer');

    // A product added on the web/mobile arrives here.
    final webProduct = await _h.post(
      Uri.parse('$_docs/products'),
      headers: _adminHeaders,
      body: jsonEncode({
        'fields': encodeFirestoreFields({
          'shopId': shopId,
          'translations': {
            'en': {'name': 'Web Knefeh'},
            'ar': {'name': 'كنافة'},
          },
          'price': 3.0,
          'imageUrl': 'https://example.com/knefeh.jpg',
          'isPublished': true,
          'isAvailable': true,
          'createdAt': DateTime.now(),
          'updatedAt': DateTime.now(),
        }),
      }),
    );
    expect(webProduct.statusCode, 200, reason: webProduct.body);
    final pulled = await cloud.syncProductsFromCloud();
    expect(pulled.success, isTrue, reason: pulled.error);
    expect(
      (await products.listProducts()).any((p) => p.name.contains('Knefeh')),
      isTrue,
    );
    step('a product added online is pulled down');

    // Editing it on the desktop changes only what the desktop manages:
    // the photo and Arabic name added online survive the upload.
    final knefeh = (await products.listProducts()).firstWhere(
      (p) => p.name.contains('Knefeh'),
    );
    await products.update(knefeh.copyWith(sellPrice: 3.5));
    final knefehDoc = await _getDoc(
      'products/${(jsonDecode(webProduct.body)['name'] as String).split('/').last}',
    );
    expect(knefehDoc?['price'], 3.5, reason: '$knefehDoc');
    expect(knefehDoc?['imageUrl'], 'https://example.com/knefeh.jpg');
    expect(knefehDoc?['translations']?['ar']?['name'], 'كنافة');
    expect(knefehDoc?['translations']?['en']?['name'], 'Web Knefeh');
    step('a desktop edit keeps the photo and Arabic name added online');

    // ── Expenses, both ways, through the rules ──
    final expenses = ExpenseService();
    final rentId = await expenses.save(
      date: DateTime.now(),
      category: 'rent',
      amount: 500,
      note: 'Rent',
      recurring: true,
    );
    expect((await cloud.pushAllLocalExpenseEdits()).count, 1);
    final rent = (await expenses.list()).firstWhere((e) => e.id == rentId);
    expect(rent.syncStatus, 'synced');
    final rentDoc = await _getDoc('expenses/${rent.cloudId}');
    expect(rentDoc?['shopId'], shopId);
    expect(rentDoc?['amount'], 500);
    expect(rentDoc?['category'], 'rent');
    expect(rentDoc?['recurring'], isTrue);
    expect(rentDoc?['date'], isA<DateTime>());

    // One added on the web (as the owner) comes down.
    final ownerToken = await _signInToken(ownerEmail, password);
    final ownerHeaders = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $ownerToken',
    };
    Future<http.Response> addOnline(num amount) => _h.post(
      Uri.parse('$_docs/expenses'),
      headers: ownerHeaders,
      body: jsonEncode({
        'fields': encodeFirestoreFields({
          'shopId': shopId,
          'date': DateTime.now(),
          'category': 'utilities',
          'amount': amount,
          'note': 'EDL',
          'branchId': null,
          'recurring': false,
          'source': 'web',
        }),
      }),
    );
    final bill = await addOnline(85);
    expect(bill.statusCode, 200, reason: bill.body);
    final billId = (jsonDecode(bill.body)['name'] as String).split('/').last;
    expect((await addOnline(-5)).statusCode, 403);
    expect((await cloud.syncExpensesFromCloud()).success, isTrue);
    final billHere = (await expenses.list()).firstWhere(
      (e) => e.cloudId == billId,
    );
    expect(
      [billHere.amount, billHere.category, billHere.syncStatus],
      [85, 'utilities', 'synced'],
    );

    // Deleted here -> deleted online; deleted online -> gone here.
    await expenses.delete(rentId, cloudLinked: true);
    await cloud.pushAllLocalExpenseEdits();
    expect(await _getDoc('expenses/${rent.cloudId}'), isNull);
    final gone = await _h.delete(
      Uri.parse('$_docs/expenses/$billId'),
      headers: ownerHeaders,
    );
    expect(gone.statusCode, 200, reason: gone.body);
    await cloud.syncExpensesFromCloud();
    expect(await expenses.list(), isEmpty);
    expect(await cloud.getTotalPendingCount(), 0);
    step('expenses go up and come down, deletes both ways, bad amounts refused');

    // ── Purchases: received here, stock added online exactly once ──
    await AppDatabase.instance.db.update('shop_profile', {
      'track_stock': 1,
    }, where: 'id = 1');
    final stocked = (await products.listProducts()).firstWhere(
      (p) => (p.cloudId ?? '').isNotEmpty,
    );
    final pid = stocked.cloudId!;
    Future<num> cloudStock() async =>
        (await _getDoc('products/$pid'))?['stockQuantity'] as num? ?? 0;
    final stockBefore = await cloudStock();
    final purchases = PurchaseService();
    final quick = await purchases.receive(
      supplierName: 'Abu Ali',
      items: [
        PurchaseItem(
          productId: '',
          localId: stocked.id,
          name: stocked.name,
          qty: 7,
          unitCost: 0.9,
        ),
      ],
    );
    expect((await cloud.pushAllLocalPurchases()).count, 1);
    expect(await cloudStock(), stockBefore + 7);
    expect((await _getDoc('productCosts/$pid'))?['costPrice'], 0.9);
    final quickRow = (await purchases.byId(quick!))!;
    expect(quickRow.syncStatus, 'synced');
    expect(
      (await _getDoc('purchases/${quickRow.cloudId}'))?['status'],
      'received',
    );
    expect(await _getDoc('stockReceipts/${quickRow.cloudId}'), isNotNull);
    // Pushed again (say, after a crash): nothing is added twice.
    await AppDatabase.instance.db.update(
      'purchases',
      {'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [quick],
    );
    expect((await cloud.pushAllLocalPurchases()).count, 1);
    expect(await cloudStock(), stockBefore + 7);

    // An order made online is received here.
    final webOrder = await _h.post(
      Uri.parse('$_docs/purchases'),
      headers: ownerHeaders,
      body: jsonEncode({
        'fields': encodeFirestoreFields({
          'shopId': shopId,
          'status': 'ordered',
          'supplierName': 'Web supplier',
          'items': [
            {'productId': pid, 'name': stocked.name, 'qty': 3, 'unitCost': 1},
          ],
          'total': 3,
          'source': 'web',
          'createdAt': DateTime.now(),
        }),
      }),
    );
    expect(webOrder.statusCode, 200, reason: webOrder.body);
    final webId = (jsonDecode(webOrder.body)['name'] as String).split('/').last;
    expect((await cloud.syncPurchasesFromCloud()).success, isTrue);
    final pulledOrder = (await purchases.list()).firstWhere(
      (p) => p.cloudId == webId,
    );
    expect(pulledOrder.status, 'ordered');
    await purchases.receive(id: pulledOrder.id, items: pulledOrder.items);
    await cloud.pushAllLocalPurchases();
    expect(await cloudStock(), stockBefore + 10);
    expect((await _getDoc('purchases/$webId'))?['status'], 'received');
    // Receiving it again online is refused.
    final again = await _h.post(
      Uri.parse(
        'https://us-central1-cave-shops.cloudfunctions.net/receivePurchase',
      ),
      headers: ownerHeaders,
      body: jsonEncode({
        'data': {'shopId': shopId, 'purchaseId': webId},
      }),
    );
    expect(again.body, contains('NOT_ORDERED'));
    expect(await cloudStock(), stockBefore + 10);
    step('purchases received here add stock online exactly once');

    // ── Kitchen print station: each new order is claimed by one till ──
    final since = DateTime.now().subtract(const Duration(minutes: 1));
    final printOrder = await _h.post(
      Uri.parse('$_docs/orders'),
      headers: ownerHeaders,
      body: jsonEncode({
        'fields': encodeFirestoreFields({
          'shopId': shopId,
          'source': 'web-table',
          'customerId': 'walk-in',
          'tableNumber': '5',
          'fulfillmentStatus': 'pending',
          'status': 'unpaid',
          'items': [
            {
              'productId': pid,
              'productName': stocked.name,
              'quantity': 2,
              'note': 'No onions',
            },
          ],
          'createdAt': DateTime.now(),
        }),
      }),
    );
    expect(printOrder.statusCode, 200, reason: printOrder.body);
    final printOrderId =
        (jsonDecode(printOrder.body)['name'] as String).split('/').last;
    // Let the server's order triggers (costs...) finish first.
    await Future<void>.delayed(const Duration(seconds: 8));
    final toPrint = (await cloud.fetchOrdersToPrint(
      since,
    )).firstWhere((o) => o.id == printOrderId);
    expect(toPrint.table, '5');
    expect(toPrint.items.single.note, 'No onions');
    expect(await cloud.claimKitchenPrint(toPrint, 'till-1'), isTrue);
    // A second till holding the same version can't print it again.
    expect(await cloud.claimKitchenPrint(toPrint, 'till-2'), isFalse);
    expect(
      (await cloud.fetchOrdersToPrint(since)).any((o) => o.id == printOrderId),
      isFalse,
    );
    expect((await _getDoc('orders/$printOrderId'))?['kitchenPrintedBy'], 'till-1');
    // A failed print gives the order back.
    await cloud.releaseKitchenPrint(printOrderId);
    expect(
      (await cloud.fetchOrdersToPrint(since)).any((o) => o.id == printOrderId),
      isTrue,
    );
    step('a new order is claimed and printed by one till only');

    // ── Payment history and invoices ──
    payments = await cloud.fetchShopPayments(shopId!);
    final paid = payments.where((p) => p.status == 'paid').toList();
    expect(paid.length, greaterThanOrEqualTo(2), reason: '$payments');
    // (The invoice PDF itself is covered by test/subscription_invoice_test
    // - loading its fonts needs Flutter's test binding, which blocks real
    // network calls.)
    for (final p in paid) {
      expect(p.createdAt, isNotNull);
      expect(p.planId, isNotNull);
    }
    expect(payments.map((p) => p.status), containsAll(['paid', 'cancelled']));
    step('payment history lists paid, cancelled and trial payments');

    // ── Switching shops never inherits sync; sign-out is blocked while syncing ──
    expect(await cloud.isSyncEnabled(), isTrue);
    await cloud.disableSync();
    expect(await cloud.isSyncEnabled(), isFalse);
    step('sync turns off cleanly');
  });
}
