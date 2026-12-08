// 注文履歴の表示・自動更新・キャンセル。
//
// User API 直叩きで注文を作成し、マイページの一覧/詳細に表示されること、admin が
// ステータスを進めるとマイページ詳細がリロードなしで更新されることを確認する。

import { test, expect } from '@playwright/test'
import { ADMIN_API, createReceivedOrder, registerAndLoginViaBff } from '../helpers/api'

async function adminLoginToken(): Promise<string> {
  const email = process.env.E2E_ADMIN_EMAIL ?? 'admin@junc-hamburger.com'
  const password = process.env.E2E_ADMIN_PASSWORD_PLAIN ?? 'admin1234'
  const res = await fetch(`${ADMIN_API}/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  })
  const body = (await res.json()) as { data: { token: string } }
  return body.data.token
}

async function adminAdvanceStatus(orderId: string, status: string): Promise<void> {
  const token = await adminLoginToken()
  const res = await fetch(`${ADMIN_API}/orders/${orderId}/status`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify({ status }),
  })
  if (!res.ok) throw new Error(`admin status update failed: ${res.status} ${await res.text()}`)
}

test('注文作成 → マイページ一覧と詳細に表示、admin で preparing に進めるとリロードなしで詳細が更新', async ({ page }) => {
  const { accessToken } = await registerAndLoginViaBff(page)
  const order = await createReceivedOrder(accessToken)

  // 一覧
  await page.goto('/mypage/orders')
  const row = page.getByTestId(`order-row-${order.id}`)
  await expect(row).toBeVisible()
  await expect(row).toContainText(order.orderNumber)

  // 詳細
  await row.click()
  await expect(page).toHaveURL(new RegExp(`/mypage/orders/${order.id}$`))
  await expect(page.getByTestId('order-detail-status')).toContainText('受付済み')
  await expect(page.getByTestId('order-cancel')).toBeVisible()

  // admin で preparing に進める (リロード無し)
  await adminAdvanceStatus(order.id, 'preparing')
  // 2 秒 polling で検知される
  await expect(page.getByTestId('order-detail-status')).toContainText('調理中', { timeout: 10_000 })
  // preparing 以降はキャンセルボタンが消える
  await expect(page.getByTestId('order-cancel')).toHaveCount(0)
})

test('received 状態の注文を自分でキャンセルできる', async ({ page }) => {
  const { accessToken } = await registerAndLoginViaBff(page)
  const order = await createReceivedOrder(accessToken)

  await page.goto(`/mypage/orders/${order.id}`)
  await expect(page.getByTestId('order-detail-status')).toContainText('受付済み')

  // confirm ダイアログで OK
  page.once('dialog', async (d) => {
    expect(d.message()).toMatch(/キャンセルしますか/)
    await d.accept()
  })
  await page.getByTestId('order-cancel').click()

  // キャンセル後 - "この注文はキャンセルされました" が表示
  await expect(page.getByTestId('order-detail-status')).toContainText('キャンセル', { timeout: 10_000 })
  await expect(page.getByTestId('order-cancel')).toHaveCount(0)
})
