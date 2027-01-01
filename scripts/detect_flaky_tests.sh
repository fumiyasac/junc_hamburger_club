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

  # NDJSON の中から testDone イベントを拾い、(testName, status) を抽出。
  # Flutter `--reporter=json` の event schema:
  #   testStart: { "type":"testStart", "test":{ "id":<int>, "name":<string>, "url":<string?> } }
  #   testDone:  { "type":"testDone", "testID":<int>, "result":"success|failure|error",
  #                "skipped":<bool>, "hidden":<bool>, "time":<ms> }
  #
  # **集計から除外する pseudo-test** (これらを除外しないと毎 run で
  # "stable な pass" のカサ増しや "name=loading ..." の架空エントリが出る):
  #
  #   - hidden: true         → group/file の synthetic wrapper。実ユーザーテストではない
  #   - name が "loading "   → `loading /path/to/test.dart` 読み込み pseudo-test
  #   - skipped: true        → スキップは pass / fail どちらでもないので独立カウント
  #
  # また、`jq -s` (slurp) が NDJSON パース失敗時に silent drop すると 1 run 分の
  # データが丸ごと消える。`|| true` を外して明示的にエラー検知できるようにする。
  jq -s --arg run "$idx" '
    (
      map(select(.type == "testStart"))
      | map({ (.test.id|tostring): .test.name })
      | add // {}
    ) as $names
    |
    map(select(.type == "testDone"))
    | map(select(.hidden != true))
    | map({
        run: ($run|tonumber),
        name: ($names[(.testID|tostring)] // "<unknown_id_\(.testID)>"),
        status: (if (.skipped == true) then "skipped" else .result end)
      })
    | map(select(.name | startswith("loading ") | not))
    | .[] | tojson
  ' "$json_out" >> "$RUN_LOG"

  rm -f "$json_out"
}

for i in $(seq 1 "$RUNS"); do
  echo "[$i/$RUNS] START $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  run_once "$i"
  echo "[$i/$RUNS] DONE"
done

# 集計: 各テストごとの pass / fail / skipped カウント。
# RUN_LOG は `{"run":N,"name":"...","status":"success|failure|error|skipped"}` の NDJSON。
# jq の出力が空でないこと (= 1 run 以上記録されている) を事前に確認する。
if [[ ! -s "$RUN_LOG" ]]; then
  echo "ERROR: $RUN_LOG が空。flutter test --reporter=json の出力を NDJSON に変換できなかった可能性。" >&2
  exit 3
fi

TMP=$(mktemp)
# `fromjson` 時点で壊れた行があれば jq が non-zero で exit する。silent drop させない。
jq -r '. | fromjson | "\(.name)\t\(.status)"' "$RUN_LOG" > "$TMP"

declare -A PASS_COUNT
declare -A FAIL_COUNT
declare -A SKIP_COUNT
declare -A SEEN

while IFS=$'\t' read -r name status; do
  SEEN["$name"]=1
  case "$status" in
    success) PASS_COUNT["$name"]=$((${PASS_COUNT["$name"]:-0} + 1)) ;;
    failure|error) FAIL_COUNT["$name"]=$((${FAIL_COUNT["$name"]:-0} + 1)) ;;
    skipped) SKIP_COUNT["$name"]=$((${SKIP_COUNT["$name"]:-0} + 1)) ;;
    *)
      # 未知 status は警告を stderr に出しつつ処理を継続する。
      echo "WARN: unknown status '$status' for test '$name'" >&2
      ;;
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
  echo "- **always fail**: 1 回以上 FAIL、PASS は 0 回 (バグなので flaky 扱いしない)"
  echo "- **stable**: 1 回以上 PASS、FAIL は 0 回"
  echo "- **skipped** は判定対象外 (参考値として Skipped 列に表示)"
  echo ""
  echo "## Flaky 一覧"
  echo ""
  echo "| Test | Pass | Fail | Skipped |"
  echo "|---|---:|---:|---:|"

  found=0
  for name in "${!SEEN[@]}"; do
    p=${PASS_COUNT["$name"]:-0}
    f=${FAIL_COUNT["$name"]:-0}
    s=${SKIP_COUNT["$name"]:-0}
    if [[ "$p" -gt 0 && "$f" -gt 0 ]]; then
      echo "| $name | $p | $f | $s |"
      found=1
    fi
  done
  if [[ "$found" -eq 0 ]]; then
    echo "| (flaky なし) | — | — | — |"
  fi

  echo ""
  echo "## 常に失敗"
  echo ""
  echo "| Test | Fail | Skipped |"
  echo "|---|---:|---:|"
  any_fail=0
  for name in "${!SEEN[@]}"; do
    p=${PASS_COUNT["$name"]:-0}
    f=${FAIL_COUNT["$name"]:-0}
    s=${SKIP_COUNT["$name"]:-0}
    if [[ "$p" -eq 0 && "$f" -gt 0 ]]; then
      echo "| $name | $f | $s |"
      any_fail=1
    fi
  done
  if [[ "$any_fail" -eq 0 ]]; then
    echo "| (常に失敗するテストなし) | — | — |"
  fi

  echo ""
  echo "## 集計サマリ"
  echo ""
  total_tests=${#SEEN[@]}
  total_pass=0
  total_fail=0
  total_skip=0
  for name in "${!SEEN[@]}"; do
    total_pass=$((total_pass + ${PASS_COUNT["$name"]:-0}))
    total_fail=$((total_fail + ${FAIL_COUNT["$name"]:-0}))
    total_skip=$((total_skip + ${SKIP_COUNT["$name"]:-0}))
  done
  echo "- Unique tests observed   : $total_tests"
  echo "- Total pass records      : $total_pass"
  echo "- Total fail records      : $total_fail"
  echo "- Total skipped records   : $total_skip"
  echo "- Runs requested          : $RUNS"
} > "$REPORT"

echo ""
echo "=== Report written: $REPORT ==="
cat "$REPORT"
