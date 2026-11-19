#!/usr/bin/env bash
# Complete test matrix. Production defaults stay standalone/offline.
# Archived Shops protocols use an explicit compile-time test opt-in and HTTP
# mocks/temp databases. This must never be used as a release build command.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter_bin="${FLUTTER_BIN:-flutter}"
legacy=(
  test/two_till_reconciliation_test.dart test/cloud_sync_regression_test.dart
  test/billing_request_replay_test.dart test/stock_count_replay_test.dart
  test/expiry_batch_replay_test.dart test/pos_sync_reconciliation_test.dart
  test/till_heartbeat_test.dart test/purchase_receipt_replay_test.dart
  test/canonical_profile_binding_test.dart test/central_accounts_continuity_test.dart
  test/registration_central_entry_test.dart test/api_route_test.dart
  test/platform_default_dark_test.dart test/pos_account_revocation_continuity_test.dart
  test/help_center_test.dart test/device_pairing_cancel_test.dart
  test/offline_cloud_test.dart test/cloud_shop_discovery_test.dart
  test/secret_store_test.dart test/native_projection_operations_test.dart
)
retail=()
while IFS= read -r file; do
  archived=false
  for item in "${legacy[@]}"; do
    if [[ "$file" == "$item" ]]; then archived=true; break; fi
  done
  if [[ "$archived" == false ]]; then retail+=("$file"); fi
done < <(find test -name '*_test.dart' -type f | sort)
# Fail closed if a named suite was renamed/deleted; none silently disappears.
for file in "${legacy[@]}"; do test -f "$file"; done
command -v node >/dev/null
node --test server/test/*.test.cjs
"$flutter_bin" test --no-pub "${retail[@]}"
# These UI suites assert both intended retail hiding and archived integration.
"$flutter_bin" test --no-pub --dart-define=CAVE_POS_LEGACY_SHOPS_ENABLED=true \
  "${legacy[@]}" test/settings_permissions_test.dart test/shop_page_test.dart \
  test/whatsapp_receipt_lifecycle_test.dart
"$flutter_bin" test --no-pub --dart-define=CAVE_POS_QA=true test/sale_recovery_ui_test.dart
dart tool/cloud_commercial_contract_test.dart
python3 scripts/check_sale_recovery_powercut.py

# Synthetic build-intent fixture only: this is a Flutter test process, never a
# package/distribution command or a claim of independent customer acceptance.
"$flutter_bin" test --no-pub \
  --dart-define=CAVE_POS_BUILD_PURPOSE=offline-customer \
  --dart-define=CAVE_POS_OFFLINE_ACCEPTANCE_SHA256=1111111111111111111111111111111111111111111111111111111111111111 \
  test/offline_customer_limits_test.dart test/premium_capabilities_test.dart test/standalone_boundary_test.dart

# Selected Cloud editions must not inherit cached Shops authority when paid v3
# delivery is OFF. These are fictional source-test profiles, never packaging.
"$flutter_bin" test --no-pub \
  --dart-define=CAVE_NATIVE_CLOUD_SETUP_ENABLED=true \
  --dart-define=CAVE_NATIVE_CLOUD_MODE=development \
  test/cloud_lane_legacy_isolation_test.dart
"$flutter_bin" test --no-pub \
  --dart-define-from-file=test/fixtures/cloud-lane-license-isolation-defines.json \
  test/cloud_lane_legacy_isolation_test.dart

# Packaging orchestration uses fake commands/artifacts only.
python3 -m unittest tool/test_build_macos_offline_beta.py
