'use client'

import { use, useState } from 'react'
import { useRouter } from 'next/navigation'
import Link from 'next/link'
import { ApiError, orderApi } from '@/lib/api'
import { usePolling } from '@/hooks/usePolling'
import type { Order } from '@/lib/types'
import { ORDER_STATUS_COLOR, ORDER_STATUS_LABEL, formatDate, formatPickupTime, formatPrice } from '@/lib/utils'

const ACTIVE_STATUSES = new Set<Order['status']>(['received', 'preparing', 'ready'])
const STEPS: Array<{ status: Order['status']; label: string }> = [
  { status: 'received', label: '受付済み' },
  { status: 'preparing', label: '調理中' },
  { status: 'ready', label: '受取可能' },
  { status: 'completed', label: '完了' },
]

export default function Page({ params }: { params: Promise<{ id: string }> }) {
  const { id } = use(params)
  const router = useRouter()
  const [cancelling, setCancelling] = useState(false)
  const [cancelError, setCancelError] = useState<string | null>(null)

  // 一度 data を受けてから active 判定するため、state で記憶する
  const [lastStatus, setLastStatus] = useState<Order['status'] | null>(null)
  const active = lastStatus === null ? true : ACTIVE_STATUSES.has(lastStatus)

  // 進行中 (received/preparing/ready) の間だけポーリング。
  // completed / cancelled に遷移した後は無駄な GET を止める。
  const { data: order, error, mutate } = usePolling<Order>(
    ['/mypage-order', id],
    () => orderApi.get(id),
    { pausedByCaller: !active || cancelling },
  )

  // data 更新時に active 判定を更新 (polling 停止トリガにも)
  if (order && order.status !== lastStatus) {
    setLastStatus(order.status)
  }

  async function handleCancel() {
    if (!order || order.status !== 'received') return
    if (!window.confirm('この注文をキャンセルしますか?\n受付後のキャンセルは一度だけ可能です。')) return
    setCancelling(true)
    setCancelError(null)
    try {
      await orderApi.cancel(order.id)
      await mutate()
    } catch (err) {
      if (err instanceof ApiError) {
        setCancelError(err.message)
      } else if (err instanceof Error) {
        setCancelError(err.message)
      } else {
        setCancelError('キャンセルに失敗しました')
      }
    } finally {
      setCancelling(false)
    }
  }

  if (error && !order) {
    return (
      <div className="text-center py-10">
        <p className="text-red-600 mb-3">注文が見つかりません</p>
        <button onClick={() => router.push('/mypage/orders')} className="btn-secondary">
          一覧に戻る
        </button>
      </div>
    )
  }
  if (!order) return <p className="text-gray-400 text-sm">読み込み中...</p>

  const stepIndex = (() => {
    if (order.status === 'cancelled') return -1
    const idx = STEPS.findIndex((s) => s.status === order.status)
    return idx === -1 ? 0 : idx
  })()
  return (
    <div className="space-y-5">
      <div className="flex items-center justify-between gap-3">
        <Link href="/mypage/orders" className="text-primary text-sm hover:underline">
          ← 注文一覧に戻る
        </Link>
      </div>

      <div className="card p-5">
        <div className="flex items-start justify-between gap-3 flex-wrap mb-3">
          <div>
            <h1 className="text-xl font-black" data-testid="order-detail-number">{order.orderNumber}</h1>
            <div className="text-xs text-gray-500 mt-0.5">受付: {formatDate(order.createdAt)}</div>
          </div>
          <span className={`badge ${ORDER_STATUS_COLOR[order.status]}`} data-testid="order-detail-status">
            {ORDER_STATUS_LABEL[order.status]}
          </span>
        </div>

        {order.pickupAt && (
          <p className="text-sm text-primary font-bold mb-3">
            🕒 受け取り予定: {formatDate(order.pickupAt)} ({formatPickupTime(order.pickupAt)})
          </p>
        )}

        {/* ステータス進捗 */}
        {order.status !== 'cancelled' && (
          <div className="mt-3">
            <div className="flex items-center justify-between">
              {STEPS.map((s, i) => {
                const reached = i <= stepIndex
                return (
                  <div key={s.status} className="flex-1 flex flex-col items-center">
                    <div
                      className={`w-6 h-6 rounded-full flex items-center justify-center text-xs font-bold ${
                        reached ? 'bg-primary text-white' : 'bg-gray-200 text-gray-400'
                      }`}
                    >
                      {reached ? '✓' : i + 1}
                    </div>
                    <div className={`text-[11px] mt-1 ${reached ? 'text-primary font-bold' : 'text-gray-400'}`}>
                      {s.label}
                    </div>
                  </div>
                )
              })}
            </div>
          </div>
        )}
        {order.status === 'cancelled' && (
          <div className="text-red-600 text-sm font-bold">この注文はキャンセルされました</div>
        )}

        {/* キャンセル */}
        {order.status === 'received' && (
          <div className="mt-5 flex items-center justify-end gap-2 flex-wrap">
            {cancelError && <span className="text-xs text-red-600">{cancelError}</span>}
            <button
              onClick={handleCancel}
              disabled={cancelling}
              data-testid="order-cancel"
              className="btn-secondary text-sm px-4 py-2 disabled:opacity-50"
            >
              {cancelling ? 'キャンセル中...' : '注文をキャンセル'}
            </button>
          </div>
        )}
      </div>

      {/* 明細 */}
      <div className="card p-5">
        <h2 className="font-bold text-lg mb-3">注文内容</h2>
        <ul className="space-y-4">
          {order.items.map((item) => (
            <li key={item.id} className="border-b border-gray-100 pb-3 last:border-b-0 last:pb-0">
              <div className="flex items-start justify-between gap-3 flex-wrap">
                <div className="min-w-0 flex-1">
                  <div className="font-bold">
                    {item.burgerName} <span className="text-gray-500 font-normal">×{item.quantity}</span>
                  </div>
                  {item.options && item.options.length > 0 && (
                    <ul className="ml-4 mt-1 text-xs text-gray-500 space-y-0.5">
                      {item.options.map((o) => (
                        <li key={o.id}>
                          └ {o.groupName}: {o.optionName}
                          {o.priceDelta > 0 && ` (+${Math.round(o.priceDelta)}円)`}
                        </li>
                      ))}
                    </ul>
                  )}
                </div>
                <div className="text-right text-sm">
                  <div className="text-gray-500">単価 {formatPrice(item.unitPrice)}</div>
                  <div className="font-bold">{formatPrice(item.subtotal)}</div>
                </div>
              </div>
            </li>
          ))}
        </ul>
        <div className="flex items-center justify-between mt-4 pt-3 border-t border-gray-100 font-black text-lg">
          <span>合計</span>
          <span className="text-primary">{formatPrice(order.totalAmount)}</span>
        </div>
      </div>
    </div>
  )
}
