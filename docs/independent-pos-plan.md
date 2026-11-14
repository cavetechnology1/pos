# Independent retail POS release boundary — 2026-11-13

User decision: POS has not been deployed. No customer migration or data transfer
is needed. Preserve existing test records and previous integration work, however.

Cave Accounts remains the identity source for optional online services. The
free local POS must start and sell without Accounts, Shops or Firebase.
The existing Firebase Hosting project is `cave-pos`; Safari verification showed
its Firestore database has not been created. Do not blindly replace the legacy
project ID: its functions, rules and subscription contracts do not exist there.

## This increment

Default retail build disables all legacy CloudSyncService REST dispatch and
token admission, saved Shops links, sync scheduler, remote help refresh, legacy
proxy selection and cloud license maintenance. Shops settings/account/billing
and connection controls are hidden; old deep links go to local owner settings.
Saved preferences and business records are not deleted. Protocol code remains
on the prior branch and can be exercised only by explicit test build define
`CAVE_POS_LEGACY_SHOPS_ENABLED=true`; never set it for retail release builds.

This does **not** implement independent sign-in or plans. The current account
and billing screens are legacy Shops screens, so remain hidden until replacement
services are qualified. No backend provision/deployment was performed.

## Remaining

- Separate POS SaaS contract: organization/register/branch identities, plans only
  (no add-ons), signed entitlements, renewals and a free offline baseline.
- Register POS as a distinct Accounts product; no duplicate profile system.
- Confirm database region/cost policy and provision only with proper authority.
- Extract restaurant product/UI while preserving shared tested foundations.
- Native and full regression tests, old beta checkout reconciliation, release.
- Shops integration deferred, not revived implicitly by POS authentication.

## POS-native application boundary (second increment)

`PosOnlineService` is an application interface, not an invented or deployed
Accounts API. Its unprovisioned adapter returns only the free offline baseline
and cannot perform HTTP, purchases, sign-in, linking or record changes. Settings
now contains a distinct read-only POS account/plans availability page in English
and Arabic; the legacy screens remain disabled. No paid pricing or feature
assignments have been invented. This is scaffolding, not completed SaaS.

### Required contract before enabling online services

- Identity: Cave Accounts subject and canonical profile remain authoritative.
  POS must validate the Accounts-issued session through the approved existing
  product registration/exchange contract, not store another password/profile.
- POS business scope: organization ID, branch ID and register ID belong to POS.
  A Shops ID is not any of these. Backend authorization must bind the current
  subject to each operation's organization and role; never trust a submitted
  organization ID alone. Existing local records do not need transfer.
- Plans: POS-owned catalog and subscription records only. No add-on entities,
  payment-provider integration or price placeholders. A verified server-issued
  entitlement may unlock a qualified plan; client plan selection cannot.
- Offline: optional sign-in, no account prerequisite for baseline sales. Online
  outage or paid expiry must not erase records or block the free baseline.
  Signed entitlement expiry/renewal needs explicit tests before paid rollout.
- Integration: POS authentication cannot implicitly link Shops or enable sync.
  A future Shops adapter must be separately scoped and opt-in.
- Enablement gate: backend/API registration, costs/region decision, authorization
  rules, server tests and offline recovery tests are still outstanding. Wire
  the availability page to live service status only when this gate passes.

### Restaurant extraction safety assessment

Do not simply force restaurantModeProvider off: it preserves access to open
restaurant tabs. Gate both AppShell navigation and direct Tables/Kitchen routes,
remove restaurant choices for new staff only, and preserve existing roles,
backups, schema/history and open-bill recovery. Review table arguments into POS
and restored restaurant settings. Fork Cave Restaurants before removing its UI;
no restaurant data or workflow has been removed in this increment.

## Retail restaurant boundary (third increment)

