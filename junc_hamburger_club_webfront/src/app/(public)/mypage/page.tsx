'use client'

import { useEffect, useState } from 'react'
import Link from 'next/link'
import { orderApi } from '@/lib/api'
import { useAuth } from '@/hooks/useAuth'
import type { OrderListItem } from '@/lib/types'
import { ORDER_STATUS_COLOR, ORDER_STATUS_LABEL, formatDate, formatPickupTime, formatPrice } from '@/lib/utils'

// 進行中扱いのステータス
const ACTIVE_STATUSES = new Set<OrderListItem['status']>(['received', 'preparing', 'ready'])

export default function MypagePage() {
  const { user } = useAuth()
  const [recent, setRecent] = useState<OrderListItem[] | null>(null)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    let cancelled = false
    void (async () => {
      try {
        const res = await orderApi.list({ limit: 5 })
        if (!cancelled) setRecent(res.orders)
      } catch (err) {
        if (!cancelled) setError(err instanceof Error ? err.message : '読み込みに失敗しました')
      }
    })()
    return () => { cancelled = true }
  }, [])

  const activeOrder = recent?.find((o) => ACTIVE_STATUSES.has(o.status))
  const top3 = recent?.slice(0, 3) ?? []

  return (
    <div className="space-y-5">
      <h1 className="text-2xl font-black">マイページ</h1>

      {user && (
        <section className="card p-5">
          <div className="text-sm text-gray-500 mb-1">こんにちは</div>
          <div className="text-lg font-bold" data-testid="mypage-user-name">{user.name} さん</div>
          <div className="text-xs text-gray-400 mt-1">{user.email}</div>
        </section>
      )}

      {activeOrder && (
        <section
          data-testid="active-order-banner"
          className="card p-5 border-2 border-primary bg-primary-light/40"
        >
          <div className="flex items-center justify-between flex-wrap gap-2">
            <div>
              <div className="text-xs text-gray-600 mb-1">進行中の注文</div>
              <div className="font-bold text-lg">{activeOrder.orderNumber}</div>
              <div className="text-sm text-gray-600 mt-1">
                状態: <span className={`badge ${ORDER_STATUS_COLOR[activeOrder.status]}`}>{ORDER_STATUS_LABEL[activeOrder.status]}</span>
              </div>
              {activeOrder.pickupAt && (
                <div className="text-sm text-gray-600 mt-1">
                  🕒 受け取り: {formatDate(activeOrder.pickupAt)} ({formatPickupTime(activeOrder.pickupAt)})
                </div>
              )}
            </div>
            <Link href={`/mypage/orders/${activeOrder.id}`} className="btn-primary text-sm px-4 py-2">
              詳細を見る
            </Link>
          </div>
        </section>
      )}

      <section className="card p-5">
        <div className="flex items-center justify-between mb-3">
          <h2 className="font-bold text-lg">直近の注文</h2>
          <Link href="/mypage/orders" className="text-sm text-primary hover:underline">すべて見る →</Link>
        </div>
        {error && <p className="text-sm text-red-600">{error}</p>}
        {!recent ? (
          <p className="text-gray-400 text-sm">読み込み中...</p>
        ) : top3.length === 0 ? (
          <EmptyOrders />
        ) : (
          <ul className="divide-y divide-gray-100">
            {top3.map((o) => (
              <li key={o.id} className="py-3">
                <Link
                  href={`/mypage/orders/${o.id}`}
                  data-testid={`mypage-order-${o.id}`}
                  className="flex items-center justify-between gap-3 hover:bg-gray-50 rounded-lg -mx-2 px-2"
                >
                  <div className="min-w-0">
                    <div className="font-bold truncate">{o.orderNumber}</div>
                    <div className="text-xs text-gray-500">{formatDate(o.createdAt)}</div>
                  </div>
                  <div className="text-right">
                    <span className={`badge ${ORDER_STATUS_COLOR[o.status]}`}>{ORDER_STATUS_LABEL[o.status]}</span>
                    <div className="text-sm font-bold text-primary mt-1">{formatPrice(o.totalAmount)}</div>
                  </div>
                </Link>
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  )
}

function EmptyOrders() {
  return (
    <div className="text-center py-10 text-gray-500 text-sm" data-testid="orders-empty">
      <div className="text-4xl mb-3">📱</div>
      <p className="mb-1">まだ注文がありません</p>
      <p className="text-xs">注文は <strong>JUNC Hamburger Club</strong> アプリから行ってください</p>
    </div>
  )
}
