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
