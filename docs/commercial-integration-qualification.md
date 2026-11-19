# Commercial integration qualification

The optional native Cloud workflow uses Cave Accounts leases and exact product,
organization and installation framing. Its online snapshots are informational;
they are not signed offline licenses. The existing free till remains independent.
The native setup remains off by default. The separately qualified Cloud customer
source lane described below can admit a future reviewed release; beta and offline
lanes keep Cloud disabled.

## Repeat the source pairing

Use the pinned Flutter/Dart toolchain, locked cached dependencies and a clean
committed Cloud checkout. The local Firestore emulator must already be running on
`127.0.0.1:8799`; the installed Firebase Admin SDK must be exactly 13.10.0.

```sh
flutter pub get --offline
export CAVE_CLOUD_SOURCE="$(cd ../cave-cloud && pwd)"
export CLOUD_TEST_FIRESTORE_HOST=127.0.0.1:8799
export CLOUD_TEST_ADMIN_SDK="$CAVE_CLOUD_SOURCE/runtime/node_modules/firebase-admin"
flutter test --no-pub test/cloud_commercial_pairing_test.dart
flutter analyze --no-pub
bash scripts/check_all_modes.sh
```

The opt-in pairing test reports a skip when these explicit prerequisites are
absent. Qualification must run it with them present. The complete mode matrix
discovers the test automatically and retains the environment above.

`tool/cloud_commercial_pairing_server.mjs` imports the actual Cloud native runtime,
commercial factory and domain services. It uses a random namespace in a fixed
demo project through the real SDK/emulator. Accounts admission and merchant
responses are synthetic; global fetch is denied. The merchant's production
protocol qualification is a fixture, not a live merchant or provider check.

The Dart gateway retains its HTTPS Cloud origin. An injected test-only client
forwards the original native path, body and headers to the owned loopback server;
production URL validation is not weakened. Controls travel over the child
process's private stdin, with no control HTTP endpoint. The harness rejects a
dirty Cloud checkout, reports its commit and source digest, and rechecks both
source and working-tree state before teardown.

Coverage includes current installation context and explicit enrollment; lost
invoice-preparation reply and reconstruction with the same retained order;
checkout, verified fixture settlement and schema-2 status; nonoverlapping renewal
without losing current coverage; period-end cancellation, keep-active and
immediate cancellation with history; tenant/product/installation isolation;
current viewer context without payment mutation; unknown checkout recovery
without a second provider creation; and session revocation.

## Free offline workflow

`test/free_offline_combined_workflow_test.dart` uses actual services and temporary
SQLite files. Each unavailable, invalid-signature and expired Cloud entitlement
case performs local owner setup, one cashier, product/customer creation, cashier
cash sale, English/Arabic PDF receipt generation, owner-only idempotent partial
return/restocking, database close/reopen, real ZIP backup/restore and another
reopen. Original sale, tender, return, inventory and staff rows are compared.
The free owner/cashier/catalog actions require no Cloud evidence; the existing
owner plus one employee policy is preserved. An effective HTTP-construction
canary is checked before asserting zero journey HTTP clients.

The existing process-recovery harness separately terminates only its own fixture
process groups and verifies uncertain/committed SQLite recovery. Neither that
harness nor database reopen is hardware power-loss, installer or OS-reboot
acceptance. The HTTP guard does not disable Mac networking, raw sockets or native
plugin networking. PDF bytes are not physical printer acceptance.

Durable commercial intents contain only exact commands and safe scope identifiers,
never Accounts grants, provider secrets, checkout URLs or receipt objects.
File flush/atomic rename and reconstruction tests establish app-private,
same-isolate recovery evidence; they do not establish directory-fsync, power-cut
or multi-isolate durability. Ambiguous or corrupt records remain held for review.

These checks establish source/local integration. Actual Accounts registrations,
live merchant qualification, native browser/platform acceptance, release enablement,
signed offline delivery and deployment retain their separate approval and
verification requirements. No real payment or customer data is used here.

## Verified source checkpoint — 2026-11-18

Against clean Cloud `9a53e34ca6a88fb844c800c7345173e65ba15f4d`, the complete
mode matrix exited zero: 2,152 retail, 237 explicit legacy, five QA, 14 offline
customer and 98 Node cases passed, plus 30 pure-Dart contract checks, both owned
SIGKILL recovery phases and 21 fake packaging tests. Analyzer reported no issues.
The actual new Cloud pairing ran; it was not skipped.

Four conditional skips remain across those batches: default process recovery and
legacy WhatsApp each run in their dedicated modes; the old Shops real-emulator
bridge lacks its separately supplied Shops source, and an archived help fixture
lacks its external sibling dataset. They are not new Cloud payment acceptance.

