# Independent POS native transport (source only)

`pos-native-handler.cjs` is a disabled transport adapter, **not a deployed or
complete backend**. It has no HTTP listener, Admin SDK, credentials, database,
Firebase configuration, payment provider or environment auto-enable path.
Run synthetic tests with `node --test server/test/pos-native-handler.test.cjs`.

The paired Flutter `PosAccountsConfiguration` proposes a distinct client ID
`cave-pos-independent-desktop` and project `cave-pos`. Existing
`cave-pos-desktop` is registered against Shops; reusing its name without a
reviewed registration change would retain the wrong service/authorization.
Both client and transport remain unconnected to the production application.

## Contract provenance

Reviewed source references (read-only, not changed by this increment):
- Accounts `912a1ff`: `adapters/web/bridge.ts`, `http-gateway.ts`,
  `deletion-access.ts`. Native exchange uses code + PKCE + exact callback;
  bridge redeems server-to-server and checks grant project/admission epoch.
- Shops `0d504f0`: `functions/caveAccounts/nativeSession.js`, `gateway.js`,
  `admission.js`, `provision.js`. Its session endpoint supplies the admission
  receipt expected by the desktop client. This is source evidence, not proof
  that the same package is deployed.

## Required trusted composition, still missing

1. Register POS's fixed native client, exact loopback path, project and workload
   service identity/audience in Accounts. Qualify ownership of the POS HTTPS
   origin. Client URL checks are guards, not proof of ownership; never use a
   user-entered backend URL.
2. Compose the reviewed bridge **for cave-pos and the new client**, including
   current replay/deletion/revocation safeguards. Supply a wrapper with
   `projectId: cave-pos`, `clientId: cave-pos-independent-desktop`, and
   `nativeExchange`. Derive those binding fields from the actual trusted bridge
   configuration, never HTTP/user input. The transport rejects mismatches, but
   declarations alone do not prove token provenance. Do not inject a Shops bridge.
3. Supply a real per-request rate limiter, a verified POS admission session lease,
   a bounded JSON HTTP parser and trusted peer key. The adapter does not verify
   tokens itself. It denies missing dependencies and inconsistent lease projects.
4. Implement new-product idempotent provisioning and service-authenticated
   status/revoke/retire-access. Do not copy Shops provisioning wholesale: it
   writes shop-owner roles, limits, shops arrays and separate profile documents.
   POS local employees must remain local; Cave Accounts is canonical identity
   and profile. Closing Accounts must retire access without deleting POS sales,
   inventory, financial history or backups.
5. POS-owned organization/branch/register membership provisioning, management and
   plans-only catalog / entitlement issuance still need implementation. A read-only
   scope authorizer is now qualified below; this transport itself grants no paid
   feature, role or membership. No pricing is assumed.
6. Qualify emulators, wrong-project/role/isolation/revocation/retired-user tests,
   service configuration and cost approvals before enabling or deployment.

The tests use injected fake bridge/lease implementations and fake credentials.
They verify transport constraints and client namespace/protocol behavior, not
central grant verification or live Firebase behavior. No real provider was called.

## Source composition and plans foundation

`pos-accounts-bridge.cjs` now composes the transport with POS-bound, injected
Auth/store/backchannel dependencies. It checks central grant project, current
admission UID/epoch/state, atomically consumes session IDs, requests custom token
minting only after admission, validates revoked Firebase tokens with exact
project issuer/audience and custom-provider claims, and supplies required
session leases and own-session logout. Only `caveSessions` records are written;
no product provisioning, profile, staff, sale or stock writes occur.

The reference Accounts broker at `912a1ff` returns grant `expiresAt` as
`clock() + 60000` at redemption (`server/broker.ts`), a redemption deadline.
The reference bridge creates a one-hour product session; this composition uses
that convention. There is no lease extension endpoint: after one hour a fresh
central sign-in is needed. Firebase token refresh alone does not extend admission.

**Enablement still blocked:** trusted workload backchannel, genuinely POS-bound
Auth/store, central registry, new-product provisioning and verified central
revocation/retire-access delivery are not wired. `centralSessionId` is retained
but this module does not itself query central state. A session can only reflect
central logout/deletion once verified revocation updates its admission/session
records, so that propagation must be qualified before any enablement.

