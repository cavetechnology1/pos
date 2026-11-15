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
sign, stage, upload or deploy anything. Existing packaging scripts remain unchanged
and do not automatically select this lane. A manually supplied digest is not proof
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
