// /admin/** と /mypage/** のサーバー側ルートガード。
// Next.js 16 では middleware.ts ではなく proxy.ts。Node.js runtime 固定。
// 詳細: https://nextjs.org/docs/app/api-reference/file-conventions/proxy
//
// 管理画面 (/admin):
//  - 未ログイン or JWT 検証失敗 → /admin/login?next=<元のパス> にリダイレクト
//  - ログイン済みで /admin/login を開いたら /admin/dashboard (または next) にリダイレクト
//  - JWT の aud / iss / alg / role は BFF (`verifyAdminSession`) と同一の実装を再利用
//
// マイページ (/mypage):
//  - access Cookie が有効 → 通過
//  - access なし かつ refresh なし → /auth?next=<元のパス> にリダイレクト
//  - access は無効/expired だが refresh がある → 通過 (ページ内の BFF 呼び出しで自動 refresh される)
//  - ログイン済みで /auth を開いても next があればそのページへ、無ければ /mypage へ (/auth は
//    page 側で next 処理する。proxy.ts は /auth を素通す)

import { NextResponse, type NextRequest } from 'next/server'
import { COOKIE_NAME as ADMIN_COOKIE, verifyAdminSession } from '@/lib/server/adminSession'
import {
  COOKIE_ACCESS as USER_ACCESS_COOKIE,
  COOKIE_REFRESH as USER_REFRESH_COOKIE,
  verifyUserAccess,
} from '@/lib/server/userSession'

const ADMIN_LOGIN = '/admin/login'
const ADMIN_HOME = '/admin/dashboard'
const USER_LOGIN = '/auth'
const MYPAGE_HOME = '/mypage'

// next クエリの安全化: 指定された prefix で始まる相対パスのみ許可。
//  - "//" (プロトコル相対) / 外部 URL / 改行混入 は拒否
//  - 長さ 512 で上限 (異常な URL の膨張防止)
function safeNext(raw: string | null, allowedPrefix: string, fallback: string): string {
  if (!raw) return fallback
  if (raw.length > 512) return fallback
  if (!raw.startsWith(allowedPrefix)) return fallback
  if (raw.startsWith('//')) return fallback
  if (/[\r\n]/.test(raw)) return fallback
  return raw
}

export async function proxy(req: NextRequest) {
  const { pathname } = req.nextUrl

  // ─── 管理画面 ────────────────────────────────────────────────
  if (pathname === '/admin' || pathname.startsWith('/admin/')) {
    const token = req.cookies.get(ADMIN_COOKIE)?.value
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
      const next = safeNext(req.nextUrl.searchParams.get('next'), '/admin/', ADMIN_HOME)
      url.pathname = next
      url.search = ''
      return NextResponse.redirect(url)
    }
    return NextResponse.next()
  }

  // ─── マイページ ───────────────────────────────────────────────
  if (pathname === '/mypage' || pathname.startsWith('/mypage/')) {
    const access = req.cookies.get(USER_ACCESS_COOKIE)?.value
    const hasRefresh = !!req.cookies.get(USER_REFRESH_COOKIE)?.value
    const accessValid = access ? (await verifyUserAccess(access)) !== null : false

    if (accessValid) return NextResponse.next()
    // access 無効/expired でも refresh 持っていれば通過 (BFF の自動 refresh に任せる)
    if (hasRefresh) return NextResponse.next()

    const url = req.nextUrl.clone()
    url.pathname = USER_LOGIN
    url.search = ''
    url.searchParams.set('next', pathname)
    return NextResponse.redirect(url)
  }

  return NextResponse.next()
}

export const config = {
  // /admin と /admin/**, /mypage と /mypage/** のみ対象。
  // /api/** や静的アセット /_next/** / /auth には触れない。
  matcher: ['/admin', '/admin/:path*', '/mypage', '/mypage/:path*'],
}

// safeNext を /auth page からも使えるよう named export
export { safeNext as _safeNextForTests }
