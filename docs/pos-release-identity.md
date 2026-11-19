# POS identity: validation versus customer packaging

Source-only guardrail based on POS `6756a8e1aa2fac11d3575b4fe8ba19c5d3aa714f`.
Neither this change nor an acceptance record authorizes a login, grant, credential,
security-setting change, deployment, install or publication. No runtime setting,
customer session, business record or local staff credential is changed.

## Actual caller audit

- `AccountTab` calls only `fetchCanonicalAccountProfile` for personal presentation.
  Its management action opens Accounts `/account`. Offline, expiry, failed reads
  and session changes clear personal state rather than recover legacy names/photos.
- Both Account-tab sign-in placements use `CaveBrowserSignIn`. With the central
  define true it builds `CentralBrowserSignIn`, whose only authentication action
  is `signInWithAccounts`. With the define false its active legacy path calls
  `startDevicePairing` / `pollDevicePairing`, opens Shops `/link-device` (or
  `/register` with that return path), and redeems a product custom token.
- `RegistrationCard` is mounted on Dashboard and AccountTab. In central mode its
  first action now goes to Settings → Account, the same Accounts browser entry.
  Inside AccountTab, duplicate registration navigation actions are suppressed in
  central mode; the actual Accounts sign-in/cancel controls remain below the
  activation information. This prevents Settings/account deep links from
  recreating the same page instead of starting sign-in. Dashboard keeps its
  navigation action. It no longer independently opens Shops `/register` in that mode. The historical
  off-mode route remains available for explicit compatibility validation.
- `CloudSyncService.signIn(email,password)` has no production UI caller. Its
  `_authenticateAndStoreTokens` helper is called only by that method and
  `changeAccountPassword`. Both public methods already reject central mode.
  `sendAccountPasswordReset` has no production UI caller and already rejects
  central mode. `startDevicePairing` and `pollDevicePairing` also already reject it.
- `ensureUserProfile` is called only by legacy `signIn`; it formerly could create
  Shops `users/{uid}` with personal fields, role and shop limit. It now returns
  before storage/network access in central mode. No memberships or role defaults
  are provisioned by this patch.
- `fetchAccountProfile` is used only by legacy `ensureUserProfile`;
  `fetchAccountIdentity`, `fetchAccountDetails`, `updateAccountDisplayName` and
  `saveAccountDetails` have no production caller outside their definitions.
  All six personal read/write entry points now reject/return unavailable before
  token restoration, file/avatar access or network in central mode. The legacy
  avatar destination is Shops Storage `users/{uid}/avatar_*`; this path is never
  used for the canonical projection. No central owner media route is added.
- `refreshRegistration` calls `getPosRegistrationToken`, which signs an installation-bound registration license; inspected Shops source does not create a user/profile there. Licensing is not canonical profile permission.
- Existing native broker exchange/lookup remains necessary to prove the mapped
  product UID/email and establish the product session. It is not a canonical
  profile read. `_proveLegacyProductUid` remains a narrowly scoped legacy binding
  proof during an explicitly requested sign-in, not automatic migration.
- `_getValidToken` retains its existing central vault/binding/admission checks and
  off-mode credential compatibility. Existing session retirement on explicit
  successful central sign-in, logout and cancellation are unchanged. This patch
  does not claim current central authorization for every direct business writer
  after deletion. That server/offline/downgrade gate remains independent.
- `LoginScreen`, `FirstRunSetupCard`, `LocalOwnerTab`, `UserManagementScreen` and
  `AuthService` manage local staff/unlock credentials. AppShell's displayed staff
  name is that local session, not a fallback cloud personal profile. These remain
  unchanged, as do shop name/logo/contact fields, business customers, membership
  roles, receipts, signed licensing and offline sales.

## Build intent and supported local validation

`CAVE_ACCOUNTS_ENABLED` and `CAVE_POS_CANONICAL_PROFILE_ENABLED` still default false.
No source change silently enables either. Ordinary debug/profile/test workflows
continue to support legacy and canonical synthetic modes.

Release compilation must now declare `CAVE_POS_BUILD_PURPOSE`:

- `validation`: permits isolated release-mode QA with explicitly chosen feature
  defines, including historical off-mode compatibility checks. It does not assert
  readiness and cannot be used by either customer packaging script.
- `customer`: requires both canonical defines true and a 64-hex
  `CAVE_POS_RELEASE_ACCEPTANCE_SHA256` from the packaging preflight.
- `offline-customer`: a separate standalone-only lane, with all online, legacy
  Shops, restaurant and QA capabilities disabled and its own reviewed evidence
  digest. It never falls back from `customer` and does not accept this document’s
  canonical acceptance record. See [offline release requirements](pos-offline-release.md).
- `cloud-customer`: a separate optional native Cloud lane requiring the closed
  qualified profile, exact backend target and its own Cloud acceptance digest.
  It forbids legacy/canonical Firebase identity flags, beta and QA. Existing
  packagers do not activate this lane; see [Cloud release composition](cloud-qualified-release.md).
- `isolated-beta`: an explicit beta candidate intent with its separate private
  native identity and offline-only constraints. It is not acceptance or a fallback
  from either customer lane. See [isolated beta intent](isolated-beta-build-intent.md)
  for the exact-artifact native acceptance and later packaging lifecycle.
- Missing/default `development`, misspelled purpose, or incomplete customer
  settings fail constant evaluation. The entrypoint also checks before Flutter,
  SQLite, vault and background service startup. Runtime AOT assertion stripping
  does not remove a failing constant evaluation.

For a future separately authorized isolated native QA build, an example is:

