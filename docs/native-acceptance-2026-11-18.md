# Native acceptance — 2026-11-18

## Local order-time source correction; new acceptance pending — 2026-11-19

This follows source `74c2c12f026365d77f44e7401f1493194f77e6df`. That exact beta's
V2 eleven-check acceptance and private ZIP remain preserved with their original
scope; they do not contain this later timestamp correction and are not a corrected
release artifact. Its original profile restoration is complete; no profile is
currently staged by this source milestone.

The native sale timestamp is SQLite's full-second, space-separated UTC default.
The earlier presenters treated it as local time: for example, a recorded UTC
`16:41` appeared as `16:41` on a UTC+2 device. A new order-specific reader now
converts that known representation and explicit-zone ISO instants to the device's
local time for receipts/PDF/preview, dues, WhatsApp receipt text and history's Today
filter. Historical naive ISO T, minute-only and date-only forms keep their local
interpretation; invalid formatter values remain raw and invalid WhatsApp dates
retain their existing omission. Stored timestamps, IDs, amounts and schema do not
change. The generic formatter and shift/subscription date behavior are unchanged.
Financial reports using SavedRecordDate retain their separately labeled as-written
calendar-date contract; those report days may differ from local receipt/history
days near midnight.

Actual OrderService/temporary SQLite and public presenters reproduced eight wrong-
date/Today failures plus a correct nonzero-timezone control in each product at both
UTC+2 and UTC-5 before the correction. The final new cohorts passed **13/13 in each
of four product/timezone runs**, with zero skips/errors, independent local-date
oracles, unchanged selected raw/economic rows and no real network/output. Both
whole-project analyzers report no issues. POS's adjacent cohort passed 255 cases
with the one unchanged `archived local review await cancels output after host
disposal` skip; Restaurants passed 258 with zero skips. The adjacent results precede
only two unused-import removals per product, whose exact reverse-hash proof and
final focused/analyzer checks are retained. Counts across these cohorts overlap.

Source qualification:
`/private/tmp/cave-order-time-final-qualification-20261119/final-qualification.json`,
SHA-256 `828bf66bf031c62263ca83ec917fcbb8aa5a408fe379603198edf907d77fdd0b`.
Independent actual-source peer review SHA-256
`10af4c957054de8ee5723e13082c8219e6e621202f52dab48953551d7b301c37`;
root combined review
`/private/tmp/cave-native-order-time-layout-root-source-review-20261119.json`,
SHA-256 `5eec6c202757e68f4718184e21c55f5bacf98f81ebe1b79904fe94ce60c7f6a0`.
The decisive RED source copies were reconstructed afterward and match their
contemporaneous hashes exactly; the report discloses that provenance and the four
brace-only test lint edits. Initial fixture-authoring failures remain separate.

This records a reviewed **source milestone**. A new committed-source whole run,
new ten-OFF beta, independent physical inspection and actual native acceptance are
still required. No earlier binary or acceptance inherits this source correction.
No source/default/beta paid or online activation gate is enabled. Real provider,
Accounts/project access, hosted CI and actual signed paid OS custody remain
separate gates. The owner keeps `cave-cloud-34d0f` and explicitly chose continued
local work with project access resolved later; no new access or deployment is
inferred. Work continues without Developer ID as previously instructed.


## Captured notification lifetime and receipt-review readiness — 2026-11-19

Restaurants `0b34ed83` completed its whole Flutter phase with 3,202 passes,
one unchanged external Shops skip and one failure. The split-checkout test had
already verified committed sales, tenders, ingredients and table remainder, then
tapped receipt review before the asynchronous recovery UI became actionable.
Its fixed short drain did not establish readiness. A separate late callback
subsequently accessed the captured notification messenger after disposal.
The failed whole run is preserved, and no downstream phase is claimed as run:
`/private/tmp/cave-native-final-restaurants-0b34ed83a3bc-20261119/result.json`,
SHA-256 `a7c127e14733c97b188a2bb5c0ae738c58227c95b393ed47294d945280fa4fd1`.
An unchanged focused pass did not clear or relabel this failure.

