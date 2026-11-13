import 'dart:io';
import 'cave_accounts_client.dart';

/// Source-only independent POS registration proposal. Nothing enables this
/// configuration in the app. Qualify the POS exchange and register this distinct
/// client before changing the disabled availability adapter.
class PosAccountsConfiguration {
  static const projectId = 'cave-pos';
  static const clientId = 'cave-pos-independent-desktop';

  /// Trusted deployment input, never a user-entered URL. HTTPS/legacy-host
  /// rejection is only a guard, not proof that this origin belongs to POS.
  /// Qualify ownership, exact endpoint and central registration before enablement.
  final Uri productOrigin;
  final String firebaseApiKey;
  final bool enabled;

  PosAccountsConfiguration({
    required this.productOrigin,
    required this.firebaseApiKey,
    this.enabled = false,
  }) {
    if (productOrigin.scheme != 'https' ||
        productOrigin.host.isEmpty ||
        productOrigin.host.endsWith('.') ||
        productOrigin.userInfo.isNotEmpty ||
        productOrigin.hasQuery ||
        productOrigin.hasFragment ||
        (productOrigin.path.isNotEmpty && productOrigin.path != '/') ||
        productOrigin.host == 'shops.cave.technology' ||
        productOrigin.host.endsWith('.shops.cave.technology') ||
        productOrigin.host == 'cave-shops.web.app' ||
        productOrigin.host == 'cave-shops.firebaseapp.com' ||
        firebaseApiKey.trim().isEmpty) {
      throw const CaveAuthException('invalid_pos_configuration');
    }
  }

  CaveAccountsClient createClient({
    CredentialVault? vault,
    HttpClient? httpClient,
    Future<bool> Function(Uri)? openBrowser,
  }) {
    if (!enabled) throw const CaveAuthException('pos_online_not_available');
    return CaveAccountsClient(
      accountsOrigin: Uri.https('accounts.cave.technology'),
      productExchange: productOrigin.resolve('/api/auth/cave/native-exchange'),
      clientId: clientId,
      productProjectId: projectId,
      firebaseApiKey: firebaseApiKey,
      vault: vault,
      httpClient: httpClient,
      openBrowser: openBrowser,
      // A desktop database is not silently reassigned to another identity.
      beforeAccountSwitch: (oldUid, newUid) async {
        throw const CaveAuthException('account_switch_requires_review');
      },
    );
  }
}
