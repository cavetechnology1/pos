import '../services/cloud_paid_configuration.dart';
import '../services/pos_product_boundary.dart';
import '../services/cloud_native_profile.dart';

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

  static const cloudCustomer = purpose == 'cloud-customer';
  static const cloudAcceptanceDigest = String.fromEnvironment(
    'CAVE_POS_CLOUD_ACCEPTANCE_SHA256',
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
    // Parses only caller-owned public configuration; disabled returns before IO.
    if (CloudPaidConfiguration.requested) {
      CloudPaidConfiguration.validatePublic();
    }
    CloudNativeProfile profile;
    try {
      profile = CloudNativeProfile.compiled;
    } catch (_) {
      throw UnsupportedError(
        'Invalid POS Cloud profile. See docs/cloud-qualified-release.md.',
      );
    }
    // Const assertions are evaluated by the release compiler, not runtime
    // assertions removed by AOT. This runs before Flutter, vault or SQLite.
    if (!_cloudRequirements.satisfied ||
        (cloudCustomer &&
            (!CloudNativeProfile.validDigest(cloudAcceptanceDigest) ||
                profile.mode != CloudNativeMode.qualifiedRelease)) ||
        (!cloudCustomer && profile.mode == CloudNativeMode.qualifiedRelease) ||
        !_isolatedBetaRequirements.satisfied ||
        !_compiledRequirements.satisfied ||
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
             purpose == 'offline-customer' ||
             purpose == 'isolated-beta' ||
             purpose == 'cloud-customer',
         'Unknown CAVE_POS_BUILD_PURPOSE.',
       ),
       assert(
         !isRelease ||
             purpose == 'validation' ||
             purpose == 'customer' ||
             purpose == 'offline-customer' ||
             purpose == 'isolated-beta' ||
             purpose == 'cloud-customer',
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
               purpose == 'offline-customer' ||
               purpose == 'isolated-beta' ||
               purpose == 'cloud-customer') &&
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
      !bool.fromEnvironment('CAVE_POS_QA') &&
      !bool.fromEnvironment('CAVE_NATIVE_CLOUD_SETUP_ENABLED') &&
      CloudNativeProfile.compiledMode == 'disabled' &&
      CloudNativeProfile.compiledJson == '' &&
      IdentityBuildPolicy.cloudAcceptanceDigest == '' &&
      !CloudPaidConfiguration.requested &&
      CloudPaidConfiguration.manifest == '' &&
      CloudPaidConfiguration.acceptanceDigest == '',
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

// Candidate intent only. Actual distribution requires independent acceptance of
// the exact built bytes; no pre-build native acceptance digest is fabricated.
const _isolatedBetaRequirements = _IsolatedBetaRequirements(
  isRelease: bool.fromEnvironment('dart.vm.product'),
  beta: bool.fromEnvironment('CAVE_ISOLATED_BETA'),
  purpose: IdentityBuildPolicy.purpose,
  incompatibleFlags:
      bool.fromEnvironment('CAVE_ACCOUNTS_ENABLED') ||
      bool.fromEnvironment('CAVE_POS_CANONICAL_PROFILE_ENABLED') ||
      bool.fromEnvironment('CAVE_RESTAURANTS_CANONICAL_PROFILE_ENABLED') ||
      bool.fromEnvironment('CAVE_POS_LEGACY_SHOPS_ENABLED') ||
      bool.fromEnvironment('CAVE_NATIVE_CLOUD_SETUP_ENABLED') ||
      bool.fromEnvironment('CAVE_POS_RESTAURANT_ENABLED') ||
      bool.fromEnvironment('CAVE_POS_QA') ||
      bool.fromEnvironment('CAVE_NATIVE_INGREDIENT_RESTART_QA') ||
      bool.fromEnvironment('CAVE_QA_INGREDIENT_ACTIVATION') ||
      CloudNativeProfile.compiledMode != 'disabled' ||
      CloudNativeProfile.compiledJson != '' ||
      IdentityBuildPolicy.cloudAcceptanceDigest != '' ||
      CloudPaidConfiguration.requested ||
      CloudPaidConfiguration.manifest != '' ||
      CloudPaidConfiguration.acceptanceDigest != '',
  canonicalDigest: String.fromEnvironment('CAVE_POS_RELEASE_ACCEPTANCE_SHA256'),
  offlineDigest: String.fromEnvironment('CAVE_POS_OFFLINE_ACCEPTANCE_SHA256'),
);

class _IsolatedBetaRequirements {
  const _IsolatedBetaRequirements({
    required bool isRelease,
    required bool beta,
    required String purpose,
    required bool incompatibleFlags,
    required String canonicalDigest,
    required String offlineDigest,
  }) : assert(
         purpose != 'isolated-beta' || beta,
         'Isolated-beta intent requires the isolated beta channel.',
       ),
       assert(
         !isRelease || !beta || purpose == 'isolated-beta',
         'Beta release builds require explicit isolated-beta intent.',
       ),
       assert(
         !beta ||
             (!incompatibleFlags &&
                 canonicalDigest == '' &&
                 offlineDigest == ''),
         'Isolated beta forbids online/QA flags and reused customer acceptance digests.',
       ),
       satisfied =
           (purpose != 'isolated-beta' || beta) &&
           (!isRelease || !beta || purpose == 'isolated-beta') &&
           (!beta ||
               (!incompatibleFlags &&
                   canonicalDigest == '' &&
                   offlineDigest == ''));

  final bool satisfied;
}

// Separate optional Cloud release lane. It never enables legacy Firebase/Shops
// identity, never shares canonical/offline acceptance, and is not a paid license.
const _cloudRequirements = _CloudReleaseRequirements(
  cloud: IdentityBuildPolicy.cloudCustomer,
  requested: bool.fromEnvironment('CAVE_NATIVE_CLOUD_SETUP_ENABLED'),
  mode: CloudNativeProfile.compiledMode,
  profile: CloudNativeProfile.compiledJson,
  digest: IdentityBuildPolicy.cloudAcceptanceDigest,
  incompatible:
      IdentityBuildPolicy.accountsEnabled ||
      IdentityBuildPolicy.canonicalProfileEnabled ||
      bool.fromEnvironment('CAVE_RESTAURANTS_CANONICAL_PROFILE_ENABLED') ||
      PosProductBoundary.legacyShopsEnabled ||
      PosProductBoundary.restaurantEnabled ||
      PosProductBoundary.independentBackendReady ||
      bool.fromEnvironment('CAVE_ISOLATED_BETA') ||
      bool.fromEnvironment('CAVE_POS_QA') ||
      bool.fromEnvironment('CAVE_NATIVE_INGREDIENT_RESTART_QA') ||
      bool.fromEnvironment('CAVE_QA_INGREDIENT_ACTIVATION'),
  otherDigests:
      IdentityBuildPolicy.acceptanceDigest != '' ||
      IdentityBuildPolicy.offlineAcceptanceDigest != '',
);

class _CloudReleaseRequirements {
  const _CloudReleaseRequirements({
    required bool cloud,
    required bool requested,
    required String mode,
    required String profile,
    required String digest,
    required bool incompatible,
    required bool otherDigests,
  }) : assert(
         !cloud ||
             (requested &&
                 mode == 'qualified-release' &&
                 profile.length > 0 &&
                 digest.length == 64 &&
                 !incompatible &&
                 !otherDigests),
         'Cloud customer intent requires a separately qualified profile/evidence and forbids legacy, beta and QA flags.',
       ),
       assert(
         cloud || digest == '',
         'Cloud acceptance digest belongs only to cloud-customer intent.',
       ),
       satisfied =
           cloud
               ? requested &&
                   mode == 'qualified-release' &&
                   profile.length > 0 &&
                   digest.length == 64 &&
                   !incompatible &&
                   !otherDigests
               : digest == '';
  final bool satisfied;
}
