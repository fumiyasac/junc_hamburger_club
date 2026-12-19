#!/usr/bin/env bash
# API レスポンスを Flutter 用の JSON フィクスチャとして記録する。
#
# 使い方:
#   ./scripts/dev-up.sh        # backend 起動済みに
#   ./scripts/record-fixtures.sh
#
# 保存先: junc_hamburger_club_mobile/test/fixtures/api/
# 正規化: id / timestamp / token / orderNumber / email は固定値に置換 (Git 差分ノイズ除去)
#
# このスクリプトは scripts/smoke.sh のパターンを再利用。シークレットや実在個人情報は含めない。

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BACKEND_DIR="$REPO_ROOT/junc_hamburger_club_backend"
FIX_DIR="$REPO_ROOT/junc_hamburger_club_mobile/test/fixtures/api"
USER_API="${USER_API_URL:-http://localhost:3100/api/v1}"
ADMIN_API="${ADMIN_API_URL:-http://localhost:8081/api/v1/admin}"

_read_env() {
  local key="$1"
  [[ -f "$BACKEND_DIR/.env" ]] || return 0
  grep -E "^${key}=" "$BACKEND_DIR/.env" | tail -1 | sed "s/^${key}=//"
}
ADMIN_EMAIL="${ADMIN_EMAIL:-$(_read_env ADMIN_EMAIL)}"
: "${ADMIN_EMAIL:=admin@junc-hamburger.com}"
: "${ADMIN_PASSWORD_PLAIN:=admin1234}"

mkdir -p "$FIX_DIR" "$FIX_DIR/errors"

# ─── 正規化フィルタ ────────────────────────────────────────────
# ID / timestamp / token / orderNumber / email は固定文字列に置換して Git 差分の
# ノイズを排除する。配列順はサーバーが返す順を保持 (fromJson の順序依存を検証できるように)。
normalize() {
  jq '
    # 再帰的に特定キーをプレースホルダに置換
    def norm:
      if type == "object" then
        with_entries(
          if .key == "id" or .key == "sid" then
            .value = "<id>"
          elif .key == "userId" or .key == "adminId" or .key == "burgerId" or .key == "cartItemId" or .key == "orderId" or .key == "optionId" or .key == "groupId" or .key == "categoryId" then
            .value = "<id>"
          elif .key == "accessToken" then
            .value = "<access_token>"
          elif .key == "refreshToken" then
            .value = "<refresh_token>"
          elif .key == "accessTokenExpiresIn" or .key == "refreshTokenExpiresIn" then
            .value = 0
          elif .key == "createdAt" or .key == "updatedAt" or .key == "pickupAt" or .key == "estimatedReadyAt" or .key == "lastUsedAt" or .key == "expiresAt" or .key == "issuedAt" or .key == "startAt" or .key == "requestedAt" or .key == "publishedAt" then
            # DateTime.parse が通る固定 ISO8601 (JST +09:00)
            .value = "2026-12-01T12:00:00+09:00"
          elif .key == "date" then
            # /pickup-slots の date などは「今日の日付」が入るので固定化
            .value = "2026-12-01"
          elif .key == "iat" or .key == "exp" then
            .value = 0
          elif .key == "orderNumber" then
            .value = "JUNC-20261201-0001"
          elif .key == "email" then
            .value = "fixture-user@example.com"
          elif .key == "todayStatus" then
            # 現在時刻依存 (OPEN / OUTSIDE_HOURS / CLOSED_TODAY)。契約としての enum 値を
            # 監視したいのでプレースホルダにはせず、固定の正常値に寄せる
            .value = "OPEN"
          else
            .value |= norm
          end
        )
      elif type == "array" then
        map(norm)
      else
        .
      end;
    norm
  '
}

# save <relative-path> <json-body>
save() {
  local path="$1" body="$2"
  local full="$FIX_DIR/$path"
  mkdir -p "$(dirname "$full")"
  echo "$body" | normalize > "$full"
  echo "  saved: $path"
}

# ─── 認証不要エンドポイント ───────────────────────────────────
echo "[fixtures] 認証不要 API"
save "burgers_list.json"   "$(curl -s "$USER_API/burgers?limit=5")"
save "burger_detail.json"  "$(curl -s "$USER_API/burgers/1")"
save "categories.json"     "$(curl -s "$USER_API/burgers/categories")"
# news は seed が日付依存 (「最近 N 日の記事」を動的生成) で CI と記録時刻で
# 返却セットが変わるため、record-fixtures.sh では上書きせずに手動管理とする。
# 契約キーの監視が必要なら test/models/news_test.dart 側で既存 fixture に対する
# fromJson を assert する。model 側で /news を参照する実装が増えた段階で
# 再度自動化を検討する。
# save "news_list.json"      "$(curl -s "$USER_API/news?limit=3")"
save "store.json"          "$(curl -s "$USER_API/store")"
save "app_config.json"     "$(curl -s "$USER_API/app-config")"
# 受け取り枠: 翌日 (lead_time で当日が全埋まりでも拾えるように)
DATE_TOMORROW=$(python3 -c "from datetime import date,timedelta;print((date.today()+timedelta(days=1)).strftime('%Y-%m-%d'))")
save "pickup_slots.json"   "$(curl -s "$USER_API/pickup-slots?date=$DATE_TOMORROW")"

