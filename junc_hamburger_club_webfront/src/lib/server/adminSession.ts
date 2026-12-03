// 管理画面セッションに関するサーバー側ユーティリティ。
// Cookie 名、BFF → admin-api 転送先、CSRF Origin 検証、JWT 検証オプション を集約。
// ブラウザバンドルには含まれない (import 側が Route Handler / proxy.ts のみ)。

import { cookies } from 'next/headers'
import { jwtVerify, type JWTPayload } from 'jose'

export const COOKIE_NAME = 'junc_admin_session'

// admin-api の JWT 発行側と一致する必要あり (Step 1 で設定済み)
export const ADMIN_AUDIENCE = 'junc-admin-api'
export const ADMIN_ISSUER = 'junc-admin-api'
export const ADMIN_ROLE = 'admin'

// 8h: admin-api のトークン TTL と一致させる (切れたら再ログイン)
export const SESSION_MAX_AGE_SEC = 60 * 60 * 8

function requireEnv(name: string): string {
  const v = process.env[name]
  if (!v) throw new Error(`[adminSession] ${name} is not set`)
  return v
}

export function getAdminApiInternalUrl(): string {
  // ブラウザからは直接呼ばない (BFF 経由) ので NEXT_PUBLIC_ は使わない
  return requireEnv('ADMIN_API_INTERNAL_URL').replace(/\/$/, '')
}

export function getAdminJwtSecret(): Uint8Array {
  return new TextEncoder().encode(requireEnv('ADMIN_JWT_SECRET'))
}

// CSRF 対策: 書き込み系リクエストで Origin ヘッダが APP_ORIGIN と完全一致しなければ拒否。
// APP_ORIGIN は "http://localhost:3002" 等のスキーム + ホスト + ポート。
export function isSameOrigin(request: Request): boolean {
  const expected = process.env.APP_ORIGIN
  if (!expected) return false
  const origin = request.headers.get('origin')
  if (!origin) return false
  return origin === expected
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

// Set-Cookie ヘッダ文字列を作る。Next.js の Response に乗せて使う。
export function buildSessionCookie(token: string): string {
  const secure = process.env.NODE_ENV === 'production' ? '; Secure' : ''
  // SameSite=Strict: トップレベル遷移でも cross-site から Cookie を送らない。
  // Path=/: /api/admin/** と /admin/** の両方で有効にする。
  return [
    `${COOKIE_NAME}=${token}`,
    'Path=/',
    'HttpOnly',
    'SameSite=Strict',
    `Max-Age=${SESSION_MAX_AGE_SEC}`,
    secure,
  ]
    .filter(Boolean)
    .join('; ')
}

export function buildClearCookie(): string {
  const secure = process.env.NODE_ENV === 'production' ? '; Secure' : ''
  return [
    `${COOKIE_NAME}=`,
    'Path=/',
    'HttpOnly',
    'SameSite=Strict',
    'Max-Age=0',
    secure,
  ]
    .filter(Boolean)
    .join('; ')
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
] as const

export function isAllowedAdminPath(segments: string[]): boolean {
  if (segments.length === 0) return false
  const first = segments[0]
  return (ADMIN_PATH_PREFIXES as readonly string[]).includes(first)
}
