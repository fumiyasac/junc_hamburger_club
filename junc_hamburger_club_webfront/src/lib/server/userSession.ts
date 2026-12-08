// 公開サイト (ユーザー向け) セッションのサーバー側ユーティリティ。
// adminSession.ts と並列で、Cookie 名 / BFF 転送先 / JWT 検証 を一元管理する。
//
// Cookie 構成:
//   junc_user_access  — access JWT、Path=/ (全エンドポイントに送る)、Max-Age=15m
//   junc_user_refresh — opaque refresh (64 hex)、Path=/api/auth (ここだけ)、Max-Age=30d
// SameSite=Lax (ユーザー向け)。管理者 (SameSite=Strict) と分離。

import { cookies } from 'next/headers'
import { jwtVerify, type JWTPayload } from 'jose'
import { buildClearCookie as buildClearCookieShared, buildCookie, requireEnv } from './sessionShared'

// user-api の tokens.ts と一致する必要あり
export const USER_AUDIENCE = 'junc-user-api'
export const USER_ISSUER = 'junc-user-api'

export const COOKIE_ACCESS = 'junc_user_access'
export const COOKIE_REFRESH = 'junc_user_refresh'

// 15 分: user-api の ACCESS_TOKEN_TTL_SEC と一致させる。CI では短縮する env で上書き可
export const ACCESS_TOKEN_MAX_AGE_SEC = 15 * 60
// 30 日: user-api の REFRESH_TOKEN_TTL_SEC と一致させる
export const REFRESH_TOKEN_MAX_AGE_SEC = 30 * 24 * 60 * 60

// refresh Cookie の Path は / に設定する:
// - proxy.ts の /mypage ガードで has_refresh (後述) を読む必要がある
// - /api/user/[...path] の BFF が自動 refresh で `readUserRefresh()` を使う
//   (/api/auth 配下に閉じ込めると /api/user から refresh が辿れなくなる)
// HttpOnly + SameSite=Lax + Secure (本番) で守る。
// **運用ポリシー**: `readUserRefresh()` の呼び出しは `src/lib/server/userRefresh.ts` と
// `src/app/api/auth/{logout,refresh}/route.ts` に限定する。/api/user catch-all は
// access Cookie しか読まない (BFF 内で `tryRefreshUserSession` を経由してのみ refresh を扱う)。
export const REFRESH_COOKIE_PATH = '/'

export function getUserApiInternalUrl(): string {
  return requireEnv('USER_API_INTERNAL_URL').replace(/\/$/, '')
}

export function getUserJwtSecret(): Uint8Array {
  return new TextEncoder().encode(requireEnv('USER_JWT_SECRET'))
}

export interface UserSessionPayload extends JWTPayload {
  userId: number
  email: string
  sid: string
}

export async function verifyUserAccess(token: string): Promise<UserSessionPayload | null> {
  try {
    const { payload } = await jwtVerify(token, getUserJwtSecret(), {
      algorithms: ['HS256'],
      audience: USER_AUDIENCE,
      issuer: USER_ISSUER,
    })
    return payload as UserSessionPayload
  } catch {
    return null
  }
}

export async function readUserAccess(): Promise<string | null> {
  const store = await cookies()
  return store.get(COOKIE_ACCESS)?.value ?? null
}

export async function readUserRefresh(): Promise<string | null> {
  const store = await cookies()
  return store.get(COOKIE_REFRESH)?.value ?? null
}

// CI で短縮したいときに ACCESS_TOKEN_MAX_AGE_SEC 相当を env から読む
function accessMaxAge(): number {
  const raw = process.env.ACCESS_TOKEN_TTL_SEC
  const n = raw ? Number(raw) : NaN
  if (Number.isFinite(n) && n > 0) return Math.min(n, ACCESS_TOKEN_MAX_AGE_SEC * 2)
  return ACCESS_TOKEN_MAX_AGE_SEC
}

export function buildUserAccessCookie(accessToken: string): string {
  return buildCookie(COOKIE_ACCESS, accessToken, {
    path: '/',
    maxAgeSec: accessMaxAge(),
    sameSite: 'Lax',
  })
}

export function buildUserRefreshCookie(refreshToken: string): string {
  return buildCookie(COOKIE_REFRESH, refreshToken, {
    path: REFRESH_COOKIE_PATH,
    maxAgeSec: REFRESH_TOKEN_MAX_AGE_SEC,
    sameSite: 'Lax',
  })
}

export function buildClearUserCookies(): string[] {
  return [
    buildClearCookieShared(COOKIE_ACCESS, { path: '/', sameSite: 'Lax' }),
    buildClearCookieShared(COOKIE_REFRESH, { path: REFRESH_COOKIE_PATH, sameSite: 'Lax' }),
  ]
}

// catch-all BFF (/api/user/[...path]) で許可するパス prefix。
// user-api 側で webfront から呼び出す必要があるものだけを登録する。
// cart は Flutter アプリ専用 (Web からの注文は無い前提) なので含めない。
export const USER_PATH_PREFIXES = ['users', 'orders'] as const

export function isAllowedUserPath(segments: string[]): boolean {
  if (segments.length === 0) return false
  const first = segments[0]
  return (USER_PATH_PREFIXES as readonly string[]).includes(first)
}
