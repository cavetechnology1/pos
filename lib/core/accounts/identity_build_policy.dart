import '../services/pos_product_boundary.dart';

/// Build intent guard only. Defines are not deployed authorization or attestation.
abstract final class IdentityBuildPolicy {
  static const accountsEnabled = bool.fromEnvironment('CAVE_ACCOUNTS_ENABLED');
  static const canonicalProfileEnabled = bool.fromEnvironment(
    'CAVE_POS_CANONICAL_PROFILE_ENABLED',
  );
  static const purpose = String.fromEnvironment(
    'CAVE_POS_BUILD_PURPOSE',
    defaultValue: 'development',
  );
  static const acceptanceDigest = String.fromEnvironment(
    'CAVE_POS_RELEASE_ACCEPTANCE_SHA256',
  );

  static const standaloneOfflineCustomer = purpose == 'offline-customer';
  static const offlineAcceptanceDigest = String.fromEnvironment(
    'CAVE_POS_OFFLINE_ACCEPTANCE_SHA256',
  );

  static List<String> customerModeBlockers({
    required bool accountsEnabled,
    required bool canonicalProfileEnabled,
  }) => [
    if (!accountsEnabled)
      'CAVE_ACCOUNTS_ENABLED must be true for customer packaging.',
    if (!canonicalProfileEnabled)
      'CAVE_POS_CANONICAL_PROFILE_ENABLED must be true for customer packaging.',
  ];

  static void verifyEntrypoint() {
    // Const assertions are evaluated by the release compiler, not runtime
    // assertions removed by AOT. This runs before Flutter, vault or SQLite.
    if (!_compiledRequirements.satisfied ||
        !_offlineRequirements.satisfied ||
        (standaloneOfflineCustomer &&
            !RegExp(r'^[0-9a-f]{64}$').hasMatch(offlineAcceptanceDigest)) ||
        (purpose == 'customer' &&
            !RegExp(r'^[0-9a-f]{64}$').hasMatch(acceptanceDigest))) {
      throw UnsupportedError(
        'Invalid POS build intent. See docs/pos-release-identity.md.',
      );
    }
  }
}

const _compiledRequirements = _ReleaseIdentityRequirements(
  isRelease: bool.fromEnvironment('dart.vm.product'),
  purpose: IdentityBuildPolicy.purpose,
  accountsEnabled: IdentityBuildPolicy.accountsEnabled,
  canonicalProfileEnabled: IdentityBuildPolicy.canonicalProfileEnabled,
  acceptanceDigest: IdentityBuildPolicy.acceptanceDigest,
);

class _ReleaseIdentityRequirements {
  const _ReleaseIdentityRequirements({
    required bool isRelease,
    required String purpose,
    required bool accountsEnabled,
    required bool canonicalProfileEnabled,
    required String acceptanceDigest,
  }) : assert(
         purpose == 'development' ||
             purpose == 'validation' ||
             purpose == 'customer' ||
             purpose == 'offline-customer',
         'Unknown CAVE_POS_BUILD_PURPOSE.',
       ),
       assert(
         !isRelease ||
             purpose == 'validation' ||
             purpose == 'customer' ||
             purpose == 'offline-customer',
         'Release builds require an explicit validation or customer purpose.',
       ),
       assert(
         purpose != 'customer' || (accountsEnabled && canonicalProfileEnabled),
         'Customer packaging requires both canonical Accounts defines.',
       ),
       assert(
         purpose != 'customer' || acceptanceDigest.length == 64,
         'Customer packaging requires the release preflight acceptance digest.',
       ),
       satisfied =
           (!isRelease ||
               purpose == 'validation' ||
               purpose == 'customer' ||
               purpose == 'offline-customer') &&
           (purpose != 'customer' ||
               (accountsEnabled &&
                   canonicalProfileEnabled &&
                   acceptanceDigest.length == 64));

  final bool satisfied;
}

// A separate lane, never an automatic fallback from canonical customer mode.
// The digest records reviewed provenance; it is not authority or a paid license.
const _offlineRequirements = _OfflineReleaseRequirements(
  offline: IdentityBuildPolicy.standaloneOfflineCustomer,
  isolated:
      !IdentityBuildPolicy.accountsEnabled &&
      !IdentityBuildPolicy.canonicalProfileEnabled &&
      !PosProductBoundary.legacyShopsEnabled &&
      !PosProductBoundary.restaurantEnabled &&
      !PosProductBoundary.independentBackendReady &&
      !bool.fromEnvironment('CAVE_POS_QA'),
  digest: IdentityBuildPolicy.offlineAcceptanceDigest,
  canonicalDigest: IdentityBuildPolicy.acceptanceDigest,
);

class _OfflineReleaseRequirements {
  const _OfflineReleaseRequirements({
    required bool offline,
    required bool isolated,
    required String digest,
    required String canonicalDigest,
  }) : assert(
         !offline || isolated,
         'Standalone offline packaging forbids Accounts, Shops, restaurants, QA and online backend.',
       ),
       assert(
         !offline || (digest.length == 64 && canonicalDigest == ''),
         'Standalone offline packaging requires its separate reviewed acceptance digest.',
       ),
       satisfied =
           !offline ||
           (isolated && digest.length == 64 && canonicalDigest == '');
  final bool satisfied;
}
