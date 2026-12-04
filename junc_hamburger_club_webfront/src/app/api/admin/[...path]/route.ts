// BFF catch-all: /api/admin/<path> への GET/POST/PUT/DELETE を admin-api に透過転送する。
//
// - Cookie を読み取り、**BFF 側で JWT を事前検証** してから admin-api に展開
//   (改ざん/期限切れ Cookie を admin-api まで届けない)
// - 書き込み系 (POST/PUT/DELETE) は Origin ヘッダを検証して CSRF を防ぐ
// - path の 1 セグメント目が admin-api 既存ルート prefix でなければ 404
// - admin-api のエラー形式 (#65) はそのまま透過する
// - DELETE はボディを運ばない前提 (admin-api の現行 DELETE は body 不要)。
//   将来 DELETE で body を要求する API が増えたら両側同時に追従する

import { NextResponse } from 'next/server'
import {
  getAdminApiInternalUrl,
  isAllowedAdminPath,
  isSameOrigin,
  readAdminSessionToken,
  verifyAdminSession,
} from '@/lib/server/adminSession'

export const dynamic = 'force-dynamic'

type Ctx = { params: Promise<{ path: string[] }> }

async function forward(req: Request, ctx: Ctx): Promise<Response> {
  const { path } = await ctx.params

  if (!isAllowedAdminPath(path)) {
    return NextResponse.json(
      { success: false, error: { code: 'RESOURCE_NOT_FOUND', message: 'リソースが見つかりません' } },
      { status: 404 },
    )
  }

  const method = req.method.toUpperCase()
  if (method !== 'GET' && !isSameOrigin(req)) {
    return NextResponse.json(
      { success: false, error: { code: 'CSRF_ORIGIN_INVALID', message: 'リクエスト元が許可されていません' } },
      { status: 403 },
    )
  }

  const token = await readAdminSessionToken()
  if (!token) {
    return NextResponse.json(
      { success: false, error: { code: 'TOKEN_MISSING', message: '認証トークンがありません' } },
      { status: 401 },
    )
  }
  // 事前検証: JWT が壊れていたら admin-api に投げず BFF で 401 を返す
  const session = await verifyAdminSession(token)
  if (!session) {
    return NextResponse.json(
      { success: false, error: { code: 'TOKEN_INVALID', message: '認証トークンが不正です' } },
      { status: 401 },
    )
  }

  const query = new URL(req.url).search
  const upstreamUrl = `${getAdminApiInternalUrl()}/${path.join('/')}${query}`

  const headers: HeadersInit = { Authorization: `Bearer ${token}` }
  const contentType = req.headers.get('content-type')
  if (contentType) (headers as Record<string, string>)['Content-Type'] = contentType

  const init: RequestInit = { method, headers, cache: 'no-store' }
  if (method !== 'GET' && method !== 'HEAD' && method !== 'DELETE') {
    init.body = await req.text()
  }

  const upstream = await fetch(upstreamUrl, init)
  const bodyText = await upstream.text()
  // admin-api からの JSON 以外は想定しないが、Content-Type は透過
  const respHeaders = new Headers()
  const upstreamCT = upstream.headers.get('content-type')
  if (upstreamCT) respHeaders.set('content-type', upstreamCT)
  return new Response(bodyText, { status: upstream.status, headers: respHeaders })
}

export const GET = forward
export const POST = forward
export const PUT = forward
export const DELETE = forward