Default retail builds now disable TABLE_ORDERING even if an old license contains
it. Kitchen navigation/direct routes are disabled; new staff choices exclude
waiter/kitchen while existing staff roles remain editable without relabeling.
Tables appear only when existing open bills need recovery. Empty/old table routes
cannot start a new restaurant bill. An admitted recovery session becomes ordinary
POS after final settlement; kitchen-send is hidden and guarded. Split bills keep
the remainder accessible. No schema, saved table settings, roles, bills or source
code was deleted. Archived restaurant test builds may explicitly enable
`CAVE_POS_RESTAURANT_ENABLED=true`, never a retail release.

Validation covers isolated temporary-database bill preservation, remaining split
bills, recovery mode, route types, role choices, and session revocation; it does
not claim a complete native interactive sale/receipt regression.

Actual optional Accounts sign-in remains blocked by a missing qualified POS
exchange/backend: the existing client targets
`shops.cave.technology/api/auth/cave/native-exchange` and the Shops Firebase
project. Repointing the URL/project alone cannot implement or authorize a new
protocol. No live backend resources or permissions have been changed.

Remaining recovery qualification issue found by review: the pre-existing
TableTabService.load skips saved lines whose product no longer exists. That can
persist a reduced cart after a restored bill is opened. This increment does not
fix that pre-existing behavior; fail-closed missing-product handling and a
restored/deleted-product test are required before release/recovery qualification.

Follow-up: the missing-product issue above is now fail-closed for retail recovery.
Strict load is checked both at route admission and before changing the cart or
active table. Missing products show a review message; the original saved bill is
unchanged. A temporary-database regression verifies its rows remain identical.
The legacy restaurant adapter behavior is retained for its separate review.

## Broader retail verification — 2026-11-13

Run `bash scripts/check_retail.sh` for the current focused retail gate (86 tests),
covering first setup, startup fallback/locale/window, local sale returns/tenders,
stock ledger and reconciliation, accounting, DB durability, receipts, local
capacity, standalone boundaries, recovery and services UI. Set FLUTTER_BIN if
Flutter is not on PATH. `--legacy-protocols` additionally runs 21 archived Shops
stock/purchase protocol tests with explicit test-only opt-in. The original
combined run had 17 failing cloud expectations because Shops is disabled;
separated retail and opted-in legacy suites both pass. Do not weaken retail
isolation to make archived cloud expectations pass.

Native release build succeeded at this revision using the already-installed
Homebrew CocoaPods (system /usr/local/bin/pod has a Ruby Logger error):
`PATH=/opt/homebrew/bin:/opt/homebrew/opt/ruby/bin:$PATH flutter build macos --release --no-pub`.
Output: `build/macos/Build/Products/Release/Cave POS.app`, 76.8 MB. Plugin Swift /
macOS deprecation warnings remain. Disk stayed above the 2 GiB reserve (4.3 GiB
free at completion). Generated Pod checksum-only changes were not retained.

This is build verification, not a native customer-data launch, notarization,
installation, deployment or complete release qualification. Independent online
Accounts/plans backend and interactive end-to-end native checks remain pending.

## Independent Accounts transport increment

Added a disabled-by-default `PosAccountsConfiguration` reusing the existing
central Accounts client, with fixed POS project/credential namespace and a new
proposed client ID. Account switching fails closed; fake tests preserve prior
credentials. Added a disabled backend native-exchange/session transport adapter
with dependency-injected reviewed bridge, session verifier and rate limiter.
See `server/README.md` for exact provenance and missing trusted composition.

27 Flutter protocol/layout tests and 12 opted-in archived continuity tests passed;
8 backend synthetic tests exercise request gates without any provider or database.
This is not completed registration, provisioning, paid plans or live sign-in.
The previous native build predates this source-only increment; no newer native
artifact or deployment is claimed.

## Bridge composition follow-up

Source-only POS bridge now performs grant/admission/replay/session checks through
injected dependencies and supports own-session logout. Synthetic composition
checks preserve business records. Added disabled plans-only entitlement resolver
with signature-verifier/catalog injection, exact scope and expiry gates and free
offline fallback. No paid prices/features, SDK configuration, provisioning,
central revocation delivery or runtime feature enablement was added. See server
README for the one-hour session limitation and explicit live blockers.

