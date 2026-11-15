# Retail unfinished-sale recovery

Local/offline only. No payment-provider operation or automatic charge is added.
Schema32 adds a separate recovery journal; it does not delete existing business
records. One active draft per local cashier, within this device's database.

- Cart and customer/discount/tax/payment/currency context autosave serially.
  The UI displays “Saving sale…” until the queued write finishes. Recovery is
  of the latest durable save, not a guarantee that an unflushed last keystroke
  survives physical power loss. Original quantities and unit prices restore.
- Before payment instructions appear, an uncertain-payment marker is durable.
- Checkout freezes cart/navigation input. A stable operation ID, immutable
  payload fingerprint and journal completion are committed in the SAME SQLite
  transaction as order, items, tenders and stock. Exact retry returns that order;
  mismatched actor/revision/payload fails rather than making another sale.
- On restart, a completed sale shows its saved receipt number and directs the
  operator to history/reprint, never to take payment again.
- Uncertain payment requires explicit operator review. Only confirmation that
  no payment was received reopens editing. If payment was received, or evidence
  is unclear, the draft remains blocked for reconciliation. A verified-tender,
  audited manual record-only completion workflow is NOT implemented here.
- Missing/inactive product, missing customer or changed base currency blocks
  automatic restoration. Nothing is silently removed or repriced.
- Storage errors block checkout. Delayed autosaves cannot reopen closed rows.

## Verification

`bash scripts/check_retail.sh` includes service tests and five headless UI cases
using temporary fake records and intercepted printing. These cover uncertain
blocking, completed receipt acknowledgement, ordinary saved drafts, explicit
unpaid review, retained prices and actual cash-dialog checkout/journal completion.

`python3 scripts/check_sale_recovery_powercut.py` starts an owned headless test
process in a uniquely marked temporary root, kills only its own process group,
then reopens the same SQLite file. SIGKILL cases: uncertain-before-payment and
committed-before-UI-acknowledgement. Tests verify no automatic retry, one order,
one tender and one stock deduction. Mid-transaction rollback is covered with
SQLite ABORT injection, not a claim of a mid-transaction SIGKILL experiment.

This is not native-device visual acceptance, a physical power-cut guarantee,
real payment-provider testing, or proof against failing disks. No customer
records, live payments, billing or service settings were touched. Existing native
app artifacts must be rebuilt before they include this source change.
