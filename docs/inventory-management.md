# Inventory controls and local returns

Open **Products → Inventory** for tracking status, guided physical counts,
movement history and sync review. English and Arabic use the existing app
localization and role model.

## Authority and counts

For a standalone catalog, an active owner or manager can explicitly enable or
disable stock tracking. Enabling requires confirmation that opening quantities
have been reviewed. Nothing enables tracking automatically. For a linked shop,
the tracking setting remains authoritative on web/mobile; POS shows the setting
and can refresh it. Catalogs retaining cloud product identities cannot silently
become independently managed local stock.

Existing product quantities are changed through guided counts, with a required
reason. CSV imports still use the normal catalog update path and identify the
importing actor. A linked physical count uses the existing canonical stock-count
operation and its observed quantity precondition. Network retries retain the
same operation. An explicit recount obtains a fresh observation, checks for
pending sales/receipts and actor/shop/branch changes, then atomically preserves
the old intent as superseded and creates a new one. It does not force an old
conflict through or reinterpret an operation for another shop/account.

## Movement history

Schema 27 adds an append-only local ledger. SQLite triggers capture every local
stock insertion/change, including system reconciliation. Sale, receipt, guided
count and return services add their source reference, reason and actor snapshot
inside the same transaction. A failed transaction leaves neither a quantity
change nor a phantom movement. Repeated purchase receipt acknowledgement does
not receive stock twice. Receiving also invalidates the product cache.

Existing products get a **history starting balance**, without changing their
quantities or inventing historical actors/events. History can be paged beyond
the latest 100 entries. A cloud pull is labelled system reconciliation: it is
an aggregate observation, not a reconstructed remote sale or receipt. This is
a device-local audit, not a shared cross-device stock-movement API.

## Local returns and manual refund credits

An active owner can open **Orders → Returns and refunds** on an original local,
fully paid sale. Select partial or full quantities, choose restocking per item,
enter a reason, preview the credit and confirm its manual payment method.
Restocking defaults off and requires an existing product and stock tracking on
the original sale. A non-restocked return records a zero-stock-change event.

The credit allocates the original discounts, tax and service charge in currency
minor units. Cumulative partial credits cannot exceed sold quantities or the
original amount. A stable operation ID and request fingerprint make a repeated
request idempotent; conflicting reuse is rejected. Credits, item records, actor
audit and stock changes commit atomically. Original sales and returned sale
items remain immutable. No payment-provider refund is executed.

Analytics, accounting/CSV credit lines, profit and the recording owner's cash
drawer include these credits at the return's date. Restocked costs reverse;
the cost of goods not returned to sellable stock remains a loss. Original
receipt reprints remain the original sale.

**Backend boundary:** there is currently no canonical linked-sale return
contract. Linked/imported/synced sales cannot be returned by this local path.
Enabling data sync on a database containing local returns is blocked
until a supported return migration/synchronization contract exists. POS does
not directly patch cloud money/stock, create new cloud collections, expand
server permissions, or pretend a local credit has synchronized. This limitation
is shown before recording a local credit. Account sign-in and license-only shop
linking retain their normal behavior; they do not start data synchronization.

## Sync review

The inventory view distinguishes pending operations, failed retryable attempts
and conflicts requiring review. Safe retry sends existing saved operations.
Purchase errors are device-local metadata; they are not added to server receipt
payloads. Recount does not erase the old intent's quantity or precondition.

## Validation and future repair integration

Focused checks live in `inventory_ledger_test.dart`,
`inventory_reconciliation_test.dart`, `inventory_ui_test.dart` and
`sale_returns_test.dart`, alongside existing receipt/count replay, offline,
backup, archive and financial tests. Tests use temporary fixtures and mocked
cloud responses. Run the full suite, analysis and target-platform builds before
release. Native Windows/Linux validation requires those hosts.

Repair software has no integration in this change. A future contract needs
canonical job/product/shop/branch identities, authenticated actors, immutable
quantity and cost snapshots, idempotent operations, reservation/consumption/
return semantics and server-side authorization. Direct SQLite adjustments or
the local audit ledger are not a shared inventory write contract.
