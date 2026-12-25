# 機能棚卸し: JUNC Hamburger Club 全コンポーネント

> 作成: 2026-12-26
> スコープ: mobile / webfront / user-api / admin-api / backend (DB + Docker + scripts)
> 目的: 「ショーケースとして demo できる完成品」に向けた未完・未配線・磨き所の全体把握

## 凡例

- ✅ 完成 / 実装済み / demo 可
- ⚠️ 部分実装 / 連携未配線 / 磨き所あり
- ❌ 未実装
- 「demo 可否」は **現在の状態でユーザー / 面接官に見せられるか** で判断

---

## 0. 全体サマリー (demo-readiness ダッシュボード)

| コンポーネント | コア機能 | demo 可否 | 主な磨き所 |
|---|---|---|---|
| **mobile (Flutter)** | ✅ | ✅ (Mock) / ⚠️ (Api) | 注文キャンセル UI 未、detail optionGroups API 配線 |
| **webfront 一般** | ✅ | ✅ | **Web 側で注文できない** (Flutter 限定)、i18n なし |
| **webfront 管理画面** | ✅ | ✅ | 売上グラフ・CSV エクスポート・バーガーカテゴリ CRUD 未 |
| **user-api** | ✅ | ✅ | 契約面は完成。rate limit 範囲を広げる余地あり |
| **admin-api** | ✅ | ✅ | ダッシュボードの時系列可視化・一括操作 UI 未 |
| **backend (DB)** | ✅ | ✅ | 8 migration / seed 11 INSERT あり、demo 投入可 |

**結論**: 全コンポーネントともデモの骨格は揃っている。残課題はほぼ「磨き」と「一部連携」のレベル。

---

## 1. Mobile (Flutter) 棚卸し

| 機能カテゴリ | 画面/機能 | 実装 | demo (Mock) | demo (Api) | 備考・欠損 |
|---|---|---|---|---|---|
| 認証/オンボーディング | オンボーディング 3 ページ | ✅ | ✅ | ✅ | |
|  | 新規登録 / ログイン (toggle) | ✅ | ✅ | ✅ | バリデーション完備 |
|  | ログアウト | ✅ | ✅ | ✅ | |
| ホーム | 人気バーガー / カテゴリ / grid | ✅ | ✅ | ✅ | Shimmer / RefreshIndicator |
|  | オーダー中バナー | ✅ | ✅ | ⚠️ | API `GET /orders/current` 未配線 |
|  | 人気タグ表示 | ✅ | ✅ | ✅ | isPopular フラグ |
| 詳細 | バーガー詳細 | ✅ | ✅ | ✅ | |
|  | オプション選択 UI | ✅ | ✅ | ⚠️ | API `GET /burgers/:id` の optionGroups が contract 待ち |
|  | 数量 +/- / カート追加 | ✅ | ✅ | ✅ | |
| 検索 | debounce 検索 | ✅ | ✅ | ✅ | 400ms debounce |
|  | 検索履歴 (SharedPreferences) | ✅ | ✅ | ✅ | |
| カート | 一覧 / 数量変更 / 削除 | ✅ | ✅ | ✅ | |
|  | ピックアップ時刻選択 | ✅ | ✅ | ✅ | |
|  | 注文確定 | ✅ | ✅ | ✅ | Idempotency-Key 自動 |
| 注文完了 | 完了画面 | ✅ | ✅ | ✅ | |
| 注文状況 | ステータス timeline + 15s polling | ✅ | ✅ | ✅ | |
|  | 注文履歴 | ✅ | ✅ | ✅ | |
| マイページ | プロフィール表示 | ✅ | ✅ | ✅ | |
|  | プロフィール編集 | ✅ | ✅ | ⚠️ | PUT /users/me/password の挙動確認 |
|  | アカウント削除 | ✅ | ✅ | ⚠️ | Mock は stub (固定成功) |
| ヘルプ | FAQ / 会社情報 / 規約 | ✅ | ✅ | ✅ | |
| テーマ | ダークモード (light/dark/system) | ✅ | ✅ | ✅ | persistent |
| エラー | ApiException マッピング | ✅ | ✅ | ✅ | sealed hierarchy |
| 認証 | AuthInterceptor (401 auto refresh) | ✅ | ✅ | ✅ | mutex で多重防止 |
| 注文キャンセル | UI | ❌ | ❌ | ❌ | **ショーケース追加候補 #1** |

