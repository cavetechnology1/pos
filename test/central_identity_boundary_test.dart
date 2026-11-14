import 'package:cave_pos/core/accounts/cave_accounts_client.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _NoVault implements CredentialVault {
  int accesses = 0;
  Never _fail() {
    accesses++;
    throw StateError('No credential access is allowed');
  }

  @override
  Future<String?> read(String key) async => _fail();
  @override
  Future<void> write(String key, String value) async => _fail();
  @override
  Future<void> delete(String key) async => _fail();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'all legacy personal entry points fail before database, vault or HTTP in central mode',
    () async {
      final vault = _NoVault();
      var requests = 0;
      final client = CaveAccountsClient(
        accountsOrigin: Uri.https('accounts.invalid'),
        productExchange: Uri.https('product.invalid', '/exchange'),
        clientId: 'synthetic',
        productProjectId: 'synthetic',
        firebaseApiKey: 'synthetic',
        vault: vault,
        openBrowser: (_) async => throw StateError('No browser allowed'),
      );
      final cloud = CloudSyncService(
        centralAccounts: true,
        accountsClient: client,
      );
      await http.runWithClient(
        () async {
          // No database is initialized. Even a swallowed read-before-guard bug is
          // exposed by the exact non-error neutral results below.
          await cloud.ensureUserProfile();
          expect(await cloud.fetchAccountIdentity(), isNull);
          expect(await cloud.fetchAccountProfile(), (
            success: false,
            displayName: null,
            photoUrl: null,
            error: 'manage_profile_in_accounts',
          ));
          expect(await cloud.fetchAccountDetails(), (
            user: null,
            error: 'manage_profile_in_accounts',
          ));
          expect(await cloud.updateAccountDisplayName('Synthetic'), (
            success: false,
            error: 'manage_profile_in_accounts',
          ));
          for (final photo in [null, '/must/not/be/read.webp']) {
            expect(
              await cloud.saveAccountDetails(
                displayName: 'Synthetic',
                displayNameAr: 'تجربة',
                phoneNumber: 'synthetic',
                newPhotoPath: photo,
                removePhoto: photo == null,
              ),
              (success: false, error: 'manage_profile_in_accounts'),
            );
          }
          expect(await cloud.signIn('synthetic@example.invalid', 'synthetic'), (
            success: false,
            error: 'central_sign_in_required',
          ));
          expect(await cloud.startDevicePairing(), (
            success: false,
            code: null,
            error: 'central_sign_in_required',
          ));
          expect(await cloud.pollDevicePairing('synthetic'), (
            status: 'error',
            error: 'central_sign_in_required',
          ));
          expect(
            await cloud.sendAccountPasswordReset('synthetic@example.invalid'),
            (success: false, error: 'manage_security_in_accounts'),
          );
          expect(
            await cloud.changeAccountPassword(
              email: 'synthetic@example.invalid',
              currentPassword: 'synthetic',
              newPassword: 'synthetic-new',
            ),
            (success: false, error: 'manage_security_in_accounts'),
          );
        },
        () => MockClient((_) async {
          requests++;
          throw StateError('No HTTP allowed');
        }),
      );
      expect(requests, 0);
      expect(vault.accesses, 0);
      client.dispose();
    },
  );
}
