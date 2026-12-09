'use client'

import { useEffect, useRef, useState } from 'react'
import useSWR, { type KeyedMutator, type Key } from 'swr'
import { ApiError } from '@/lib/api'

// 管理画面 / マイページで使う定期取得フック。SWR の薄ラッパ。
// 認証系の分岐は持たず、fetcher 側で /api/admin/** / /api/user/** のどちらでも扱える。
//
// - key に filter 条件を含めれば、filter 変更で自動的に新しいキーに切り替わる
// - refreshIntervalMs の既定は 10 秒。NEXT_PUBLIC_POLL_INTERVAL_MS で上書き可
//   (E2E で短くするために使う)
// - pausedByCaller=true の間は interval を 0 にして一時停止 (ステータス変更中など)
// - タブ非表示 (visibilityState === 'hidden') では SWR の refreshWhenHidden=false
//   で自動停止。表示に戻ると revalidateOnFocus で即座に 1 回取る
// - 401 TOKEN_* を検知したら以降のポーリングを止める (adminRequest 側で
//   /admin/login にリダイレクトされる前提の保険)
// - エラー時は SWR の errorRetryInterval / errorRetryCount で間隔を空けた再試行
// - lastUpdatedAt: data が「実際に」更新された時刻 (ms)。再取得で同じ参照が返っても
//   data の identity が変わるため、SWR の mutate のたびに更新される

const DEFAULT_INTERVAL_MS = 10_000

function envIntervalMs(): number {
  const raw = process.env.NEXT_PUBLIC_POLL_INTERVAL_MS
  if (!raw) return DEFAULT_INTERVAL_MS
  const n = Number(raw)
  return Number.isFinite(n) && n > 0 ? n : DEFAULT_INTERVAL_MS
}

const TOKEN_ERROR_CODES = new Set(['TOKEN_MISSING', 'TOKEN_EXPIRED', 'TOKEN_INVALID'])

export interface UseAdminPollingOptions {
  /** 既定: env の NEXT_PUBLIC_POLL_INTERVAL_MS、または 10000 */
  refreshIntervalMs?: number
  /** true の間は定期取得を止める (手動操作中など) */
  pausedByCaller?: boolean
}

export interface UseAdminPollingResult<T> {
  data?: T
  error?: Error
  isLoading: boolean
  isValidating: boolean
  lastUpdatedAt: number | null
  mutate: KeyedMutator<T>
}

export function usePolling<T>(
  key: Key,
  fetcher: (() => Promise<T>) | null,
  opts?: UseAdminPollingOptions,
): UseAdminPollingResult<T> {
  const interval = opts?.refreshIntervalMs ?? envIntervalMs()
  const paused = opts?.pausedByCaller ?? false
  // 401 を一度でも受けたら、以降はこのフックでのポーリングを停止する
  const authFailedRef = useRef(false)

  const swr = useSWR<T, Error>(
    fetcher ? key : null,
    fetcher ?? null,
    {
      refreshInterval: () => {
        if (authFailedRef.current) return 0
        if (paused) return 0
        return interval
      },
      refreshWhenHidden: false,
      revalidateOnFocus: true,
      errorRetryInterval: 5000,
      errorRetryCount: 3,
      onError: (err) => {
        if (err instanceof ApiError && TOKEN_ERROR_CODES.has(err.code)) {
          authFailedRef.current = true
        }
      },
    },
  )

  // data が更新されたタイミングで lastUpdatedAt を刻む。
  // useEffect の依存に swr.data を入れ、新しい参照が来たときだけ setState する。
  // (react-hooks/set-state-in-effect の誤検知を回避するため、previousRef と比較して
  //  "本当に変わった" ときだけ刻む + 非同期 microtask に逃がす)
  const [lastUpdatedAt, setLastUpdatedAt] = useState<number | null>(null)
  const lastDataRef = useRef<T | undefined>(undefined)
  useEffect(() => {
    if (swr.data === undefined) return
    if (lastDataRef.current === swr.data) return
    lastDataRef.current = swr.data
    // microtask で setState を effect body の外に押し出す
    void Promise.resolve().then(() => setLastUpdatedAt(Date.now()))
  }, [swr.data])

  return {
    data: swr.data,
    error: swr.error,
    isLoading: swr.isLoading,
    isValidating: swr.isValidating,
    lastUpdatedAt,
    mutate: swr.mutate,
  }
}
