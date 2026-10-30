import 'package:cave_pos/core/accounts/cave_accounts_client.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

class _Cloud extends CloudSyncService {
  _Cloud({super.accountsClient, super.centralAccounts});
  Future<void> Function()? onPush;
  Future<void> Function()? beforeLink;
  int pushes = 0;
  bool linkSucceeds = true;
  final linked = <String>[];
  @override
  Future<bool> pushShopProfileToCloud({
    String? shopIdOverride,
    String? expectedActorUid,
    bool cacheLogo = true,
  }) async {
    pushes++;
    await onPush?.call();
    return true;
  }

  @override
  Future<CloudSyncLinkResult> linkShop(
    String id,
    String name, {
    String? expectedActorUid,
    bool stopSync = false,
  }) async {
    linked.add(id);
    await beforeLink?.call();
    if (!linkSucceeds) {
      return const CloudSyncLinkResult(
        success: false,
        error: 'synthetic link interruption',
      );
    }
    return super.linkShop(
      id,
      name,
      expectedActorUid: expectedActorUid,
      stopSync: stopSync,
    );
  }

  @override
  Future<bool> refreshShopLicense() async => true;
  @override
  Future<CloudSyncResult> syncShopProfile() async =>
      const CloudSyncResult(success: true);
}

class _CentralClient extends CaveAccountsClient {
  _CentralClient(this.current)
    : super(
        accountsOrigin: Uri.parse('https://accounts.example.test'),
        productExchange: Uri.parse(
          'https://shops.example.test/native-exchange',
        ),
        clientId: 'synthetic',
        productProjectId: 'cave-shops',
        firebaseApiKey: 'synthetic',
      );
  final CloudSession current;
  @override
  Future<CloudSession?> restore() async => current;
  @override
  Future<DateTime> admissionLease(CloudSession session) async =>
      DateTime.now().add(const Duration(hours: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late PreferencesService prefs;
  String token(String uid) =>
      'x.${base64Url.encode(utf8.encode(jsonEncode({'user_id': uid})))}.x';
  Map<String, dynamic> receipt(Map<String, dynamic> r) => {
    'protocol': 'shop-lifecycle-v1',
    'action': 'create',
    'requestId': r['requestId'],
    'actorUid': r['expectedActorUid'],
    'id': 'server-shop',
    'shop': {'id': 'server-shop', 'ownerId': r['ownerId']},
  };
  Future<CloudSyncLinkResult> create(_Cloud cloud) => cloud.createShop(
    name: 'Synthetic',
    baseCurrency: 'USD',
    phone: 'local-no-provider',
  );
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('cave_lifecycle_test_');
    PathProviderPlatform.instance = _Paths(temp.path);
    await AppDatabase.instance.init();
    prefs = PreferencesService();
    await prefs.ensureTable();
    FlutterSecureStorage.setMockInitialValues({
      'cloud_sync_id_token': token('owner'),
    });
    await prefs.setString('cloud_sync_id_token', token('owner'));
    await prefs.setString(
      'cloud_sync_token_expiry',
      DateTime.now().add(const Duration(hours: 1)).toIso8601String(),
    );
    await prefs.setString('cloud_sync_shop_id', 'existing-shop');
    await prefs.setBool('cloud_sync_enabled', true);
  });
  tearDown(() async {
    await AppDatabase.instance.close();
    await temp.delete(recursive: true);
  });
  test(
    'unknown creation retries same callable request after restart before local linking',
    () async {
      final requests = <Map<String, dynamic>>[];
      var first = true;
      final client = MockClient((r) async {
        expect(r.url.path, endsWith('/shopLifecycle'));
        final body = Map<String, dynamic>.from(
          (jsonDecode(r.body) as Map)['data'] as Map,
        );
        requests.add(body);
        if (first) {
          first = false;
          throw TimeoutException('unknown');
        }
        return http.Response(jsonEncode({'result': receipt(body)}), 200);
      });
      await http.runWithClient(() async {
        final initial = await create(_Cloud());
        expect(initial.success, false);
        expect(await prefs.getString('cloud_sync_shop_id'), 'existing-shop');
        expect(await prefs.getBool('cloud_sync_enabled'), true);
        final restarted = _Cloud();
        final result = await create(restarted);
        expect(result.success, true);
        expect(restarted.linked, ['server-shop']);
      }, () => client);
      expect(requests, hasLength(2));
      expect(requests[0]['requestId'], requests[1]['requestId']);
      expect(requests[0]['expectedActorUid'], 'owner');
      expect(await prefs.getString('cloud_sync_shop_id'), 'server-shop');
      expect(await prefs.getBool('cloud_sync_enabled'), false);
    },
  );
  test('malformed receipt never changes local shop/sync or links', () async {
    final cloud = _Cloud();
    final client = MockClient((r) async {
      final body = Map<String, dynamic>.from(
        (jsonDecode(r.body) as Map)['data'] as Map,
      );
      return http.Response(
        jsonEncode({
          'result': {...receipt(body), 'protocol': 'old'},
        }),
        200,
      );
    });
    final result = await http.runWithClient(() => create(cloud), () => client);
    expect(result.success, false);
    expect(cloud.linked, isEmpty);
    expect(await prefs.getString('cloud_sync_shop_id'), 'existing-shop');
    expect(await prefs.getBool('cloud_sync_enabled'), true);
  });
  test(
    'account switch after remote reply refuses local linking and retains original draft',
    () async {
      final cloud = _Cloud();
      final client = MockClient((r) async {
        final body = Map<String, dynamic>.from(
          (jsonDecode(r.body) as Map)['data'] as Map,
        );
        FlutterSecureStorage.setMockInitialValues({
          'cloud_sync_id_token': token('other'),
        });
        return http.Response(jsonEncode({'result': receipt(body)}), 200);
      });
      final result = await http.runWithClient(
        () => create(cloud),
        () => client,
      );
      expect(result.success, false);
      expect(result.error, contains('ACCOUNT_CHANGED'));
      expect(cloud.linked, isEmpty);
      expect(await prefs.getString('cloud_sync_shop_id'), 'existing-shop');
    },
  );
  test('failure linking a confirmed shop keeps request ID for retry', () async {
    final requests = <Map<String, dynamic>>[];
    final client = MockClient((r) async {
      final body = Map<String, dynamic>.from(
        (jsonDecode(r.body) as Map)['data'] as Map,
      );
      requests.add(body);
      return http.Response(jsonEncode({'result': receipt(body)}), 200);
    });
    await http.runWithClient(() async {
      final cloud = _Cloud()..linkSucceeds = false;
      expect((await create(cloud)).success, false);
      expect(await cloud.pendingShopCreation(), isNotNull);
      expect((await create(_Cloud())).success, true);
    }, () => client);
    expect(requests[0]['requestId'], requests[1]['requestId']);
  });
  test(
    'changed draft does not create another shop while original request is unknown',
    () async {
      var count = 0;
      final client = MockClient((r) async {
        count++;
        throw TimeoutException('unknown');
      });
      await http.runWithClient(() async {
        expect((await create(_Cloud())).success, false);
        final changed = await _Cloud().createShop(
          name: 'Changed',
          baseCurrency: 'USD',
        );
        expect(changed.success, false);
        expect(
          changed.error,
          contains('PENDING_SHOP_CREATION_REVIEW_REQUIRED'),
        );
      }, () => client);
      expect(count, 1);
    },
  );
  test(
    'existing central shop binding rejects new link before profile push or preference changes',
    () async {
      await prefs.setString('cloud_central_product_uid', 'owner');
      await prefs.setString('cloud_central_shop_id', 'existing-shop');
      final account = _CentralClient(
        CloudSession(
          productUid: 'owner',
          projectId: 'cave-shops',
          idToken: token('owner'),
          refreshToken: 'synthetic',
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        ),
      );
      final cloud = _Cloud(accountsClient: account, centralAccounts: true);
      final client = MockClient((r) async {
        final body = Map<String, dynamic>.from(
          (jsonDecode(r.body) as Map)['data'] as Map,
        );
        return http.Response(jsonEncode({'result': receipt(body)}), 200);
      });
      final out = await http.runWithClient(() => create(cloud), () => client);
      expect(out.success, false);
      expect(out.error, contains('shop_switch_requires_review'));
      expect(cloud.pushes, 0);
      expect(await prefs.getString('cloud_sync_shop_id'), 'existing-shop');
      expect(await prefs.getBool('cloud_sync_enabled'), true);
      expect(await cloud.pendingShopCreation(), isNotNull);
    },
  );
  test(
    'account switch during explicit profile push cannot prebind a shop',
    () async {
      final cloud =
          _Cloud()
            ..onPush = () async {
              FlutterSecureStorage.setMockInitialValues({
                'cloud_sync_id_token': token('other'),
              });
            };
      final client = MockClient((r) async {
        final body = Map<String, dynamic>.from(
          (jsonDecode(r.body) as Map)['data'] as Map,
        );
        return http.Response(jsonEncode({'result': receipt(body)}), 200);
      });
      final out = await http.runWithClient(() => create(cloud), () => client);
      expect(out.success, false);
      expect(cloud.linked, isEmpty);
      expect(await prefs.getString('cloud_sync_shop_id'), 'existing-shop');
      expect(await prefs.getBool('cloud_sync_enabled'), true);
    },
  );
  test(
    'account switch on entering linkShop cannot change local tenant binding',
    () async {
      final cloud =
          _Cloud()
            ..beforeLink = () async {
              FlutterSecureStorage.setMockInitialValues({
                'cloud_sync_id_token': token('other'),
              });
            };
      final client = MockClient((r) async {
        final body = Map<String, dynamic>.from(
          (jsonDecode(r.body) as Map)['data'] as Map,
        );
        return http.Response(jsonEncode({'result': receipt(body)}), 200);
      });
      final out = await http.runWithClient(() => create(cloud), () => client);
      expect(out.success, false);
      expect(await prefs.getString('cloud_sync_shop_id'), 'existing-shop');
      expect(await prefs.getBool('cloud_sync_enabled'), true);
    },
  );
  test(
    'explicit profile push targets confirmed shop with captured token and refuses switched actor',
    () async {
      var calls = 0;
      final client = MockClient((r) async {
        calls++;
        expect(r.method, 'PATCH');
        expect(r.url.path, endsWith('/shops/server-shop'));
        expect(r.headers['authorization'], 'Bearer ${token('owner')}');
        FlutterSecureStorage.setMockInitialValues({
          'cloud_sync_id_token': token('other'),
        });
        return http.Response('{}', 200);
      });
      final ok = await http.runWithClient(
        () => CloudSyncService().pushShopProfileToCloud(
          shopIdOverride: 'server-shop',
          expectedActorUid: 'owner',
          cacheLogo: false,
        ),
        () => client,
      );
      expect(ok, false);
      expect(calls, 1);
      expect(await prefs.getString('cloud_sync_shop_id'), 'existing-shop');
    },
  );
  test(
    'own account details read only captured token UID and no global directory',
    () async {
      final calls = <Uri>[];
      final client = MockClient((r) async {
        calls.add(r.url);
        expect(r.method, 'GET');
        expect(r.url.path, endsWith('/users/owner'));
        return http.Response(
          jsonEncode({
            'fields': {
              'displayName': {'stringValue': 'Owner'},
            },
          }),
          200,
        );
      });
      final result =
          await http.runWithClient(()=>CloudSyncService().fetchAccountDetails(),()=>client);
      expect(result.user?['displayName'], 'Owner');
      expect(calls.length, 1);
    },
  );
  test(
    'late own-account detail after switch cannot display prior identity',
    () async {
      final client = MockClient((r) async {
        expect(r.url.path, endsWith('/users/owner'));
        FlutterSecureStorage.setMockInitialValues({
          'cloud_sync_id_token': token('other'),
        });
        return http.Response(
          jsonEncode({
            'fields': {
              'displayName': {'stringValue': 'Private prior user'},
            },
          }),
          200,
        );
      });
      final result =
          await http.runWithClient(()=>CloudSyncService().fetchAccountDetails(),()=>client);
      expect(result.user, isNull);
      expect(result.error, contains('ACCOUNT_CHANGED'));
    },
  );
  test(
    'late Auth profile after switch cannot display prior identity',
    () async {
      final client = MockClient((r) async {
        expect(r.url.path, endsWith('/accounts:lookup'));
        expect(jsonDecode(r.body)['idToken'], token('owner'));
        FlutterSecureStorage.setMockInitialValues({
          'cloud_sync_id_token': token('other'),
        });
        return http.Response(
          jsonEncode({
            'users': [
              {'localId': 'owner', 'displayName': 'Private prior user'},
            ],
          }),
          200,
        );
      });
      final result =
          await http.runWithClient(()=>CloudSyncService().fetchAccountProfile(),()=>client);
      expect(result.success, false);
      expect(result.displayName, isNull);
      expect(result.error, contains('ACCOUNT_CHANGED'));
    },
  );
}
