// Cookie / CSRF / env の共通ユーティリティ。
// adminSession.ts と userSession.ts で共有し、両者を 1 か所から管理できるようにする。
// ブラウザバンドルには含まれない (Route Handler / proxy.ts からのみ import する)。

export function requireEnv(name: string): string {
  const v = process.env[name]
  if (!v) throw new Error(`[sessionShared] ${name} is not set`)
  return v
}

// CSRF 対策: 書き込み系リクエストで Origin ヘッダが APP_ORIGIN と完全一致しなければ拒否。
export function isSameOrigin(request: Request): boolean {
  const expected = process.env.APP_ORIGIN
  if (!expected) return false
  const origin = request.headers.get('origin')
  if (!origin) return false
  return origin === expected
}

export type SameSite = 'Strict' | 'Lax'

export interface CookieOptions {
  path: string
  maxAgeSec: number
  sameSite: SameSite
}

// Set-Cookie ヘッダ文字列を作る。Next.js の Response に乗せて使う。
export function buildCookie(name: string, value: string, opts: CookieOptions): string {
  const secure = process.env.NODE_ENV === 'production' ? '; Secure' : ''
  return [
    `${name}=${value}`,
    `Path=${opts.path}`,
    'HttpOnly',
    `SameSite=${opts.sameSite}`,
    `Max-Age=${opts.maxAgeSec}`,
    secure,
  ]
    .filter(Boolean)
    .join('; ')
}

export function buildClearCookie(
  name: string,
  opts: Pick<CookieOptions, 'path' | 'sameSite'>,
): string {
  const secure = process.env.NODE_ENV === 'production' ? '; Secure' : ''
  return [
    `${name}=`,
    `Path=${opts.path}`,
    'HttpOnly',
    `SameSite=${opts.sameSite}`,
    'Max-Age=0',
    secure,
  ]
    .filter(Boolean)
    .join('; ')
}
