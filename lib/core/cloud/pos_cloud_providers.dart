import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cave_pos/core/accounts/cave_accounts_client.dart';
import 'package:cave_pos/core/cloud/plan_record.dart';
import 'package:cave_pos/core/cloud/pos_backend_client.dart';
import 'package:cave_pos/core/cloud/pos_cloud_api.dart';
import 'package:cave_pos/core/cloud/pos_online.dart';
import 'package:cave_pos/core/cloud/pos_plan_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';

/// Public keys of Cave Cloud's signed plan record, shipped with the app.
Future<PlanRecordVerifier> loadPlanVerifier() async =>
    PlanRecordVerifier.fromKeysJson(
      await rootBundle.loadString('assets/cave-registry/entitlement-keys.json'),
    );

/// The till's store link and plan. Loaded once at start; with online services
/// off it stays on Free and is never consulted for gating.
final posPlanServiceProvider = ChangeNotifierProvider<PosPlanService>((ref) {
  final service = PosPlanService(
    storage: PreferencesPlanStorage(PreferencesService()),
    verifier: loadPlanVerifier(),
  );
  // A storage error leaves the till on Free; it never stops the app.
  if (PosOnline.enabled) service.load().catchError((Object _) {});
  return service;
});

/// What the till may use now (rebuilds when the plan or its window changes).
final posPlanAccessProvider = Provider<PlanAccess>(
  (ref) => ref.watch(posPlanServiceProvider).access,
);

/// The Cave Accounts client of the till, or null when this build has no online services.
final posAccountsClientProvider = Provider<CaveAccountsClient?>((ref) {
  final client = PosOnline.accountsClient();
  if (client != null) ref.onDispose(client.dispose);
  return client;
});

final posCloudApiProvider = Provider<PosCloudApi?>((ref) {
  final accounts = ref.watch(posAccountsClientProvider);
  if (accounts == null) return null;
  final client = PosBackendClient(
    origin: Uri.parse(PosOnline.backend),
    session: AccountsSessionSource(accounts),
  );
  ref.onDispose(client.close);
  return PosCloudApi(client);
});
