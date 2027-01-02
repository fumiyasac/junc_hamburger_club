#!/usr/bin/env bash
# qa_senario_testing.md の 12 シナリオのうち、API 層で検証可能な
# データフロー (admin → user の反映 / セッション跨ぎ 等) を自動化。
# UI 操作が必要な部分 (タップで画面遷移等) はスキップし、スクリプトでは
# 「サーバー側データが正しく伝播するか」だけを担保する。
#
# 使い方:
#   ./scripts/scenario_test.sh
#
# 前提: ./scripts/dev-up.sh でバックエンド起動済み、jq インストール済み。

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BACKEND_DIR="$REPO_ROOT/junc_hamburger_club_backend"
USER_API="${USER_API_URL:-http://localhost:3100/api/v1}"
ADMIN_API="${ADMIN_API_URL:-http://localhost:8081/api/v1/admin}"

_read_env() { [[ -f "$BACKEND_DIR/.env" ]] || return 0; grep -E "^${1}=" "$BACKEND_DIR/.env" | tail -1 | sed "s/^${1}=//"; }
ADMIN_EMAIL="${ADMIN_EMAIL:-$(_read_env ADMIN_EMAIL)}"
: "${ADMIN_EMAIL:=admin@junc-hamburger.com}"
: "${ADMIN_PASSWORD_PLAIN:=admin1234}"

STEP=0; FAILED=0; CUR_SCEN=""; LAST_RES=""
_scen() { CUR_SCEN="$1"; printf "\n\033[1m=== %s ===\033[0m\n" "$1"; }
_ok()   { STEP=$((STEP+1)); printf "[\033[32m✓\033[0m] %-24s %s\n" "$1" "${2:-}"; }
_fail() { STEP=$((STEP+1)); printf "[\033[31m✗\033[0m] %-24s %s\n" "$1" "${2:-}"; echo "    response: $LAST_RES" | head -c 400; echo; FAILED=$((FAILED+1)); }
_check() { if eval "$1"; then _ok "$2" "${3:-}"; else _fail "$2" "${3:-}"; fi; }

# ─── 共通セットアップ ─────────────────────────────────────────
ADMIN_RES=$(curl -s -X POST "$ADMIN_API/login" -H "Content-Type: application/json" \
  -d "{\"email\":\"$ADMIN_EMAIL\",\"password\":\"$ADMIN_PASSWORD_PLAIN\"}")
ADMIN_TOKEN=$(echo "$ADMIN_RES" | jq -r '.data.token // empty')
if [[ -z "$ADMIN_TOKEN" ]]; then echo "admin login 失敗: $ADMIN_RES" >&2; exit 1; fi

EMAIL="scen-$(date +%s)-$$@test.com"
PASSWORD="password123"
REG_RES=$(curl -s -X POST "$USER_API/auth/register" -H "Content-Type: application/json" \
  -d "{\"name\":\"Scen\",\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")
AT=$(echo "$REG_RES" | jq -r '.data.accessToken // empty')
RT=$(echo "$REG_RES" | jq -r '.data.refreshToken // empty')
[[ -n "$AT" ]] || { echo "user 登録失敗: $REG_RES" >&2; exit 1; }

# 共通で使う burgerId + 必須オプション 1 セット
BURGER_RES=$(curl -s "$USER_API/burgers")
BID=$(echo "$BURGER_RES" | jq -r '.data.burgers[0].id')
DETAIL=$(curl -s "$USER_API/burgers/$BID")
BID_NAME=$(echo "$DETAIL" | jq -r '.data.name')
OPT_IDS=$(echo "$DETAIL" | jq -c '[(.data.optionGroups // [])[] | select(.isRequired==true) | (.options|map(select(.isAvailable==true))|first).id | select(.!=null)]')