The shared notification helper now returns before its first context access when
the captured messenger is no longer mounted. Actual widget regressions captured
a real messenger, disposed its widget tree and completed a held asynchronous
operation: each product first reproduced the original error while its live
positive control passed, then both passed after the three-line guard.
Restaurants now waits for the actual enabled receipt-review button before both
split receipt taps using the existing bounded 80-by-100ms helper. Every original
financial and journal assertion and the timeout budget remain intact.
No service, schema, financial, paid-policy or custody behavior changed.

POS passed both focused lifecycle cases; Restaurants passed all 13 split and
notification cases, with no skips. Both whole analyzers and the retained legacy
proof passed (165 methods, 11 parts, 12 families, 705 expectations, 136 retained
cases, zero differences). Qualification report SHA-256
`2064c659bf0a454737deeca90d30bbb476b6c6525ba2a23572db2edca7b8b594`;
independent final peer review
`eb880f5e9a5bf528d1e8bbc9c374788d6bb22dd07dcf879c914b70964d417842`.
New exact committed-source whole qualification and artifacts remain required.
The owner has no Developer ID and requested continuing without it for now;
private local beta work continues, while signed release and actual paid Keychain
custody remain unqualified. No bypass or live activation is introduced.

## Exact POS 7704 offline native acceptance passed — 2026-11-19

The independently inspected POS `7704ba886887e2518c3771b07d65bf983117e518`
passed actual native upgrade and clean first-use, two-product offline import,
stock counts, owner-plus-one free employee capacity and excess refusal, cashier
switching and draft preservation, zero-paid credit and collection, partial card
recording and collection, invalid cash precision rejection, cash/change and
receipt, owner return/restock, manual ZIP marker restoration and Arabic cold
restart. Three sales total USD 15, one return USD 4.50, net USD 10.50, no dues,
Coffee 9 and Tea 8 were observed and independently checked in credential-free
operational snapshots. Card entries were fictional manual terminal records;
no provider was contacted. Generated recovery-key content was never output/copied.

Exact acceptance `/private/tmp/cave-native-7704-0b34-acceptance-20261119/pos-7704-native-acceptance.json`
has SHA-256 `8a4e804669fade7f944e82207c938b65c4512cc9eb2dac9dc5c195605d94e9ba`;
root observations `a57d2362e8bce1c55dc312de6674e55f19d952d6b82a78a2d61dc7506b7eebe9`.
This binds candidate record
`6d1c8394976f1dcc7ad81908c6488f06548fa8c3ad153df732664165cb83305c`
and 268-entry bundle
`2e51349cc8c34c10fd887a467d5ed8f497513660d3b46cf46c87263bd5e8482c`.
Both beta apps were closed; the original complete fictional profile was restored
byte-identically and the fresh accepted fixture preserved separately. Restoration
proof `68dd76509d41e392302f050a4f0027b731775cd18321bdea063e6be67f32e478`.
Before/after upgrade snapshot digest is `7a29c9eda7c2e219f4f906626954d85a7f85e7d621b4c3ac8a32106a78401cac`;
before/after Arabic restart digest is `a02fc07ca7d47c26783ebe86f86f4953e8356809165469486082afd9abd337fe`.
This acceptance belongs to the immutable 7704 artifact and does not relabel a
subsequent notification-guard build as accepted. No package/public release,
Developer ID/notarization or actual paid device-custody result is claimed.


## Offline product creation and partial-save correction — 2026-11-19

Actual POS `396be83` first-use testing found a blocking Quick Add failure: a
two-product offline list stopped at 50%, leaving only the first product with an
empty SKU. The schema correctly requires unique non-null SKUs; both Quick Add
producers supplied the same empty value and lacked save-error cleanup. Real
widget-to-ProductService/temporary-SQLite tests reproduced that exact constraint
failure in both products, plus the same optional/hidden ProductForm defect.
Default required/manual identifiers and historical rows remain distinct contracts.

The correction generates an IMP-prefixed UUID only for new missing identifiers
in the supported flows. It preserves required/manual and edited identifiers,
including historical blanks, without changing ProductService, schema, uniqueness,
payment, license or existing financial behavior. Saves freeze validated input and
actor before awaits, disable busy edits/duplicate dispatch and hold Escape/back.
Only explicit read-only pricing preflight errors remain editable. Every error
after entering persistence holds for Close/review, even if its text resembles a
validation failure. Quick Add reports confirmed rows honestly, preserves category
and product side effects, refreshes both consumers and never automatically
retries an uncertain row or restarts a partly completed batch.

