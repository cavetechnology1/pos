# Shops lifecycle cutover

Connected shop creation uses the authenticated `shopLifecycle` callable in `cave-shops`, us-central1. It requires the coordinated `shop-lifecycle-v1` server/rules rollout; there is no direct Firestore create fallback. The server owns generated IDs, owner admission and quotas. Offline free POS and SQLite backup/restore remain unchanged.

A durable actor/action/owner journal stores the immutable original public draft and request ID, never tokens. Unknown/malformed responses, crash/restart, failed local linking or actor changes retain that original intent. Retry cannot allocate a second ID with changed details. Explicit cancellation only clears after the server's permanent cancellation proof. A completed receipt returned instead is not deleted: retry finishes local linking.

A confirmed receipt must match protocol, actor, action, request ID and owner. Profile push targets that explicit confirmed shop ID with the captured identity before global local binding changes. Central shop-switch restrictions are checked before that push. Local shop binding and stopped-sync state commit together under captured credential revision/generation checks. Both existing native session/lease expiry guards remain in place. The journal clears only after successful local linking.

Tests use disposable SQLite databases, synthetic vault sessions and mock HTTP. No live SSO, production mutations, printers or payments were exercised. Publishing this source does not activate the native Accounts client or establish Windows/macOS device readiness. After separately approved native/server activation, the owner pilot must cover browser callback, vault restart, offline lease expiry, two-till reconnect and the real target devices. No installer or signing work is included.