**ショーケース磨き所**: 注文キャンセル UI / 詳細のオプション金額反映サマリー / 検索の rate limit 429 recover

**user-api 未配線**: `GET /orders/current` / `GET /burgers/:id` の optionGroups contract / プロフィール関連エラー詳細

**テスト**: 29 ファイル (model/VM/repo/widget/service/router/contract)、Mock 完全整備。契約テスト + fixture-sync.yml で backend 変更の自動検知あり。

---

## 2. Webfront (Next.js) 棚卸し

### 2.1 一般ユーザー向け

| 機能 | ルート | 実装 | demo | 備考・欠損 |
|---|---|---|---|---|
| ホーム (Hero / 人気 / News) | `/` | ✅ | ✅ | ISR 60s |
| メニュー一覧 | `/menu` | ✅ | ✅ | カテゴリ分類 |
| メニュー詳細 | `/menu/[id]` | ✅ | ✅ | |
| お知らせ一覧 | `/news` | ✅ | ✅ | カテゴリ filter / page |
| お知らせ詳細 | `/news/[id]` | ✅ | ✅ | |
| ログイン/登録 | `/auth` | ✅ | ✅ | タブ切替 + next redirect |
| マイページ Top | `/mypage` | ✅ | ⚠️ | 進行中注文バナー (Web 注文が無いので表示困難) |
| プロフィール | `/mypage/profile` | ✅ | ⚠️ | user-api 連携済、実データ待ち |
| 注文履歴 | `/mypage/orders` | ✅ | ⚠️ | UI 完成、Flutter で作った注文なら表示可 |
| 注文詳細 | `/mypage/orders/[id]` | ✅ | ⚠️ | 同上 |
| **カート / 決済 (Web)** | — | ❌ | ❌ | **Web 注文フロー未実装 — 要検討** |

### 2.2 管理画面

| 機能 | ルート | 実装 | demo | 備考 |
|---|---|---|---|---|
| ログイン | `/admin/login` | ✅ | ✅ | HttpOnly Cookie |
| ダッシュボード | `/admin/dashboard` | ✅ | ✅ | SWR 10s polling, メンテナンスバナー |
| 注文一覧 / ステータス遷移 | `/admin/orders` | ✅ | ✅ | 状態マシン、新着検知 |
| バーガー管理 | `/admin/burgers` | ✅ | ✅ | 販売可否トグル、削除 |
| バーガーオプション紐付け | `/admin/burgers/[id]/options` | ✅ | ✅ | グループ選択 UI |
| オプション管理 | `/admin/options` | ✅ | ✅ | CRUD |
| ユーザー管理 | `/admin/users` | ✅ | ✅ | 有効/無効トグル |
| 受け取り枠設定 | `/admin/pickup-settings` | ✅ | ✅ | 間隔・定員・営業時間 |
| アプリ設定 | `/admin/app-config` | ✅ | ✅ | メンテモード、バージョン管理、楽観ロック |
| サイドバー + 新着バッジ | 全管理ページ | ✅ | ✅ | |
| 売上グラフ (時系列) | — | ❌ | ❌ | **ショーケース追加候補 #2** |
| 注文 CSV エクスポート | — | ❌ | ❌ | 磨き所 |
| バーガーカテゴリ CRUD | — | ❌ | ❌ | admin-api 未実装、DB は対応済 |
| 検索機能 (バーガー/ユーザー) | — | ❌ | ❌ | 現状はフィルタのみ |

**磨き所**: 公開サイトは「読むだけ」で UI カバレッジは広いが、Web でも 1 本注文できないとショーケース的に片手落ち感はある (→ 要議論)。i18n なし。

**user-api / admin-api 連携**: 管理画面はほぼ全 API 配線済 (BFF 経由)。公開サイトも user-api に実配線済。