`pos-plan-entitlements.cjs` is a pure, disabled plans-only resolver. Signature
verification/revocation and the feature catalog are trusted injected services;
no signing keys, algorithms, paid catalog, prices or billing are implemented.
The comparison scope must come from verified installation/membership authorization,
never caller-selected request IDs. A verified plan is bound to exact POS organization/branch/register and validity
window; otherwise only the free offline baseline remains. Feature names in tests
are fictional fixtures, not product commitments. It is not wired into runtime
licensing and does not grant product membership or account authorization.

## Access retirement and entitlement verification qualification

`pos-access-retirement.cjs` implements the Accounts `912a1ff` retire-access
contract in source: exact central/product UID + operation ID + consecutive epoch,
atomic terminal admission latch, and exact idempotent receipt. Its separate
service-only ingress defaults disabled and requires a real workload-token
verifier matching pinned identity/audience before accessing the store. Synthetic
tests close a previously valid lease, retry the same operation and prove orders,
stock and profile fixture documents remain unchanged. No Auth deletion or
business data deletion is performed. General central logout/revoke delivery,
real service authentication/registration and runtime routing remain unconnected.

`pos-entitlement-signature.cjs` supplies real cryptographic verification for the
existing desktop two-part RSA/SHA-256 envelope using only a trusted pinned RSA
public key (minimum 2048 bits), not token-provided algorithms or keys. A current
entitlement/revocation predicate is mandatory. Synthetic tests generate ephemeral
keys in memory and check wrong keys, modified tokens, expiration, wrong scope and
revocation. No production key, issuer, price, provider or paid catalog exists.
This server-side verifier is not a new offline local authorization mechanism;
if the current-state verifier is unavailable, the resolver returns free offline.

25 Node synthetic tests pass at this increment. This is source qualification,
not emulator deployment or real Firebase/provider testing. Next enabling work
still requires trusted SDK/store/verifier composition, source provisioning,
registry/IAM review, exact region/cost decision and deployment authorization.

## Fake end-to-end online plan gate

`pos-online-plan-gate.cjs` composes the bridge admission lease with a required
server-side installation/membership authorizer and the signed-plan resolver.
Scope/catalog/roles are not taken from caller claims. Disabled/offline or failed
admission returns free; it never blocks local sales. The integration fixture
starts with native exchange, checks the signed plan for an authorized device,
rejects a foreign device, retires Accounts access, then confirms free fallback
without another installation authorization or business document changes.
All dependencies are still fake/unconfigured; no real provider was contacted.

## Latest read-only provisioning checkpoint

2026-11-14: authenticated Firestore database listing for `cave-pos` succeeded
and returned an empty list. No database was created. See
`../docs/independent-pos-plan.md` for the current immutable-location, first-eligible
free-quota and alerts-only versus service-specific spend-cap checklist. These
findings do not remove any backend composition, registration or cost gates.

## Failure and membership regression checkpoint

29 Node synthetic tests pass after adding repeated-request checks for removed
installation membership, a disabled catalog plan, membership/verifier exceptions
and an unavailable lease provider. Each failure returns the free baseline and
preserves fake business records; restored valid dependencies allow online plan
resolution again. These are injected failures, not live provider qualification.

## Restricted Firestore persistence adapter

`pos-firestore-store.cjs` supplies an explicitly disabled-by-default transaction
adapter for an injected `cave-pos` Firestore instance. Only admission, session,
retirement receipt and rollout reads are allowed; rollout and all business-data
writes are rejected. It creates no SDK, database, credentials or listener.

33 synthetic Node tests pass. A separate real local Firestore emulator run
verified concurrent transaction retry, rejected-write rollback, idempotent
retirement and unchanged fake order data. Emulator lock contention was retried
successfully by the SDK. No deployed Firestore rules/IAM or real Auth were tested.

To repeat, start a fresh, disposable Firestore emulator on `127.0.0.1:18089`, then run:
```
FIRESTORE_EMULATOR_HOST=127.0.0.1:18089 POS_FIREBASE_ADMIN_PATH=/absolute/path/to/installed/firebase-admin node scripts/check_pos_firestore_emulator.cjs
```
The opt-in harness uses the Firestore SDK dependency from that explicit installed
package, an explicit local host and synthetic documents only. It does not use
Admin credential initialization or initialize any live Firebase application.
The harness overwrites the emulator rollout fixture and leaves synthetic records;
never run it against a shared emulator containing other test work. Stop the owned
disposable emulator afterward. This is not backend enablement:
registration, admission provisioning, service identity, rate limiting, HTTP
runtime, real token verification and plans issuance still require qualification.