Both focused cohorts passed 38 cases with zero skips: 21 new actual-widget/SQLite
and lifecycle cases plus 17 unchanged adjacent regressions. Owned analyzers and
diff checks are clean. Final source/test checkpoint
`/private/tmp/cave-quick-add-product-form-final-checkpoint-20261119.json` has
SHA-256 `4317c9c62271cce58aaff55b75a34c263e4b4fdd4fb2167d18a46dff3c2c60f0`;
independent peer review `8e8fde6ba8ae7cef5ab1784cfe975240da5198c9aa26e42dbe892bf175c3b3dc`.
Original causal red assertions/logs and the pre-fix source snapshot are preserved.
New committed-source whole qualification, fresh exact artifacts and actual native
catalog/financial/staff/backup acceptance remain required.

The actual failed native report is
`/private/tmp/cave-native-396-ff4-acceptance-20261119/pos-396be83-native-quick-add-blocker.json`,
SHA-256 `bf28709a8e7d19c2e073a966ba09fc41f8f816c1afb64d92b29f51c62d74d4a8`.
Root quit with verified backup, preserved the failed fictional fresh profile and
restored the complete original profile byte-identically; restoration proof
`178711ce642fd893692aba8bf25dba1bca0bedbd7933d5be868843e025370a3b`.
Original seven sales/three returns, stock and history were retained. The old
396/ff4 source and physical passes retain their exact scope; neither artifact is
relabeled fully native accepted. No credentials/recovery key, live payment,
customer signing/custody, public deployment or real customer data was used.


## Plain-Dart configuration regression and correction — 2026-11-19

The complete POS `1aa85163` run stopped naturally after its retail phase with
2,490 passed, three explicit skips and 16 failures. All failures were retained
plain-Dart identity/configuration probes: public intent validation had imported
Flutter-only runtime dependencies, and copied-source CLI fixtures lacked the
new transitive modules. Source, tracked inputs/assets, HEAD and tree were unchanged
throughout the run. Both actual Cloud commercial and signed-management pairings
ran and passed in that phase; those scoped results do not make the whole run green.
The preserved failure report is
`/private/tmp/cave-native-final-pos-1aa85163b786-20261119/result.json`, SHA-256
`92bef090e0346e637ffc5a5c57fb04cec7dd6fec17f76c9833e2c1e7a785e9d4`.

The shared correction extracts pure public flags/profile/trust validation from
Flutter composition. Normal main explicitly checks runtime/platform eligibility
before bindings, locale and SQLite startup; that validation constructs no device
store or authority. Disabled/default paths return before configuration parsing or
paid IO. Existing positive and negative CLI assertions are unchanged; the copied
fixture now includes the actual required pure modules. The bounded corrected
cohorts passed 106 POS and 84 Restaurants cases, including new actual plain-Dart
and pre-binding checks. These counts overlap earlier focused cohorts.

Current source freeze SHA-256
`5335cbb72e93a6ebbbaffe8787b560bb4dc5d8f2dbb05a4f9d9496201b94f7ec`
binds the 15 corrected source/test paths. A fresh complete qualification against
the corrected committed source is required before a new candidate build. The
failed run, older physical artifacts and their accepted workflow scopes remain
unchanged. Current generic beta instructions now describe ten OFF flags; historical
nine-flag physical evidence retains its original source binding. No production
activation, signing/entitlement, live provider or real customer-data change occurs.


## Reviewed signed-management source milestone — 2026-11-19

This source milestone implements target/product/installation-bound signed employee
allowances, per-paid-period issue/refresh eligibility, exact uncertain-request
resolution and explicit existing-installation/device replacement. The primary
owner plus one employee and useful core operations remain permanently free
without Accounts, Cloud or a subscription. Existing staff and operational records
are retained when additional employee creation/reactivation is held.

The current qualified checks are separate overlapping cohorts, not an additive
whole-product total:

- 110 paid core/provider/service/transport cases per product, clean selected
  analyzers and macOS-12 Swift typechecking. Persistent OS custody is unqualified.
