#!/usr/bin/env bash
# QA 自動化の 3 段ゲート (単体契約 → 跨ぎシナリオ) を 1 コマンドで通す。
# 第 3 段 (UI/人手) は qa_checklist.md を見て手動で回す。
#
# 使い方:
#   ./scripts/qa_all.sh
#
# 前提: ./scripts/dev-up.sh でバックエンド (user-api + admin-api + mysql) 起動済み。

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TS="$(date +%Y-%m-%d\ %H:%M:%S)"

HAS_FAIL=0
run_gate() {
  local name="$1"
  local path="$2"
  printf "\n\033[1m━━━ [%s] %s ━━━\033[0m\n" "$name" "$path"
  if "$path"; then
    printf "\033[32m[%s] OK\033[0m\n" "$name"
  else
    printf "\033[31m[%s] FAIL\033[0m\n" "$name"
    HAS_FAIL=1
  fi
}

printf "\033[1mQA 自動化 (3 段ゲートのうち 1, 2)  —  %s\033[0m\n" "$TS"

# Gate 1: 単体 API 契約
run_gate "Gate1/smoke" "$SCRIPT_DIR/smoke.sh"

# Gate 2: 跨ぎシナリオ
run_gate "Gate2/scenario" "$SCRIPT_DIR/scenario_test.sh"

# まとめ
echo
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
if [[ "$HAS_FAIL" -eq 0 ]]; then
  printf "\033[32m✓ 全自動ゲート通過。Gate3 (UI 手動確認) は qa_checklist.md 参照。\033[0m\n"
  exit 0
else
  printf "\033[31m✗ 自動ゲートで失敗あり。上の出力で失敗 step を確認してください。\033[0m\n"
  exit 1
fi
