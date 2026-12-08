// BFF: 現在のセッション情報を返す。
// access Cookie が有効なら user-api /users/me をそのまま呼ぶ。
// access が expired の場合は tryRefreshUserSession で refresh を自動実行し、新しい
// access で再試行する。refresh も失敗したら Cookie を消して 401。

import { NextResponse } from 'next/server'
import { getUserApiInternalUrl, readUserAccess } from '@/lib/server/userSession'
import { tryRefreshUserSession } from '@/lib/server/userRefresh'

export const dynamic = 'force-dynamic'

async function fetchMe(accessToken: string): Promise<{ status: number; bodyText: string; contentType: string }> {
  const upstream = await fetch(`${getUserApiInternalUrl()}/users/me`, {
    method: 'GET',
    headers: { Authorization: `Bearer ${accessToken}` },
    cache: 'no-store',
  })
  return {
    status: upstream.status,
    bodyText: await upstream.text(),
    contentType: upstream.headers.get('content-type') ?? 'application/json',
  }
}

function errorCodeOf(bodyText: string): string | null {
  try {
    const parsed = JSON.parse(bodyText) as { error?: { code?: string } } | null
    return parsed?.error?.code ?? null
  } catch { return null }
}

export async function GET(req: Request) {
  const access = await readUserAccess()
  if (access) {
    const first = await fetchMe(access)
    // 401 かつ TOKEN_EXPIRED のときのみ refresh にフォールスルー。
    // TOKEN_INVALID / USER_DEACTIVATED 等は refresh しても通らない透過する。
    if (first.status !== 401 || errorCodeOf(first.bodyText) !== 'TOKEN_EXPIRED') {
      return new Response(first.bodyText, { status: first.status, headers: { 'content-type': first.contentType } })
    }
  }

  // refresh を試す
  const refreshed = await tryRefreshUserSession(req)
  if (!refreshed.ok) {
    const res = new Response(refreshed.bodyText, {
      status: refreshed.status,
      headers: { 'content-type': 'application/json' },
    })
    for (const c of refreshed.clearCookieHeaders) res.headers.append('Set-Cookie', c)
    return res
  }

  // 新 access で /users/me を再取得
  const retried = await fetchMe(refreshed.session.accessToken)
  const res = new Response(retried.bodyText, { status: retried.status, headers: { 'content-type': retried.contentType } })
  for (const c of refreshed.session.setCookieHeaders) res.headers.append('Set-Cookie', c)
  return res
}