## Retirement/signature follow-up

Added disabled service-only terminal access retirement based on Accounts' exact
operation/epoch receipt contract. Source tests demonstrate retirement denies an
existing POS lease without deleting business documents. Added pinned RSA public
key verification for the existing token envelope plus mandatory current-state
check; only ephemeral synthetic keys were used. 25 Node tests pass. Real workload
verification, provider store, Accounts registration, general revoke propagation,
provisioning and live runtime wiring are still not configured.

## Customer-facing offline setup and integrated fake gate

Found and fixed a remaining first-run UX issue: after local setup the retail
build still offered the old Shops connection chooser. It now goes directly to
the local dashboard after the existing recovery-key step. English/Arabic widget
tests exercise the actual setup form and navigation with fake local Auth.
The focused retail script now includes these two tests (88 total).

The disabled source online plan gate now joins bridge admission, server-authorized
installation scope and signature/catalog verification. 27 backend synthetic tests
pass, including native exchange -> signed plan -> foreign-device denial ->
terminal retirement -> free fallback with business documents preserved. This
is not production integration, and no release build after this UI fix is claimed.

## Refreshed native artifact (2026-11-13)

Rebuilt source `4fb841a` with the default retail flags (legacy Shops and restaurant
features off), using the same per-command Homebrew CocoaPods PATH above. Native
macOS release build passed: 76.8 MB, universal arm64/x86_64. Executable SHA-256:
`d788ed009bd371ddf911716e9954cc77511c91ea72c6324e839e9e5229ee5e91`.
The monitored build retained the 2 GiB reserve; 3.4 GiB remained at completion.
The build-only Pod checksum delta was restored, with no dependency changes.
Node synthetic suite rerun: 27 passed. The latest 88-test retail run and
independent review remain the source qualification, not a claim of interactive
native QA. No native launch against customer files, distribution, signing,
notarization or deployment was performed.

## Real backend enablement and cost gate

No cloud resources were created or changed. Optional online functionality remains
disabled; free local operation is not blocked by this decision.

Required before real online testing:
- Choose the POS backend region and approved spending policy; inspect billing
  usage before claiming any free allowance remains.
- Provision a POS-owned database, Auth/Admin binding, API runtime and trusted
  workload identity. Register the distinct POS client and service audience in
  central Accounts, without importing Shops roles or profiles.
- Implement bounded request handling/rate limits, idempotent provisioning,
  installation membership and central revocation/retirement delivery.
- Qualify the exact SDK/store/IAM bindings and failure/retry paths with isolated
  fake records; do not enable merely because injected fake tests pass.
- Define plans/features and entitlement issuer/key rotation. No prices or paid
  features are inferred from synthetic test fixtures.

Official pricing checked 2026-11-13:
- Firestore permits one free-quota database per project: 1 GiB storage, 50,000
  reads/day, 20,000 writes/day, 20,000 deletes/day, 10 GiB egress/month. TTL,
  backup/PITR and restore operations have no free usage.
  https://firebase.google.com/docs/firestore/quotas
- Cloud Run has a free tier, but build/artifact storage and outbound transfer
  are separate billable dimensions. An exact monthly total cannot be established
  without region, traffic, resource sizes and current shared billing usage.
  https://cloud.google.com/run/pricing
- Artifact Registry's first 0.5 GiB-month allowance is shared across a billing
  account, not renewed for each project. Do not assume a new POS project means
  another free artifact allowance.
  https://cloud.google.com/artifact-registry/pricing

Recommendation: finish the free offline beta independently. For online plans,
obtain an explicit allowable cloud-cost policy rather than promise guaranteed
zero costs on Blaze. Scale-to-zero and quotas can reduce usage but do not by
themselves establish a zero-dollar guarantee across all services.

## Final entitlement-boundary review correction