The local emulator harness also now composes the real Firestore adapter with
fake Accounts/Auth and plan dependencies: native session persistence, duplicate
exchange denial before a second mint, valid versus foreign installation, then
retirement denial and free-plan fallback. This passes with real emulator
transactions; central identity and cryptographic plan issuance remain fake.

## Server-owned installation scope (source + local emulator)

`pos-installation-authorizer.cjs` supplies the online gate's default-off
installation authorizer. It reads one coherent server-side snapshot of active,
non-revoked POS installation, organization, branch, register and user membership
records. Every project/id/cross-link must match; membership must explicitly list
the register. Caller roles, local employees, profile records and wildcard grants
are never consulted. Only the admitted bridge product UID is a valid caller.
Installation ID is an untrusted selector, not proof of device possession.

`pos-firestore-membership-store.cjs` is a separate read-only adapter for an
injected `cave-pos` Firestore instance. It exposes no mutation method and rejects
all identity/business paths. Membership is stored under
`posMemberships/{organizationId}/users/{productUid}`; other scope records are
`posInstallations`, `posOrganizations`, `posBranches` and `posRegisters`.
All records need `projectId`, exact ID bindings, `state: active`, `revokedAt: null`;
membership additionally needs `allowedRegisterIds`. These records must be backend-owned and client writes must be denied before
deployment. No deployed rules were verified; no service rules or IAM were changed.

41 Node tests pass. The real disposable local emulator also passes persisted
membership removal/revocation, restoration, wrong-installation denial and free
fallback, alongside exchange/logout/retirement and business preservation.
Accounts/Auth and plan issuer remain synthetic; this is not deployed SaaS.

This authorizes online plan resolution only, not business mutations or device
attestation. Provisioning, membership-management APIs, device binding, issuer,
production catalog, Accounts registration and actual runtime remain unfinished.
The extra snapshot is up to five document reads per plan check; no polling is
wired. Do not infer zero operational cost or a project-wide $5 hard stop.
Free local sales remain independent of all online failures. Restaurants must
use its own product/project/kind and records, not POS membership or plan grants.

## Current entitlement lifecycle and trusted catalog

`pos-plan-catalog.cjs` validates trusted operator-supplied plans-only configuration
and copies feature arrays. It defines no paid features or prices, rejects add-ons,
duplicate/malformed IDs and `free_offline` overrides. Disabled configuration
produces an empty catalog. The returned Map belongs to trusted backend composition,
not a request or a public catalog-editing endpoint.

`pos-current-entitlement.cjs` fills the signature verifier's fresh-state predicate.
It requires an exact server record matching entitlement ID, positive revision,
project/kind, plan, scope and validity window. Revoked, expired, superseded or
unavailable records deny optional online grants. The separate restricted
`pos-firestore-entitlement-store.cjs` only reads `posEntitlements/{id}` snapshots.
Stable entitlement IDs and increasing revisions must be enforced by a future
issuer; this reader does not create/renew plans or enforce one ID per register.
Backend ownership and denied client writes must be verified before deployment.

50 Node tests pass. The local emulator now uses ephemeral real RSA signatures,
the current-state predicate and persisted entitlement revocation/revision checks,
not a fake signature predicate. Central Accounts/Auth remains synthetic. No
production private key, issuance endpoint, billing, catalog pricing, scheduled
renewal or provisioning was introduced. One additional entitlement document read
is required per online grant check; no polling is enabled. The free offline core
is never suspended by plan expiration or cloud failure.

## Trusted issuance/renewal service (synthetic source qualification only)

`pos-entitlement-issuer.cjs` is disabled by default and has no HTTP entrypoint.
A required trusted `approveCommand` must freshly authorize the operator/service
and derive the exact membership scope, plan and explicit validity window from
server-owned approval. Caller-selected roles or payment success claims are not
an implementation of that dependency. There is no such production approver yet.

The stable entitlement ID hashes the exact project/org/branch/register tuple.
An atomic injected store persists the current revision and signed result plus
an operation-ID receipt; duplicate exact requests return that result, mismatched
reuse denies, and later revision/revocation prevents old-operation resurrection.
Renewal is an explicitly approved replacement window, not automatic billing or
an extension inferred from a price. Revoked grants require a new authorized
operation before reissue. Signing failure rolls back both records.

The injected signer must be side-effect-free and local because a real transaction
may retry. Tests use ephemeral RSA keys only. No production key, signing service,
issuance store adapter, endpoint, authorization policy or provider was configured.
The remaining live composition needs authenticated operator approval, exact
membership qualification, restricted writes/rules, signing custody and rotation,
retention for operation receipts, rate limits and approved service costs.

