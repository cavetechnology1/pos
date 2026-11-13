# Isolated native QA harness

This is not a customer release or the full till UI. It exercises the real first-run
setup UI followed by a restricted screen using real local sale/return services.
All transactions are synthetic; no payment provider is present.

## Isolation

- Explicit entrypoint `lib/qa_main.dart` plus `CAVE_POS_QA=true` required.
- Production `main.dart` rejects QA mode before startup.
- Exact bundle ID `technology.cave.pos.qa` required before creating files.
- Every launch creates a fresh private temporary root, overrides all used path
  provider directories before DB initialization, and writes a QA session receipt.
- SecretStore uses memory-only storage in QA; no retained customer token is read.
- No production startup, background scheduler, backup, print station or license
  worker is started. Dart HTTP is blocked; native sandbox omits network, printing,
  user-selected file access and shared keychain entitlements.
- QA first-run clipboard copying and brand website launch are disabled.
- Only Login and the QA transaction panel are routed. It is not safe to add full
  production routes without reviewing file/plugin/network effects again.
- Root isolation is enforced by the dedicated entrypoint, not a user-supplied
  directory or HOME change. Never launch the ordinary retail app for this test.

## Build and inspect

`bash scripts/build_qa_macos.sh` builds but does not launch. It needs 3 GiB starting
headroom and stops below 2 GiB free. Per-command Xcode overrides change only Runner
variables, leaving normal production defaults intact. The build artifact is
`build/macos/Build/Products/Release/Cave POS QA.app`.

Before each launch, verify exact bundle identity, entrypoint, deep code signature
and signed entitlements. Do not rely solely on source xcconfig.

## Verified checkpoint

2026-11-14: QA release build passed, 61.9 MB. Bundle ID verified exactly;
`codesign --verify --deep --strict` passed. Signed entitlements were sandbox=true
and development get-task-allow=true only, with no network/printing/file/keychain
grants. Compiled payload contains the QA identity/no-network/session markers.
Disk remained over the 2 GiB reserve.

4 QA tests pass: wrong identity refusal; production entrypoint QA refusal; HTTP
blocking; isolated DB plus memory secrets and local sale/manual return with stock
10 → 8 → 9. Non-QA identity refusal test passes. Production retail gate: 91 passed.
Affected analysis passes. Source isolation independently reviewed.

Native visual smoke is NOT verified: Computer Use app access was aborted before
a UI state was returned. A later enabled-app inventory did not include Cave POS QA.
No screenshots, onboarding completion or native transaction result is claimed.
Do not route around app access refusal or operate a production app as a substitute.

## Pending visible test (once app access is available)

1. Open only the verified QA app. Confirm fresh first-run screen.
2. Use synthetic owner/shop names and local open mode (no real account).
3. Acknowledge its disposable recovery key without copying it.
4. Verify direct navigation to the QA panel; click the single test action once.
5. Verify PASS and stock 10 → 8 → 9, inspect QA result receipt inside its
   fresh root and capture screenshot. Close only this QA app.

No installer, deployment, default PDF/application association, cloud resource,
OS user, system permission setting or customer data change is part of this task.

## QA-to-retail build reset verification

After the QA build, a new retail build of source `ed1648e` passed (76.8 MB).
The per-command Xcode override was removed and `lib/main.dart` explicitly selected
with QA, legacy Shops and restaurant flags all false. Generated build settings
confirmed those exact values. Built bundle ID is `technology.cave.pos`; deep
strict signature verification passed. Signed entitlements returned to the existing
retail sandbox/network/printing/user-selected-file set (plus development
get-task-allow), not the QA-only entitlement set. No production entitlements were
added or removed by the QA flavor. This is development signing, not notarization
or production-distribution approval.

Retail App.framework/App SHA-256:
`af584f28f966dd7dc8f1ecdbe38bece49859fa595a7197c806666d39ff8e8f45`.
Disk remained above reserve, 3.2 GiB free at completion. Build-generated Pod
checksum-only changes were restored. Neither app was launched during this check.

The QA build does not appear to leave sticky identity/entrypoint settings in a
subsequent explicitly configured retail build. Native visual smoke and live
optional backend qualification remain pending as described above.
