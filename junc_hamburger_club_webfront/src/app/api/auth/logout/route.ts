// BFF: ログアウト。user-api /auth/logout でリフレッシュトークンを失効させてから Cookie を削除する。
// user-api 側がエラーを返しても (既に失効しているなど)、こちら側は必ず Cookie を消す。

import { NextResponse } from 'next/server'
import {
  buildClearUserCookies,
  getUserApiInternalUrl,
  readUserRefresh,
} from '@/lib/server/userSession'
import { isSameOrigin } from '@/lib/server/sessionShared'

export const dynamic = 'force-dynamic'

export async function POST(req: Request) {
  if (!isSameOrigin(req)) {
    return NextResponse.json(
      { success: false, error: { code: 'CSRF_ORIGIN_INVALID', message: 'リクエスト元が許可されていません' } },
      { status: 403 },
    )
  }

  const refreshToken = await readUserRefresh()
  if (refreshToken) {
    try {
      await fetch(`${getUserApiInternalUrl()}/auth/logout`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ refreshToken }),
        cache: 'no-store',
      })
    } catch (err) {
      // user-api が落ちていても Cookie は確実に消す
      console.error('[api/auth/logout] user-api logout failed:', err)
    }
  }

  const res = NextResponse.json({ success: true, data: null })
  for (const c of buildClearUserCookies()) res.headers.append('Set-Cookie', c)
  return res
}