_add_cart() {
  curl -s -X POST "$USER_API/cart" -H "Authorization: Bearer $1" -H "Content-Type: application/json" \
    -d "{\"burgerId\":\"$BID\",\"quantity\":1,\"selectedOptionIds\":$OPT_IDS}" > /dev/null
}
_create_order() {
  local token="$1" slot="$2" key="scen-$(date +%s%N)-$$"
  _add_cart "$token"
  LAST_RES=$(curl -s -X POST "$USER_API/orders" -H "Authorization: Bearer $token" \
    -H "Idempotency-Key: $key" -H "Content-Type: application/json" \
    -d "{\"pickupAt\":\"$slot\"}")
  echo "$LAST_RES" | jq -r '.data.id // empty'
}
# backend は JST 固定 (user-api mysql2 pool / admin-api DSN いずれも +09:00)。
# CI runner の UTC `date +%Y-%m-%d` だと、JST 未明 (UTC 16:xx〜23:xx 帯) に
# 「JST では翌日」の日付を問うことになり、pickup-slots が `closedReason: past`
# で空扱いになる。TZ 明示で JST 日付を取る (scripts/smoke.sh も同様)。
TODAY=$(TZ=Asia/Tokyo date +%Y-%m-%d)
SLOTS=$(curl -s "$USER_API/pickup-slots?date=$TODAY" -H "Authorization: Bearer $AT")
SLOT=$(echo "$SLOTS" | jq -r '.data.slots[]? | select(.available==true) | .startAt' | head -1)
[[ -n "$SLOT" ]] || { echo "available slot なし" >&2; exit 1; }

# ─── S1. 新規登録 → 注文 → admin status 進捗 → user 側で追随 ──
_scen "S1. end-to-end 注文フロー"
ORDER_ID=$(_create_order "$AT" "$SLOT")
_check '[[ -n "$ORDER_ID" ]]' "user order created" "id=$ORDER_ID (burger=$BID_NAME)"

# admin 側で同じ注文が見える
LAST_RES=$(curl -s -H "Authorization: Bearer $ADMIN_TOKEN" "$ADMIN_API/orders?limit=50")
FOUND=$(echo "$LAST_RES" | jq -r --arg id "$ORDER_ID" '.data.orders // [] | map(select(.id==$id)) | length')
_check '[[ "$FOUND" == "1" ]]' "admin sees order" "id=$ORDER_ID"

# admin: received → preparing → ready → completed の 3 段遷移
for next in preparing ready completed; do
  LAST_RES=$(curl -s -X PUT "$ADMIN_API/orders/$ORDER_ID/status" \
    -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
    -d "{\"status\":\"$next\"}")
  OK=$(echo "$LAST_RES" | jq -r '.success')
  _check '[[ "$OK" == "true" ]]' "admin → $next"
done

# user 側 GET /orders/:id で completed になっている
LAST_RES=$(curl -s -H "Authorization: Bearer $AT" "$USER_API/orders/$ORDER_ID")
USER_STATUS=$(echo "$LAST_RES" | jq -r '.data.status')
_check '[[ "$USER_STATUS" == "completed" ]]' "user sees completed" "status=$USER_STATUS"

# completed になれば GET /orders/current は null (終端ステータス)
LAST_RES=$(curl -s -H "Authorization: Bearer $AT" "$USER_API/orders/current")
CUR=$(echo "$LAST_RES" | jq -r '.data // empty')
_check '[[ -z "$CUR" || "$CUR" == "null" ]]' "current=null after completed"

# ─── S2. user 側キャンセル (received 中のみ可能) ─────────────
# smoke.sh の "user cancel" と重複するが、ここでは「shape 検証 (必須
# field が揃っているか)」を追加して shape drift の早期検知を兼ねる。
_scen "S2. user cancel (received 中)"
CANCEL_ID=$(_create_order "$AT" "$SLOT")
_check '[[ -n "$CANCEL_ID" ]]' "setup order for cancel" "id=$CANCEL_ID"

LAST_RES=$(curl -s -X PUT "$USER_API/orders/$CANCEL_ID/cancel" -H "Authorization: Bearer $AT")
OK=$(echo "$LAST_RES" | jq -r '.success')
_check '[[ "$OK" == "true" ]]' "user cancel 2xx"

