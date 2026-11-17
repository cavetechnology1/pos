# Standalone offline customer packaging lane

This is a separately reviewed **free offline POS** distribution lane, not approval
of independent online Accounts, SaaS, billing, Cloud entitlements or Shops access.
The existing canonical `customer` lane and its native identity acceptance remain
unchanged. Never substitute the offline lane automatically when that lane fails.

## Build intent

The offline lane uses `CAVE_POS_BUILD_PURPOSE=offline-customer` and its own
`CAVE_POS_OFFLINE_ACCEPTANCE_SHA256` digest. Accounts, canonical profile, legacy
Shops, restaurant and QA flags must all be false. A valid existing canonical
acceptance digest is not an offline acceptance. Validation builds are not customer
builds. Do not weaken an assertion or enable a legacy test flag to package retail.

Free local checkout remains available. Cached legacy subscriptions and registration
must not expand this lane's limits or activate paid features. Preserve cached
records for recovery rather than deleting them. An unsigned Cloud status card is
informational and cannot activate anything. No production Cloud transport or
independent backend registration is approved by this lane.

## Independent acceptance record

No real acceptance record is provided or generated. Reviewers must assess evidence
and authorize the exact source revision and target platform separately. Hashes only
check integrity; they do not prove evidence is sufficient, true, or approved.

The local JSON record has exactly these fields:

- `version`: integer `1`
- `decision`: `accepted-for-offline-customer-packaging`
- `product`: `cave-pos`
- `lane`: `offline-customer`
- `sourceRevision`: exact committed 40-character lowercase Git SHA
- `platform`: `macos`, `windows`, or `linux`
- `evidence`: exactly the five references below, each with only `path` and `sha256`

Evidence references must point to nonempty regular files, at most 2 MiB each,
under the acceptance record directory. Paths are relative conservative filenames,
not URLs, traversal paths or symlink files. SHA-256 must match the artifact bytes.
The acceptance record itself must be a regular file no larger than 64 KiB.

Required evidence:

1. `offlineCore`: tested first-run setup, local sales, tender/return correctness,
   inventory effects, local permissions, receipt and backup behavior.
2. `productIsolation`: no Shops dispatch or Accounts dependency, no restaurant/QA
   capabilities, no paid grants from cached legacy tokens or unsigned snapshots.
3. `powerCutRecovery`: owned synthetic-process fault/restart recovery with no
   duplicate money or stock effects. State clearly whether hardware loss was tested.
4. `targetPlatform`: actual isolated release-mode native smoke and packaging,
   correct bundle identity, signing/entitlements, and distribution restrictions.
5. `upgradeOffline`: synthetic existing-data opening, recovery, backups and
   directory isolation. No access to real customer records is implied.

A passing unit suite does not replace native target evidence. Do not label unrun
hardware, signing/notarization or upgrade checks as passed.

## Preflight only

Run from the exact clean committed repository containing this tool, using all
seven arguments in this order:

```sh
dart run tool/check_offline_release.dart \
  --accounts-enabled=false \
  --canonical-profile-enabled=false \
  --legacy-shops-enabled=false \
  --restaurant-enabled=false \
  --qa-enabled=false \
  --platform=macos \
  --acceptance-file=/path/to/independently-reviewed-record.json
```

Success prints only the acceptance SHA-256; failure does not authorize a build.
The actual build flags must match the checked flags. This tool does not build,
sign, stage, upload or deploy anything. The separate `tool/build-macos-offline-beta.sh` packager selects this lane
explicitly. Existing canonical packaging scripts do not select or fall back to it. A manually supplied digest is not proof
that preflight ran or that a reviewer approved distribution.

The test fixtures are synthetic and must never be reused as customer acceptance.

## Complete source test matrix

`bash scripts/check_all_modes.sh` discovers all Flutter test files. Retail UI,
local storage and safety tests retain default standalone flags. Archived Shops
protocol fixtures use the explicit `CAVE_POS_LEGACY_SHOPS_ENABLED=true` test-only
mode with mocks, never a production configuration. Mode-aware settings/shop
navigation tests run in both modes. The runner also executes server contracts,
QA recovery UI, Cloud snapshot parsing, process-kill SQLite recovery and synthetic
offline-customer paid-access isolation. It does not generate acceptance, build,
sign or distribute customer artifacts. Existing prerequisite-dependent skips must
be reported, not interpreted as passes.

## First-use offline acceptance status (2026-11-16)

The retail first-run UI goes directly to the local dashboard without a Cave
Accounts sign-in or online shop creation. The optional shop name is a local
SQLite profile. Local owner/PIN/password choices are local device access, not
online authentication.

The current candidate has no qualified customer installer or real offline
acceptance record. The existing `scripts/build_qa_macos.sh` builds a different QA
entrypoint and must not be presented as customer installer acceptance. No Mac
network settings were changed, and no existing user database was opened.

Automated service/UI evidence is useful but not equivalent to installation:
- EN/AR first-run widget coverage and local SQLite setup tests: 12 passed.
- Isolated HTTP-denied local setup/sale/reopen regression: 2 passed (with and
  without optional shop name). It verifies one persisted owner, no linked online
  shop/email, a synthetic cash sale of 10, stock 10 to 8, and no duplicate sale
  or stock ledger changes across repeated database reopen. The HTTP-blocking
  canary is verified before asserting zero journey HTTP attempts. See
  `test/offline_first_sale_journey_test.dart` for exact assertions.
  The test blocks and counts Dart HttpClient creation; it does not disable the
  Mac network, raw sockets or native-plugin networking. Database close/reopen
  is not an OS reboot or a separate app process.

Remaining native acceptance requires a supported isolated test machine/profile,
exact reviewed source and candidate package, networking unavailable for the app,
and fresh private application storage. Verify launch, local setup (no Cave
account), first product and cash sale, full app quit/relaunch, persisted receipt
and stock, then package signing/install behavior. Record actual evidence before
any release acceptance; never fill in missing evidence with synthetic hashes or
substitute this service test for the target-platform checks above.

## Dedicated macOS artifact packaging

`tool/build-macos-offline-beta.sh` runs the exact-source offline preflight before
any build and again afterwards. It rejects external Xcode/Dart overrides, stale
outputs, unexpected identity/version, invalid signatures and a non-universal
executable. Its normal main-entrypoint release build sets Accounts, canonical
profile, legacy Shops, restaurant, native Cloud and QA flags explicitly false.
It produces a local ZIP only and never touches website files, update feeds,
installer links, network settings or deployed services.

`python3 -m unittest tool/test_build_macos_offline_beta.py` tests orchestration
with synthetic commands and artifacts. Those tests do not establish native
acceptance, create real evidence or grant permission to distribute. The release
matrix runs them alongside the existing product tests.

The offline-beta packager requires a fresh reviewed worktree with no `build/macos`
tree and the default Flutter build directory. It refuses existing native outputs
without removing them, and refuses a no-op build that produces no new app. It does
not change global Flutter configuration. Preserve old artifacts rather than clearing
them to satisfy this requirement.

Output filenames include the marketing version and build number. Both are checked
against the bundle. Output paths cannot be symlinks; a worktree lock prevents
concurrent packagers. Archive creation uses private same-filesystem staging and ZIP
integrity validation before atomic no-overwrite publication. Failed packaging does
not leave a partial final ZIP. Existing final paths, including dangling symlinks,
are preserved and cause failure. The source/evidence preflight is repeated before
publication; temporary staging files are never acceptance evidence.
