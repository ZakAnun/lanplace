#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
studio="${DEVECO_HOME:-/Applications/DevEco-Studio.app/Contents}"
export PATH="$studio/tools/node/bin:$studio/tools/ohpm/bin:$studio/tools/hvigor/bin:$PATH"
export DEVECO_SDK_HOME="${DEVECO_SDK_HOME:-$studio/sdk}"
rtk node --test scripts/*.test.mjs
rtk node scripts/verify_radar_layout_local.mjs
rtk python3 features/reports/src/test/test_migration.py
rtk ohpm install
for path in commons/foundation commons/connectivity features/nearby features/diagnostics features/reports entry; do
  name="${path##*/}"
  if [[ -f "$path/src/test/List.test.ets" ]]; then
    report="$path/.test/default/intermediates/test/coverage_data/test_result.txt"
    marker=$(mktemp)
    rtk hvigorw --mode module -p module="$name@default" -p product=default test --no-daemon
    if [[ ! "$report" -nt "$marker" ]]; then
      echo "No fresh Hypium report for $name" >&2
      exit 1
    fi
    unlink "$marker"
    printf '%s ' "$name"
    grep -E '^Tests run: [1-9][0-9]*, Failure: 0, Error: 0, Pass: [1-9][0-9]*, Ignore: 0' "$report"
  fi
  if [[ "$name" != entry ]]; then
    rtk hvigorw --mode module -p module="$name@default" -p product=default assembleHar --no-daemon
  fi
done
for product in default release; do
  for mode in debug release; do
    rtk hvigorw --mode module -p module=entry@default -p product="$product" -p buildMode="$mode" assembleHap --no-daemon
  done
done