Twenty-three focused widget cases passed. Eight clearly fixture-marked EN/AR
1440-pixel desktop/480-pixel narrow renders were inspected with readable money,
UTC dates, provider/verification separation and no observed overflow. Source
renders are distinct from [actual native acceptance](native-acceptance-2026-11-18.md),
which found follow-up UI correctness issues before release.


## Qualified native profile source — 2026-11-19

The optional source composition now has closed disabled/development/qualified
release modes and a separate Cloud customer build purpose/evidence digest. The
backend target uses the same canonical JSON and golden digest as Cloud's actual
helper, with the full cloud_tenant_sets namespace path. Qualified catalog,
context, commercial and entitlement replies require that exact header before
body use; requests also send the expected target so the server can refuse
misrouted writes before domain work. Accounts has a separately configured
issuer/audience and uses no Cloud target header.

Final focused profile/runtime/gateway/commercial/workspace and native Accounts
broker/session checks passed 116 cases.
The new source-only intent probes plus existing identity, settings, screen and
backup cases passed 197 checks. Exact source/evidence upgrades reopen the same
installation, organization, enrollment generation and commercial command; another
target or copied legacy/foreign bytes cannot replay them. No bearer, receipt or
provider URL is persisted. Existing development constructors remain compatible.
See [profile contract and limits](cloud-qualified-release.md).

No profile is activated, no new native artifact was built from these edits and
no live Accounts/provider/deployment assertion follows. The previously inspected
8a285d1 beta bytes and their separate native acceptance remain unchanged.

First-run routing follow-up (2026-11-19): two EN/AR owner-setup route cases pass
in default offline mode, and the same two pass under the explicit development
Cloud profile. The local owner is created in temporary SQLite, unavailable online
setup is absent, the available optional entry opens the account/plans settings,
and an HTTP-construction canary remains zero. The chosen-language toast and fresh
backup summary also passed the existing settings/screens/backup cohort. Final
root analyzer and whitespace checks passed after these changes. Native evidence
remains scoped to the unchanged 8a285d1 beta; source-only profile tests do not
activate a release or establish real provider settlement.


## Actual qualified export pairing — 2026-11-19

The source-only audience correction `908f010` makes native grants target the public
Cloud origin; target.accountsAudience binds the managed Cloud→Accounts receiver
only. The 33 focused profile/runtime/workspace checks and analyzer passed after the
correction. No profile was activated and existing beta bytes remain unchanged.

The upgraded POS and Restaurants Dart pairing cases both passed through actual
qualified `createNativeExport` raw request checks, native/domain composition and
installed SDK 13.10.0 on explicit loopback emulator on port 8799. Exact clean Cloud source
fc9b6abc55d96a2d221af2b9d1d712a67e18d0fd and expanded source digest
b4fcfdc20a6b99480ee512905501ec069ce9f17eeb9a71dd5837e0ad803a1a25
were checked before/after each run. Qualified `CloudWorkspaceAccess` accepts the
public native grant. Missing/foreign target organization-create requests return
403 before export SDK loading or domain writes; correct target responses are
validated before use. The managed workload audience is separately asserted.

All retained lost-reply/reconstruction/exact-retry, unknown checkout without
redispatch, qualified fixture status, renewal/current coverage, cancellation
history, current viewer/revocation and tenant/product/installation checks passed.
Product-bound grants cannot authorize the other product's native route. More than
31 actual commands pass the closed commercial admission instead of the old
shared pilot fence. Accounts/provider/merchant dependencies remain fictional; no
live credential, endpoint activation, real payment or paid offline license is
established. These source tests do not replace exact-artifact native acceptance.

## Whole ed8c93d source matrix — 2026-11-19

The frozen, pushed ed8c93d source passed the whole mode matrix: 2,206 retail and
237 explicit-legacy Flutter cases, 98 Node cases, five QA cases, 14 offline
customer cases, 30 pure Dart contracts, both owned-process recovery phases and
21 packaging checks. Analyzer was clean. Three retail conditional skips and one
unchanged external Help fixture skip remain scoped; the actual qualified Cloud
export pairing executed against clean fc9b6ab with its expanded digest checked
again at shutdown. No live Accounts/provider dependency was used.

The preceding aggregate run exposed a release CLI fixture that omitted the
newly imported native profile source. The ed8c93d change adds that fixture input;
the four unchanged CLI cases and the final full matrix passed. No release guard,
flag, dependency or application behavior was relaxed.

This checkpoint precedes the last employee/feature/Daily Summary/local Help and
checkout-origin source follow-up. Their final matrix and fresh native artifact
must be recorded separately. Existing accepted artifacts do not acquire new
source behavior merely because those tests pass.