- Both actual Dart clients paired with clean Cloud
  `19d73c7efc57b1c4047e8ac90eeb9d56628d630f`, installed Admin 13.10 and explicit
  loopback Firestore. Canonical closure, lost-response recovery, same-installation
  fresh-key replacement without another payment, signed denial and a new paid
  period with a retained old head passed. Keys, Accounts and provider inputs are
  fictional/ephemeral; this is not a live provider or native Keychain result.
- 135 final UI/workflow cases per product with zero skips and clean owned
  analyzers. Separate unselected purchase-availability consent, exact recovery,
  staff/context replacement, view interruption/reopen, first-use restart and
  read-only customer-label history behavior are covered. EN/AR source fixtures
  render at 920px available width with readable references and unchecked action
  confirmations; Arabic explicitly describes used employees out of the total.
- Both explicit Cloud-requested and qualified paid-OFF modes passed their three
  actual provider/SQLite cases per product. The chosen Cloud edition ignores
  legacy cached allowance authority even while paid delivery is OFF. Existing
  default/explicit legacy assertions, valid RSA verification and cached bytes are
  retained. The POS existing-mode cohort passed 23 cases per mode and Restaurants
  passed 30 per mode; no historical entitlement is globally revoked or rewritten.

Evidence: `/private/tmp/cave-native-paid-owned-final-followup-qualification-20261119.json`
(SHA-256 `1a567eb5bce3ffe3ccfa6b0b3a1cf2cfc949a1abfa6fc77eb547594bf5057964`)
and `/private/tmp/cave-paid-management-ui-final-checkpoint-20261119.json`
(SHA-256 `1a7a4e85ff50b826d33df1ba628b2aed4319b7231c0df9d617bf5e892bdbe570`).
These reports bind precise source/log/render hashes; private fixture harnesses are
not product entrypoints. Root independently reviewed representative final EN/AR
paid, device and terminal-resolution captures.

Whole exact-commit matrices, guarded fresh artifacts and their actual native
acceptance remain the next required qualification. The exact older native
artifacts below retain their original accepted workflow scopes and hashes. Actual
customer signing/access-group custody, owner production policy, Whish merchant
contract/origins/finality, real Accounts/authority/ingress, hosted CI and explicit
activation/release review remain separate gates. Default/release/beta paid gates
stay OFF; no entitlement change, signing identity, live key/provider, public IAM,
deployment or real customer record was used in this source milestone.


## Exact 3809212 corrected workflows and fresh first-use — 2026-11-19

Exact startup beta 3809212 also passed actual fresh first-use setup without an online account: English open-shop setup, a fictional owner and shop name, then an offline dashboard. A cold restart retained the owner and did not repeat setup. The generated recovery key was never output or copied. This used a reversible fresh marked app profile; the complete original fictional profile was restored byte-identically, preserving seven orders, three returns, staff, customer, stock and the older diagnostic order. Report SHA-256 `1b98941cc97040d8fc70f7e92cb919a2822ff8e1616c151159a7f9063dd50675` at `/private/tmp/cave-pos-native-38092123-fresh-first-run-20261119.json`; restoration proof `0f2f6fb6d5c71689be06b33bd70894607f4ab352f814c8a673926efe6b93e6a4`. This supersedes the exact-artifact first-run pending statement below. The original workflow report and artifact hashes remain unchanged.

The same unchanged inspected artifact passed owner-to-cashier held-draft recovery, customer selection and zero-paid debt/collection, partial card/debt collection, invalid USD 9.005 rejection, USD 9.00 cash sale/tender 10/change 1, owner one-unit restocking return, manual ZIP marker restore and Arabic cold restart. Original report SHA-256 `3972cc5a900760549a3d42ba8752879986e8085424e1612107afa7570f7255a2`. Candidate record `600268a0f2babdc24c9f52969ee443003c393e07cc0369fa9a56a4a74aac72d1`; bundle `7dd48632f5726daf2865f533db14fdc5e3dc0a6cda10ac5f038b0242b13ae8ae`. Historical raw-tender anomaly remains unchanged. Only fictional isolated-beta data was used.

