// /admin/app-config の E2E。
//
// 重要: app_config は DB 単一行の共有設定。各テスト後に必ず初期値へ戻すため
// test.afterEach で resetAppConfig を呼ぶ (他テストや Flutter 開発に影響を残さない)。

import { test, expect } from '@playwright/test'
import { loginAsAdmin } from '../helpers/admin-auth'
import { resetAppConfig, USER_API } from '../helpers/api'

test.afterEach(async () => {
  await resetAppConfig()
})

test('アプリ設定を変更して保存 → User API /app-config に即反映', async ({ page }) => {
  await loginAsAdmin(page)
  await page.goto('/admin/app-config')

  // ページが読み込み完了するまで待つ
  await expect(page.getByRole('heading', { name: /アプリ設定/ })).toBeVisible()
  await expect(page.getByTestId('ios-min-version')).toBeVisible()

  // iOS min 1.2.0 / latest 1.3.0 に変更
  await page.getByTestId('ios-min-version').fill('1.2.0')
  await page.getByTestId('ios-latest-version').fill('1.3.0')

  // 最低バージョン引き上げは破壊的変更なので confirm ダイアログが出る → OK を押す
  page.once('dialog', async (d) => {
    expect(d.message()).toContain('iOS 最低バージョン')
    await d.accept()
  })
  await page.getByTestId('save-button').click()
  await expect(page.getByTestId('message')).toHaveText(/保存しました/)

  // User API に反映されているか (BFF を介さず直接 user-api に打つ)
  const res = await page.request.get(`${USER_API}/app-config`)
  expect(res.ok()).toBe(true)
  const body = await res.json()
  expect(body.data.ios.minVersion).toBe('1.2.0')
  expect(body.data.ios.latestVersion).toBe('1.3.0')
})

test('形式違反のバージョン (1.2) はエラー表示され保存されない', async ({ page }) => {
  await loginAsAdmin(page)
  await page.goto('/admin/app-config')
  await expect(page.getByTestId('ios-min-version')).toBeVisible()

  await page.getByTestId('ios-min-version').fill('1.2')
  await page.getByTestId('save-button').click()

  // VERSION_FORMAT の issue が出るはず (クライアント側検証で即表示)
  await expect(page.locator('text=x.y.z 形式').first()).toBeVisible()

  // User API 側は変わっていない
  const res = await page.request.get(`${USER_API}/app-config`)
  const body = await res.json()
  expect(body.data.ios.minVersion).toBe('1.0.0')
})

test('最低バージョン > 最新バージョンはエラー表示され保存されない', async ({ page }) => {
  await loginAsAdmin(page)
  await page.goto('/admin/app-config')
  await expect(page.getByTestId('ios-min-version')).toBeVisible()

  await page.getByTestId('ios-min-version').fill('2.0.0')
  await page.getByTestId('ios-latest-version').fill('1.0.0')
  await page.getByTestId('save-button').click()

  await expect(page.locator('text=/最低バージョン.*最新バージョン.*以下にしてください/').first()).toBeVisible()

  const res = await page.request.get(`${USER_API}/app-config`)
  const body = await res.json()
  expect(body.data.ios.minVersion).toBe('1.0.0')
})

test('メンテナンス ON + メッセージ空はエラー表示され保存されない', async ({ page }) => {
  await loginAsAdmin(page)
  await page.goto('/admin/app-config')
  await expect(page.getByTestId('maintenance-toggle')).toBeVisible()

  // ON に切り替え (まだメッセージは空のはず) → 保存
  await page.getByTestId('maintenance-toggle').check()
  // メッセージ空なので client validation が先に落ちる (confirm は出ない)
  await page.getByTestId('save-button').click()

  await expect(page.locator('text=メンテナンスモードを有効にする場合はメッセージを入力してください').first()).toBeVisible()

  const res = await page.request.get(`${USER_API}/app-config`)
  const body = await res.json()
  expect(body.data.maintenance.enabled).toBe(false)
})

test('メンテ ON 確認ダイアログでキャンセルすると保存されない', async ({ page }) => {
  await loginAsAdmin(page)
  await page.goto('/admin/app-config')
  await expect(page.getByTestId('maintenance-toggle')).toBeVisible()

  // ON + メッセージ入力 → 保存で confirm ダイアログが出る → キャンセル
  await page.getByTestId('maintenance-toggle').check()
  await page.getByTestId('maintenance-message').fill('テストメンテナンス')

  page.once('dialog', async (d) => {
    expect(d.message()).toContain('メンテナンスモード: OFF → ON')
    await d.dismiss()
  })
  await page.getByTestId('save-button').click()

  // 保存されていないことを User API で確認 (DB は OFF のまま)
  const res = await page.request.get(`${USER_API}/app-config`)
  const body = await res.json()
  expect(body.data.maintenance.enabled).toBe(false)
})
