#!/usr/bin/env bash
# benchmark_mobile_tests.sh
#
# Phase 12: モバイルテスト (Unit / Widget / integration_test / Maestro) を
# 同一シナリオで複数回繰り返し、実行時間と成否の分布を計測する。
#
# Usage:
#   scripts/benchmark_mobile_tests.sh --target widget --runs 10
#   scripts/benchmark_mobile_tests.sh --target integration-smoke --device "iPhone 17 Pro Max" --runs 5
#   scripts/benchmark_mobile_tests.sh --target maestro-smoke --runs 3
#
# Options:
#   --target <widget|integration-smoke|integration-regression|maestro-smoke>
#       widget                : `flutter test` の Unit + Widget 全部 (ヘッドレス)
#       integration-smoke     : integration_test/smoke_test.dart (IT-001/002/003)
#       integration-regression: integration_test/regression_test.dart (IT-004/007)
#       maestro-smoke         : `maestro test --include-tags=smoke .maestro/flows` (happy_path のみ)
#   --runs <N>    繰り返し回数 (既定 10)
#   --device <id> integration-smoke / integration-regression のみ必須
#                 (flutter devices で確認できる値)
#   --out <path>  結果 CSV の出力先 (既定: build/benchmark_<target>.csv)
#
# Output:
#   - 標準出力: 各 run の start/end/elapsed/exit_code
#   - 最後にサマリ (count / passed / failed / median / p95 / min / max)
#   - CSV に `run_index, elapsed_sec, exit_code, timestamp` を追記
#
# Notes:
#   - 本スクリプトは **ローカル or CI (workflow_dispatch)** での手動実行を想定。
#     通常 PR では走らせない (CI リソース消費が大きい)。
#   - Cold Start と Warm Start は本スクリプトでは**区別しない** (連続実行は
#     すべて Warm 扱い。Cold を測りたい時は 1 回ずつ別 shell で呼び出す)。
#   - 計測できない / 対象デバイスが無い場合、該当 run は exit_code != 0 で
#     結果に記録される (= 失敗として見える)。数値を捏造しない。

set -euo pipefail

TARGET=""
RUNS=10
DEVICE=""
OUT=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target)
      TARGET="$2"; shift 2 ;;
    --runs)
      RUNS="$2"; shift 2 ;;
    --device)
      DEVICE="$2"; shift 2 ;;
    --out)
      OUT="$2"; shift 2 ;;
    -h|--help)
      sed -n '2,30p' "$0"; exit 0 ;;
    *)
      echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [[ -z "$TARGET" ]]; then
  echo "ERROR: --target is required" >&2
  exit 2
fi

case "$TARGET" in
  widget|integration-smoke|integration-regression|maestro-smoke) ;;
  *) echo "ERROR: unknown target: $TARGET" >&2; exit 2 ;;
esac

if [[ "$TARGET" == "integration-smoke" || "$TARGET" == "integration-regression" ]]; then
  if [[ -z "$DEVICE" ]]; then
    echo "ERROR: --device is required for $TARGET" >&2
    echo "       Hint: flutter devices で接続デバイス ID を確認" >&2
    exit 2
  fi
fi

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
MOBILE_DIR="$ROOT_DIR/junc_hamburger_club_mobile"
MAESTRO_DIR="$ROOT_DIR/.maestro"

mkdir -p "$ROOT_DIR/build"
if [[ -z "$OUT" ]]; then
  OUT="$ROOT_DIR/build/benchmark_${TARGET}.csv"
fi

echo "run_index,elapsed_sec,exit_code,timestamp" > "$OUT"

run_cmd() {
  case "$TARGET" in
    widget)
      (cd "$MOBILE_DIR" && flutter test --reporter=compact)
      ;;
    integration-smoke)
      (cd "$MOBILE_DIR" && flutter test integration_test/smoke_test.dart -d "$DEVICE" --reporter=compact)
      ;;
    integration-regression)
      (cd "$MOBILE_DIR" && flutter test integration_test/regression_test.dart -d "$DEVICE" --reporter=compact)
      ;;
    maestro-smoke)
      (cd "$ROOT_DIR" && maestro test --include-tags=smoke "$MAESTRO_DIR/flows")
      ;;
  esac
}

ELAPSEDS=()
PASSED=0
FAILED=0

for i in $(seq 1 "$RUNS"); do
  START=$(date +%s)
  echo "[$i/$RUNS] START $(date -u +%Y-%m-%dT%H:%M:%SZ)"

  set +e
  run_cmd
  CODE=$?
  set -e

  END=$(date +%s)
  ELAPSED=$((END - START))
  ELAPSEDS+=("$ELAPSED")

  if [[ "$CODE" -eq 0 ]]; then
    PASSED=$((PASSED + 1))
    STATUS="PASS"
  else
    FAILED=$((FAILED + 1))
    STATUS="FAIL"
  fi

  echo "[$i/$RUNS] $STATUS exit=$CODE elapsed=${ELAPSED}s"
  echo "$i,${ELAPSED},${CODE},$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$OUT"
done

# サマリ計算 (bash 内で sort して中央値 / p95 を出す)
SORTED=$(printf "%s\n" "${ELAPSEDS[@]}" | sort -n)
COUNT=${#ELAPSEDS[@]}
MIN=$(echo "$SORTED" | head -n1)
MAX=$(echo "$SORTED" | tail -n1)
MED_IDX=$(( (COUNT + 1) / 2 ))
MEDIAN=$(echo "$SORTED" | sed -n "${MED_IDX}p")
# p95 index: ceil(0.95 * N)
P95_IDX=$(( (COUNT * 95 + 99) / 100 ))
if [[ "$P95_IDX" -lt 1 ]]; then P95_IDX=1; fi
P95=$(echo "$SORTED" | sed -n "${P95_IDX}p")

FIRST_PASS_RATE="0.00"
if [[ "$COUNT" -gt 0 ]]; then
  # pass / total, 2 桁小数
  FIRST_PASS_RATE=$(awk -v p="$PASSED" -v t="$COUNT" 'BEGIN { printf "%.2f", (p/t) }')
fi

echo ""
echo "=== Summary ($TARGET, runs=$COUNT) ==="
echo "Passed       : $PASSED"
echo "Failed       : $FAILED"
echo "FirstPassRate: $FIRST_PASS_RATE"
echo "Min (s)      : $MIN"
echo "Median (s)   : $MEDIAN"
echo "P95 (s)      : $P95"
echo "Max (s)      : $MAX"
echo "CSV          : $OUT"

if [[ "$FAILED" -gt 0 ]]; then
  echo ""
  echo "Note: 失敗が含まれるため、時間系の統計は 'テストが完走したケース' に偏る点に注意。"
fi
