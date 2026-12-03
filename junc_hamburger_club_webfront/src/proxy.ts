// /admin/** のサーバー側ルートガード。
// Next.js 16 では middleware.ts ではなく proxy.ts。Node.js runtime 固定。
// 詳細: https://nextjs.org/docs/app/api-reference/file-conventions/proxy
//
// ガード方針:
//  - 未ログイン or JWT 検証失敗 → /admin/login?next=<元のパス> にリダイレクト
//  - ログイン済みで /admin/login を開いたら /admin/dashboard (または next) にリダイレクト
//  - JWT の aud / iss / alg / role は BFF (`verifyAdminSession`) と同一の実装を
//    再利用することで、2 箇所が将来ドリフトしないようにする

import { NextResponse, type NextRequest } from 'next/server'
import { COOKIE_NAME, verifyAdminSession } from '@/lib/server/adminSession'

const ADMIN_LOGIN = '/admin/login'
const ADMIN_HOME = '/admin/dashboard'

// next クエリパラメータの安全化:
//  - /admin/ で始まる相対パスのみ許可 (オープンリダイレクト防止)
//  - "//" で始まるプロトコル相対や、改行混入、外部 URL は拒否してフォールバック
//  - 長さを 512 で上限 (異常な長大パスで URL を膨らませる経路を塞ぐ)
function safeNext(raw: string | null, fallback: string): string {
  if (!raw) return fallback
  if (raw.length > 512) return fallback
  if (!raw.startsWith('/admin/')) return fallback
  if (raw.startsWith('//')) return fallback
  if (/[\r\n]/.test(raw)) return fallback
  return raw
}

export async function proxy(req: NextRequest) {
  const { pathname } = req.nextUrl
  const token = req.cookies.get(COOKIE_NAME)?.value
  const valid = token ? (await verifyAdminSession(token)) !== null : false

  if (!valid && pathname !== ADMIN_LOGIN) {
    const url = req.nextUrl.clone()
    url.pathname = ADMIN_LOGIN
    url.search = ''
    url.searchParams.set('next', pathname)
    return NextResponse.redirect(url)
  }
  if (valid && pathname === ADMIN_LOGIN) {
    const url = req.nextUrl.clone()
    const next = safeNext(req.nextUrl.searchParams.get('next'), ADMIN_HOME)
    url.pathname = next
    url.search = ''
    return NextResponse.redirect(url)
  }
  return NextResponse.next()
}

export const config = {
  // /admin (末尾スラッシュなし) と /admin/** の両方を対象。
  // /api/** や静的アセット /_next/** には触れない。
  matcher: ['/admin', '/admin/:path*'],
}
