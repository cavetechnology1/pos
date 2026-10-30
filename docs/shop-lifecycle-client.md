# Shops lifecycle cutover

Connected shop creation uses the authenticated `shopLifecycle` callable in `cave-shops`, us-central1. It requires the coordinated `shop-lifecycle-v1` server/rules rollout; there is no direct Firestore create fallback. The server owns generated IDs, owner admission and quotas. Offline free POS and SQLite backup/restore remain unchanged.

A durable actor/action/owner journal stores the immutable original public draft and request ID, never tokens. Unknown/malformed responses, crash/restart, failed local linking or actor changes retain that original intent. Retry cannot allocate a second ID with changed details. Explicit cancellation only clears after the server's permanent cancellation proof. A completed receipt returned instead is not deleted: retry finishes local linking.

A confirmed receipt must match protocol, actor, action, request ID and owner. Profile push targets that explicit confirmed shop ID with the captured identity before global local binding changes. Central shop-switch restrictions are checked before that push. Local shop binding and stopped-sync state commit together under captured credential revision/generation checks. Both existing native session/lease expiry guards remain in place. The journal clears only after successful local linking.

Tests use disposable SQLite databases, synthetic vault sessions and mock HTTP. No live SSO, production mutations, printers or payments were exercised. Publishing this source does not activate the native Accounts client or establish Windows/macOS device readiness. After separately approved native/server activation, the owner pilot must cover browser callback, vault restart, offline lease expiry, two-till reconnect and the real target devices. No installer or signing work is included.

## Member-directory privacy inventory

This POS client has no global userDirectory lookup, shop member-name loader or cloud staff-administration screen. Local cashier/staff/PIN identities and receipt snapshots are SQLite POS data and remain independent of Cave Accounts. No cloud staff invitation UI was invented in this pass; use the Shops website/mobile consent flow to manage connected-shop membership.

Existing account details read only users/{uid} derived from the signed-in token; account display-name/photo uses Auth accounts:lookup with that same token. Both now recheck the current admitted actor after HTTP response so an account switch cannot return the prior user's profile to the UI. Mock HTTP/disposable database regressions verify captured UID targeting and switched-actor rejection. Neither native lease expiry guard was removed. No new directory endpoint or profile-cache fallback was introduced.

## One-time plans and retained billing attempts

ShopPlanOption now preserves isRenewable (missing remains true). A fresh in-app purchase is disabled for an explicit one-time plan once any same-shop subscription history row uses that plan, including cancelled/expired periods. Pending payments do not establish prior activation. Unknown history cannot authorize a fresh one-time selection. The existing planRegistrationOnWeb default remains true; no native purchase surface was enabled.

Existing immutable billing-attempt rows have a separate original-request recovery action. Replay requires the stored key, expected shopId and original requestId, rechecks current actor/shop, and uses the existing SQLite request-ID guard and receipt CAS path. A missing/replaced journal cannot allocate a new purchase. Server idempotency remains first; a full-discount paid-plan response lost after activation reuses the original ID and grants once. Global coupon limits retain their global meaning.

review_required payments show EN/AR review instructions, preserve the original reference and block another in-app purchase while review is pending. No automatic cancellation, refund or settlement repair was added. The existing plan-change carryover copy remains unchanged. Tests use mock HTTP and disposable SQLite only; actual paid-provider settlement and native device acceptance were not performed.
