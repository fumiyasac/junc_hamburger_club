// BFF: 管理者ログイン。
// ブラウザは本エンドポイントのみを叩き、admin-api には直接到達しない。
// 成功時は HttpOnly Cookie に admin トークンを乗せて返す (localStorage は使わない)。

import { NextResponse } from 'next/server'
import {
  buildSessionCookie,
  getAdminApiInternalUrl,
  isSameOrigin,
} from '@/lib/server/adminSession'

export const dynamic = 'force-dynamic'

export async function POST(req: Request) {
  // CSRF: 書き込み操作なので Origin が APP_ORIGIN と一致することを必須化
  if (!isSameOrigin(req)) {
    return NextResponse.json(
      { success: false, error: { code: 'CSRF_ORIGIN_INVALID', message: 'リクエスト元が許可されていません' } },
      { status: 403 },
    )
  }

  let body: unknown
  try {
    body = await req.json()
  } catch {
    return NextResponse.json(
      { success: false, error: { code: 'VALIDATION_FAILED', message: '入力値が不正です' } },
      { status: 400 },
    )
  }

  const upstream = await fetch(`${getAdminApiInternalUrl()}/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
    cache: 'no-store',
  })
  const upstreamJson = (await upstream.json().catch(() => null)) as
    | { success: true; data: { token: string; user: { id: string; email: string } } }
    | { success: false; error: { code: string; message: string; details?: unknown } }
    | null

  if (!upstream.ok || !upstreamJson || upstreamJson.success === false) {
    // admin-api のエラー形式 (#65) をそのまま透過。
    // upstream が 200 なのに JSON parse できなかった異常ケースは 502 Bad Gateway に落とす
    // (そのまま 200 を返すと "成功ステータスなのに success:false" で呼び出し側が混乱する)
    const status = upstream.ok ? 502 : upstream.status
    return NextResponse.json(
      upstreamJson ?? { success: false, error: { code: 'INTERNAL_ERROR', message: 'サーバー内部エラーが発生しました' } },
      { status },
    )
  }

  // admin-api からの Set-Cookie は意図的に無視 (ブラウザには admin-api の Cookie を
  // 一切見せない方針)。将来 admin-api が refresh cookie を発行するような変更を
  // したら、この場所で extract して自前の HttpOnly Cookie に再発行する。
  const res = NextResponse.json({ success: true, data: { user: upstreamJson.data.user } })
  res.headers.set('Set-Cookie', buildSessionCookie(upstreamJson.data.token))
  return res
}
