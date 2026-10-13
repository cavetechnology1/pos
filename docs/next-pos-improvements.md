# POS local accounts, capacity and recovery

Implementation updated 2026-10-13. This source is for the next desktop release.
The Cedar Pharmacy images are already uploaded to the live demo. Desktop app,
website, backend and Firestore rule changes still need their normal deployment
or release; the existing installer URLs/update feed are unchanged.

## Accounts and sign-in

The first-run screen says **Create your local account** and uses the Cave logo.
Local users belong to this installation and are labeled local in English and
Arabic. A Cave account is a separate online identity.

Choose **Open shop**, **Local PIN**, or **Local password**. Open mode needs no
password and hides local Logout. Switching a local user in Open mode records
attribution without authenticating identity. PIN/password protect identity.
Optional passwords are represented by private random credentials, never a shared
factory password or empty password. First-run owner/profile/mode changes are
transactional. Existing installations retain their protected sign-in mode.

Owners manage authentication and recovery under **Settings → Security & Access**.
The earlier Disable authentication control has moved out of Others. Recover
with the offline recovery key, or share the Installation ID with Cave support.
After verifying ownership, a super admin can issue a short-lived installation
bound unlock code from **Admin → POS recovery**. Tokens are single-use; issuance
requires an ownership verification reason and is audited without saving tokens.
Clients cannot write audit entries. Cave cloud password reset stays separate.

## Local capacity and premium features

Guest: 100 active products, 100 customers and one cashier, plus the owner.
Registered Free: unlimited local products, customers and cashier accounts;
categories, brands and local orders also have no plan count ceiling. Register
with Cave online and sign in once in Account settings for permanent activation.
The dashboard and Account page explain this action. Registration does not upload
local data or publish a storefront.

Signed older activations containing 500/500/3 remain valid: verified registration
unlocks the current built-in unlimited local policy. A signed paid entitlement
also proves registration, including after subscription expiry. Subscription
capacity never reduces the unlimited local catalog.

Cloud quotas remain separate: cloud catalog, monthly new orders, media and staff
seats follow the linked shop plan. New products/customers that cannot upload
stay saved locally with a visible pending message. Local selling continues when
cloud sync pauses; remote stock and reports can be stale until it resumes.

Restaurant and Cloud Sync have locked previews with a plan action. Paid storefront
colors are also locked according to the current entitlement. Owners can turn off
**Show premium features** in Appearance. Visibility does not grant access.
Existing table bills remain accessible for settlement after expiry, including
when previews are hidden. Basic selling, receipts, backup and recovery stay usable.

## Archive and optimize

Owners can use **Settings → Archive and optimize** at any time; there is no annual
timer or automatic order deletion. Select a cutoff, preview up to 5,000 eligible
receipts, prepare a verified complete ZIP backup and printable PDF/CSV, review,
then confirm. Each preview freezes exact receipt IDs and accounting details.
A changed receipt aborts the operation; newly created receipts are kept.

Only fully paid, completed receipts qualify. Debt, pending payments, linked cloud
orders awaiting sync, unfinished/unknown deliveries, refunds and current open
shift receipts are excluded. Offline-only archived receipts are deliberately
excluded from future historical cloud retries. Background sweeps pause/drain
before archive writes, optimization and database replacement.

Archiving changes **visibility**, not financial rows. Stock, customer totals,
loyalty, tender/payment details and lifetime reports remain intact. History can
include archived receipts for ordinary search and inspection. Archive history
shows PDF/CSV exports and can return receipts to active history without replacing
newer data. Referenced full backups are pinned against normal ZIP retention.
Later changes to payment totals, debt, status or delivery progress automatically
return archived receipts to active work. Unchanged cloud refreshes keep archival.
PDF summaries are point-in-time exports; mixed-currency tender details remain in
the full backup and detailed reports.

**Optimize database** first creates a verified full backup, then runs SQLite
VACUUM and refreshes query statistics. It reclaims existing unused pages; soft
archival does not free the storage used by retained financial rows. Optimization
needs temporary disk space. This release does not physically purge order history
or automatically delete images.

