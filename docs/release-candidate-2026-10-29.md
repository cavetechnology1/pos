# POS release candidate — 29 October 2026

Source version `1.2.1+4`, schema 25. Review branch only. Do not deploy Hosting, enable the central client, or publish
an installer until the approval and device acceptance below are complete.

The till now persists canonical shop-base amounts with a currency-precision
snapshot. New local sales cannot be relabeled by a display/tender selection.
Foreign-currency catalogue prices/costs are converted before entering the cart.
Invoice/cart/split subtotals use the same rounded-line/component policy.
New sale lines retain the original unit price, quantity and discount inputs so
their canonical rounded total can be reproduced on sync. Percentage service
quotes use exact decimal multiplication at the base currency's precision after
the rounded invoice discount; JOD 1.005 at 10% therefore records 0.101.
Amounts settle in integer minor units; true zero due no longer depends on a
floating-point comparison. POS and Shops exchange `currencyDecimalPlaces` on
new orders, and subsequent due payments use the order's snapshot. If the linked
shop's authoritative precision has changed, first sync is rejected for
reconciliation; the saved receipt remains local with a clear EN/AR review
message instead of silently repricing history.

Connected release also requires acceptance of reconciliation between multiple
tills and of remote settlements/closed orders in the local due list. Those
existing pull/reconciliation paths are outside this focused money correction;
do not advertise connected multi-till debt reconciliation as accepted.

Schema 25 adds only nullable `orders.currency_decimal_places` and
`due_payments.operation_id`, with a unique non-null operation index. Historical
amounts/currency labels are deliberately unchanged: older ambiguous mixed-
currency receipts need an owner reconciliation decision, never an automatic
financial rewrite. Back up before upgrade; an older binary must not open a
schema-25 working database. Roll back using the prior binary and an appropriate
pre-upgrade backup in a separate profile, retaining any newer unsynced work.

Local due collection rejects invalid/nonfinite amounts, overpayment and stale
settled/closed orders atomically. Reusing one operation ID returns its original
row; conflicting reuse fails. Re-entry is blocked from checkout/due-dialog
preparation through completion. Cloud payment retries continue to use stable
local payment IDs and the actual stored amount. The first order upload carries
the same stable IDs for dues collected offline before that upload, so later
replay cannot add them again; an absent cloud order leaves its payment pending. Recording a card/Whish payment
is still an operator confirmation, not independent processor settlement.

A false/canceled native printing result follows the same receipt fallback path
as an unavailable printer. PDF fallback is a saved receipt, not proof of paper
output. Native print, kitchen print and shift-report cancellation also respect
the platform's boolean result. Local selling, staff unlock and data recovery
remain available independently of central cloud authentication.

Customer edits no longer upload local credit limits as cloud debt, and cloud
balance is no longer pulled into the local credit-limit field. Actual local due
amounts remain derived from order/payment rows. Existing ambiguous values are
not automatically rewritten; review previously synced credit limits separately.

## Central Accounts contract and activation gate

The compile-time `CAVE_ACCOUNTS_ENABLED` default remains **false**. No registry,
runtime environment, account flag, credential or security setting was changed.
The paired Shops review branch implements the product gateway contract:

- `POST /api/auth/cave/native-exchange`: existing client ID / PKCE code,
  verifier and redirect URI; product UID must match the Firebase lookup.
- `POST /api/auth/cave/session`: strict empty JSON body, bearer product ID
  token, `X-Cave-Request: 1`; response is
  `{ productUid, projectId, expiresAt }`, with integer UTC milliseconds.
  The UID/project must match the stored product session; expiry is bounded by
  the original one-hour admission and is not renewed by refreshing an ID token.
- `POST /api/auth/cave/logout`: same empty-body/bearer/request-marker contract;
  revokes the authenticated own product session only. Local vault deletion is
  serialized first and remains possible offline. Business data and staff stay.

