// BFF 内の自動リフレッシュで、同一 refresh token に対する並走を 1 本にまとめる mutex。
//
// 背景:
//   マイページ表示で /api/auth/me + /api/user/orders + /api/user/users/me 等が
//   同時に access expired を検知 → 3 つの BFF ハンドラが並走し、user-api に対し
//   3 回 /auth/refresh を呼んでしまう。user-api 側に 90s の rotation grace があり
//   force-logout にはならないが、無駄な DB 書き込みと Set-Cookie の衝突が起きる。
//
// 対策:
//   プロセス内 Map<refreshTokenHash, Promise<RefreshResult>> で、最初の 1 本だけが
//   user-api を呼び、他は同じ Promise を await する。10 秒後にエントリを削除。
//
// 制約:
//   - 単一 Node.js プロセス前提 (Next.js の webfront はシングルインスタンス運用)
//   - マルチインスタンス運用に移行する場合は user-api の grace が 2 段目の保険
//     として働く (REFRESH_ROTATION_GRACE_SEC=90)

import { createHash } from 'node:crypto'

export interface RefreshResult {
  ok: boolean
  status: number
  accessToken?: string
  refreshToken?: string
  bodyText: string // user-api のレスポンス body (失敗時のエラー透過用)
}

const inflight = new Map<string, Promise<RefreshResult>>()
const CLEANUP_DELAY_MS = 10_000

// refresh token の値そのものを map key にすると、メモリ上に plaintext を保持してしまう。
// SHA-256 ハッシュ化して、plaintext を map に残さない。
function keyFor(refreshToken: string): string {
  return createHash('sha256').update(refreshToken).digest('hex')
}

export function refreshWithCoalesce(
  refreshToken: string,
  doRefresh: () => Promise<RefreshResult>,
): Promise<RefreshResult> {
  const key = keyFor(refreshToken)
  const existing = inflight.get(key)
  if (existing) return existing

  const promise = (async () => {
    const result = await doRefresh()
    // 失敗 (user-api 503 / 401 TOKEN_REUSE_DETECTED 等) は即座に map から削除。
    // これを残すと一時的な障害が復旧後も N 秒間ユーザー全員に失敗を伝播させてしまう
    // (negative caching の落とし穴)。
    if (!result.ok) {
      inflight.delete(key)
      return result
    }
    // 成功のみ短時間だけ結果を保持し、ほぼ同時 (ms 単位) に遅れて来た並走リクエストにも
    // 同じ新トークンを返す。map の肥大化を防ぐため 10 秒後にクリーンアップ。
    setTimeout(() => {
      if (inflight.get(key) === promise) inflight.delete(key)
    }, CLEANUP_DELAY_MS).unref?.()
    return result
  })()
  inflight.set(key, promise)
  // 例外が throw された場合も map に居残らないよう catch で削除
  promise.catch(() => inflight.delete(key))
  return promise
}

// テスト用: 既存のエントリ数を公開する (本番コードでは使わない)
export function _inflightSize(): number {
  return inflight.size
}
