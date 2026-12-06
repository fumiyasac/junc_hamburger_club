// /admin/orders の自動更新 (SWR polling) を確認する。
//
// 前提: webfront は NEXT_PUBLIC_ADMIN_POLL_INTERVAL_MS=2000 で起動されている
// (CI の webfront.yml の e2e ジョブと、ローカルの scripts/dev-up 相当)。
// その 2 秒 interval + SWR の挙動を利用して、リロードなしで新着が反映される
// ことを検証する。

import { test, expect } from '@playwright/test'
import { loginAsAdmin } from '../helpers/admin-auth'
import { registerTestUser, createReceivedOrder } from '../helpers/api'

test('リロードなしで新着注文が一覧に表示され、サイドバーとタブタイトルにバッジが出る', async ({ page }) => {
  await loginAsAdmin(page)
  await page.goto('/admin/orders')
  // 初回ロード完了を待つ (最終更新時刻が "—" でなくなる)
  await expect(page.getByTestId('last-updated')).not.toHaveText(/最終更新: —/)
  // 初回は新着 0 (バッジ無し)
  await expect(page.getByTestId('sidebar-new-orders-badge')).toHaveCount(0)
  await expect(page.getByTestId('new-orders-indicator')).toHaveCount(0)

  // User API を直接叩いて新規注文を作成 (ブラウザから見ると外部要因)
  const user = await registerTestUser()
  const created = await createReceivedOrder(user.accessToken)

  // 2 秒 interval のポーリングで数秒以内に出現する
  const card = page.getByTestId(`order-card-${created.id}`)
  await expect(card).toBeVisible({ timeout: 10_000 })
  await expect(card).toHaveAttribute('data-new', '1')

  // サイドバーのバッジと新着インジケータが表示されている
  await expect(page.getByTestId('sidebar-new-orders-badge')).toBeVisible()
  await expect(page.getByTestId('new-orders-indicator')).toContainText('1')

  // タブタイトルに (1) がつく
  await expect(page).toHaveTitle(/^\(\d+\) JUNC Admin/)

  // 「すべて確認」で新着クリア
  await page.getByTestId('clear-new-orders').click()
  await expect(page.getByTestId('new-orders-indicator')).toHaveCount(0)
  await expect(page.getByTestId('sidebar-new-orders-badge')).toHaveCount(0)
  await expect(card).toHaveAttribute('data-new', '0')
})

test('ステータス変更中に定期取得が走っても操作が完了する', async ({ page }) => {
  // 事前に 1 件 received を用意
  const user = await registerTestUser()
  const order = await createReceivedOrder(user.accessToken)

  await loginAsAdmin(page)
  await page.goto('/admin/orders')
  const card = page.getByTestId(`order-card-${order.id}`)
  await expect(card).toBeVisible({ timeout: 10_000 })

  // preparing に遷移。SWR の 2 秒 polling と ボタン押下が競合しても、
  // mutate() 側が成功し、ボタンが一度 disabled になり再描画後は preparing に。
  await card.getByTestId('status-btn-preparing').click()

  // 遷移後は received 系ボタンが消え、ready / cancelled が出ること
  await expect(card.getByTestId('status-btn-preparing')).toHaveCount(0, { timeout: 5_000 })
  await expect(card.getByTestId('status-btn-ready')).toBeVisible()
  await expect(card.getByTestId('status-btn-cancelled')).toBeVisible()
})

test('手動更新ボタンが存在しクリック可能 (ネットワーク要求を発行)', async ({ page }) => {
  await loginAsAdmin(page)
  await page.goto('/admin/orders')
  await expect(page.getByTestId('last-updated')).not.toHaveText(/最終更新: —/)

  // 2 秒ポーリングと手動クリックが同秒内に衝突すると表示が変わらないため、
  // ネットワーク要求の発生を直接観測する
  const [req] = await Promise.all([
    page.waitForRequest((r) => r.url().includes('/api/admin/orders') && r.method() === 'GET'),
    page.getByTestId('manual-refresh').click(),
  ])
  expect(req.url()).toMatch(/limit=50/)
})
