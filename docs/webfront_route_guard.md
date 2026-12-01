# webfront Route Guard メモ (proxy.ts による管理画面保護)

本ファイルは **次タスク** で `junc_hamburger_club_webfront` の管理画面 `/admin/**` を **サーバー側で保護** する実装に着手する際の設計メモ。現状は Client Component + `localStorage` ベースの `useAdminAuth` だけで保護しており、サーバー側ガードはない。

## ゴール

- 未ログインまたは期限切れトークンで `/admin/**` にアクセスしたら **サーバーで** `/admin/login` にリダイレクト
- ログイン済みで `/admin/login` を開いたら `/admin/dashboard` にリダイレクト
- 既存の Client Component 側 `useAdminAuth` はそのまま残す (多重防御: サーバーで弾いた後に Client でも検証)
- Flutter / user-api 側の認証仕様 (JWT HS256 / `JWT_SECRET` 32+ 文字 / 24h) には触らない

## Next.js 16 での前提変更: middleware.ts → proxy.ts

Next.js 16 で `middleware.ts` は **`proxy.ts` にリネーム**された。機能は従来と同等だが、**Node.js ランタイム専用** (Edge ランタイムは非推奨)。

- 位置: `src/proxy.ts` (App Router の場合。`src/` 配下。pages ルートでは `proxy.ts` をルート直下に置く)
- runtime: Node.js のみ (Node.js 16 で Edge は deprecated、`experimental.nodeMiddleware` は不要になり、Node が既定)
- 公式ガイド:
  - Upgrade guide: https://nextjs.org/docs/app/guides/upgrading/version-16
  - Proxy API: https://nextjs.org/docs/app/api-reference/file-conventions/proxy
  - matcher: https://nextjs.org/docs/app/api-reference/file-conventions/proxy#matcher

## スケルトン (実装は次タスクで)

```ts
// src/proxy.ts
import { NextResponse, type NextRequest } from 'next/server'
import { jwtVerify } from 'jose'

const ADMIN_LOGIN = '/admin/login'
const ADMIN_HOME = '/admin/dashboard'

export async function proxy(req: NextRequest) {
  const { pathname } = req.nextUrl
  // HttpOnly Cookie から取得 (localStorage ではサーバーから読めないため、ログインハンドラで Set-Cookie する設計に変える)
  const token = req.cookies.get('admin_access_token')?.value
  const verified = token ? await verify(token).catch(() => null) : null

  // 未ログインで /admin/** にアクセス → /admin/login にリダイレクト (元 URL を next で保持)
  if (!verified && pathname.startsWith('/admin') && pathname !== ADMIN_LOGIN) {
    const url = req.nextUrl.clone()
    url.pathname = ADMIN_LOGIN
    url.searchParams.set('next', pathname)
    return NextResponse.redirect(url)
  }

  // ログイン済みで /admin/login → /admin/dashboard
  if (verified && pathname === ADMIN_LOGIN) {
    const url = req.nextUrl.clone()
    url.pathname = ADMIN_HOME
    return NextResponse.redirect(url)
  }

  return NextResponse.next()
}

async function verify(token: string) {
  const secret = new TextEncoder().encode(process.env.ADMIN_JWT_SECRET!)
  return (await jwtVerify(token, secret)).payload
}

export const config = {
  // /admin 以下と /admin/login のみに適用。静的アセット・API Route・_next は除外
  matcher: ['/admin/:path*'],
}
```

## 詰めるべき論点 (次タスク着手時に判断)

### 1. トークンをどこに置くか

現状は `localStorage['admin_access_token']`。proxy.ts からは読めないため **Cookie に移す必要がある**:

| 選択肢 | 長所 | 短所 |
|---|---|---|
| **HttpOnly + Secure + SameSite=Lax Cookie** (推奨) | XSS で盗まれない、proxy.ts から読める | ログイン成功時に admin-api がサーバー経由で `Set-Cookie` できる必要あり。Next.js API Route (`/api/admin/login`) を一枚挟んで中継する構成になる |
| Cookie (非 HttpOnly) | 既存 `fetch` に `credentials: 'include'` を追加するだけ | XSS 耐性が落ちる。意味がない |
| localStorage 併用 | 変更なし | proxy.ts で検証できない (サーバーから読めない) → ガード不成立 |

**推奨**: HttpOnly Cookie 化。`src/lib/api.ts` の `adminFetch` を Next.js の API Route 経由に変える。既存 `useAdminAuth` はクライアント側で `/api/admin/me` 等を叩いてユーザー情報だけ取る形に縮小。

### 2. JWT 検証を proxy.ts でやるか / API に問い合わせるか

