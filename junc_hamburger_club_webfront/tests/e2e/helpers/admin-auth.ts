// admin 用の認証済みページを作る fixture。
// Next.js の BFF (/api/admin/login) 経由で HttpOnly Cookie を取得し、
// Playwright の context に流し込んで再利用する。
// localStorage は使わない (サーバー側ガード + HttpOnly の Cookie に移行済み)。

import { Page, APIRequestContext, request as prequest, BrowserContextOptions, Cookie } from '@playwright/test'

const BASE_URL = process.env.E2E_BASE_URL ?? 'http://localhost:3002'
const ADMIN_EMAIL = process.env.E2E_ADMIN_EMAIL ?? 'admin@junc-hamburger.com'
const ADMIN_PASSWORD_PLAIN = process.env.E2E_ADMIN_PASSWORD_PLAIN ?? 'admin1234'

let cachedCookies: Cookie[] | null = null

async function fetchAdminCookies(): Promise<Cookie[]> {
  const ctx: APIRequestContext = await prequest.newContext({ baseURL: BASE_URL })
  try {
    const res = await ctx.post('/api/admin/login', {
      headers: { Origin: BASE_URL, 'Content-Type': 'application/json' },
      data: { email: ADMIN_EMAIL, password: ADMIN_PASSWORD_PLAIN },
    })
    if (!res.ok()) {
      throw new Error(`admin login failed: ${res.status()} ${await res.text()}`)
    }
    const state = await ctx.storageState()
    return state.cookies
  } finally {
    await ctx.dispose()
  }
}

/**
 * Cookie を browser context に注入してログイン済み状態にする。
 * 既存テスト: `await loginAsAdmin(page)` だけで同様に使える。
 */
export async function loginAsAdmin(page: Page): Promise<void> {
  if (!cachedCookies) cachedCookies = await fetchAdminCookies()
  await page.context().addCookies(cachedCookies)
}

/** storageState オプションとして渡せる形で返す (route-guard の new context テストで使用) */
export async function adminStorageState(): Promise<BrowserContextOptions['storageState']> {
  if (!cachedCookies) cachedCookies = await fetchAdminCookies()
  return { cookies: cachedCookies, origins: [] }
}
