---
name: admin-page
description: Next.js 管理画面 (junc_hamburger_club_webfront/src/app/(admin)/admin/) に一覧・詳細・編集ページを追加するとき、useAdminAuth + AdminSidebar + src/lib/api.ts の既存パターンと Tailwind のデザイントークンに揃える。「管理画面にページ追加」「admin に一覧を」「Next.js の admin ページ」などの依頼で使用する。
---

# Next.js 管理画面ページ追加の手順

管理画面は `src/app/(admin)/admin/<topic>/page.tsx` の形式で配置される。全ページ `'use client'` で、認証・API 呼び出し・レイアウトに定型パターンがある。

前提: Next.js 16 (`middleware.ts` ではなく **`proxy.ts`**、`next lint` 廃止で `eslint src` 直接実行、React 19.2)。詳細は [`junc_hamburger_club_webfront/CLAUDE.md`](../../../junc_hamburger_club_webfront/CLAUDE.md)、管理画面のサーバー側ガード設計は [`docs/webfront_route_guard.md`](../../../docs/webfront_route_guard.md) 参照。

## 既存ルート

```
src/app/(admin)/admin/
├── login/              管理者ログイン (唯一認証不要)
├── dashboard/          ダッシュボード
├── orders/             注文管理 (status フィルタ + ステータス更新)
├── burgers/            バーガー CRUD
└── users/              ユーザー有効/無効切替
```

新規追加は `src/app/(admin)/admin/<topic>/page.tsx` を作る。

## 共通規約

| 項目 | ルール |
|---|---|
| ファイル先頭 | `'use client'` (admin 配下は全て Client Component) |
| 認証 | [`useAdminAuth()`](../../../junc_hamburger_club_webfront/src/hooks/useAdminAuth.ts) から `isLoading` / `isAuthenticated` / `user` を取得。**ページ側で `router.replace('/admin/login')` を書く必要は無い** — proxy.ts が未ログインを `/admin/login?next=...` に自動リダイレクトする |
| API 呼び出し | [`src/lib/api.ts`](../../../junc_hamburger_club_webfront/src/lib/api.ts) の `adminXxxApi.*` を直接呼ぶ。**`token` 引数は不要** (BFF 経由で HttpOnly Cookie が自動付与される)。401 は `adminRequest` が自動で `/admin/login` にリダイレクト |
| 新規 API 追加 | admin-api 側のルート prefix を [`src/lib/server/adminSession.ts`](../../../junc_hamburger_club_webfront/src/lib/server/adminSession.ts) の `ADMIN_PATH_PREFIXES` にも追加する (catch-all BFF の許可リスト) |
| 型 | [`src/lib/types.ts`](../../../junc_hamburger_club_webfront/src/lib/types.ts) に追加。**ID は必ず string** |
| レイアウト | `<div className="flex min-h-screen"><AdminSidebar /><main className="flex-1 min-w-0 p-8">...</main></div>` (`min-w-0` は内部 `overflow-x-auto` を有効化するため必須) |
| カラー | Tailwind トークン (`primary` / `primary-dark` / `primary-light` 等)。hex ハードコード禁止 |
| ユーティリティ | `clsx` で条件付き className。`formatPrice()` / `formatDate()` は `src/lib/utils.ts` |
| 削除・破壊的操作 | `confirm('<msg>')` でブラウザ確認ダイアログ → 成功後に一覧を再フェッチ |
| useEffect fetch パターン | `react-hooks/set-state-in-effect` (admin 配下は error) を踏まないよう、**初回フェッチは async IIFE を使う** (後述のテンプレート参照) |

## 作業順序

### 1. API クライアント追加

[`src/lib/api.ts`](../../../junc_hamburger_club_webfront/src/lib/api.ts) の `// ── Admin API ──` 以降に `adminXxxApi` オブジェクトを追加。認証必須なので全メソッドで `token` を受け取る。

[`templates/api-client-section.ts`](templates/api-client-section.ts) を参考に追加。

### 2. 型定義

[`src/lib/types.ts`](../../../junc_hamburger_club_webfront/src/lib/types.ts) に interface を追加。ID は string。既存の `Order` を拡張するなら `extends Order` + 追加フィールド。

