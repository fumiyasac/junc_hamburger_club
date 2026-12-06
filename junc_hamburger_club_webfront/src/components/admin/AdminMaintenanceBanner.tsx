'use client'

import Link from 'next/link'
import { usePathname } from 'next/navigation'
import { useEffect, useState } from 'react'
import { adminAppConfigApi, ApiError } from '@/lib/api'
import type { AppConfig } from '@/lib/types'

// メンテナンスモードが ON のときに管理画面の全ページ上部に赤帯を表示する。
// /admin/login と /admin/app-config 自身では非表示 (前者はちらつき防止、
// 後者はフォームに同じ情報が見えているため冗長)。
// 30 秒ごとにポーリングして他タブからの切替を反映する。
//
// 以下の 2 点で admin-api への無駄な負荷を抑える:
//  - タブが非表示 (document.visibilityState === 'hidden') の間はスキップ
//  - 連続失敗が MAX_CONSECUTIVE_FAILURES に達したらポーリングを停止
//    (次回タブがアクティブになったら手動で位置回復するまで待つ)

const POLL_INTERVAL_MS = 30_000
const MAX_CONSECUTIVE_FAILURES = 3
const EXCLUDED_PATHS = new Set(['/admin/login', '/admin/app-config'])

export default function AdminMaintenanceBanner() {
  const pathname = usePathname()
  const [config, setConfig] = useState<AppConfig | null>(null)

  useEffect(() => {
    if (EXCLUDED_PATHS.has(pathname)) return
    let cancelled = false
    let consecutiveFailures = 0
    let intervalId: ReturnType<typeof setInterval> | null = null

    const fetchOnce = async () => {
      // タブが非表示の間は admin-api に負荷をかけない (バナーは隠れているので更新不要)
      if (typeof document !== 'undefined' && document.visibilityState === 'hidden') return
      try {
        const c = await adminAppConfigApi.get()
        if (!cancelled) {
          setConfig(c)
          consecutiveFailures = 0
        }
      } catch (err) {
        // 401 は adminRequest が /admin/login にリダイレクトするのでカウントしない
        if (err instanceof ApiError && err.httpStatus === 401) return
        consecutiveFailures++
        console.error(
          `[AdminMaintenanceBanner] fetch failed (${consecutiveFailures}/${MAX_CONSECUTIVE_FAILURES}):`,
          err,
        )
        // 連続失敗で暴走させないためポーリングを停止
        if (consecutiveFailures >= MAX_CONSECUTIVE_FAILURES && intervalId) {
          clearInterval(intervalId)
          intervalId = null
        }
      }
    }

    void fetchOnce()
    intervalId = setInterval(fetchOnce, POLL_INTERVAL_MS)
    return () => {
      cancelled = true
      if (intervalId) clearInterval(intervalId)
    }
  }, [pathname])

  if (EXCLUDED_PATHS.has(pathname)) return null
  if (!config?.maintenance.enabled) return null

  return (
    <div
      role="alert"
      className="bg-red-600 text-white px-4 py-2 flex items-center justify-between gap-3 flex-wrap text-sm"
    >
      <div className="flex items-center gap-2">
        <span>🚧</span>
        <span className="font-bold">メンテナンスモード ON</span>
        {config.maintenance.message && (
          <span className="opacity-90">— {config.maintenance.message}</span>
        )}
      </div>
      <Link
        href="/admin/app-config"
        className="underline font-bold hover:text-red-100 whitespace-nowrap"
      >
        設定画面へ
      </Link>
    </div>
  )
}
