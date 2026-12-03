// BFF: 管理者ログアウト。
// admin-api にはログアウトエンドポイントが無いため、Cookie 側の失効のみで対応する。
// (トークン有効期限中はサーバー側で無効化できないが、8h 期限で割り切る)

import { NextResponse } from 'next/server'
import { buildClearCookie, isSameOrigin } from '@/lib/server/adminSession'

export const dynamic = 'force-dynamic'

export async function POST(req: Request) {
  if (!isSameOrigin(req)) {
    return NextResponse.json(
      { success: false, error: { code: 'CSRF_ORIGIN_INVALID', message: 'リクエスト元が許可されていません' } },
      { status: 403 },
    )
  }

  const res = NextResponse.json({ success: true, data: null })
  res.headers.set('Set-Cookie', buildClearCookie())
  return res
}