# ─── 認証: register → login ──────────────────────────────────
echo "[fixtures] 認証系"
FIX_EMAIL="fixture-$(date +%s)-$$@test.com"
REG_RES=$(curl -s -X POST "$USER_API/auth/register" -H "Content-Type: application/json" \
  -d "{\"name\":\"Fixture\",\"email\":\"$FIX_EMAIL\",\"password\":\"password123\"}")
save "auth_login.json" "$REG_RES"  # register / login は同じ shape

AT=$(echo "$REG_RES" | jq -r '.data.accessToken')
RT=$(echo "$REG_RES" | jq -r '.data.refreshToken')

REFRESH_RES=$(curl -s -X POST "$USER_API/auth/refresh" -H "Content-Type: application/json" \
  -d "{\"refreshToken\":\"$RT\"}")
save "auth_refresh.json" "$REFRESH_RES"
# refresh は新しい accessToken / refreshToken を発行済なので、以降は新 AT を使う
AT=$(echo "$REFRESH_RES" | jq -r '.data.accessToken')

save "user_me.json"    "$(curl -s -H "Authorization: Bearer $AT" "$USER_API/users/me")"

# ─── カート + 注文 ────────────────────────────────────────────
echo "[fixtures] カート + 注文"
# カートを空にしてから add
curl -s -X DELETE -H "Authorization: Bearer $AT" "$USER_API/cart" > /dev/null
# 必須オプションを burger 1 から拾う
REQ_OPT=$(curl -s "$USER_API/burgers/1" | jq -r '.data.optionGroups[] | select(.isRequired) | .options[] | select(.isAvailable) | .id' | head -1)
if [[ -n "$REQ_OPT" ]]; then
  OPT_JSON="[\"$REQ_OPT\"]"
else
  OPT_JSON="[]"
fi
curl -s -X POST -H "Authorization: Bearer $AT" -H "Content-Type: application/json" \
  -d "{\"burgerId\":\"1\",\"quantity\":1,\"selectedOptionIds\":$OPT_JSON}" \
  "$USER_API/cart" > /dev/null
save "cart.json" "$(curl -s -H "Authorization: Bearer $AT" "$USER_API/cart")"

# 利用可能な slot を探す
SLOT=""
for offset in 0 1 2 3 4 5; do
  D=$(python3 -c "from datetime import date,timedelta;print((date.today()+timedelta(days=$offset)).strftime('%Y-%m-%d'))")
  S=$(curl -s -H "Authorization: Bearer $AT" "$USER_API/pickup-slots?date=$D" \
    | jq -r '.data.slots[] | select(.available) | .startAt' | head -1)
  if [[ -n "$S" ]]; then SLOT="$S"; break; fi
done
if [[ -z "$SLOT" ]]; then
  echo "  WARN: available slot が無いため order 系フィクスチャはスキップ"
else
  save "order_preview.json" \
    "$(curl -s -X POST -H "Authorization: Bearer $AT" -H "Content-Type: application/json" \
       -d "{\"pickupAt\":\"$SLOT\"}" "$USER_API/orders/preview")"
  IDEM_KEY="fix-$(date +%s)-$$"
  ORDER_RES=$(curl -s -X POST \
    -H "Authorization: Bearer $AT" -H "Content-Type: application/json" \
    -H "Idempotency-Key: $IDEM_KEY" \
    -d "{\"pickupAt\":\"$SLOT\"}" "$USER_API/orders")
  save "order_create.json" "$ORDER_RES"
  ORDER_ID=$(echo "$ORDER_RES" | jq -r '.data.id')
  save "orders_list.json"  "$(curl -s -H "Authorization: Bearer $AT" "$USER_API/orders?page=1&limit=20")"
  save "order_detail.json" "$(curl -s -H "Authorization: Bearer $AT" "$USER_API/orders/$ORDER_ID")"
fi

# ─── 代表エラー ────────────────────────────────────────────────
echo "[fixtures] 代表エラー"
# TOKEN_EXPIRED / TOKEN_INVALID: 壊したトークンで users/me
save "errors/token_invalid.json" \
  "$(curl -s -H "Authorization: Bearer invalid.jwt.token" "$USER_API/users/me")"
# USER_LOGIN_FAILED: 存在しないメール
save "errors/user_login_failed.json" \
  "$(curl -s -X POST "$USER_API/auth/login" -H "Content-Type: application/json" \
     -d '{"email":"nope-doesnt-exist@test.com","password":"password123"}')"
# VALIDATION_FAILED: register で不正な email
save "errors/validation_failed.json" \
  "$(curl -s -X POST "$USER_API/auth/register" -H "Content-Type: application/json" \
     -d '{"name":"X","email":"not-an-email","password":"password123"}')"
# RESOURCE_NOT_FOUND: 存在しない burger
save "errors/resource_not_found.json" \
  "$(curl -s "$USER_API/burgers/99999")"

# ─── クリーンアップ: logout (refresh を失効) ──────────────────
curl -s -X POST -H "Content-Type: application/json" \
  -d "{\"refreshToken\":\"$(echo "$REFRESH_RES" | jq -r '.data.refreshToken')\"}" \
  "$USER_API/auth/logout" > /dev/null || true

echo
echo "完了: $FIX_DIR に記録しました。'git diff $FIX_DIR' で差分を確認してください。"