## Whole 7b12739 matrix and subsequent native finding

Exact clean 7b127390e9095441f184bee41f5470efdf9a8090 / Cloud
aef9b04adf6a386eddd38ebd1743baabddfe387e passed: retail2,228 (three scoped
conditionals), explicit legacy237 (one unchanged external Help fixture skip),
Node98, QA5, offline-customer14, Dart contracts30, both actual owned-process
uncertain/committed SIGKILL phases and packaging21. Actual qualified pairing
executed with expanded Cloud digest
434fa04a41b46b20d77eed9a95d419569158d401031eba79de76e33f8282bfeb;
source/tree/clean guards were identical before/after. Log SHA-256:
01ea46eb5d54ef4f06a2e710fba4dfc3b9962cd4410d0d951fcd3b77384933a2.

The subsequent bffa98c CI-only commit pins two official action revisions; all899
other tracked files remain byte-identical. Actual 7b native acceptance then found
a new cash-entry precision defect. That blocker and subsequent correction tests
are separate from this passing baseline; see the native record. Existing
historical reads and exact committed replay must survive a new-entry fix.

## Cash precision source correction — 2026-11-19

New physical tender values and paid amounts must fit the declared currency grid
(0–4 places), allowing only binary representation noise. Invalid/unknown currency,
negative/nonfinite/malformed values and the observed USD4.505 input are rejected.
The dialog gives localized EN/AR feedback, safely presents missing/duplicate
currency definitions, selects prefilled input and rechecks current text on click.
Change now uses the selected currency precision instead of a fixed0.005 cutoff;
unrepresentable change holds confirmation. Deliberate partial/due flows remain.

Persistence validates inside the transaction after existing exact replay/fences
and before financial/stock effects. Current base identity/precision must remain
coherent; source currency grids and aggregate converted net must agree with paid
money. Foreign converted fractions retain the existing aggregate rounding policy.
Historical rows are never repaired and completed exact replay precedes new-entry
validation. No item-price, weighted-quantity or overpayment policy was changed.

Final combined financial cohort:168 passed; final analyzer has no issues.
This includes33 new real temporary-SQLite service cases and the44-case UI/helper
cohort, plus existing cash/foreign/due/saved-money/recovery/free-offline assertions.
Both independent source reviews are clear. No existing business assertion was
changed. Failed new-fixture setup attempts remain separate from passing evidence.
The complete committed matrix, fresh artifact and native invalid-entry/correct
cash/change/return/restart/restore checks follow this source milestone. The old
7b12739 artifact remains unchanged and still exhibits the observed defect.

## Complete payment-producer closure — 2026-11-19

The exact d45c353 POS matrix passed2,283 retail cases (three existing conditionals)
then stopped in legacy mode at236 pass / one unchanged external Help skip / one
new-record fixture failure. Later phases were not run or attributed to that
aggregate. The due/no-journal fixture supplied a stated LBP90000 conversion but
never installed its currency metadata. The repair adds only that explicit setup
in both original test files; all original business assertions, names, skips and
legacy gates remain unchanged. Both files then passed26 cases each.

The producer audit found and closes ordinary partial-card raw base conversion,
ordinary due falling through to card entry, and manual Whish using display-only
FX fallback. Card entry now validates original physical currency money, normalizes
only proven binary source noise, retains the same-source raw FX witness and
canonicalizes paid base money once. Deliberate partial/overpaid policy is retained;
Restaurants' frozen quote/snapshot and recipe/table/journal fences are unchanged.
This records an observed terminal payment and never charges a card.

Ordinary due retains zero paid without a card dialog and preserves required
customer/permission checks. One awaited immutable full currency/profile snapshot
precedes pricing/payment instructions; active physical choices derive from the
existing settings policy. An inactive base can supply calculation metadata
without becoming an offered tender. With no effective preference, checkout uses
only an actual active choice; explicit invalid FX stays blocked. Strict Whish
quote validation happens before paying preview, uncertainty or instructions,
without changing manual full-total policy or claiming provider settlement.
Captured actor/session, customer, method, cart and pricing inputs are checked
again after asynchronous boundaries and before effects.

Actual component-to-service cases passed10 per product; real PosScreen-to-SQLite
context/debt/Whish cases passed21 per product, including EN/AR, delayed metadata,
inactive base/no-preference and late customer/method/session changes. Cash/base
component cohorts passed55 per product. Their final combined producer/financial
cohorts passed210 POS and267 Restaurants; these overlap the component counts,
which must not be summed as independent tests. No source guard or retained
business assertion was weakened to make fixtures pass. Current full matrices,
new artifacts and native financial acceptance remain separate gates.