**テスト**: Playwright E2E 12 spec (管理 8 + 公開 4) で広範カバー。Vitest UT 3 ファイル (薄め)。CI/CD pipeline 未整備。

---

## 3. user-api (TypeScript / Express) 棚卸し

全 25+ エンドポイントが実装済み。docker compose 起動 + seed data で happy path (登録→ログイン→バーガー取得→カート→注文→確認) 即通る。

| カテゴリ | エンドポイント | 実装 | demo | 備考 |
|---|---|---|---|---|
| 認証 | POST /auth/register / login / refresh / logout | ✅ | ✅ | bcrypt / access 15m / refresh 7d rotation + reuse detect |
| ユーザー | GET/PUT/DELETE /users/me (+ /password) | ✅ | ✅ | soft delete |
| バーガー | GET /burgers / :id / search / categories | ✅ | ✅ | filter + ページネーション + 全文検索 |
| カート | GET/POST/PUT/DELETE /cart (/+itemId) | ✅ | ✅ | option_hash upsert、tax 計算 |
| 注文 | POST /orders / preview、GET /orders / :id、PUT cancel | ✅ | ✅ | Idempotency-Key + FOR UPDATE lock |
| ピックアップ | GET /pickup-slots | ✅ | ✅ | 認証不要、枠容量 |
| 店舗情報 | GET /store | ✅ | ✅ | todayStatus 60s キャッシュ |
| お知らせ | GET /news / categories / :id | ✅ | ✅ | published_at 未来除外 |
| アプリ設定 | GET /app-config | ✅ | ✅ | no-store キャッシュ |

**磨き所**:
- ✅ 統一エラー形式 (code/message/details) + 日本語ユーザーメッセージ
- ⚠️ rate limit は login/register/refresh のみ (全体 rate limit 無し)
- ⚠️ OpenAPI spec description が薄い
- ❌ 監査ログ (API リクエスト全体のトレース) なし

**fixture 整合性**: Flutter `test/fixtures/api/*.json` と実装レスポンス完全一致。

**テスト**: jest UT 20+ (tokens / options / pickup_rules)。controller / tx / middleware の統合テストは手動 (curl + docker compose) のみ、CI 未自動化。

---

## 4. admin-api (Go / Gin) 棚卸し

全 21 エンドポイント実装済み。webfront 管理画面との 1:1 対応 95% 完成。

| カテゴリ | エンドポイント | 実装 | demo | 備考 |
|---|---|---|---|---|
| 認証 | POST /login | ✅ | ✅ | bcrypt + 8h JWT (refresh なし) |
| ダッシュボード | GET /dashboard | ✅ | ✅ | 本日受付 / 売上 / 人気 Top5 |
| バーガー | CRUD + availability | ✅ | ✅ | 注文参照時は `BURGER_REFERENCED_BY_ORDERS` |
| 注文 | GET list / :id、PUT status | ✅ | ✅ | 状態機 + cancel 時 slot 減算 |
| ユーザー | GET list / :id、PUT toggle | ✅ | ✅ | 無効化で refresh_sessions を revoke |
| 受け取り枠 | GET/PUT settings、GET slots | ✅ | ✅ | 定員・間隔・営業時間 |
| オプション | CRUD + availability + M:N bridge | ✅ | ✅ | burger ↔ option_group の紐付け UI 完 |
| アプリ設定 | GET/PUT /app-config | ✅ | ✅ | 楽観ロック (updatedAt) |

**磨き所**:
- ❌ ダッシュボードの時系列可視化 (売上グラフ / 日別推移)
- ❌ 注文の CSV エクスポート
- ❌ バーガーカテゴリ CRUD (DB は対応、endpoint 未)
- ❌ 一括操作 UI (複選チェックボックス)
- ⚠️ `limit` パラメータの上限ガード無し

**webfront 統合**: 全 endpoint が BFF (`/api/admin/**`) から Cookie 認証付きで叩かれている。完成度高い。

**テスト**: middleware (`auth_test.go`) + model (`order_status_test.go`) の UT のみ。handlers に unit テスト無し。E2E は webfront Playwright で代用。

---