Storage warnings are advisory: below 1 GiB free, database above 1 GiB, managed
images above 2 GiB, or three consecutive sampled active-history queries above
one second. Samples run every ten minutes while health is watched. Warnings link
to maintenance and never block checkout. Actual free space may be unavailable
on an unsupported or inaccessible drive.

## Backup safety and scope

Full manual ZIP backups include a consistent SQLite snapshot, product images,
shop logos/payment QR assets and archive exports. ZIP packing, streaming hashes
and extraction run outside the UI isolate. A versioned manifest records every
file's SHA-256 and length; files are re-extracted and verified before publication.
SQLite integrity, foreign keys and schema compatibility are checked too.
Temporary files are renamed only after verification. Cancellation or destination
failure keeps previous backups.

Automatic scheduled/close-time `.db` snapshots contain the database only.
Their snapshot is validated before replacing a previous file. Keep a full ZIP on
another drive when image recovery or protection against disk loss is needed.
Choose a destination explicitly; an inaccessible selected folder reports failure.

Preparing, saving, verifying and restoring stages have progress indicators.
ZIP saving/verifying reports byte progress. Close-time snapshots report four
completed work steps, from preparation through saving, verification and finishing;
these are stage counts, not estimates of bytes copied or time remaining.
The initialized database path is reused during closing instead of calling a
native path-provider channel again. A snapshot is validated once before
publication. Last verified backup time and location are cached before closing;
timeout recovery never waits on another read from a potentially blocked database.
Close and Quit share one task.
A timeout/failure offers Retry, another folder, Return to POS, or an explicit
exit without a new backup. A failed native close releases the overlay for retry.
Failures show the last stage reached, and source-run console logs include stage
timings. A cancelled attempt cannot update a later attempt's progress. Cancelling
does not interrupt an in-flight SQLite/native filesystem operation; publication
is cancelled at the next safe checkpoint, and another backup cannot overlap it.

Restore first verifies in staging and creates a full undo backup. A durable
journal keeps the previous database/assets until replacement, migration and
portable image rebasing succeed. Startup rolls back an interrupted replacement.
If rollback itself fails, its journal and original data remain for recovery.
After successful restore, product/barcode caches, cached data/permissions and the local session reset;
the restored owner must sign in again.

## Verification and release

Regression coverage includes real SQLite backup/restore with orders, debt,
payments, stock, sync IDs, logos and Whish QR assets; checksum corruption;
cancelled backups; inaccessible destinations; startup rollback of an interrupted
restore; a 32 MiB image backup with UI responsiveness; close/quit retry choices;
archive accounting preservation/races; archive retention; owner permissions;
and English/Arabic screen layouts at minimum and full-HD window sizes.

Web recovery has UI tests and emulator tests for owner verification, admin-only
issuance, device/expiry binding and token-free auditing. The website browser
checker covers 15 scenarios across all pages, languages, directions, themes,
responsive widths and unavailable localStorage.

Deploy the shared registration policy, recovery callable and Firestore rules
before publishing the updated web client. Publish/test desktop installers before
changing `website/updates/latest.json`. No live plans or subscriptions were
migrated, no production financial records were cleaned, and USB activation and
Cloudflare deployment remain deferred. Real Windows/macOS restore and power-loss
release drills are still needed; isolated automated tests cannot replace them.

Final validation: the full 444-test POS regression suite passed; the additional
archive lifecycle and restore-cache checks passed afterwards. Web: 209 tests and
production build passed. Backend: 145 unit tests and 52 emulator tests passed.
Website: all 15 browser scenarios passed. The macOS debug build succeeded.
Static analysis retains the same 16 pre-existing findings; no new findings were
introduced in the implementation.

### Windows close-time follow-up

The reported Windows source-run hang is still awaiting a native Windows retest.
Confirmed code defects were missing numeric progress and database reads inside
the timeout recovery handler. Regression tests cover empty snapshots when native
path lookup is unavailable, blocked metadata recovery, and a cancelled snapshot
queued behind a real SQLite transaction. Empty snapshot creation and verification
took 4 ms in the isolated macOS test; that timing is not a Windows measurement.
The full updated POS suite passed all 453 tests, the macOS debug build succeeded,
and static analysis retained the same 16 existing findings with no new findings.
