# CLAUDE.md — Web フロントエンド (Next.js)

Next.js 16 (App Router) + React 19.2 + TypeScript + Tailwind 3。詳細は [`../README.md`](../README.md) §7 を参照。

- 本ディレクトリでは AI エージェント向け規約として **本 `CLAUDE.md` が優先**。`AGENTS.md` は Next.js 16 が `next dev` 実行時に自動生成・再追記するもので (`node_modules/next/dist/server/lib/generate-agent-files.js`)、Next.js ランタイム仕様の参照用。手で編集しても dev 起動で上書きされるため、コミットだけして放置する運用。

- Lint は Next.js 16 で `next lint` が廃止され、ESLint 9 **flat config** (`eslint.config.mjs`) + `eslint src` 直接実行。
- 認証は **サーバー側** (proxy.ts + BFF + HttpOnly Cookie) を正とする。詳細: [`../docs/webfront_route_guard.md`](../docs/webfront_route_guard.md)
  - `src/proxy.ts` が `/admin/**` と `/mypage/**` を Cookie 検証でガード (未ログインは `/admin/login?next=` / `/auth?next=` に戻す)
  - ブラウザから admin-api / user-api (認証必須) は直接呼ばず、**常に `/api/admin/**` / `/api/auth/**` / `/api/user/**` 経由** (BFF Route Handler が Cookie→Authorization に展開)
  - admin 用 JWT は `ADMIN_JWT_SECRET` (aud=`junc-admin-api` / role=`admin` 強制)、ユーザー用は `USER_JWT_SECRET` (= user-api の `JWT_SECRET` と同一値、aud=`junc-user-api`)。両者完全分離
  - ユーザー Cookie は access (Max-Age=15m) + refresh (Max-Age=30d) の 2 本。期限切れは BFF で自動 refresh される (`src/lib/server/refreshMutex.ts` で並走を 1 本に coalesce + user-api 側 90s grace の多層)
  - 公開 API (`burgers` / `news` / `store` / `app-config` など認証不要) のみブラウザから `NEXT_PUBLIC_USER_API_URL` で直接叩く
- `AdminMaintenanceBanner` が全管理ページ上部でメンテナンス状態を 30 秒ポーリング表示 (OFF 戻し忘れ防止)。`/admin/login` と `/admin/app-config` 自身では非表示。アプリ設定のルールは [`../docs/app_config_rules.md`](../docs/app_config_rules.md)
- `(admin)` 配下は `NewOrdersProvider` で包まれ、一覧系ページは [`useAdminPolling`](src/hooks/useAdminPolling.ts) (SWR 薄ラッパ、既定 10 秒、`NEXT_PUBLIC_ADMIN_POLL_INTERVAL_MS` で上書き可) で定期取得する。新着検知・Sidebar バッジ・タブタイトル `(N)` 表示は `NewOrdersContext` が担う。定型は [`.claude/skills/admin-page/SKILL.md`](../.claude/skills/admin-page/SKILL.md) 参照
- `react-hooks/set-state-in-effect` と `react-hooks/purity` は admin 配下 (`src/app/(admin)/**`, `src/components/admin/**`, `src/hooks/useAdminAuth.ts`) では **error**。全体 (ユーザー `/auth` 側) は `set-state-in-effect` のみ warn (認証仕様未決のため)

## ルートグループ

```
src/app/
├── (public)/   # 公開サイト — Header / Footer あり / 基本 RSC
│   ├── page.tsx                トップ
│   ├── menu/page.tsx           メニュー一覧
│   ├── menu/[id]/page.tsx      メニュー詳細
│   └── auth/page.tsx           ログイン / 新規登録
└── (admin)/    # 管理画面 — AdminSidebar / 全て Client Component ("use client")
    └── admin/
        ├── login/              管理者ログイン
        ├── dashboard/
        ├── orders/
        ├── burgers/
        └── users/
```

- `(public)` 配下はデフォルト RSC。フェッチはサーバー側で `burgerApi.*` を直接 await。`export const revalidate = 60` などで ISR 制御
- `(admin)` 配下はインタラクション中心なので全ページ Client Component。認証は `src/hooks/useAdminAuth.ts`

## API クライアントと環境変数

- クライアント: `src/lib/api.ts` (`burgerApi` / `adminBurgerApi` など)
- 型: `src/lib/types.ts`
- `.env.local` に以下を設定:

```
NEXT_PUBLIC_USER_API_URL=http://localhost:3100/api/v1
NEXT_PUBLIC_ADMIN_API_URL=http://localhost:8081/api/v1/admin
```

## バーガー画像

- ローカル画像は `public/burgers/{id}.jpg` (id: 1〜20)
- 解決は `src/lib/utils.ts` の `resolveBurgerImage(id, fallback)` を使う。ID が 1〜20 にあればローカル画像、それ以外は API 由来 `imageUrl` にフォールバック
- 新しい外部ドメインから画像を読み込みたい場合は `next.config.ts` の `images.remotePatterns` を追加する必要あり

## カラートークン

カラーは Tailwind トークン (`tailwind.config.ts`) と CSS 変数 (`src/app/globals.css`) の 2 箇所で定義されている。**値を変える時は必ず両方を同じ値で更新する**。ハードコードされた `#` 値ではなく `primary` / `secondary` / `accent` / `primary-dark` / `primary-light` / `background` を使うこと。

## 常用コマンド

```bash
npm install
npm run dev          # http://localhost:3002
npm run build
npm run start
npx tsc --noEmit     # 型チェックのみ
npm run lint         # eslint src (Next.js 16 で next lint は廃止)
npm test             # Vitest (ユニット)
npm run e2e          # Playwright (バックエンド起動済み前提)
```

`autoprefixer` は PostCSS 経由で必須依存。削除しないこと。

## テスト

### ユニットテスト (Vitest)

- 対象: `src/lib/{api,order_status,utils}.ts` 等の純粋ロジック
- 配置: `src/**/__tests__/*.test.ts(x)`
- 設定: `vitest.config.ts` + `src/test/setup.ts` (jsdom, @testing-library)
- 実行: `npm test` (watch なら `npm run test:watch`)
- フレームワーク選定理由: Next.js 公式推奨、Vite ベースで高速、Jest 互換 API

### E2E テスト (Playwright)

- 対象: 管理画面 CRUD、公開サイト、注文ステータス遷移など
- 配置: `tests/e2e/{admin,public}/*.spec.ts` + `tests/e2e/helpers/`
- 設定: `playwright.config.ts` (baseURL=3002, trace=on-failure)
- 実行:
  ```bash
  # 1) バックエンド起動
  cd .. && ./scripts/dev-up.sh && cd junc_hamburger_club_webfront
  # 2) Next.js を別ターミナルで (npm run dev か build + start)
  npm run dev
  # 3) E2E
  npm run e2e
  ```
- 要素特定は **getByRole 優先**、動的 ID は `data-testid` を最小限追加
- シークレットは env: `E2E_ADMIN_EMAIL` / `E2E_ADMIN_PASSWORD_PLAIN`
- 既存命名: `order-card-${id}`, `status-btn-${status}`, `option-availability-${id}`, `toggle-availability-${id}`
- 詳細: [`.claude/skills/playwright-e2e-flow/SKILL.md`](../.claude/skills/playwright-e2e-flow/SKILL.md)
