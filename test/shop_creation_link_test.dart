import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/legal/shop_creation.dart';
import 'shop_creation_legal_test.dart' show Fixture;

class Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  Paths(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

class CreationService extends CloudSyncService {
  CreationService(ShopCreationClient client)
    : super(shopCreationClient: client, centralAccounts: false);
  int profiles = 0, links = 0;
  bool failProfile = false, failLink = false;
  @override
  Future<bool> pushShopProfileToCloud() async {
    profiles++;
    return !failProfile;
  }

  @override
  Future<CloudSyncLinkResult> linkShop(String id, String name) async {
    links++;
    return CloudSyncLinkResult(
      success: !failLink,
      error: failLink ? 'link interrupted' : null,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cave_shop_legal_');
    PathProviderPlatform.instance = Paths(dir.path);
    await AppDatabase.instance.init();
    await PreferencesService().ensureTable();
  });
  tearDown(() async {
    await AppDatabase.instance.close();
    await dir.delete(recursive: true);
  });
  test(
    'POS creates through lifecycle and only then attaches validated shop and clears journal',
    () async {
      final f = Fixture(), service = CreationService(f.client());
      final answer = await service.createShop(
        name: 'Synthetic shop',
        baseCurrency: 'USD',
        consent: f.consent(),
      );
      expect(answer.success, true);
      expect(f.commits, 1);
      expect(service.profiles, 1);
      expect(service.links, 1);
      expect(f.storage, isEmpty);
      expect(await service.getLinkedShopId(), 'created-1');
      expect(await PreferencesService().getBool('cloud_sync_enabled'), false);
      expect(
        f.requests.where((r) => r['action'] == 'create').single['shopData'],
        isNot(contains('legalConsent')),
      );
    },
  );
  test(
    'profile or link failure keeps original receipt; retry links same shop without another create',
    () async {
      final f = Fixture(),
          service = CreationService(f.client())..failProfile = true;
      final first = await service.createShop(
        name: 'Synthetic shop',
        baseCurrency: 'USD',
        consent: f.consent(),
      );
      expect(first.success, false);
      expect(f.commits, 1);
      expect(f.storage, isNotEmpty);
      service.failProfile = false;
      service.failLink = true;
      final linked = await service.retryPendingShopCreation();
      expect(linked.success, false);
      expect(f.storage, isNotEmpty);
      expect(f.commits, 1);
      service.failLink = false;
      final recovered = await service.retryPendingShopCreation();
      expect(recovered.success, true);
      expect(f.commits, 1);
      expect(f.storage, isEmpty);
    },
  );
  test(
    'receipt failure never mutates sync flags, linked tenant or profile',
    () async {
      final f = Fixture()..omitReceipt = true;
      final service = CreationService(f.client());
      final answer = await service.createShop(
        name: 'Synthetic shop',
        baseCurrency: 'USD',
        consent: f.consent(),
      );
      expect(answer.success, false);
      expect(service.profiles, 0);
      expect(service.links, 0);
      expect(await service.getLinkedShopId(), isNull);
      expect(await PreferencesService().getBool('cloud_sync_enabled'), isNull);
      expect(f.storage, isNotEmpty);
    },
  );
  test(
    'an existing linked shop cannot be silently replaced; no new create is sent',
    () async {
      final f = Fixture(), service = CreationService(f.client());
      await PreferencesService().setString(
        'cloud_sync_shop_id',
        'previous-tenant',
      );
      await PreferencesService().setBool('cloud_sync_enabled', true);
      final answer = await service.createShop(
        name: 'Synthetic shop',
        baseCurrency: 'USD',
        consent: f.consent(),
      );
      expect(answer.success, false);
      expect(f.requests, isEmpty);
      expect(await service.getLinkedShopId(), 'previous-tenant');
      expect(await PreferencesService().getBool('cloud_sync_enabled'), true);
    },
  );
  test(
    'owner changes during response never link the old owner shop to the new account',
    () async {
      final f = Fixture(), service = CreationService(f.client());
      f.gate = null;
      // Inject a context switch after the fake server commits, before the client validates.
      final base = f.client();
      final client = ShopCreationClient(
        enabled: true,
        actor: () async => f.uid,
        read: base.read,
        write: base.write,
        remove: base.remove,
        requestId: () => 'shop_actor_change_request',
        call: (data) async {
          final result = await f.call(data);
          if (data['action'] == 'create') f.uid = 'second';
          return result;
        },
      );
      final changed = CreationService(client);
      final answer = await changed.createShop(
        name: 'Synthetic shop',
        baseCurrency: 'USD',
        consent: f.consent(),
      );
      expect(answer.success, false);
      expect(changed.profiles, 0);
      expect(changed.links, 0);
      expect(await service.getLinkedShopId(), isNull);
      expect(f.storage, isNotEmpty);
    },
  );
  test(
    'default disabled creation cannot alter POS cloud state or send a request',
    () async {
      final f = Fixture(), service = CreationService(f.client(enabled: false));
      final answer = await service.createShop(
        name: 'Synthetic shop',
        baseCurrency: 'USD',
        consent: f.consent(),
      );
      expect(answer.success, false);
      expect(f.requests, isEmpty);
      expect(await service.getLinkedShopId(), isNull);
      expect(service.profiles, 0);
    },
  );
  test(
    'cancel after lost create reply recovers and links the existing shop instead of deleting or creating again',
    () async {
      final f = Fixture()..loseReply = true;
      final service = CreationService(f.client());
      final first = await service.createShop(
        name: 'Synthetic shop',
        baseCurrency: 'USD',
        consent: f.consent(),
      );
      expect(first.success, false);
      expect(f.commits, 1);
      expect(service.links, 0);
      final answer = await service.cancelPendingShopCreation();
      expect(answer.success, true);
      expect(f.commits, 1);
      expect(service.links, 1);
      expect(f.storage, isEmpty);
      expect(f.requests.any((r) => r['action'] == 'delete'), false);
    },
  );
}