```sh
flutter build macos --release --no-pub \
  --dart-define=CAVE_POS_BUILD_PURPOSE=validation \
  --dart-define=CAVE_ACCOUNTS_ENABLED=true \
  --dart-define=CAVE_POS_CANONICAL_PROFILE_ENABLED=true
```

Use `windows` or `linux` only on a supported target host. This command is documented,
not run here. It does not sign, stage, install or deploy. Use a separate worktree
and a disposable, authorized test environment. The purpose flag is **not a runtime
sandbox**: do not install/run the validation output against real user databases,
vaults or accounts. Do not distribute it or copy it into `website/files`. Native
release-mode QA is still required; debug/profile/unit tests cannot replace it.

## Customer packaging preflight

Previously both packagers ran bare `flutter build --release`, which used legacy
mode. Both now run `tool/check_release_identity.dart` before build/sign/stage or
network fetches, explicitly pass canonical values, `purpose=customer` and the
validated record digest, then recheck the exact source/evidence after compilation.
`--website-only`, `-SkipBuild` and unknown arguments are refused: a validation or
older binary cannot silently be reused. Existing packaging/signing/publishing
side effects remain separately authorized actions. Linux has no customer packager
in this repository; a future one must apply the same checks.

The packagers read these environment variables:

- `CAVE_ACCOUNTS_ENABLED=true`
- `CAVE_POS_CANONICAL_PROFILE_ENABLED=true`
- `CAVE_POS_RELEASE_ACCEPTANCE_FILE`: path to a separately reviewed local JSON record.

No acceptance record is provided. `.release-acceptance/` is ignored to keep private
acceptance evidence out of source. The preflight is read-only, uses the existing
locked `crypto` dependency, reads Git HEAD/status and bounded evidence files, and
makes no network request. Missing inputs, dirty/uncommitted source, wrong revision
or platform, altered hashes, missing/extra fields or evidence, traversal/URL paths,
empty/oversized artifacts and direct evidence symlinks fail closed. Stdout on
success contains only the record SHA-256 for embedding in the binary.

The record has exactly these fields:

- `version`: integer `1`.
- `decision`: `accepted-for-customer-packaging`.
- `product`: `cave-pos`; `clientId`: `cave-pos-desktop`; `projectId`: `cave-shops`.
- `sourceRevision`: exact clean 40-hex Git HEAD used by the packager.
- `platform`: `macos`, `windows` or `linux`, matching that packager's target.
- `nativeProfileContractSha256`: `8915985661d2b62c70b2f0aeed8de66ce2425d9cc5fa698dfa4232f02670088a`.
- `evidence`: exactly `nativeAccounts`, `nativeProfile`, `retirement`,
  `targetPlatform`, `upgradeOffline`. Each is exactly `{path, sha256}` with a
  relative, bounded regular local artifact and its lowercase SHA-256. Artifact
  paths use letters, digits, `_`, `-`, optional directories and a file extension.

Required evidence review, **not performed by the JSON validator**:

- `nativeAccounts`: intended enabled `productClients/cave-pos-desktop`,
  public-native PKCE flow, fixed project/client, existing verified workload
  identity/audience, original product UID/membership continuity and current
  central session/provenance/credential generation. No email-based adoption.
- `nativeProfile`: deployed `/api/auth/cave/profile-self-native-v1` and proof route,
  exact independent source `caveProfileReadPurposes/product-self-profile-v1/clients/cave-pos-desktop`
  and Accounts `productProfileReaders/cave-pos-desktop` approvals, fixed native
  purpose/broker binding, bidirectional mapping, bounded private avatar and honest
  unavailable behavior. Sign-in registration is not profile permission.
- `retirement`: real independent retirement authority/runtime composition and
  rechecks, including failure, central deletion/revocation and stale source
  sessions. Fake authority records or synthetic test grants are not acceptance.
- `targetPlatform`: isolated **release-mode** callback, cancellation/retry,
  OS-vault failure/restart, personal display/Arabic/avatar, expiry/sign-out/offline,
  and native platform acceptance, with exact validation source/defines/artifact.
- `upgradeOffline`: supported installed upgrade, staff unlock, retained business
  database/queues, original actor/shop identity, held work and downgrade/restore
  safeguards. No implicit account migration, destructive cleanup or new POS model.

This is evidence bookkeeping and accidental-misconfiguration prevention, **not
cryptographic build attestation, authorization or proof of the evidence's truth**.
A digest is not a live grant. A deliberate manual compiler invocation can fabricate
one, as a developer can alter source; it is not a security boundary. Reviewers must
verify evidence sufficiency, current deployment/configuration and actual authority
independently. No record can authorize cloud/security actions. Source commit plus
platform pins prevent accidental carry-over; they do not guarantee runtime state
has remained unchanged since review.

A passing preflight permits only a fresh packaging candidate. The resulting
**customer-purpose** artifact still needs its own exact hash, signing/distribution
checks and isolated smoke acceptance before release. Validation and customer
purpose differ, so validation evidence alone is not that final artifact's proof.
Publication, deployment, live permission/configuration changes and final approval
remain separate. Current live acceptance is unknown and no customer artifact has
been built, staged, installed or published by this change.

## Source checks

The default full synthetic suite includes legacy/offline compatibility. The existing
CI workflow now also runs a bounded explicit canonical-mode suite; it does not
build native binaries or contact a live provider. Compiler-mode probes evaluate
pure Dart constants, not a native executable. Packager failure tests substitute
mock tools. PowerShell execution and macOS/Windows/Linux packaged runtime behavior
remain target-host acceptance work, not inferred from these source checks.
