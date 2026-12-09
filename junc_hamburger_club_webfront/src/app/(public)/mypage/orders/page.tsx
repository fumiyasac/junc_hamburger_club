'use client'

import { Suspense, useEffect, useState } from 'react'
import Link from 'next/link'
import { useRouter, useSearchParams } from 'next/navigation'
import { orderApi } from '@/lib/api'
import type { OrderListItem, PaginationMeta } from '@/lib/types'
import { ORDER_STATUS_COLOR, ORDER_STATUS_LABEL, formatDate, formatPickupTime, formatPrice } from '@/lib/utils'

const PAGE_LIMIT = 10

export default function Page() {
  return (
    <Suspense fallback={<div className="text-gray-400 text-sm">読み込み中...</div>}>
      <OrderList />
    </Suspense>
  )
}

function OrderList() {
  const searchParams = useSearchParams()
  const router = useRouter()
  const page = Math.max(1, Number(searchParams.get('page') ?? '1') || 1)

  const [data, setData] = useState<{ orders: OrderListItem[]; pagination: PaginationMeta } | null>(null)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    let cancelled = false
    void (async () => {
      try {
        const res = await orderApi.list({ page, limit: PAGE_LIMIT })
        if (!cancelled) setData(res)
      } catch (err) {
        if (!cancelled) setError(err instanceof Error ? err.message : '読み込みに失敗しました')
      }
    })()
    return () => { cancelled = true }
  }, [page])

  function goPage(p: number) {
    const url = new URL(window.location.href)
    url.searchParams.set('page', String(p))
    router.push(url.pathname + url.search)
  }

  return (
    <div className="space-y-4">
      <h1 className="text-2xl font-black">注文履歴</h1>
      {error && <p className="text-sm text-red-600">{error}</p>}

      {!data ? (
        <p className="text-gray-400 text-sm">読み込み中...</p>
      ) : data.orders.length === 0 ? (
        <div className="card p-10 text-center text-gray-500" data-testid="orders-empty">
          <div className="text-4xl mb-3">📱</div>
          <p>注文がありません</p>
          <p className="text-xs mt-1">注文は <strong>JUNC Hamburger Club</strong> アプリから</p>
        </div>
      ) : (
        <>
          <ul className="space-y-3">
            {data.orders.map((o) => (
              <li key={o.id}>
                <Link
                  href={`/mypage/orders/${o.id}`}
                  data-testid={`order-row-${o.id}`}
                  className="card p-4 flex items-center justify-between gap-3 hover:shadow-md transition-shadow"
                >
                  <div className="min-w-0 flex-1">
                    <div className="font-bold">{o.orderNumber}</div>
                    <div className="text-xs text-gray-500 mt-0.5">
                      受付: {formatDate(o.createdAt)}
                    </div>
                    {o.pickupAt && (
                      <div className="text-xs text-primary font-bold mt-0.5">
                        🕒 {formatDate(o.pickupAt)} ({formatPickupTime(o.pickupAt)})
                      </div>
                    )}
                    <div className="text-xs text-gray-500 mt-1 truncate">
                      {o.items.map((i) => `${i.burgerName} ×${i.quantity}`).join(' / ')}
                    </div>
                  </div>
                  <div className="text-right flex-shrink-0">
                    <span className={`badge ${ORDER_STATUS_COLOR[o.status]}`}>{ORDER_STATUS_LABEL[o.status]}</span>
                    <div className="font-bold text-primary mt-1">{formatPrice(o.totalAmount)}</div>
                  </div>
                </Link>
              </li>
            ))}
          </ul>

          <div className="flex items-center justify-between mt-4 text-sm">
            <button
              onClick={() => goPage(page - 1)}
              disabled={page <= 1}
              data-testid="orders-prev"
              className="btn-secondary px-4 py-2 disabled:opacity-40"
            >
              ← 前へ
            </button>
            <span className="text-gray-500" data-testid="orders-pagination">
              {data.pagination.page} / {Math.max(1, data.pagination.pages)} ページ (全 {data.pagination.total} 件)
            </span>
            <button
              onClick={() => goPage(page + 1)}
              disabled={page >= data.pagination.pages}
              data-testid="orders-next"
              className="btn-secondary px-4 py-2 disabled:opacity-40"
            >
              次へ →
            </button>
          </div>
        </>
      )}
    </div>
  )
}
