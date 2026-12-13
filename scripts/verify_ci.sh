#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STUDIO="${DEVECO_HOME:-/Applications/DevEco-Studio.app/Contents}"
export DEVECO_SDK_HOME="${DEVECO_SDK_HOME:-$STUDIO/sdk}"
export PATH="$STUDIO/tools/node/bin:$STUDIO/tools/ohpm/bin:$STUDIO/tools/hvigor/bin:$PATH"

cd "$ROOT"

echo "==> 工程、单元测试、HAR/HAP 构建"
rtk bash scripts/verify_modules.sh

echo "==> CodeLinter"
LINT_REPORT="$(mktemp)"
trap 'rm -f "$LINT_REPORT"' EXIT
rtk node "$STUDIO/plugins/codelinter/run/index.js" \
  -c code-linter.json5 \
  -f json \
  -o "$LINT_REPORT" \
  -e error \
  .
if [[ "$(tr -d '[:space:]' < "$LINT_REPORT")" != "[]" ]]; then
  echo "CodeLinter reported errors" >&2
  cat "$LINT_REPORT" >&2
  exit 1
fi

if [[ "${RUN_DEVICE_CI:-0}" == "1" ]]; then
  echo "==> 设备 CI"
  rtk bash scripts/run_emulator_agc_tests.sh
else
  echo "==> 跳过设备 CI（设置 RUN_DEVICE_CI=1 启用）"
fi

echo "==> CI 完成"
