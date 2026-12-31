#!/usr/bin/env bash
# detect_flaky_tests.sh
#
# Phase 12: flutter test を N 回繰り返し、同一コードで実行毎に合否が変動する
# テスト (= flaky) を検出する。**同じ入力から同じ結果を再現できる** ことを
# 品質目標とするため、flaky を特定したら原因除去を優先する。
#
# Usage:
#   scripts/detect_flaky_tests.sh --target unit --runs 10
#   scripts/detect_flaky_tests.sh --target integration-smoke --device "iPhone 17 Pro Max" --runs 20
#
# Options:
#   --target <unit|integration-smoke|integration-regression>
#   --runs <N>    (既定 10)
#   --device <id> (integration-* のみ)
#
# Output:
#   - 各 run の start / end / 失敗したテスト名
#   - 最後に "flaky test list" を標準出力 + build/flaky_report_<target>.md に書き出す
#
# 判定:
#   - ある testName が N 回中 1 回以上 PASS し、かつ 1 回以上 FAIL したら flaky とする
#     (全失敗は "常に失敗 = flaky ではなくバグ"、全成功は "安定" として扱う)
#
# 失敗テスト抽出:
#   `flutter test --reporter=json` を使って machine-readable 出力を得る。
#   JSON は 1 行 1 イベント形式で、`"type":"testDone"` + `"result":"success"|"failure"|"error"`
#   を見て判定する。
#
# Notes:
#   - 実行は **ローカル or CI (workflow_dispatch)** 想定。PR 必須チェックには含めない。
#   - テストが flaky ではなく "環境不整備で常に落ちる" ことを区別する責務は呼び出し側。
#   - jq が必要。CI では `sudo apt-get install jq` または brew install jq。

set -euo pipefail

TARGET=""
RUNS=10
DEVICE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target) TARGET="$2"; shift 2 ;;
    --runs) RUNS="$2"; shift 2 ;;
    --device) DEVICE="$2"; shift 2 ;;
    -h|--help) sed -n '2,30p' "$0"; exit 0 ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [[ -z "$TARGET" ]]; then
  echo "ERROR: --target is required" >&2
  exit 2
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "ERROR: jq is required. Install via 'brew install jq' or 'apt-get install jq'" >&2
  exit 2
fi

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
MOBILE_DIR="$ROOT_DIR/junc_hamburger_club_mobile"

mkdir -p "$ROOT_DIR/build"
RUN_LOG="$ROOT_DIR/build/flaky_runs_${TARGET}.ndjson"
REPORT="$ROOT_DIR/build/flaky_report_${TARGET}.md"
: > "$RUN_LOG"

run_once() {
  local idx="$1"
  local json_out="$ROOT_DIR/build/.flaky_run_${TARGET}_${idx}.json"
  : > "$json_out"

  case "$TARGET" in
    unit)
      (cd "$MOBILE_DIR" && flutter test --reporter=json) > "$json_out" || true
      ;;
    integration-smoke)
      [[ -n "$DEVICE" ]] || { echo "ERROR: --device required" >&2; exit 2; }
      (cd "$MOBILE_DIR" && flutter test integration_test/smoke_test.dart -d "$DEVICE" --reporter=json) > "$json_out" || true
      ;;
    integration-regression)
      [[ -n "$DEVICE" ]] || { echo "ERROR: --device required" >&2; exit 2; }
      (cd "$MOBILE_DIR" && flutter test integration_test/regression_test.dart -d "$DEVICE" --reporter=json) > "$json_out" || true
      ;;
    *)
      echo "ERROR: unknown target: $TARGET" >&2; exit 2 ;;
  esac

  # NDJSON の中から testDone イベントを拾い、
  # (testName, status) を抽出して NDJSON に追記する。
  # Flutter の reporter=json の testDone event schema:
  #   { "type":"testDone", "testID": <int>, "result":"success|failure|error", "time": <ms> }
  # testStart イベントで testID → test.name を引ける。
  jq -c --arg run "$idx" '
    (
      [ inputs | select(.type == "testStart") | { (.test.id|tostring): .test.name } ]
      | add // {}
    ) as $names
    | inputs
  ' "$json_out" > /dev/null 2>&1 || true

  # 上の jq は 1-pass では難しいので、Python 風に 2 段に分ける:
  # 1. まず id → name の辞書を作る
  # 2. 次に testDone を回して name を引く
  jq -s --arg run "$idx" '
    (
      map(select(.type == "testStart")) | map({ (.test.id|tostring): .test.name }) | add // {}
    ) as $names
    |
    map(select(.type == "testDone")) | .[] |
    {
      run: ($run|tonumber),
      name: ($names[(.testID|tostring)] // "unknown"),
      status: .result
    } | tojson
  ' "$json_out" >> "$RUN_LOG" || true

  rm -f "$json_out"
}

for i in $(seq 1 "$RUNS"); do
  echo "[$i/$RUNS] START $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  run_once "$i"
  echo "[$i/$RUNS] DONE"
done

# 集計: 各テストごとの pass / fail カウント
TMP=$(mktemp)
jq -r '. | fromjson | "\(.name)\t\(.status)"' "$RUN_LOG" > "$TMP"

declare -A PASS_COUNT
declare -A FAIL_COUNT
declare -A SEEN

while IFS=$'\t' read -r name status; do
  SEEN["$name"]=1
  case "$status" in
    success) PASS_COUNT["$name"]=$((${PASS_COUNT["$name"]:-0} + 1)) ;;
    failure|error) FAIL_COUNT["$name"]=$((${FAIL_COUNT["$name"]:-0} + 1)) ;;
  esac
done < "$TMP"
rm -f "$TMP"

{
  echo "# Flaky Test Report — target=$TARGET, runs=$RUNS"
  echo ""
  echo "生成: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo ""
  echo "## 判定基準"
  echo ""
  echo "- **flaky**: 同一テストが $RUNS 回中 **1 回以上 PASS** し、かつ **1 回以上 FAIL** した"
  echo "- **always fail**: $RUNS 回全てで FAIL (バグなので flaky 扱いしない)"
  echo "- **stable**: $RUNS 回全て PASS"
  echo ""
  echo "## Flaky 一覧"
  echo ""
  echo "| Test | Pass | Fail |"
  echo "|---|---:|---:|"

  found=0
  for name in "${!SEEN[@]}"; do
    p=${PASS_COUNT["$name"]:-0}
    f=${FAIL_COUNT["$name"]:-0}
    if [[ "$p" -gt 0 && "$f" -gt 0 ]]; then
      echo "| $name | $p | $f |"
      found=1
    fi
  done
  if [[ "$found" -eq 0 ]]; then
    echo "| (flaky なし) | — | — |"
  fi

  echo ""
  echo "## 常に失敗"
  echo ""
  echo "| Test | Fail |"
  echo "|---|---:|"
  any_fail=0
  for name in "${!SEEN[@]}"; do
    p=${PASS_COUNT["$name"]:-0}
    f=${FAIL_COUNT["$name"]:-0}
    if [[ "$p" -eq 0 && "$f" -gt 0 ]]; then
      echo "| $name | $f |"
      any_fail=1
    fi
  done
  if [[ "$any_fail" -eq 0 ]]; then
    echo "| (常に失敗するテストなし) | — |"
  fi
} > "$REPORT"

echo ""
echo "=== Report written: $REPORT ==="
cat "$REPORT"
