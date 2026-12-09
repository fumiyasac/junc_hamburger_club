// 認証セッションの境界ケース E2E。
// - access 期限切れ後の自動リフレッシュ
// - 同時並走する複数のリクエストで強制ログアウトにならない (refreshMutex + grace の多層)
// - admin Cookie と user Cookie が互いに影響しない (Cookie 名が分離されている)

import { test, expect } from '@playwright/test'
import { loginAsAdmin } from './helpers/admin-auth'
import { registerAndLoginViaBff } from './helpers/api'

// CI では backend を ACCESS_TOKEN_TTL_SEC=10 で起動している前提
// (webfront.yml の "Prepare backend .env" ステップで注入)。
// ローカルで本 spec を回す場合は同じ env で user-api を再起動する。
const ACCESS_TOKEN_TTL_SEC = Number(process.env.E2E_ACCESS_TOKEN_TTL_SEC ?? '10')

test('access 期限切れ後も、BFF の自動リフレッシュでログイン状態のまま操作を続けられる', async ({ page }) => {
  test.slow() // 期限切れを待つため
  await registerAndLoginViaBff(page)
  await page.goto('/mypage')
  await expect(page.getByTestId('mypage-user-name')).toBeVisible()

  // access TTL + 2 秒待つと JWT は確実に expired
  await page.waitForTimeout((ACCESS_TOKEN_TTL_SEC + 2) * 1000)

  // この時点で /api/auth/me / /api/user/orders を叩くと BFF が自動 refresh する。
  // ログアウトされないので /mypage/orders が普通に開ける。
  await page.goto('/mypage/orders')
  // /auth にリダイレクトされていないことを確認
  await expect(page).toHaveURL(/\/mypage\/orders$/)
})

test('access expired 状態で複数リクエストが同時に走っても強制ログアウトにならない', async ({ page }) => {
  test.slow()
  await registerAndLoginViaBff(page)
  await page.goto('/mypage')

  // access expired まで待つ
  await page.waitForTimeout((ACCESS_TOKEN_TTL_SEC + 2) * 1000)

  // ブラウザ側で 3 本同時に BFF を叩く (refreshMutex で 1 本に coalesce される想定)
  const results = await page.evaluate(async () => {
    const paths = ['/api/auth/me', '/api/user/orders', '/api/user/users/me']
    const responses = await Promise.all(paths.map((p) => fetch(p, { credentials: 'include' })))
    return responses.map((r) => r.status)
  })
  // 3 本すべて 200 (または 429 等のアプリエラー) で、401 で強制ログアウトになっていないこと
  for (const s of results) {
    expect(s).toBeLessThan(400)
  }
})

test('admin ログインと user ログインが同じブラウザで共存 (Cookie 名が分離)', async ({ page }) => {
  // user を先にログイン
  await registerAndLoginViaBff(page)
  // admin も追加でログイン (同じ context に Cookie が併存)
  await loginAsAdmin(page)

  // 両方の Cookie があることを確認
  const cookies = await page.context().cookies()
  const names = new Set(cookies.map((c) => c.name))
  expect(names.has('junc_user_access')).toBe(true)
  expect(names.has('junc_user_refresh')).toBe(true)
  expect(names.has('junc_admin_session')).toBe(true)

  // 互いに影響しない: user マイページが表示できる
  await page.goto('/mypage')
  await expect(page.getByTestId('mypage-user-name')).toBeVisible()

  // admin ダッシュボードにも入れる
  await page.goto('/admin/dashboard')
  await expect(page.getByRole('heading', { name: /ダッシュボード/ })).toBeVisible()

  // user ログアウトしても admin Cookie は残る
  await page.goto('/mypage')
  await Promise.all([
    page.waitForURL('http://localhost:3002/'),
    page.getByTestId('header-logout').click(),
  ])
  const afterUserLogout = await page.context().cookies()
  const afterNames = new Set(afterUserLogout.map((c) => c.name))
  expect(afterNames.has('junc_user_access')).toBe(false)
  expect(afterNames.has('junc_user_refresh')).toBe(false)
  expect(afterNames.has('junc_admin_session')).toBe(true)

  // admin 側は依然として入れる
  await page.goto('/admin/dashboard')
  await expect(page.getByRole('heading', { name: /ダッシュボード/ })).toBeVisible()
})