Before compiling a central-enabled distribution, approve a staging/pilot client
registration for `cave-pos-desktop` targeting Firebase **cave-shops**, its bounded
loopback callback `/cave/callback`, appropriate product admission policy and the
gateway's allowed native-client configuration. The current live registry/client
state was not changed. Deploy and verify the paired server/rules contract first.
Test wrong project/UID, denied/expired/revoked lease, account/shop switching with
pending work, browser return/cancel/retry and OS-vault restart behavior on signed
macOS and Windows builds. No live-account acceptance was performed here.

## Distribution and owner acceptance

Existing website feed/installers remain unchanged; a source version bump is not
permission to publish or replace a working installer's URL. Use separate
versioned installer names and retain the previous download and recovery path.

1. Run analysis, the full synthetic test suite and supported-platform release
   builds from the locked dependencies. macOS on this host may need the process-
   local `RUBYOPT=-rlogger` preload for its existing CocoaPods installation.
2. The owner supplies existing approved Developer ID/notary configuration or
   their Windows signing process separately. This change does not obtain or
   install certificates/credentials. macOS release compilation alone can produce
   an ad hoc signature and must not be represented as distribution signing.
3. On the signed/notarized Mac candidate, run
   `tool/check-macos-distribution.sh 'Cave POS.app' candidate.dmg`.
   The release builder currently staples the DMG; if the app itself is shipped
   separately, staple and validate that app as part of the owner signing process.
   On Windows, run `tool/check-windows-distribution.ps1 -Installer candidate.exe`.
   Record publisher, timestamp and SHA-256. These scripts are read-only gates;
   a failure must not be bypassed with an unsigned stable upload.
4. On dedicated Apple Silicon/Intel Mac and actual supported Windows profiles,
   install/upgrade an old synthetic profile and compare staff IDs, products,
   debts, stock, media and pending work. Test first launch, restart, reboot,
   offline unlock/selling and protected vault denial. No Windows-ready claim
   follows from a successful Mac build.
5. Verify USD 0.10 × 3 paid as 0.30, USD/LBP conversion and mixed tender/change,
   JOD three-decimal partial/final payments, weighted quantities, discount/tax,
   a stale due dialog, rapid button/keyboard submission and lost cloud response.
   Require one intended operation, correct stock and zero phantom debts.
6. With the actual approved printer/scanner and customer display devices, test
   EN/AR long/mixed-script receipts, QR/logo, paper widths, cancel/disconnect/
   out-of-paper, saved fallback and reprint without another sale; barcode/scale
   focus/repeated scan; display pairing, disconnect/reconnect and intended fields.
   No real printer, drawer or customer device was exercised in these tests.
7. Restore full ZIP and DB-only backups into disposable profiles. Compare amounts,
   debt/tenders, stock, media and pending owner binding. Test corrupt/future-schema
   rejection, full/unavailable drive and interrupted restore recovery. Define
   the supported return/refund policy; reporting a refunded status is not a
   completed money/stock reversal workflow.
8. Only after acceptance, approve versioned installer staging and Hosting/feed
   publication separately. Marketing readiness remains gated by these results.

## Local verification

- Four initial audit regressions failed against the unchanged baseline before
  implementation, then passed with the fixes.
- Final `flutter analyze --no-pub`: no issues.
- Final `flutter test --no-pub --reporter expanded`: 945 passed, one existing
  sibling-help-article fixture skip. The backup-history test now waits for
  actual local loading instead of a fixed delay; the navigation test isolates
  unrelated background notification I/O.
- Follow-up regressions first reproduced lost raw line discounts (plain and
  converted weighted items) and JOD percentage precision loss. These now pass,
  alongside decimal ties 10.075/2.135 and an invoice-discount service quote.
- `RUBYOPT=-rlogger COCOAPODS_DISABLE_STATS=true flutter build macos --release
  --no-pub`: compiled a universal x86_64/arm64 `1.2.1+4` app. CocoaPods refreshed
  local native-spec checksums; Dart dependency versions remain locked.
- The read-only distribution gate rejected the ad hoc app as intended. No
  Developer ID/notarized or Windows artifact, real OS-vault restart, printer,
  scanner, display-device or real-account acceptance is claimed.
