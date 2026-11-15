# Customer display child close

The installed macOS `window_manager` implementation calls `NSApp.terminate` for
`destroy()`, so using it from the customer-display engine can terminate the cashier.
The plugin's `close()` calls `performClose` on its registrar's own view window.

POS now uses only guarded child close for till IPC. Concurrent close requests share
one pending result; a failed release/close attempts to restore the kiosk guard and
permits an authorized retry. There is no fallback to application termination.
Preview close notifications are not intercepted or recursively re-closed; native
preview closing is already allowed. Kiosk close remains prevented except till IPC.

Tests use injected callbacks plus display models/widgets, not physical hardware
or proof of actual paired-engine macOS behavior. Native isolated cashier-survival
verification is still needed; no app was launched for this change.

## Prepared native fixture, not executed

`integration_test/customer_display_native_qa.dart` is a dedicated CI-style source
entrypoint, not imported by the production or existing manual QA application.
It requires an explicit build flag, matching source hash, exact executable and a
nonce-marked temp directory in the `technology.cave.pos.qa` sandbox. It rejects
normal product roots, blocks Dart HTTP, product app-support paths and printing,
and accepts only a synthetic preview with no external image/URL configuration.

Future modes exercise till IPC close and native preview close in two engines,
then require child removal plus the parent window and rendered heartbeat to
survive. No database, authentication, sale, payment or printer is initialized.
There is intentionally no launch script or automatic test registration yet.

This source was statically analyzed only. It has NOT been built or launched and
is NOT native survival evidence. A separately reviewed launch/build procedure,
valid QA signature, controlled owned-process cleanup and required user app-access
authorization must be in place before executing it. Do not use this fixture to
route around a denied or aborted app-access request.

Runner prerequisites from review: create a fresh empty owned nonce directory,
reject stale/symlink marker files, independently verify exact bundle ID and strict
signature, and enforce sandbox entitlements without native network/printing.
Dart `HttpOverrides` alone does not block arbitrary native-plugin network access.
These runner requirements are not implemented or exercised by this source file.
