// BFF catch-all: /api/user/<path> への GET/POST/PUT/DELETE を user-api に透過転送する。
//
// - Cookie から access を読む → 事前 JWT 検証 (pass しない access は user-api に投げない)
// - JWT 検証失敗 or user-api から 401 TOKEN_EXPIRED が返ったら、refreshMutex 経由で
//   自動 refresh → 新 access を Cookie に乗せて再試行
// - 書き込み系 (POST/PUT/DELETE) は Origin ヘッダを検証して CSRF を防ぐ
// - path の 1 セグメント目が USER_PATH_PREFIXES (users / orders) でなければ 404

import { NextResponse } from 'next/server'
import {
  getUserApiInternalUrl,
  isAllowedUserPath,
  readUserAccess,
  verifyUserAccess,
} from '@/lib/server/userSession'
import { isSameOrigin } from '@/lib/server/sessionShared'
import { tryRefreshUserSession } from '@/lib/server/userRefresh'

export const dynamic = 'force-dynamic'

type Ctx = { params: Promise<{ path: string[] }> }

// 401 の body から error.code を取り出す。改ざんで JSON 以外が返ってきたら null。
function errorCodeOf(bodyText: string): string | null {
  try {
    const parsed = JSON.parse(bodyText) as { error?: { code?: string } } | null
    return parsed?.error?.code ?? null
  } catch {
    return null
  }
}

interface ForwardResult {
  status: number
  bodyText: string
  contentType: string
}

async function forwardOnce(
  req: Request,
  pathSegments: string[],
  accessToken: string,
  bodyText: string | null,
): Promise<ForwardResult> {
  const method = req.method.toUpperCase()
  const query = new URL(req.url).search
  const upstreamUrl = `${getUserApiInternalUrl()}/${pathSegments.join('/')}${query}`

  const headers: Record<string, string> = { Authorization: `Bearer ${accessToken}` }
  const ct = req.headers.get('content-type')
  if (ct) headers['Content-Type'] = ct

  const init: RequestInit = { method, headers, cache: 'no-store' }
  if (bodyText !== null) init.body = bodyText

  const upstream = await fetch(upstreamUrl, init)
  return {
    status: upstream.status,
    bodyText: await upstream.text(),
    contentType: upstream.headers.get('content-type') ?? 'application/json',
  }
}

async function handle(req: Request, ctx: Ctx): Promise<Response> {
  const { path } = await ctx.params

  if (!isAllowedUserPath(path)) {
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

  // 書き込み系は 2 回 forward する可能性があるので body を 1 回だけ読んで保持
  let bodyText: string | null = null
  if (method !== 'GET' && method !== 'HEAD' && method !== 'DELETE') {
    bodyText = await req.text()
  }

  let access = await readUserAccess()
  let didRefresh = false
  let setCookieHeaders: string[] = []

  // 1) 事前検証: access が無い or 壊れている場合は refresh を試す
  if (!access || (await verifyUserAccess(access)) === null) {
    const refreshed = await tryRefreshUserSession(req)
    if (!refreshed.ok) {
      const res = new Response(refreshed.bodyText, {
        status: refreshed.status,
        headers: { 'content-type': 'application/json' },
      })
      for (const c of refreshed.clearCookieHeaders) res.headers.append('Set-Cookie', c)
      return res
    }
    access = refreshed.session.accessToken
    setCookieHeaders = refreshed.session.setCookieHeaders
    didRefresh = true
  }

  // 2) 1 回目の forward
  let result = await forwardOnce(req, path, access, bodyText)

  // 3) user-api から TOKEN_EXPIRED のみ refresh リトライ。
  //    TOKEN_INVALID / USER_DEACTIVATED / TOKEN_REUSE_DETECTED の 401 は refresh しても
  //    どうせ通らない (state が壊れているため) ので透過して Cookie を消す。
  if (!didRefresh && result.status === 401 && errorCodeOf(result.bodyText) === 'TOKEN_EXPIRED') {
    const refreshed = await tryRefreshUserSession(req)
    if (!refreshed.ok) {
      const res = new Response(refreshed.bodyText, {
        status: refreshed.status,
        headers: { 'content-type': 'application/json' },
      })
      for (const c of refreshed.clearCookieHeaders) res.headers.append('Set-Cookie', c)
      return res
    }
    access = refreshed.session.accessToken
    setCookieHeaders = refreshed.session.setCookieHeaders
    result = await forwardOnce(req, path, access, bodyText)
  }

  const res = new Response(result.bodyText, {
    status: result.status,
    headers: { 'content-type': result.contentType },
  })
  for (const c of setCookieHeaders) res.headers.append('Set-Cookie', c)
  return res
}

export const GET = handle
export const POST = handle
export const PUT = handle
export const DELETE = handle