Independent review found cached legacy Shops licenses could still grant optional
features through the shared premium provider. Retail now ignores those grants
without deleting the cached token; desktop baseline features remain available.
An explicit test proves the standalone paid-feature path never reads the legacy
license provider. Archived opt-in tests retain legacy grant behavior. Standalone
locked-feature copy no longer advertises Shops add-ons or unavailable purchases.

Focused retail gate: 91 passed; archived capability checks: 3 passed; affected
analysis: no issues. Backend synthetic rerun: 27 passed. A final monitored macOS build after these corrections passed (76.8 MB, universal
arm64/x86_64), retaining 3.4 GiB free. The compiled App.framework/App SHA-256 is
`b22812f1bbf3036cfd4cf66f09f6e88cb35ff882d0b3c728b50870ea92579e65`.
This is the Dart application payload; the native runner hash above remains
unchanged. Obsolete Shops subscription banners are hidden after preserving
local low-disk warnings. Interactive isolated native smoke tests, signing and
distribution remain unperformed.

## Firestore/budget read-only recheck (2026-11-14 00:49 UTC)

`gcloud firestore databases list --project=cave-pos
--format='json(name,locationId,type,freeTier,createTime)' --quiet` returned `[]`
with exit 0. This confirms no currently listed database, not a billing balance,
existing budget, or configured backend. No records were read or written.

Deployment checklist refinements from current official documentation:
- Only the first eligible database per project receives free quota, regardless
  of database ID; do not assume every named database is free. Backups, restore,
  PITR and TTL have no free usage.
  https://firebase.google.com/docs/firestore/pricing
- Database location cannot be changed after provisioning. Check existing default
  Google Cloud resource-location constraints, runtime proximity and intended
  users before choosing; an empty database list does not prove location is
  unconstrained. No region was selected or provisioned.
  https://firebase.google.com/docs/firestore/locations
- Alerts-only budgets notify, but do not stop usage or spending.
  https://docs.cloud.google.com/billing/docs/how-to/budgets
- Do not generalize this to all budgets: separate spend-cap budgets now support
  Cloud Run and Cloud Run functions among listed eligible services. Firestore
  is not listed. Caps scope to one project/service; delayed enforcement can
  still incur overages, and ongoing fixed resources continue accruing charges.
  They therefore do not establish guaranteed zero cost for the full POS stack.
  https://docs.cloud.google.com/billing/docs/how-to/budgets-spend-caps

Before online enablement, obtain an explicit region and spending policy compatible
with the user's no-added-cost constraint. Inspect actual service/budget eligibility
and all charge categories, not just a budget-alert amount. Existing offline
operation remains available. No database, billing setting, budget, IAM, service
configuration or production data was changed during this check.

## Region / free-quota decision note (2026-11-14)

No region has been selected. Candidate recommendation: a regional database and
API co-located in `europe-west1` (Belgium), subject to default-resource constraints
and measured customer latency. This is not a zero-cost region guarantee or a
provisioning instruction. Firebase documents regional locations as lower-cost
than multi-region and location as immutable after creation:
https://firebase.google.com/docs/firestore/locations

Published Standard free allowance remains 1GiB, 50,000 reads/day, 20,000
writes/day, 20,000 deletes/day and 10GiB outbound/month. This is an allowance,
not verified remaining billing capacity or an operating budget. Spark does not
include Cloud Functions; the proposed server runtime cannot be described as a
complete guaranteed-free Spark SaaS:
https://firebase.google.com/pricing
https://firebase.google.com/docs/firestore/quotas

Source-level floor before retries: native exchange reads two documents and
writes one session; an admission lease reads two; first retirement reads three
and writes two. Plan membership/current-entitlement checks add reads not yet
specified. Illustration only: 100 registers polling a two-read lease every five
minutes for 24 hours consume 57,600 reads/day, already beyond 50,000 before other
operations. Keep local sales independent of network polling; online frequency
and complete traffic assumptions must be measured before cost promises.

Decision needed for live enablement: approve the exact immutable region and a
bounded billed-service policy, or keep hosted SaaS off while releasing offline.
No price, paid plan catalog, billing enrollment or service setting is changed.