This closes the observed duplicate-workspace startup defect and the listed scoped offline workflows for 3809212. It does not qualify newer paid source, OS key custody, Developer ID/notarization, Intel/macOS-12 runtime, real provider/Accounts, hardware or public release. Shop-details onboarding progress without optional phone was inconsistent after restart; source follow-up is assigned. Earlier blocker reports below remain historical rather than current claims for 3809212.


## Exact bb208b74 native check and startup blocker — 2026-11-19

The fresh exact-source isolated beta passed independent physical inspection:
candidate-record SHA-256
`6131cb7c423324b16bd7906092af1aefde0dd5f8ca9316158009b02f3158c760`,
268-entry bundle SHA-256
`4b4b80204c7158a1a67a776372427ee09cd506fe6e384824347d1942cd1fba8d`.
Both remained unchanged after actual native use. The complete source matrix also
passed on bb208b74; source, artifact and accepted workflows remain distinct.

Actual Arabic upgrade retained the fictional owner/shop, products, staff and
history. USD 4.505 visibly produced the localized precision error and disabled
cash confirmation. A valid one-coffee sale at USD 4.50 with tender USD 5.00
produced paid USD 4.50/change USD 0.50 on receipt
`R-1795081718105-C9A3`; stock moved 9 to 8 exactly once. The old anomalous raw
4.505 fictional order was preserved unchanged. Cold launch selected the owner;
the earlier cashier selection was a pre-exit observation, not cold-launch
session persistence. Explicit cashier switching, limited language/appearance
settings and the chosen English toast worked.

**Not accepted:** choosing a fictional customer for the cashier's first tea
blocked draft saving before checkout. Review Again retained the unpaid tea but
lost the customer selection; choosing the retained customer reproduced the hold.
There was no fifth order or extra stock/tender effect. The actual startup/login,
owner cash sale/receipt preview and switch sequence reproduced this in source:
default `/login` route generation also mounted a hidden `/` workspace. After
staff switching it opened a second hidden till, competing for the same cart and
journal. The narrow single-initial-route correction passes the actual startup regression,
preserving the journal guards and held draft rather than clearing them. The
route-only cohort passed 21 cases plus navigation/display/QA checks; analyzer
reported no issues. Named routing and secondary entrypoints are byte-identical.
The first new cashier due commit records paid 0/due 3 without a tender and
acknowledges the same retained draft once. These are source fixture results, not
a replacement native artifact.

Final native debt/card/return/restart/manual ZIP marker-restore acceptance needs
corrected exact bytes. Graceful exit reported verified backup (4 of 4), and
inventory confirmed no beta remained running. Partial observation report:
`/private/tmp/cave-pos-native-producer-partial-20261119.json`, SHA-256
`6d3b5c8069388045ed4762c50924c13321a9f1f48d2f75216847520fb10b75ff`.
No real provider, terminal, printer, customer data or Cloud activation occurred.
Paid-delivery source is a separate newer phase and cannot inherit this artifact's
hashes or acceptance. Earlier checkpoints below remain historical evidence.


## Native 7b12739 financial follow-up — 2026-11-19

The independently inspected isolated 7b12739 beta has record SHA-256
`f5a7ea0d403d113496a722f406f2262714d0fac8a40eeac47a03ab1490a51fd7`
and 268-entry bundle digest
`795d17c518ed09bdda878e73753611f370ed924e6470546d202b2584c3d135fe`.
Its fifteen universal components, macOS 12 metadata, strict ad-hoc signature,
five entitlements, normal beta entrypoint, disabled Cloud and eleven packaged
bilingual Help guides passed independent inspection. No notarization or other
platform runtime claim follows.

Actual native upgrade preserved the fictional shop. The corrected employee page
showed owner plus one free local employee and truthful local roles. A fictional
cashier was added without a password under existing open mode; a second employee
was rejected with the correct allowance message. The switcher explicitly says
open mode records a selected person without verifying identity. Cashier settings
exposed language/appearance only, history exposed only its own order, and the new
local Help guides were visible. English-to-Arabic switching worked.

**New release blocker:** the coordinator appended `5` to the prefilled `4.50`
tender rather than replacing it. New USD input `4.505` was accepted for a `4.50`
sale. Receipt/history showed paid `4.51`; a read-only check of the exact marked
beta order confirmed recorded precision2, total4.50, paid4.51 and one raw tender
4.505/in-base4.505. Coffee stock moved10 to9 exactly once. The display warning
preserved raw evidence but does not validate such a new payment. The dummy record
is retained; no financial row was corrected, deleted or rewritten.