### 3. サイドバーにナビゲーション追加 (トップレベル項目の場合)

[`src/components/admin/AdminSidebar.tsx`](../../../junc_hamburger_club_webfront/src/components/admin/AdminSidebar.tsx) の `NAV` 定数に追加:

```tsx
const NAV = [
  { href: '/admin/dashboard', label: 'ダッシュボード', icon: '📊' },
  // ...
  { href: '/admin/reviews', label: 'レビュー管理', icon: '⭐' },
]
```

既存ページ配下の詳細/編集ページ (`/admin/reviews/[id]` 等) なら NAV 変更不要。

### 4. ページを作成

`src/app/(admin)/admin/<topic>/page.tsx` を作成。[`templates/list-page.tsx`](templates/list-page.tsx) が一覧ページの典型。

**認証の定型** — proxy.ts が未ログインを `/admin/login?next=...` に弾くため、
ページ側で redirect ロジックは**書かない**。useAdminAuth は UI 状態 (user 表示、
ログアウトボタン) のためだけに使う:

```tsx
const { isLoading } = useAdminAuth()

if (isLoading) return <div className="min-h-screen flex items-center justify-center">読み込み中...</div>
```

**データ取得の定型** — 一覧・詳細画面で定期取得が要るなら
[`useAdminPolling`](../../../junc_hamburger_club_webfront/src/hooks/useAdminPolling.ts)
を使う。SWR の薄ラッパで、以下を一体で面倒見てくれる:

- 既定 10 秒ごとのポーリング (`NEXT_PUBLIC_ADMIN_POLL_INTERVAL_MS` で上書き可、E2E は 2 秒)
- タブ非表示では自動停止、表示に戻ると即座に 1 回取得 (SWR の `refreshWhenHidden:false` + `revalidateOnFocus:true`)
- 操作中の一時停止 (`pausedByCaller` オプション)
- 401 TOKEN_* で以降のポーリング停止 (`adminRequest` 側の `/admin/login` 誘導と連動)
- エラー時のバックオフ再試行 + `data` を保持したまま小さな ⚠️ を見せる運用

```tsx
import { useAdminPolling } from '@/hooks/useAdminPolling'

const [isMutating, setIsMutating] = useState(false)
const [status, setStatus] = useState<string>('')   // filter 例

// key に filter を含めれば、変更で自動的に新しいキーに切り替わる
const { data, error, isLoading, lastUpdatedAt, mutate } = useAdminPolling<ReviewList>(
  ['/admin-reviews', status],
  () => adminReviewApi.list({ status: status || undefined }),
  { pausedByCaller: isMutating },
)

async function toggle(id: string) {
  setIsMutating(true)
  try {
    await adminReviewApi.toggle(id)
    await mutate()   // 即時再取得で楽観的更新なしのシンプル化
  } finally {
    setIsMutating(false)
  }
}
```

**定期取得を使わない場合** (設定画面など、保存時だけ更新で十分) は従来の
async IIFE パターンで OK:

```tsx
useEffect(() => {
  let cancelled = false
  void (async () => {
    try {
      const result = await adminReviewApi.list()
      if (!cancelled) setItems(result.items)
    } catch (err) { console.error(err) }
  })()
  return () => { cancelled = true }
}, [])
```

**新着検知が要るとき** (`/admin/orders` の例): `useSetNewOrderCount`
([`NewOrdersContext`](../../../junc_hamburger_club_webfront/src/components/admin/NewOrdersContext.tsx)) で Sidebar バッジ + タブタイトルに通知。前回取得時の ID
集合を `useRef<Set<string>>` で保持し、新規 ID を `newIds` state に追加して
強調表示 (30 秒で自動解除)。

### 5. 動作確認

```bash
# バックエンド起動
cd junc_hamburger_club_backend && docker compose up -d --build

# Next.js 起動
cd junc_hamburger_club_webfront && npm run dev
# → http://localhost:3002/admin/login で管理者ログイン後、/admin/<topic> を確認

# 型チェック
npx tsc --noEmit
```

## UI パーツの定型

### テーブル (一覧表示)

