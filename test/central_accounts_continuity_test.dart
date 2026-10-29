import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cave_pos/core/accounts/cave_accounts_client.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

class _Client extends CaveAccountsClient {
  _Client()
    : super(
        accountsOrigin: Uri.parse('https://accounts.example.test'),
        productExchange: Uri.parse(
          'https://shops.example.test/native-exchange',
        ),
        clientId: 'cave-pos-desktop',
        productProjectId: 'cave-shops',
        firebaseApiKey: 'synthetic',
      );
  final started = Completer<void>(), answer = Completer<CloudSession>();
  CloudSession? current;
  int discarded = 0;
  String? language;
  bool denyLease = false;
  Completer<DateTime>? leaseGate;
  @override
  Future<DateTime> admissionLease(CloudSession session) async {
    if (denyLease) throw const CaveAuthException('sign_in_required');
    return leaseGate?.future ?? DateTime.now().add(const Duration(hours: 1));
  }

  @override
  Future<CloudSession> signInDesktop({String language = 'en'}) async {
    this.language = language;
    started.complete();
    return current = await answer.future;
  }

  @override
  Future<void> cancelSignIn() async {}
  @override
  Future<CloudSession?> restore() async => current;
  @override
  Future<void> discardSession(CloudSession session) async {
    discarded++;
    current = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late PreferencesService prefs;
  late _Client client;
  late CloudSyncService cloud;
  CloudSession session(String uid) => CloudSession(
    productUid: uid,
    projectId: 'cave-shops',
    idToken: 'synthetic-id',
    refreshToken: 'synthetic-refresh',
    email: 'synthetic@example.test',
    expiresAt: DateTime.now().add(const Duration(hours: 1)),
  );
  setUp(() async {
    root = await Directory.systemTemp.createTemp('cave_central_continuity_');
    PathProviderPlatform.instance = _Paths(root.path);
    await AppDatabase.instance.init();
    prefs = PreferencesService();
    await prefs.ensureTable();
    client = _Client();
    cloud = CloudSyncService(accountsClient: client, centralAccounts: true);
  });
  tearDown(() async {
    client.dispose();
    await AppDatabase.instance.close();
    await root.delete(recursive: true);
  });
  test(
    'cancelling an in-flight central sign-in cannot restore cloud state or change local staff',
    () async {
      final staffBefore = await AppDatabase.instance.db.query('users');
      final result = cloud.signInWithAccounts(language: 'ar');
      await client.started.future;
      expect(client.language, 'ar');
      await cloud.cancelAccountsSignIn();
      client.answer.complete(session('original'));
      expect((await result).success, isFalse);
      expect(await prefs.getString('cloud_sync_email'), anyOf(isNull, ''));
      expect(await client.restore(), isNull);
      expect(await AppDatabase.instance.db.query('users'), staffBefore);
    },
  );
  test(
    'another central account cannot take over this local database after sign-out',
    () async {
      await prefs.setString('cloud_central_product_uid', 'original');
      final result = cloud.signInWithAccounts();
      await client.started.future;
      client.answer.complete(session('another'));
      expect((await result).success, isFalse);
      expect(await prefs.getString('cloud_central_product_uid'), 'original');
      expect(client.discarded, 1);
    },
  );
  test(
    'a new central cloud session leaves local staff IDs and sign-in mode unchanged',
    () async {
      final staffBefore = await AppDatabase.instance.db.query('users');
      final result = cloud.signInWithAccounts();
      await client.started.future;
      client.answer.complete(session('original'));
      expect((await result).success, isTrue);
      expect(await prefs.getString('cloud_central_product_uid'), 'original');
      expect(await AppDatabase.instance.db.query('users'), staffBefore);
      expect(await prefs.getString('local_sign_in_mode'), isNull);
    },
  );
  test(
    'denied product lease cannot commit account binding or impair local staff',
    () async {
      final staffBefore = await AppDatabase.instance.db.query('users');
      client.denyLease = true;
      final result = cloud.signInWithAccounts();
      await client.started.future;
      client.answer.complete(session('original'));
      expect((await result).success, false);
      expect(
        await prefs.getString('cloud_central_product_uid'),
        anyOf(isNull, ''),
      );
      expect(await prefs.getString('cloud_sync_email'), anyOf(isNull, ''));
      expect(await AppDatabase.instance.db.query('users'), staffBefore);
      expect(client.discarded, 1);
    },
  );
  test(
    'cancelling during product lease cannot commit late account binding',
    () async {
      client.leaseGate = Completer<DateTime>();
      final result = cloud.signInWithAccounts();
      await client.started.future;
      client.answer.complete(session('original'));
      await Future<void>.delayed(Duration.zero);
      await cloud.cancelAccountsSignIn();
      client.leaseGate!.complete(DateTime.now().add(const Duration(hours: 1)));
      expect((await result).success, false);
      expect(
        await prefs.getString('cloud_central_product_uid'),
        anyOf(isNull, ''),
      );
    },
  );
}