The app was gracefully quit with its automatic backup verified; inventory then
showed no beta running. New-entry precision/net consistency needs correction in
both products, followed by focused/full qualification and fresh inspected bytes.
Correct-cash/change, owner return, restart and manual restore acceptance remain
pending for the eventual corrected artifact. No real money, credential, provider,
customer record or physical printer was used. Existing checkpoints below remain
immutable historical evidence.



Source correction now passed its focused financial cohort and clean analyzer,
with independent review. This does not change the inspected old app bytes or mark
the native blocker resolved: the corrected source still needs a fresh inspected
artifact and actual invalid-entry/correct cash/change/return/restart/restore
acceptance. See the commercial qualification record for exact source scope.


The subsequent producer audit also corrected card FX canonicalization, ordinary
due-to-card fallthrough, invalid manual Whish quote fallback and asynchronous
currency/intent context handling. Actual screen/component-to-database regression
cohorts now pass in both products. The eventual native pass must exercise zero-paid
customer debt and valid card/cash recording, in addition to rejecting USD4.505.
Existing observed app bytes and fictional anomalous history remain preserved.

## Inspected ed8c93d upgrade and UX follow-up — 2026-11-19

A fresh detached isolated beta was built from exact pushed source
`ed8c93d787ce06b7649388ae2b08dc2f0277622d` and independently inspected.
Candidate-record SHA-256:
`e24defe51fb61fc5c6486ce1f58d7f41693935c8693a08749b17d4c62da3ba1f`.
The 267-entry bundle-manifest digest is
`6029b7701f462e4999ffe2632c6ed3bc754ac89a3456eb441787013015a5b31a`.
Its normal entrypoint, isolated identity, disabled Cloud flags, five entitlements,
15 universal binaries/macOS 12 metadata and deep strict ad-hoc signature passed.
This does not establish notarization or runtime coverage on Intel/macOS 12.

Actual native upgrade preserved the disposable fictional owner, two products,
two orders, two returns and USD 4.50 net revenue from the accepted 8a285d1
checkpoint below. Changing Arabic to English produced the corrected English
language-change toast. No staff or new monetary record was created in this
limited pass. The exact ed8c93d app remains separate from later source changes.

The Local Employees page still displayed obsolete legacy account/paid-plan
guidance. The subsequent source batch corrects the actual local allowance and
roles, gates unavailable online controls, gives honest feature/hardware guidance,
removes the unavailable shared Daily Summary navigation entry and ships eleven
bilingual local POS Help guides. Focused source tests and independent review
cover those changes; fresh whole-source qualification, exact-source artifact and
native staff/cashier/restart/restore acceptance remain required after freeze.
No real customer data, payment, provider, printer or deployment was used.


## Updated exact-candidate native checkpoint — 2026-11-19

Source `8a285d1010111e3df89879ad4bb3b4203671a5ad` was freshly built in a
detached checkout and independently inspected. App path:
`/private/tmp/cave-pos-commercial-beta-8a285d1-20261118/build/macos/Build/Products/Release/Cave POS Beta.app`.
Candidate record SHA-256:
`b4a9d3b843597eb250c854f78590f4a9fc166ca2f919bc8c898038836b5d5340`.
267-entry bundle-manifest SHA-256:
`6a978a57a9b5d1912064b323505810646ef8ff4fa3be40c0e7c8b3871d822594`.
Both slices of all 15 binaries, macOS 12 metadata, exact beta identity/flags,
five entitlements and deep strict ad-hoc signature validation passed. This is
not Developer ID/notarization or Intel/macOS-12 runtime qualification.

Actual native controls verified on those unchanged bytes, with a disposable
isolated shop only:

- Upgrade retained the owner and first fictional product. Dashboard add-product
  immediately refreshed both dashboard count and checkout catalog. Five local
  setup steps were shown, with no unavailable legacy-online setup step.
- Coffee quantity 2 × USD 4.50: cash sale USD 9.00, tender USD 10.00, change USD
  1.00 and readable local PDF receipt. One-unit non-restocking credit USD 4.50
  survived graceful restart. Return UI showed exactly one remaining unit.
