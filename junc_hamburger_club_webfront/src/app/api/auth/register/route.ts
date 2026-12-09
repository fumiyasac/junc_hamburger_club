// BFF: ユーザー新規登録。/api/auth/login と同じフロー (Cookie 設定 + {user} 返却)。

import { NextResponse } from 'next/server'
import {
  buildUserAccessCookie,
  buildUserRefreshCookie,
  getUserApiInternalUrl,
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

  let body: unknown
  try { body = await req.json() } catch {
    return NextResponse.json(
      { success: false, error: { code: 'VALIDATION_FAILED', message: '入力値が不正です' } },
      { status: 400 },
    )
  }

  const upstream = await fetch(`${getUserApiInternalUrl()}/auth/register`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(req.headers.get('user-agent') ? { 'User-Agent': req.headers.get('user-agent')! } : {}),
    },
    body: JSON.stringify(body),
    cache: 'no-store',
  })

  const upstreamText = await upstream.text()
  if (!upstream.ok) {
    return new Response(upstreamText, {
      status: upstream.status,
      headers: { 'content-type': upstream.headers.get('content-type') ?? 'application/json' },
    })
  }

  let parsed: unknown
  try { parsed = JSON.parse(upstreamText) } catch {
    return NextResponse.json(
      { success: false, error: { code: 'INTERNAL_ERROR', message: 'user-api のレスポンスが不正です' } },
      { status: 502 },
    )
  }
  const data = (parsed as { data?: { accessToken?: string; refreshToken?: string; user?: unknown } }).data
  if (!data?.accessToken || !data.refreshToken || !data.user) {
    return NextResponse.json(
      { success: false, error: { code: 'INTERNAL_ERROR', message: '登録レスポンスが不正です' } },
      { status: 502 },
    )
  }

  const res = NextResponse.json({ success: true, data: { user: data.user } })
  res.headers.append('Set-Cookie', buildUserAccessCookie(data.accessToken))
  res.headers.append('Set-Cookie', buildUserRefreshCookie(data.refreshToken))
  return res
}
