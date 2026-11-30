import 'package:cave_pos/core/accounts/cave_accounts_client.dart';
import 'package:cave_pos/core/accounts/pos_accounts_configuration.dart';

/// Cave POS online services: Cave Accounts sign-in and plans from Cave Cloud,
/// through the POS backend (`functions/` in this repository).
///
/// One build switch. Off (the default), the till works exactly as before:
/// every local tool is free and nothing goes online. On
/// (`--dart-define=CAVE_POS_ONLINE=true`), the paid tools and the number of
/// people on the till follow the store's signed plan from Cave Cloud, and
/// Settings → Plan & billing lets the owner sign in, link a store and pay.
abstract final class PosOnline {
  static const enabled = bool.fromEnvironment('CAVE_POS_ONLINE');

  /// The POS backend origin (Hosting rewrites /api/** to the `api` function).
  static const backend = String.fromEnvironment(
    'CAVE_POS_BACKEND',
    defaultValue: 'https://pos.cave.technology',
  );

  /// Web API key of Firebase project cave-pos (public; identifies the project).
  static const firebaseApiKey = String.fromEnvironment(
    'CAVE_POS_FIREBASE_API_KEY',
  );

  /// The paid tools a POS plan can include (cave-cloud registry, product `pos`).
  static const planFeatures = {
    'ANALYTICS',
    'PROFIT_REPORTS',
    'DAILY_SUMMARY',
    'RESTOCK',
    'PURCHASES',
    'EXPENSES',
    'CUSTOMER_DISPLAY',
  };

  /// The Cave Accounts client of the till, or null when online services are
  /// off or not configured in this build.
  static CaveAccountsClient? accountsClient() {
    if (!enabled || firebaseApiKey.isEmpty) return null;
    try {
      return PosAccountsConfiguration(
        productOrigin: Uri.parse(backend),
        firebaseApiKey: firebaseApiKey,
        enabled: true,
      ).createClient();
    } on CaveAuthException {
      return null;
    }
  }
}