```tsx
<div className="card overflow-hidden">
  <table className="w-full text-sm">
    <thead className="bg-gray-50 text-gray-500 text-xs uppercase">
      <tr>
        <th className="text-left px-4 py-3">名前</th>
        <th className="text-right px-4 py-3">価格</th>
        <th className="text-center px-4 py-3">操作</th>
      </tr>
    </thead>
    <tbody>
      {items.map(it => (
        <tr key={it.id} className="border-t">...</tr>
      ))}
    </tbody>
  </table>
</div>
```

### ステータスバッジ

```tsx
<span className="badge bg-primary-light text-primary">人気</span>
```

### アクションボタン

```tsx
<button
  onClick={() => toggleAvailability(it.id)}
  className="text-primary hover:underline"
>
  切り替え
</button>
```

## エラーハンドリング (PR #65 以降)

`src/lib/api.ts` の `request<T>` は失敗時に **`ApiError { code, message, details, httpStatus }`** を throw する (旧 `Error(json.error)` 文字列は廃止)。

```tsx
import { ApiError } from '@/lib/api'

try {
  await adminXxxApi.doSomething(token, ...)
  await fetchItems()
} catch (err) {
  if (err instanceof ApiError) {
    switch (err.code) {
      case 'TOKEN_EXPIRED':
      case 'TOKEN_INVALID':
      case 'TOKEN_MISSING':
      case 'USER_DEACTIVATED':
        // 管理者トークンが切れた・無効化 → ログインへ
        router.replace('/admin/login')
        return
      case 'VALIDATION_FAILED':
        setFieldErrors(err.details?.issues ?? [])
        return
      case 'ORDER_INVALID_STATUS_TRANSITION':
        alert(`${err.message}\n現: ${err.details?.current} / 可能: ${(err.details?.allowed as string[])?.join(', ')}`)
        return
      case 'BURGER_REFERENCED_BY_ORDERS':
        alert(err.message)  // 「販売停止にしてください」
        return
    }
    // 未分類のエラー: message をそのまま UI に出せる (日本語で揃っている)
    alert(err.message)
  } else {
    console.error(err)
    alert('通信エラーが発生しました')
  }
}
```

### authApi (公開サイト) と adminAuthApi (admin) のトークン名が違う

PR #66 で `authApi` (公開サイトのユーザー用) は `accessToken` / `refreshToken` を返すが、**`adminAuthApi` (管理画面) は従来通り `{ token, user }` を返す**。admin の `useAdminAuth` が保存しているのは `token` (単一の admin JWT 24h)。混ぜない。

```tsx
// 管理画面 (variables が異なる)
const { token } = await adminAuthApi.login(email, password).then(r => r)
setLoggedIn(r.token)     // ← token

// 公開サイト (別ファイル)
const result = await authApi.login(email, password)
setLoggedIn(result.user, result.accessToken)   // ← accessToken
```

## 最終チェックリスト

- [ ] ファイル先頭に `'use client'`
- [ ] `useAdminAuth()` の `isLoading` でスピナーを出す (未認証リダイレクトは proxy.ts が担当、ページ側では書かない)
- [ ] `AdminSidebar` を左に配置
- [ ] API は `src/lib/api.ts` の `adminXxxApi` 経由 (直接 `fetch` 書かない)
- [ ] 定期取得が要るなら `useAdminPolling` (SWR 薄ラッパ)、不要なら async IIFE パターン
- [ ] 型は `src/lib/types.ts` に追加し、ID は string
- [ ] tailwind トークン使用 (`primary` 等)、hex ハードコードなし
- [ ] 破壊的操作は `confirm()` で確認、成功後に再フェッチ
- [ ] `npx tsc --noEmit` エラーなし
- [ ] `npm run dev` で起動、該当ページを目視確認

## 禁止事項

- **サーバーサイドで管理 API を叩かない**: admin ページは RSC ではなく Client Component (`'use client'`) で、クライアントから直接 `localStorage` の token を使う。Server Components から fetch する構成にしない
- **`fetch` の直書き禁止**: 必ず `src/lib/api.ts` の `request<T>` 経由
- **既存 `(public)` ルート配下に admin ページを置かない** (Header/Footer が付いてしまう)