- After explicit opening-quantity review, local stock tracking was enabled.
  Tea cash sale reduced stock 5 → 4; checked restocking return restored 4 → 5
  and recorded one USD 3.00 credit. No provider or physical printer was used.
- Manual database/images ZIP creation and restore completed through the native
  UI. Dashboard showed two products, two orders, two return entries and USD 4.50
  net revenue. A second graceful restart preserved all four financial entries.
- Native Arabic checkout at 1000×680 displayed shaped RTL strings, readable
  product cards, prices and stock. Arabic selection persisted across restart.

The initial partial-credit dialog had a stale accessibility tree after a long
interruption; safe read-only checking found exactly one credit, and a graceful
restart showed the correct persisted return and remaining quantity. Subsequent
tracked-return confirmation closed normally. No confirmation was used to
create a duplicate credit.

Observed source follow-ups: the language-change toast used the previously
selected language, and the app-shell disk monitor could leave a ten-minute-old
record count in Backup settings. Source now uses the selected locale for that
toast and refreshes the health monitor after the asynchronous backup list load.
These source changes are newer than the accepted 8a285d1 artifact; their own
verification and any replacement native build are separate evidence.

Still separate: native cashier-role/secondary-window acceptance, physical
printing, platform coverage, live Cloud/Accounts/Whish, public release and
deployment. No canonical app data, recovery keys, credentials or real customer
payments were used or copied into this record. Existing historical evidence
below is preserved.


## Baseline inspected artifact

Cave POS Beta 1.2.1 (5), source `1977a15b698537e3ec366045218e3759c4af83d0`,
bundle identity `technology.cave.pos.beta`. Before launch, the complete bundle
manifest matched its prior independent inspection exactly: `9f78e50f721784e758d30e172debf9532d0067f0d718e724f308bfb14fd2b77f`.
This is the existing isolated normal-entrypoint beta, ad-hoc signed and without
Accounts, Cloud, legacy Shops, restaurant or QA activation. It is not a newly
built commercial client, Developer ID signature, notarization or release.

Native controls are available again. An initial launch call stalled, then the
actual first-use form was observed. No OS security protection was bypassed.

## Observed with disposable fictional beta data

- Open-shop local setup completed without an online account or password.
- Product creation from the dashboard saved exact values (cost 2.00, sale 4.50,
  stock 10) in the isolated beta SQLite database. The product form correctly
  rejected an absent SKU before the final successful save.
- **Release blocker found:** dashboard and checkout retained the previous empty
  product-provider result after that route returned. Direct SKU lookup also read
  the stale cached list. The saved row remained present; no duplicate product was
  created to work around the problem. A central successful-save refresh fix and exact
  UI-route regression are source-qualified; rebuilt-artifact acceptance remains
  pending.
- **Onboarding follow-up:** the standalone dashboard still shows an optional
  legacy online-shop connection step even though that lane is off. Remove the
  dead action is now hidden, and its legacy provider is not read under the
  standalone policy. Rebuilt-artifact acceptance remains pending.

Only the beta-private marker and whitelisted fictional product fields were read
for diagnosis. No production database, credentials, recovery keys or signing
material were copied into this record. No physical printer, real payment, live
identity or customer data was used.

Native sale/receipt/return, restart, upgrade and backup/restore acceptance remain
unfinished. Source-level combined workflow, process recovery and commercial
pairing tests are separate evidence; see [source qualification](commercial-integration-qualification.md).
After the fixes, build a clean candidate and bind acceptance to its exact bytes.
No archive, prerelease publication, deployment or release approval is established.

## Source correction verified

The unchanged actual Dashboard → form → Save → POS test reproduced the old bug,
then passed with exactly one saved row and an immediately visible product/count.
Independent checks passed: 27 product/scanner/catalog cases, five explicit legacy
mode cases, and 16 EN/AR dashboard/products/product-form/POS screen cases at both
1000×680 and 1920×1080. Analyzer and diff checks are clean. Optional legacy mode
retains its enabled setup step; standalone setup has five local steps and zero
legacy-link reads. No core money, stock or persistence behavior was changed.

These are source checks after the full commercial matrix. They do not mark the
older already-running beta or a not-yet-built candidate accepted.