# shape 保証: cancel 直後の GET /orders/:id が必須 field を全て含むか
LAST_RES=$(curl -s -H "Authorization: Bearer $AT" "$USER_API/orders/$CANCEL_ID")
SHAPE_OK=$(echo "$LAST_RES" | jq -r '
  .data | (has("id") and has("orderNumber") and has("status") and
           has("totalAmount") and has("createdAt") and has("items"))')
_check '[[ "$SHAPE_OK" == "true" ]]' "cancelled Order shape 完全"

STATUS=$(echo "$LAST_RES" | jq -r '.data.status')
_check '[[ "$STATUS" == "cancelled" ]]' "status=cancelled" "$STATUS"

# preparing 以降は user cancel 不可 (409)
NEXT_ID=$(_create_order "$AT" "$SLOT")
curl -s -X PUT "$ADMIN_API/orders/$NEXT_ID/status" -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H "Content-Type: application/json" -d '{"status":"preparing"}' > /dev/null
LAST_RES=$(curl -s -X PUT "$USER_API/orders/$NEXT_ID/cancel" -H "Authorization: Bearer $AT")
CODE=$(echo "$LAST_RES" | jq -r '.error.code // empty')
_check '[[ "$CODE" == "ORDER_CANCEL_NOT_ALLOWED" ]]' "preparing は user cancel 不可" "code=$CODE"

# 後片付け
curl -s -X PUT "$ADMIN_API/orders/$NEXT_ID/status" -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H "Content-Type: application/json" -d '{"status":"cancelled"}' > /dev/null

# ─── S3. admin キャンセル + 不正遷移エラー ──────────────────
_scen "S3. admin キャンセル + 不正遷移"
ORDER_ID=$(_create_order "$AT" "$SLOT")
_check '[[ -n "$ORDER_ID" ]]' "setup order" "id=$ORDER_ID"

# received → ready は不正 (received→preparing か cancelled のみ)
LAST_RES=$(curl -s -X PUT "$ADMIN_API/orders/$ORDER_ID/status" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{"status":"ready"}')
CODE=$(echo "$LAST_RES" | jq -r '.error.code // empty')
_check '[[ "$CODE" == "ORDER_INVALID_STATUS_TRANSITION" ]]' "invalid transition 409" "code=$CODE"

# 正常 received → cancelled
LAST_RES=$(curl -s -X PUT "$ADMIN_API/orders/$ORDER_ID/status" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{"status":"cancelled"}')
OK=$(echo "$LAST_RES" | jq -r '.success')
_check '[[ "$OK" == "true" ]]' "admin cancel OK"

# user 側で status=cancelled
LAST_RES=$(curl -s -H "Authorization: Bearer $AT" "$USER_API/orders/$ORDER_ID")
S=$(echo "$LAST_RES" | jq -r '.data.status')
_check '[[ "$S" == "cancelled" ]]' "user sees cancelled" "status=$S"

# ─── S4. カート multi-session 永続化 ────────────────────────
_scen "S4. カート multi-session 永続化"
_add_cart "$AT"
# 別セッション (login) で同じアカウントに入る
LOGIN2=$(curl -s -X POST "$USER_API/auth/login" -H "Content-Type: application/json" \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")
AT2=$(echo "$LOGIN2" | jq -r '.data.accessToken')
_check '[[ -n "$AT2" && "$AT2" != "$AT" ]]' "別セッション取得"

LAST_RES=$(curl -s -H "Authorization: Bearer $AT2" "$USER_API/cart")
CART_COUNT=$(echo "$LAST_RES" | jq -r '.data.items | length')
_check '[[ "$CART_COUNT" -gt 0 ]]' "別セッションからカート見える" "items=$CART_COUNT"

# 片方をクリア → 両方のセッションで空
curl -s -X DELETE "$USER_API/cart" -H "Authorization: Bearer $AT" > /dev/null
LAST_RES=$(curl -s -H "Authorization: Bearer $AT2" "$USER_API/cart")
AFTER=$(echo "$LAST_RES" | jq -r '.data.items | length')
_check '[[ "$AFTER" == "0" ]]' "別セッションで clear 反映" "items=$AFTER"

# ─── S5. 販売停止 → user 側で isAvailable=false ─────────────
_scen "S5. バーガー availability 同期"
LAST_RES=$(curl -s -X PUT "$ADMIN_API/burgers/$BID/availability" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{"isAvailable":false}')
OK=$(echo "$LAST_RES" | jq -r '.success')
_check '[[ "$OK" == "true" ]]' "admin availability=false"

LAST_RES=$(curl -s "$USER_API/burgers")
IS_AV=$(echo "$LAST_RES" | jq -r --arg id "$BID" '.data.burgers // [] | map(select(.id==$id)) | .[0].isAvailable // empty')
# user-api の /burgers は is_available=1 のみ返すので、消えていれば isAvailable=false 反映 (empty or absent)
_check '[[ -z "$IS_AV" || "$IS_AV" == "false" ]]' "user 一覧から消える or false" "id=$BID in list: $IS_AV"

# 戻す
curl -s -X PUT "$ADMIN_API/burgers/$BID/availability" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{"isAvailable":true}' > /dev/null
LAST_RES=$(curl -s "$USER_API/burgers")
BACK=$(echo "$LAST_RES" | jq -r --arg id "$BID" '.data.burgers // [] | map(select(.id==$id)) | length')
_check '[[ "$BACK" == "1" ]]' "戻しで一覧復活"

# ─── S6. カテゴリ CRUD → user 側 chip 反映 ──────────────────
_scen "S6. カテゴリ CRUD 反映"
BEFORE=$(curl -s "$USER_API/burgers/categories" | jq -r '.data | length')
NEW_NAME="QA-$(date +%s)"
LAST_RES=$(curl -s -X POST "$ADMIN_API/categories" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d "{\"name\":\"$NEW_NAME\",\"emoji\":\"🧪\",\"description\":\"qa\",\"displayOrder\":99}")
NEW_ID=$(echo "$LAST_RES" | jq -r '.data.id // empty')
_check '[[ -n "$NEW_ID" ]]' "admin カテゴリ追加" "id=$NEW_ID name=$NEW_NAME"

AFTER=$(curl -s "$USER_API/burgers/categories" | jq -r '.data | length')
_check '[[ "$AFTER" -eq "$((BEFORE+1))" ]]' "user 側で件数+1" "before=$BEFORE after=$AFTER"

# 新カテゴリで /burgers?category= → 0 件 (未割当)
LAST_RES=$(curl -s "$USER_API/burgers?category=$NEW_ID")
NC=$(echo "$LAST_RES" | jq -r '.data.burgers | length')
_check '[[ "$NC" == "0" ]]' "新カテゴリで絞り込み 0 件"

# 削除 → 件数戻る
curl -s -X DELETE "$ADMIN_API/categories/$NEW_ID" -H "Authorization: Bearer $ADMIN_TOKEN" > /dev/null
RESTORED=$(curl -s "$USER_API/burgers/categories" | jq -r '.data | length')
_check '[[ "$RESTORED" -eq "$BEFORE" ]]' "削除で件数戻る" "=$RESTORED"

# ─── S7. お知らせ (user-api 返却の整合) ─────────────────────
_scen "S7. お知らせ整合"
LIST=$(curl -s "$USER_API/news?limit=3")
NCNT=$(echo "$LIST" | jq -r '.data.news | length')
_check '[[ "$NCNT" -ge 1 && "$NCNT" -le 3 ]]' "news limit=3" "返却=$NCNT"

# 必須 field 確認 (title / category / excerpt / publishedAt)
NREQ_OK=$(echo "$LIST" | jq -r '.data.news | map(has("title") and has("category") and has("excerpt") and has("publishedAt")) | all')
_check '[[ "$NREQ_OK" == "true" ]]' "news 必須 field 揃っている"

# ─── S11. 受け取り枠満枠 → 代替時刻 ───────────────────────
# S1 で既に SLOT に 1 件の予約 (completed) が入っているので、capacity=1 に
# 下げれば SLOT は自動的に満枠になる。追加の注文を立てる必要なし。
_scen "S11. 受け取り枠満枠"
SETTINGS_BEFORE=$(curl -s -H "Authorization: Bearer $ADMIN_TOKEN" "$ADMIN_API/pickup-settings")
CAP_ORIG=$(echo "$SETTINGS_BEFORE" | jq -r '.data.slotCapacity')
_check '[[ -n "$CAP_ORIG" && "$CAP_ORIG" != "null" ]]' "現在 capacity 取得" "cap=$CAP_ORIG"

LAST_RES=$(curl -s -X PUT "$ADMIN_API/pickup-settings" -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H "Content-Type: application/json" -d "$(echo "$SETTINGS_BEFORE" | jq '.data | .slotCapacity=1')")
OK=$(echo "$LAST_RES" | jq -r '.success // empty')
_check '[[ "$OK" == "true" ]]' "capacity=1 に設定"

# user 側 pickup-slots で該当時刻が available=false
# 注: jq の `// empty` は bool false も fallback 対象にするため tostring で
#     文字列化してから比較する。
LAST_RES=$(curl -s -H "Authorization: Bearer $AT" "$USER_API/pickup-slots?date=$TODAY")
SLOT_AV=$(echo "$LAST_RES" | jq -r --arg s "$SLOT" '.data.slots // [] | map(select(.startAt==$s)) | .[0].available | tostring')
_check '[[ "$SLOT_AV" == "false" ]]' "満枠スロットが available=false" "slot=$SLOT av=$SLOT_AV"

# 他枠は available
OTHER_AV=$(echo "$LAST_RES" | jq -r '.data.slots // [] | map(select(.available==true)) | length')
_check '[[ "$OTHER_AV" -gt 0 ]]' "他枠は選択可" "available=$OTHER_AV"

# capacity を元に戻す
curl -s -X PUT "$ADMIN_API/pickup-settings" -H "Authorization: Bearer $ADMIN_TOKEN" \
  -H "Content-Type: application/json" -d "$(echo "$SETTINGS_BEFORE" | jq ".data | .slotCapacity=$CAP_ORIG")" > /dev/null

# ─── S8. 認証ライフサイクル (register→logout→login→refresh→logout 後失効) ──
_scen "S8. 認証ライフサイクル"
EMAIL_S8="scen-s8-$(date +%s)-$$@test.com"
REG=$(curl -s -X POST "$USER_API/auth/register" -H "Content-Type: application/json" \
  -d "{\"name\":\"Scen S8\",\"email\":\"$EMAIL_S8\",\"password\":\"password123\"}")
S8_AT=$(echo "$REG" | jq -r '.data.accessToken // empty')
S8_RT=$(echo "$REG" | jq -r '.data.refreshToken // empty')
_check '[[ -n "$S8_AT" && -n "$S8_RT" ]]' "register → tokens"

# logout
LAST_RES=$(curl -s -X POST "$USER_API/auth/logout" -H "Content-Type: application/json" \
  -d "{\"refreshToken\":\"$S8_RT\"}")
_check '[[ "$(echo "$LAST_RES" | jq -r .success)" == "true" ]]' "logout 2xx"

# logout 後の accessToken で /users/me → TOKEN_INVALID (sid 失効)
LAST_RES=$(curl -s -H "Authorization: Bearer $S8_AT" "$USER_API/users/me")
CODE=$(echo "$LAST_RES" | jq -r '.error.code // empty')
_check '[[ "$CODE" == "TOKEN_INVALID" ]]' "post-logout AT で 401 TOKEN_INVALID" "code=$CODE"

# 同じメール/パスワードで再 login
LAST_RES=$(curl -s -X POST "$USER_API/auth/login" -H "Content-Type: application/json" \
  -d "{\"email\":\"$EMAIL_S8\",\"password\":\"password123\"}")
S8_AT2=$(echo "$LAST_RES" | jq -r '.data.accessToken // empty')
S8_RT2=$(echo "$LAST_RES" | jq -r '.data.refreshToken // empty')
_check '[[ -n "$S8_AT2" && "$S8_AT2" != "$S8_AT" ]]' "再 login で新 tokens"

# refresh で rotate → 新 refreshToken が発行される (JWT accessToken は iat が
# 同秒だと同一になる可能性あるので refreshToken の rotate で判定する)
LAST_RES=$(curl -s -X POST "$USER_API/auth/refresh" -H "Content-Type: application/json" \
  -d "{\"refreshToken\":\"$S8_RT2\"}")
S8_AT3=$(echo "$LAST_RES" | jq -r '.data.accessToken // empty')
S8_RT3=$(echo "$LAST_RES" | jq -r '.data.refreshToken // empty')
_check '[[ -n "$S8_AT3" && -n "$S8_RT3" && "$S8_RT3" != "$S8_RT2" ]]' "refresh で rotate (RT rotate)"

# 注: rotate 前の RT は 90s grace period 内なら再利用成功 (リトライ耐性)。
# grace を越えると TOKEN_REUSE_DETECTED になる仕様 (docs/flutter_auth_guide.md)。
# scenario_test は秒以内に完走するので grace 内挙動のみ確認する。
LAST_RES=$(curl -s -X POST "$USER_API/auth/refresh" -H "Content-Type: application/json" \
  -d "{\"refreshToken\":\"$S8_RT2\"}")
WITHIN_GRACE_OK=$(echo "$LAST_RES" | jq -r '.success // empty')
_check '[[ "$WITHIN_GRACE_OK" == "true" ]]' "rotate 前 RT が 90s grace 内で再利用可能"

# ─── まとめ ────────────────────────────────────────────────
echo
if [[ "$FAILED" -eq 0 ]]; then
  printf "\033[32m全 %d ステップ成功\033[0m\n" "$STEP"
  exit 0
else
  printf "\033[31m%d / %d ステップ失敗\033[0m\n" "$FAILED" "$STEP"
  exit 1
fi