Issuer checkpoint: 59 total Node tests pass, including same-operation dedupe,
concurrent distinct operations, expired/corrupted receipt replay denial and
rollback after a simulated second-write failure. Issuance tests use a serialized
in-memory store; they are not real Firestore issuance transaction qualification.

## POS-only issuance persistence qualification

`pos-firestore-issuance-store.cjs` now supplies the separately injected atomic
issuance store. Default off, pinned to `cave-pos`, it permits only fixed-hash
`posEntitlements/{id}` and safe-ID `posEntitlementOperations/{operationId}` paths.
It exposes no delete and rejects identity/business paths, escaped transaction
handles and reads after writes. No SDK initialization, rules or live services.

62 Node tests pass. Real local-emulator transactions additionally qualify
concurrent same-operation dedupe, exact signed-result retry, renewal supersession,
stale-operation denial and rollback on injected failure after the entitlement
write. Fake business documents stay unchanged. Operator approval and Accounts/Auth
remain fake, keys ephemeral, and no production backend is enabled. This is a
POS-specific adapter behind portable service ports, not a shared SaaS foundation.

## Operator approval and POS service composition

`pos-issuance-approver.cjs` derives issuance parameters only from a backend-owned
approval record, after a required fresh operator verifier and explicit active
operator action/organization checks. Request roles, scope, plan and windows cannot
override that record. `pos-firestore-operator-store.cjs` exposes read-only coherent
snapshots of `posSaasOperators`/`posSaasApprovals`; it neither creates approvals nor
grants permissions. Production identity verification and approval creation remain
missing. Local shop staff are not SaaS operators.

`pos-saas-service.cjs` composes these portable ports with the catalog, issuer,
membership and current-entitlement resolver for POS only. No Firebase SDK or
HTTP listener exists in the composition; no shared admin or shared SaaS package.
72 Node tests pass. Actual local emulator tests exercise server-owned approval →
issue/sign → membership-bound resolve and denial for bad operator assertion,
revoked operator and foreign organization approval. Principals are fake and
signing keys ephemeral, not production identity qualification.

The initial authorization snapshot is now revalidated inside the same issuance
transaction before any writes. A mandatory callback re-verifies the operator
identity and reads current operator/approval records via that transaction;
parameters must still exactly match the initial approval. The issuance adapter
permits these two authorization collections for reads only, never writes.

Local emulator concurrency checks pause after initial approval, revoke the operator
or approval in another operation, then resume issuance: both deny and preserve
the existing entitlement. Authorization is serialized at the transaction commit;
revocation after a completed commit does not retroactively cancel that issuance.
Identity-verifier revocation outside Firestore remains the trusted provider's
responsibility. Production identity verification, approval creation, restricted
client writes/IAM, key custody, registration and runtime remain unconfigured.

## POS approval creation and audit (source-only)

`pos-approval-creator.cjs` requires a fresh verified creator and an explicit
backend-owned `create-approval` capability, separate from issuance operators
and local staff. Within the creation transaction it checks creator organization
permission, target operator action/scope and exact active org/branch/register/
installation links. A required trusted bounded validity-policy callback supplies
limits; no commercial duration, price or creator role is invented or enrolled.

`pos-firestore-approval-store.cjs` exposes only create operations for approvals
and audit records; authority/scope documents are read-only. Approval plus audit
is atomic, operation IDs immutable, mismatched/corrupted replay denied. Audit
records contain actor, action, scope, windows and timestamp, never assertions.
No update/delete API or production logging/retention policy is introduced.

78 Node tests pass. Local emulator qualification covers concurrent approval
creation dedupe and audit persistence, followed by issue/sign/scoped resolution;
fake creator/operator identities and ephemeral keys remain explicit. Audit
write-failure rollback is synthetic-tested. Production enrollment/identity,
validity policy, client-write restrictions, key custody and runtime remain
unconfigured; no shared admin panel or shared SaaS was added.

## Desktop plan overview boundary

The desktop POS services page now supports an optional display-only trusted
`PosPlanOverviewSource`: localized catalog descriptions and verified current
activation/expiry. It never changes premium permissions or issues a plan.
“Check activation” only refreshes status; no price, purchase, renewal or code-entry
flow is fabricated. Production still constructs the page without a source, so
online unavailable/free offline messaging stays honest and no HTTP starts.
A real authenticated POS status/catalog adapter and deployed service are still
required before this becomes a live account/plan UI. The tests use fake loaders,
not provider or native visual acceptance.