## 5. Backend (DB + Docker + scripts) 棚卸し

| 要素 | 状態 | 備考 |
|---|---|---|
| **MySQL 8.0 コンテナ** | ✅ | docker-compose.yml で port 3307→3306 |
| **スキーマ (01_schema.sql)** | ✅ | 329 行、users / burgers / categories / option_groups / options / cart / orders 等 |
| **seed (02_seed_data.sql)** | ✅ | 219 行、11 INSERT (demo 投入可能) |
| **migrations 03〜08** | ✅ | news / pickup_slot / options / idempotency / app_config / refresh_sessions |
| **dev-up.sh / dev-reset.sh** | ✅ | `scripts/dev-up.sh` で backend 一発起動 |
| **dev-migrate.sh** | ✅ | migrate 投入 |
| **record-fixtures.sh** | ✅ | Flutter fixture 再生成 |
| **smoke.sh** | ✅ | 疎通確認 |
| **dev-login.sh** | ✅ | テストトークン取得 |

**全要素揃っている**。demo 時は `scripts/dev-up.sh` 1 回で backend + DB 立ち上がり、seed 投入済の状態で mobile / webfront 両方が叩ける。

---

## 6. 横断的な demo blocker & 磨き所 (優先度順)

### 🔴 高 (demo に明らかに影響する)
_該当なし_ — 現状でも全コンポーネント demo 可能。

### 🟠 中 (入れると ショーケース完成度が大きく上がる)

1. **Mobile: 注文キャンセル UI** — 受付中ステータスのみキャンセル button を注文状況画面に。user-api `PUT /orders/:id/cancel` は既にあるので配線のみ。
2. **Webfront 管理画面: ダッシュボード時系列グラフ** — 売上の日別推移 / カテゴリ別円グラフを 2 本追加。Recharts / Chart.js 等で。
3. **Mobile オプション詳細: optionGroups API 配線** — `GET /burgers/:id` レスポンスに optionGroups 配列を追加 → UI 側で「パティ ダブル +600」等の金額を正しく表示。
4. **Mobile: `GET /orders/current` API 配線** — ホームのオーダー中バナーが Api モードでも機能。

### 🟡 低 (完成度向上)

5. Webfront 管理画面: 注文 CSV エクスポート
6. Webfront 管理画面: バーガーカテゴリ CRUD (DB 対応済、admin-api に追加必要)
7. user-api: 全体 rate limit 拡張
8. user-api / admin-api: OpenAPI spec description 拡充
9. admin-api: handler の integration テスト (testcontainers)
10. Webfront: i18n (ja/en 切替)
11. Webfront 一般: Web でもカート / 決済できる軽量フロー (議論必要)

---

## 7. 推奨実装順 (次のステップ B 向け)

ショーケース体感インパクト × 工数で優先度付け:

| 順 | タスク | 対象 | 工数感 | 備考 |
|---|---|---|---|---|
| 1 | Mobile: 注文キャンセル UI 追加 | mobile のみ | S | API 既存、UI 追加のみ |
| 2 | Mobile: `GET /orders/current` 配線 | user-api + mobile | M | endpoint 追加 + Api repo + VM 配線 |
| 3 | Mobile: 詳細 optionGroups 配線確認 + UI 金額反映 | user-api + mobile | M | fixture + Api repo 確認、detail UI 磨き |
| 4 | Webfront 管理: ダッシュボード時系列グラフ | webfront のみ | M | Recharts 導入 + 既存データ加工 |
| 5 | Webfront 管理: 注文 CSV エクスポート | webfront のみ | S | クライアント生成で可 |
| 6 | Webfront 管理: バーガーカテゴリ CRUD | admin-api + webfront | M | admin-api endpoint 追加 + UI ページ 1 本 |
| 7 | user-api / admin-api: OpenAPI 補足 | docs のみ | S | 時間ある時に |

S = 半日以内、M = 1 日程度、L = 2〜3 日

---

## 8. 次アクション

このドキュメントを PR で merge した後、**ステップ B「未完機能実装」** に進みます。

上記 表 7 の「順」順で着手するか、user 判断で順序入替可能。
