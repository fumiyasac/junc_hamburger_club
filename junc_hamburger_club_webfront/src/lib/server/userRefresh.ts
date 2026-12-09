// BFF Route Handler から呼ぶ「access が expired のときに refresh を自動実行する」ヘルパ。
// user-api /auth/refresh を refreshMutex で coalesce して叩き、新 access/refresh Cookie を
// Set-Cookie 用に返す。

import { buildClearUserCookies, buildUserAccessCookie, buildUserRefreshCookie, getUserApiInternalUrl, readUserRefresh } from './userSession'
import { refreshWithCoalesce, type RefreshResult } from './refreshMutex'

export interface RefreshedSession {
  accessToken: string
  refreshToken: string
  setCookieHeaders: string[] // Response.headers.append('Set-Cookie', x) で乗せる
}

export type RefreshOutcome =
  | { ok: true; session: RefreshedSession }
  | { ok: false; status: number; bodyText: string; clearCookieHeaders: string[] }

// Cookie から refresh を取り出し、user-api /auth/refresh を叩いて新トークンを得る。
// 並走する同一 refresh 呼び出しは refreshMutex で 1 本に集約する。
// 失敗時は両 Cookie を Max-Age=0 で消す headers を一緒に返すので、呼び出し側は
// そのまま response に乗せて 401 を返せばよい。
export async function tryRefreshUserSession(req: Request): Promise<RefreshOutcome> {
  const refreshToken = await readUserRefresh()
  if (!refreshToken) {
    return {
      ok: false,
      status: 401,
      bodyText: JSON.stringify({
        success: false,
        error: { code: 'TOKEN_MISSING', message: '認証トークンがありません' },
      }),
      clearCookieHeaders: buildClearUserCookies(),
    }
  }

  const result = await refreshWithCoalesce(refreshToken, async () => {
    const upstream = await fetch(`${getUserApiInternalUrl()}/auth/refresh`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        // user-api の rotation 検知で UA/IP mismatch が family revoke を引き起こさないよう
        // ブラウザから届いた値をそのまま転送する
        ...(req.headers.get('user-agent') ? { 'User-Agent': req.headers.get('user-agent')! } : {}),
      },
      body: JSON.stringify({ refreshToken }),
      cache: 'no-store',
    })
    const bodyText = await upstream.text()
    let parsed: unknown = null
    try { parsed = JSON.parse(bodyText) } catch { /* noop */ }
    const data = (parsed as { data?: { accessToken?: string; refreshToken?: string } } | null)?.data
    const res: RefreshResult = {
      ok: upstream.ok,
      status: upstream.status,
      accessToken: data?.accessToken,
      refreshToken: data?.refreshToken,
      bodyText,
    }
    return res
  })

  if (!result.ok || !result.accessToken || !result.refreshToken) {
    return {
      ok: false,
      status: result.status,
      bodyText: result.bodyText,
      clearCookieHeaders: buildClearUserCookies(),
    }
  }

  return {
    ok: true,
    session: {
      accessToken: result.accessToken,
      refreshToken: result.refreshToken,
      setCookieHeaders: [
        buildUserAccessCookie(result.accessToken),
        buildUserRefreshCookie(result.refreshToken),
      ],
    },
  }
}