- **proxy.ts で `jose` 検証** (推奨): `ADMIN_JWT_SECRET` を Next.js サーバーに渡せば HS256 を自己完結で検証できる。admin-api と同じ秘密鍵を共有する必要あり (環境変数で `JWT_SECRET` を揃える)
- **API 問い合わせ**: ミドルウェアごとに `/api/v1/admin/me` を叩く。レイテンシ増、admin-api への負荷。ただし失効の即時反映は強い

→ 現状 admin-api の `JWT_SECRET` と webfront 側 `ADMIN_JWT_SECRET` を同一値で `.env.local` に設定する前提で proxy.ts 検証。失効即時性は 24h 有効期限と next タスクの refresh 実装次第。

### 3. matcher の設計

- `['/admin/:path*']` だと `/admin/login` にも入る。login ページでは未ログインを許容し、ログイン済みなら dashboard にリダイレクトするロジックを proxy 内で分岐 (上記スケルトン参照)
- 静的アセット (`/_next`, `/favicon.ico` 等) は matcher の **negative lookahead** で除外するパターンも検討可
- 公式サンプル: https://nextjs.org/docs/app/api-reference/file-conventions/proxy#matcher

### 4. Cookie の読み方

- proxy.ts: `req.cookies.get('admin_access_token')?.value` (NextRequest API)
- Server Component (RSC): `import { cookies } from 'next/headers'`; Next.js 16 で **async 化**されているので `const c = await cookies()` と書く
- 公式: https://nextjs.org/docs/app/api-reference/functions/cookies

### 5. CSRF 対策

Cookie ベースにすると `fetch` が自動付与されるため、admin-api 側で CSRF トークンを要求するか `SameSite=Strict` にして最低限防ぐ。admin-api は現状 CSRF ヘッダを要求していないので、SameSite=Strict + Origin ヘッダ検証のどちらかを追加する必要あり (次タスクの範囲)。

### 6. ログインフロー

`src/app/(public)/auth/page.tsx` は変更不要 (ユーザー向け)。管理画面ログインは `src/app/(admin)/admin/login/page.tsx` を **Server Action** または Next.js API Route (`src/app/api/admin/login/route.ts`) に書き換えて、admin-api に POST → 成功時に `Set-Cookie` を返す。

### 7. ログアウト

`/api/admin/logout` API Route を用意し、`Set-Cookie: admin_access_token=; Max-Age=0` を返す。admin-api の `POST /admin/logout` にも呼び出し (サーバー側の refresh token family 失効)。

## 既存コードで変更が必要な箇所 (次タスクで触る)

- `src/lib/api.ts` — admin 用 fetch を Cookie ベース (`credentials: 'include'`) に。Authorization ヘッダ注入は廃止
- `src/hooks/useAdminAuth.ts` — localStorage 参照をやめ、Server Component から渡される `user` を初期値に
- `src/app/(admin)/admin/login/page.tsx` — Server Action 化 (fetch → `/api/admin/login`)
- `src/app/(admin)/admin/**/page.tsx` — すべて Client Component を維持しつつ、ページトップで RSC ラッパを噛ませて Server 側で user を解決
- `src/app/api/admin/login/route.ts` (新規)
- `src/app/api/admin/logout/route.ts` (新規)
- `src/proxy.ts` (新規)
- `.env.local.example` — `ADMIN_JWT_SECRET` を追加

## 既存 E2E (Playwright) への影響

`tests/e2e/admin/*.spec.ts` は `localStorage.setItem` で token を直接埋める global-setup を使っている (おそらく)。Cookie ベースに変えたら:

- global-setup を **API Route 経由のログイン + Playwright の `context.storageState`** 保存に書き換え
- 既存の 7 本は書き換え必須

## 参考: Next.js 16 公式ドキュメント

| トピック | URL |
|---|---|
| Upgrade to 16 | https://nextjs.org/docs/app/guides/upgrading/version-16 |
| Proxy (旧 middleware) | https://nextjs.org/docs/app/api-reference/file-conventions/proxy |
| Proxy matcher | https://nextjs.org/docs/app/api-reference/file-conventions/proxy#matcher |
| cookies() | https://nextjs.org/docs/app/api-reference/functions/cookies |
| Authentication guide | https://nextjs.org/docs/app/guides/authentication |
| Route Handlers (API Route) | https://nextjs.org/docs/app/api-reference/file-conventions/route |

## スコープ外 (さらに先)

- NextAuth / Auth.js 導入 (現状の admin-api JWT と二重管理になるので当面見送り)
- Session Table で refresh token family を admin-api 側で管理 → webfront が意識せず `/api/admin/me` で毎回取得する方式
- CSRF double-submit cookie
