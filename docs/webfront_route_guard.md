# webfront 管理画面サーバー側ガード (実装済み)

> 本ファイルは `feature/admin_api_token_separation` (Step 1) と
> `feature/admin_auth_server_side_guard` (Step 2–4) で実装された内容の
> リファレンスドキュメント。構成全体の把握と、今後の拡張 (リフレッシュ等) を
> 検討する際の起点として使う。

## 全体構成

```
                ┌───────────────┐
Browser  ─────▶ │  Next.js 16   │ ── proxy.ts: /admin/** を Cookie 検証でガード
                │ (localhost:   │    → 未ログインは /admin/login?next=... にリダイレクト
                │   3002)       │
                │               │
                │  Route        │ /api/admin/login   : POST → admin-api/login → Set-Cookie
                │  Handlers     │ /api/admin/logout  : POST → Set-Cookie Max-Age=0
                │  (BFF)        │ /api/admin/me      : Cookie 検証して {email,role}
                │               │ /api/admin/[...]   : Cookie→Authorization に変換して透過
                └───────┬───────┘
                        │ Authorization: Bearer <JWT>  (サーバー間、Cookie はブラウザのみ)
                        ▼
                ┌───────────────┐
                │  admin-api    │ middleware.AdminAuth
                │ (localhost:   │  - WithValidMethods([HS256])
                │   8081)       │  - WithAudience("junc-admin-api")
                │               │  - WithIssuer("junc-admin-api")
                │               │  - claims.Role == "admin"
                └───────────────┘
```

管理者 JWT の秘密鍵 (`ADMIN_JWT_SECRET`) は admin-api と Next.js サーバー両方が
同一値を持ち、**user-api の `JWT_SECRET` とは別物**。この分離によって user-api
で発行された一般ユーザー access token では admin API が決して通らない。

## コンポーネント詳細

### 1. admin-api の aud/iss/role (Step 1 で実装)

| 項目 | 値 / 実装 |
|---|---|
| secret | `ADMIN_JWT_SECRET` 環境変数、32 文字以上、`secret` / `change_me` プレースホルダは拒否 |
| alg | `HS256` 固定 (`jwt.WithValidMethods`) — alg:none / RS256 混同攻撃を遮断 |
| aud | `junc-admin-api` (`jwt.WithAudience`) |
| iss | `junc-admin-api` (`jwt.WithIssuer`) |
| role | `admin` を claim に埋め、`middleware.AdminAuth` で追加チェック |
| TTL | 8 時間 (1 シフト相当。refresh はスコープ外) |
| テスト | `middleware/auth_test.go` 8 ケース |

user-api 側も `signAccessToken` / `verifyAccessToken` で `aud:junc-user-api`
/ `iss:junc-user-api` / `algorithms:["HS256"]` を強制 (多層防御)。Flutter は
現状 mock 駆動で影響なし。

### 2. HttpOnly Cookie

