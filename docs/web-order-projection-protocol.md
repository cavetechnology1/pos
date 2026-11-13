# Non-economic web-order receipt protocol v1

Implemented on the isolated POS roadmap branch; NOT enabled in a release, UI,
network adapter, or production. Backend code is coordinated separately.

Protocol: `cave-pos-web-order-projection-v1`.
The original Shops order already owns stock, revenue, payment and debt. A POS
copy is an informational receipt projection, never another sale. Do not pass it
to staffCheckout, OrderService, payment/return services or ordinary order import.

## Storage and retry

`WebOrderProjectionStore` uses separate `web_order_projection_requests` and
`web_order_receipt_projections` tables. It never writes orders, order items,
products, customer balances, payments or financial reporting views. Consequently
it cannot overwrite a pending local sale with the same remote order ID.

Receipt ID is SHA-256 of JSON `[shopId, orderId]`, matching the backend. The
prepared request records shop/order, enrolled register, branch, authenticated
actor and source revision. Prepare before network access. Recover the original
request from SQLite after process loss with the same authenticated scope. Changed
source/register/account context requires review, not an overwritten intent.

Server input contains only shopId, orderId, registerId, branchId, sourceVersion.
Actor identity must come from authenticated transport, never the request body.
The future transport performs claim then record/replay and returns
`{receipt, replay}`. No concrete transport is shipped here. The coordinator
rechecks context after the response; a real adapter must serialize identity/shop
switches and enforce authorization on receipt reads. Client shape checks are not
a substitute for backend authorization.

The immutable acknowledgement must match the exact request plus:
- state=`recorded`, canFinalize=false
- economicOwner=`shops-original-order`
- stockAction/paymentAction/bookkeepingAction=`none`
- top-level enrolled branch; snapshot branch is the same for branch inventory,
  and null or the same enrolled branch for global inventory.

The backend's canonical snapshot is retained, not repriced locally. Status is
paid/partially_paid/unpaid; invoiceId may be null or a string. Receipt replays must
match the original acknowledgement; altered receipts never replace it silently.

## Economic import defense

Ordinary reconciliation rejects projection protocol markers (including unknown
versions), economicOwner or bookkeepingAction before touching economic rows.
Real projection documents belong only in backend `posOrderProjections`, not
`orders`. This is defense in depth, not a new polling path. Existing ordinary
remote POS sales continue through the existing reconciliation flow.

## Cross-product verification

`test/fixtures/pos-order-projection-v1.json` is an exact synthetic fixture generated
by the backend's operation-key/snapshot implementation. POS verifies the receipt
ID and snapshot match. Tests cover concurrent retries, request/ack persistence,
lost response/restart recovery, account/register mismatch, malformed response,
immutable acknowledgement, same-ID pending local sale preservation, and rejection
of a misrouted projection before economic import. Existing two-till reconciliation
regressions run alongside these tests. No live customers, charges or refunds used.

## Required before activation

Authenticated transport and exported backend endpoints remain off. Complete
server-enrolled register lifecycle, identity-switch serialization, all order-writer
fences, authorization for offline receipt reads, UI/receipt rendering and actual
cross-process end-to-end acceptance before enabling. This does not yet replace
the legacy QR cancellation workflow or claim the whole POS roadmap is finished.

Verification on 13 November: 66 projection/import/two-till regression tests
passed; focused new-code analysis clean. Existing reconciliation-test file has
pre-existing style-only lint findings; no runtime or compilation finding in the
focused check. No full suite, production transport or native installer tested.
