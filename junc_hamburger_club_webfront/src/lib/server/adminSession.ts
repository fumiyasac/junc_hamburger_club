// 管理画面セッションに関するサーバー側ユーティリティ。
// Cookie 名、BFF → admin-api 転送先、CSRF Origin 検証、JWT 検証オプション を集約。
// Cookie ビルダ・Origin 検証は sessionShared.ts にまとめ、ユーザー側 (userSession.ts)
// と共通化している。ブラウザバンドルには含まれない (Route Handler / proxy.ts のみ)。

import { cookies } from 'next/headers'
import { jwtVerify, type JWTPayload } from 'jose'
import { buildClearCookie as buildClearCookieShared, buildCookie, requireEnv } from './sessionShared'

export { isSameOrigin } from './sessionShared'

export const COOKIE_NAME = 'junc_admin_session'

// admin-api の JWT 発行側と一致する必要あり
export const ADMIN_AUDIENCE = 'junc-admin-api'
export const ADMIN_ISSUER = 'junc-admin-api'
export const ADMIN_ROLE = 'admin'

// 8h: admin-api のトークン TTL と一致させる (切れたら再ログイン)
export const SESSION_MAX_AGE_SEC = 60 * 60 * 8

export function getAdminApiInternalUrl(): string {
  // ブラウザからは直接呼ばない (BFF 経由) ので NEXT_PUBLIC_ は使わない
  return requireEnv('ADMIN_API_INTERNAL_URL').replace(/\/$/, '')
}

export function getAdminJwtSecret(): Uint8Array {
  return new TextEncoder().encode(requireEnv('ADMIN_JWT_SECRET'))
}

export interface AdminSessionPayload extends JWTPayload {
  adminId: number
  email: string
  role: string
}

// Cookie の JWT を検証。失敗時は null (呼び出し側で 401 を返す)。
export async function verifyAdminSession(token: string): Promise<AdminSessionPayload | null> {
  try {
    const { payload } = await jwtVerify(token, getAdminJwtSecret(), {
      algorithms: ['HS256'],
      audience: ADMIN_AUDIENCE,
      issuer: ADMIN_ISSUER,
    })
    if ((payload as Partial<AdminSessionPayload>).role !== ADMIN_ROLE) return null
    return payload as AdminSessionPayload
  } catch {
    return null
  }
}

// Route Handler からの Cookie 取得 (Next.js 16 で async)。
export async function readAdminSessionToken(): Promise<string | null> {
  const store = await cookies()
  return store.get(COOKIE_NAME)?.value ?? null
}

// SameSite=Strict + Path=/ で管理画面 + /api/admin/** の両方で有効にする
export function buildSessionCookie(token: string): string {
  return buildCookie(COOKIE_NAME, token, {
    path: '/',
    maxAgeSec: SESSION_MAX_AGE_SEC,
    sameSite: 'Strict',
  })
}

export function buildClearCookie(): string {
  return buildClearCookieShared(COOKIE_NAME, { path: '/', sameSite: 'Strict' })
}

// catch-all BFF で許可するパス prefix (admin-api のルートと対応)。
// admin-api の router.go に新規ルートを足したらここにも追加する。
export const ADMIN_PATH_PREFIXES = [
  'dashboard',
  'burgers',
  'orders',
  'users',
  'option-groups',
  'options',
  'pickup-settings',
  'pickup-slots',
  'app-config',
  'categories',
] as const

export function isAllowedAdminPath(segments: string[]): boolean {
  if (segments.length === 0) return false
  const first = segments[0]
  return (ADMIN_PATH_PREFIXES as readonly string[]).includes(first)
}