| 属性 | 値 |
|---|---|
| 名前 | `junc_admin_session` |
| 値 | admin-api が発行した JWT (そのまま) |
| HttpOnly | 常時 |
| SameSite | `Strict` — トップレベル遷移も含め cross-site から Cookie を送らない |
| Path | `/` — `/admin/**` と `/api/admin/**` 両方で有効 |
| Secure | `process.env.NODE_ENV === 'production'` のとき (dev の http://localhost でも動くようにする) |
| Max-Age | 8 時間 (admin-api JWT の TTL と一致) |

`localStorage` は使わない。XSS が起きても JWT は盗まれない。

### 3. BFF Route Handler (`src/app/api/admin/`)

#### `POST /api/admin/login`
- body: `{email, password}` を admin-api `/login` に転送
- 成功時: `Set-Cookie: junc_admin_session=<jwt>; ...` + body は `{user}` のみ (トークンはブラウザから見えない)
- 失敗時: admin-api のエラーレスポンスをそのまま透過 (`ApiError` が機能し続ける)

#### `POST /api/admin/logout`
- Cookie を `Max-Age=0` で消す
- admin-api にはログアウトエンドポイントが無いため backend 側では何もしない
- トークン有効期限中はサーバー側で無効化できないトレードオフを 8h TTL で許容

#### `GET /api/admin/me`
- Cookie を読み、`jose.jwtVerify` で aud/iss/HS256 を検証
- `role: admin` を確認
- クライアントはこれを唯一の認証ソースにする (`useAdminAuth`)

#### `GET/POST/PUT/DELETE /api/admin/[...path]`
- Cookie を Authorization ヘッダに展開して admin-api へ透過転送
- パス許可リスト (admin-api のルート 1 段目): `dashboard`, `burgers`, `orders`, `users`, `option-groups`, `options`, `pickup-settings`, `pickup-slots`, `app-config`
  - 新規ルートを admin-api に足したら `src/lib/server/adminSession.ts` の `ADMIN_PATH_PREFIXES` にも追加する
- 転送先: `ADMIN_API_INTERNAL_URL` (サーバー側 env、`NEXT_PUBLIC_` は使わない)

### 4. CSRF 対策 (多層)

1. `SameSite=Strict` — cross-site からの Cookie 自動送信を遮断
2. `Origin` ヘッダー検証 — 書き込み系 (POST/PUT/DELETE) で `process.env.APP_ORIGIN` と完全一致でなければ `403 CSRF_ORIGIN_INVALID`
3. GET (読み取り) では Origin は検証しない (副作用なし)

### 5. proxy.ts (ルートガード)

- `src/proxy.ts` (Next.js 16 で `middleware.ts` → `proxy.ts` にリネーム)
- matcher: `/admin/:path*` のみ (静的アセット・`/api/**` には触れない)
- Cookie を読み `jose.jwtVerify` で aud/iss/HS256/role を確認
- 未ログイン: `/admin/login?next=<元のパス>` にリダイレクト
- ログイン済み `/admin/login` → `/admin/dashboard` (または `next`) に戻す
- `next` の安全化: `/admin/` で始まる相対パスのみ許可 (`//` prefix / 外部 URL / 改行混入を拒否)。オープンリダイレクト防止

### 6. クライアント側

- `src/lib/api.ts`: admin 系関数は `/api/admin/*` 相対パスに。`token` 引数を全て削除。401 の `TOKEN_*` 系を受けたら `window.location.href = '/admin/login?next=...'` に遷移
- `src/hooks/useAdminAuth.ts`: `/api/admin/me` のレスポンスを唯一の UI ソース。localStorage 参照なし
- 各管理ページ: proxy.ts 側が未ログインを弾くので、ページコンポーネント側での `router.replace('/admin/login')` チェックは削除
- `src/app/(admin)/admin/orders/page.tsx`: `isOverdue` の `Date.now()` を state + `setInterval(30s)` に移行し、`react-hooks/purity` を error に戻した
- `AdminSidebar`: ログアウトボタンは `/api/admin/logout` を叩いて Cookie 削除 → `window.location.assign('/admin/login')` (hard navigation で Cookie 反映を確実にする)

### 7. ESLint

`eslint.config.mjs` で管理画面配下のみ `react-hooks/set-state-in-effect` と
`react-hooks/purity` を error に戻した (overrides で `src/app/(admin)/**`,
`src/components/admin/**`, `src/hooks/useAdminAuth.ts` を対象)。`/auth` 側の
`useAuth` は認証仕様未確定のため warn のまま。

## 環境変数

| 名前 | スコープ | 用途 |
|---|---|---|
| `JWT_SECRET` | user-api | 一般ユーザー JWT。32 文字以上 |
| `ADMIN_JWT_SECRET` | admin-api + Next.js (BFF + proxy.ts) | 管理者 JWT。user-api の `JWT_SECRET` と**別値** |
| `ADMIN_API_INTERNAL_URL` | Next.js サーバー側のみ | BFF → admin-api の転送先。`NEXT_PUBLIC_` は使わない |
| `APP_ORIGIN` | Next.js サーバー側のみ | CSRF 検証用。書き込み系の `Origin` ヘッダと厳密一致 |

`NEXT_PUBLIC_ADMIN_API_URL` は廃止 (ブラウザから admin-api を直接呼ばない)。

## 検証項目チェックリスト

- [x] 一般ユーザー access token で `GET /api/v1/admin/dashboard` → 401 `TOKEN_INVALID`
- [x] 未ログインで webfront `/admin/**` → `/admin/login?next=...`
- [x] ログイン後 `next` のパスに復帰
- [x] 外部 URL / プロトコル相対の `next` は無視され `/admin/dashboard` にフォールバック
- [x] Cookie 削除 / ログアウトで管理画面にアクセスするとログイン画面に戻る
- [x] `.next/static/` に `ADMIN_JWT_SECRET` の名称も値も含まれない
- [x] 書き込み系で `Origin` が `APP_ORIGIN` と一致しないと `403 CSRF_ORIGIN_INVALID`
- [x] Playwright 12/12 pass (既存 7 + 新規 route-guard 5)

## 今後の拡張 / セキュリティ TODO (本 PR ではスコープ外)

- **Refresh token / 強整合ログアウト**: admin-api には現在 logout エンドポイントも refresh_sessions テーブルも無い。Cookie 削除 + 8h TTL で割り切っているが、XSS で Cookie が奪われた場合 attacker は最大 8h 使い続けられる。必要になったら user-api の `refresh_rotation.ts` を参考に、admin-api にブラックリストまたは短命 access + refresh を導入する
- **admin ログインの rate limit**: BFF 化で外部からの試行は `/api/admin/login` に 1 本化された。credential stuffing 対策として IP + email ベースの slow-down を BFF に入れるか、admin-api 側にログイン専用 rate limit middleware を追加する (user-api の `rate_limit.middleware.ts` を移植)
- **`__Host-` Cookie prefix**: 本番の admin ドメインが決まったら Cookie 名を `__Host-junc_admin_session` にしてサブドメインからの上書き攻撃 (session fixation の亜種) を仕様レベルで防ぐ。開発は `Secure` が無い HTTP なので `__Host-` 要件を満たさず使えないため、env 切り替えになる
- **TTL 短縮**: 現状 8h。ログアウトで即時失効できないトレードオフの被害時間を減らすため、まずは 2–4h への短縮を検討。`adminSession.ts` の `SESSION_MAX_AGE_SEC` と admin-api の `adminTokenTTL` を**両方**同時に変える (片方だけだと Cookie と JWT の寿命がズレる)
- **BFF catch-all の body サイズ上限**: 現状 `req.text()` で全読みしており、DoS の潜在リスクがある。認証突破後の内部リスクだが、1〜2MB の `Content-Length` ガードを入れる余地あり
- **複数管理者対応**: 現状は env ベース 1 名 (`ADMIN_EMAIL` + `ADMIN_PASSWORD_HASH`)。DB テーブル化 + role 追加 (`admin` / `operator` 等) が次段
- **公開サイト `/auth` の HttpOnly Cookie 化**: 本 PR はユーザー側ログインに触れない (方針未決)。将来仕様が固まったら同じ構成を転用可能
- **admin 配下への CSP ヘッダ**: `next.config.ts` の `headers()` で admin ルートに strict CSP (`default-src 'self'`) を付けると XSS 発生時の影響を限定できる

## 参考: Next.js 16 公式

- [proxy.ts (file convention)](https://nextjs.org/docs/app/api-reference/file-conventions/proxy)
- [`cookies()` (async)](https://nextjs.org/docs/app/api-reference/functions/cookies)
- [Authentication guide](https://nextjs.org/docs/app/guides/authentication)
- [Route Handlers](https://nextjs.org/docs/app/api-reference/file-conventions/route)
