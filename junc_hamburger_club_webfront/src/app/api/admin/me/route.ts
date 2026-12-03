// BFF: 現在のセッション情報を返す。
// クライアント (useAdminAuth) はこのレスポンスを唯一の認証ソースとする。
// JWT の検証はサーバー側で完結し、秘密鍵はクライアントに露出しない。

import { NextResponse } from 'next/server'
import { ADMIN_ROLE, readAdminSessionToken, verifyAdminSession } from '@/lib/server/adminSession'

export const dynamic = 'force-dynamic'

export async function GET() {
  const token = await readAdminSessionToken()
  if (!token) {
    return NextResponse.json(
      { success: false, error: { code: 'TOKEN_MISSING', message: '認証トークンがありません' } },
      { status: 401 },
    )
  }

  const payload = await verifyAdminSession(token)
  if (!payload) {
    return NextResponse.json(
      { success: false, error: { code: 'TOKEN_INVALID', message: '認証トークンが不正です' } },
      { status: 401 },
    )
  }

  // role は verifyAdminSession で "admin" を確認済みなので定数で返す。
  // 将来 role が複数化 (viewer 等) したら、ここで payload.role を返す形に戻す。
  return NextResponse.json({
    success: true,
    data: { email: payload.email, role: ADMIN_ROLE },
  })
}
