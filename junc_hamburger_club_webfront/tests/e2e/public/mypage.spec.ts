// マイページ基本動作の E2E。
// 登録 → マイページ表示 → ログアウト → 再ログイン / 未ログインガード / プロフィール変更。

import { test, expect } from '@playwright/test'
import { registerAndLoginViaBff } from '../helpers/api'

test('未ログインで /mypage/orders を開くと /auth?next=/mypage/orders に戻され、登録後に元ページへ', async ({ page }) => {
  await page.goto('/mypage/orders')
  await expect(page).toHaveURL(/\/auth\?next=%2Fmypage%2Forders/)

  const email = `e2e-redirect-${Date.now()}@example.com`
  await page.getByTestId('auth-tab-register').click()
  await page.getByTestId('auth-name').fill('Redirect Test')
  await page.getByTestId('auth-email').fill(email)
  await page.getByTestId('auth-password').fill('password123')
  await page.getByTestId('auth-submit').click()

  // Cookie 反映 + hard navigation で next 先へ
  await expect(page).toHaveURL(/\/mypage\/orders$/)
  // 空注文メッセージ
  await expect(page.getByTestId('orders-empty')).toBeVisible()
})

test('登録 → マイページ表示 → ログアウト → 再ログインで戻る', async ({ page }) => {
  const { email, password } = await registerAndLoginViaBff(page)

  await page.goto('/mypage')
  await expect(page.getByTestId('mypage-user-name')).toBeVisible()
  await expect(page.getByTestId('mypage-user-name')).toContainText('さん')

  // ログアウト (Header)
  await page.getByTestId('header-logout').click()
  await expect(page).toHaveURL('http://localhost:3002/')

  // 未ログイン状態で /mypage/orders → /auth に戻る
  await page.goto('/mypage/orders')
  await expect(page).toHaveURL(/\/auth\?next=/)

  // 同じ資格情報でログイン
  await page.getByTestId('auth-tab-login').click()
  await page.getByTestId('auth-email').fill(email)
  await page.getByTestId('auth-password').fill(password)
  await page.getByTestId('auth-submit').click()
  await expect(page).toHaveURL(/\/mypage\/orders$/)
})

test('ヘッダに localStorage 由来の admin トークンや旧 junc_token が残らない', async ({ page }) => {
  await registerAndLoginViaBff(page)
  await page.goto('/mypage')
  const tokens = await page.evaluate(() => {
    return {
      juncToken: localStorage.getItem('junc_token'),
      juncUser: localStorage.getItem('junc_user'),
      juncAdminToken: localStorage.getItem('junc_admin_token'),
    }
  })
  expect(tokens.juncToken).toBeNull()
  expect(tokens.juncUser).toBeNull()
  expect(tokens.juncAdminToken).toBeNull()
})
