#!/usr/bin/env bash
# No network/provider fixtures: temporary local databases and HTTP mocks only.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -gt 1 || ( $# -eq 1 && "$1" != "--legacy-protocols" ) ]]; then
  echo 'Usage: bash scripts/check_retail.sh [--legacy-protocols]' >&2
  exit 2
fi
flutter_bin="${FLUTTER_BIN:-flutter}"
# The desktop serialization test executes a pure Node handler fixture, never a
# listener. Require Node before starting so a missing prerequisite fails clearly.
command -v node >/dev/null || { echo 'Node.js is required for POS contract tests.' >&2; exit 1; }
node --test server/test/*.test.cjs
"$flutter_bin" test --no-pub \
  test/first_run_setup_test.dart test/retail_first_run_ui_test.dart \
  test/startup_test.dart test/startup_locale_test.dart test/startup_window_test.dart \
  test/sale_returns_test.dart test/order_tenders_test.dart test/sale_recovery_test.dart \
  test/inventory_ledger_test.dart test/inventory_reconciliation_test.dart \
  test/accounting_test.dart test/db_durability_test.dart test/receipt_bidi_test.dart \
  test/local_capacity_limits_test.dart test/standalone_boundary_test.dart \
  test/retail_restaurant_boundary_test.dart test/table_tabs_test.dart \
  test/pos_online_service_test.dart test/pos_plan_overview_test.dart test/pos_plan_overview_http_test.dart test/premium_capabilities_test.dart \
  test/customer_display_window_close_test.dart
"$flutter_bin" test --no-pub --dart-define=CAVE_POS_QA=true test/sale_recovery_ui_test.dart
# Abrupt process tests are an explicit separate command:
# python3 scripts/check_sale_recovery_powercut.py
# Archived Shops protocol suites require an explicit opt-in. They are not
# proof that Shops is enabled in a retail app, and never configure a release.
if [[ "${1:-}" == "--legacy-protocols" ]]; then
  "$flutter_bin" test --no-pub --dart-define=CAVE_POS_LEGACY_SHOPS_ENABLED=true \
    test/stock_count_replay_test.dart test/purchase_receipt_replay_test.dart
elif [[ $# -gt 0 ]]; then
  echo 'Usage: bash scripts/check_retail.sh [--legacy-protocols]' >&2
  exit 2
fi
