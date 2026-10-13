# POS usability, security and capacity recommendations

Reviewed 2026-10-13. These recommendations build on the capacity implementation;
they do not activate a new unlimited entitlement or delete any records.

## Changes completed during this review

- The first-run local setup form now uses the Cave logo from the sign-in screen.
- Closing shows a progress bar. A failed or hung native window-close operation
  releases the overlay, reports the failure and allows another close attempt.
- Concurrent Quit and window-close requests share the same backup task rather
  than allowing Quit to bypass an unfinished backup.
- Full ZIP backups include product images, shop logos and payment QR images.
- Restoring a ZIP rebases packaged image paths under the destination's data
  folder, including old Windows paths/ZIP entries and Whish QR preferences.
- Backups use SQLite's consistent `VACUUM INTO` snapshot instead of reading the
  live database file after a checkpoint. Full ZIPs and automatic snapshots use
  temporary files before replacement; unfinished files are not listed as backups.
- Local storage accounting includes the actual `logos` folder.

The web error screen was also fixed in Cave Shops: it had been outside the app's
theme providers. Its recovery UI now applies the saved Cave theme and language
direction even when the provider tree fails.

## Clear local setup and Cave registration

Use **Set up your shop** for the local owner/profile screen. Use **Create a free
Cave account** for online registration. The two accounts serve different
purposes and should not share ambiguous “Create account” wording.

Show a calm Guest edition card on the dashboard and Account settings with the
benefits and a registration action. Never interrupt checkout with registration.
The current shipped-in-source Registered Free allowance is still 500 products,
500 customers and 3 cashiers. Do not advertise unlimited allowances until the
license policy, local creation/sync behavior and website all implement them.

## Optional local sign-in and recovery

Recommend three explicit local modes: Open shop, PIN, and Password. A password
is optional for local POS use; a Cave cloud account still uses its authenticated
sign-in flow. Do not implement “optional password” with a shared default password.
Open mode should enter the owner's local session and clearly explain access.

Move Security out of Others into its own owner-only settings page. Put startup
sign-in, owner password/PIN, recovery key and session controls together. Hide the
local Logout action in Open mode; there is no meaningful login screen to return
to. Cloud account sign-out remains a separate action. Where local user selection
is retained for cashier attribution, make it clear that Open mode does not
authenticate that identity.

The code already supports offline recovery keys and signed support unlock codes.
The owner opens the recovery dialog on the login screen. With the recovery key,
they can reset the local owner password directly. If that key is lost too, they
share the Installation ID; a Cave super admin issues a short-lived, single-use
code bound to that device. The owner pastes it into the recovery dialog and
chooses new credentials. Codes and key rotation are covered by tests.

Add an **Admin → POS recovery** screen for the existing
`generateSupportUnlockToken` callable, with ownership verification, installation
ID, reason, expiry and audit history. That admin UI was not found in this review.
Confirm the callable and its signing secret are deployed before relying on it
operationally. Never introduce a universal master password. Cave cloud password
recovery remains the email reset flow, independent of local POS recovery.

## Premium visibility

Show relevant paid features to owners with a Premium badge and a useful locked
preview explaining the benefit and upgrade action. Add **Show premium features**
under Appearance, enabled by default, so small shops can simplify navigation.
This preference only controls visibility; routes/actions must still enforce
entitlements. Staff permissions remain separate from upgrade availability.

Keep checkout, receipt printing, local backup, export and restore available.
Never use a backup or recovery operation as an upgrade barrier.

## Unlimited local Registered Free

Recommend removing plan count limits on local products, customers, orders,
categories, brands and basic local users after one-time Cave registration.
Keep Guest a useful smaller introduction. Keep cloud product/customer capacity,
monthly new cloud orders, storage, synced staff/devices and paid features bounded.
An unlimited local allowance is not an unlimited cloud bill or disk capacity.

A subscription must never reduce an already unlimited local catalog allowance.
Local and cloud allowances must become separate policies: when cloud catalog
capacity is exhausted, preserve new products locally and explain what has not
synced rather than deleting/rolling back the local additions. The same applies
to local customers. Maintain visible pending/local-only records and predictable
upgrade/resume behavior. Charge for cloud sync, multi-device/branch operation,
remote management, advanced permissions/integrations and optional support.

Update registration messaging to **Create your free Cave account to unlock
unlimited local products and customers** only after that policy is implemented.

## Archive and optimize

Recommend an owner-run **Archive and optimize** tool with a selectable date
range, rather than an annual timer or automatic deletion when the PC is slow.
Warn based on disk space, database/image size and repeated measured slowness.
First improve indexes, pagination and background work; cleanup is a choice.

The tool should preview eligible paid, completed records; save a complete
verified backup/archive; generate a printable PDF and CSV summary; and require
confirmation before moving them out of active history. Include totals by
currency, receipts/payments, refunds and the selected period. A printed summary
does not replace the restorable archive.

Preserve unpaid balances and their orders, un-synced orders/payments, open shifts,
returns in progress, stock, products, customers and subscriptions. Keep detailed
archives searchable and restorable. Removing history must not reset stock,
customer debt, loyalty or lifetime reports. Reclaim SQLite disk space afterwards,
with adequate temporary free space and no concurrent maintenance operations.

## Backup priority and remaining verification

The full desktop suite passed all 420 tests. The focused suite has 42 passing
tests covering backup/restore, close/quit,
local storage, setup and owner recovery. The populated restore test verifies
orders, payments, debt amounts, pending sync IDs, pending stock, product images,
shop logo, Whish QR, SQLite integrity and foreign keys after restore. The web
error fallback passed English/light and Arabic/dark recovery tests and its
production build. Focused analysis of the modified desktop services is clean.

Before enabling destructive maintenance, add verified manifests/checksums and
pre-restore SQLite integrity validation, a temporary restore/recovery swap, and
fault tests for interrupted writes, full disk, inaccessible external/network
destinations and concurrent writes. Add large-image benchmarks and perform
restore drills on real Windows and macOS installations. Move expensive ZIP work
off the UI thread and avoid holding very large image backups entirely in memory.

Make backup stages and outcomes explicit: preparing, saving, verifying and done.
Show actual byte progress where available. If a backup fails or times out, do
not present it as successful: offer retry, another destination, or an explicit
close without a new backup, and show the last verified backup's date/location.
The current guard still follows the existing policy of allowing exit after a
backup timeout. Today's native-close fix does not replace this future outcome UX.

Scheduled and close-time `.db` files remain database-only snapshots. Full manual
ZIPs now include images; keep a complete verified backup on a separate drive or
another chosen destination. A successful unit test is not a power-failure or
real-device restore guarantee.

SQLite documents consistent backup snapshots and `VACUUM INTO` in its
[backup documentation](https://sqlite.org/backup.html). Firebase documents Cave
account [email password resets](https://firebase.google.com/docs/auth/web/manage-users#send_a_password_reset_email).
