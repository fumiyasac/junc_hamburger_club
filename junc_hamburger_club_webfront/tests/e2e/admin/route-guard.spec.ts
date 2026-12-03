// proxy.ts + BFF による管理画面のサーバー側ガードを検証。
//
// - 未ログインは /admin/login?next=... にリダイレクト、ログイン後 next に戻る
// - ログイン済みの /admin/login は /admin/dashboard にリダイレクト
// - Cookie 削除後の画面操作は /admin/login に戻される
// - ログアウト後 /admin/dashboard を開くとログイン画面にリダイレクト
// - next パラメータに外部 URL を入れても外部に遷移しない (オープンリダイレクト防止)

import { test, expect } from '@playwright/test'
import { loginAsAdmin } from '../helpers/admin-auth'

const ADMIN_EMAIL = process.env.E2E_ADMIN_EMAIL ?? 'admin@junc-hamburger.com'
const ADMIN_PASSWORD_PLAIN = process.env.E2E_ADMIN_PASSWORD_PLAIN ?? 'admin1234'

test('未ログインで /admin/orders を開くと /admin/login?next=/admin/orders に戻され、ログイン後に /admin/orders に戻る', async ({ page }) => {
  // 未ログイン (Cookie クリア済 context)
  await page.goto('/admin/orders')
  await expect(page).toHaveURL(/\/admin\/login\?next=%2Fadmin%2Forders/)

  // ログイン
  await page.getByPlaceholder('admin@junc-hamburger.com').fill(ADMIN_EMAIL)
  await page.locator('input[type="password"]').fill(ADMIN_PASSWORD_PLAIN)
  await page.getByRole('button', { name: /ログイン/ }).click()

  // next で指定した /admin/orders に戻る
  await expect(page).toHaveURL(/\/admin\/orders$/)
  await expect(page.getByRole('heading', { name: /注文管理/ })).toBeVisible()
})

test('ログイン済みで /admin/login を開くと /admin/dashboard にリダイレクト', async ({ page }) => {
  await loginAsAdmin(page)
  await page.goto('/admin/login')
  await expect(page).toHaveURL(/\/admin\/dashboard$/)
})

test('Cookie を削除した状態で /admin/orders にアクセスするとログイン画面に戻される', async ({ page }) => {
  await loginAsAdmin(page)
  await page.goto('/admin/dashboard')
  await expect(page).toHaveURL(/\/admin\/dashboard$/)

  // Cookie 削除後に別画面へ
  await page.context().clearCookies()
  await page.goto('/admin/orders')
  await expect(page).toHaveURL(/\/admin\/login\?next=%2Fadmin%2Forders/)
})

test('ログアウト後に /admin/dashboard を開くとログイン画面にリダイレクト', async ({ page }) => {
  await loginAsAdmin(page)
  await page.goto('/admin/dashboard')
  // ログアウトボタン (AdminSidebar)
  await page.getByRole('button', { name: /ログアウト/ }).click()
  await expect(page).toHaveURL(/\/admin\/login/)

  await page.goto('/admin/dashboard')
  await expect(page).toHaveURL(/\/admin\/login\?next=%2Fadmin%2Fdashboard/)
})

test('next に外部 URL を入れても外部にはリダイレクトされない (ログイン済みの /admin/login 遷移)', async ({ page }) => {
  await loginAsAdmin(page)
  // 外部 URL を next に仕込む
  await page.goto('/admin/login?next=' + encodeURIComponent('https://evil.example.com/pwn'))
  // proxy.ts の safeNext が弾き、/admin/dashboard にフォールバック
  await expect(page).toHaveURL(/\/admin\/dashboard$/)

  // プロトコル相対も同様に拒否
  await page.goto('/admin/login?next=' + encodeURIComponent('//evil.example.com/pwn'))
  await expect(page).toHaveURL(/\/admin\/dashboard$/)
})
