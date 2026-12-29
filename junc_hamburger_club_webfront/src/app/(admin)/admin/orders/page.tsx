'use client'

import { useEffect, useMemo, useRef, useState } from 'react'
import { adminOrderApi } from '@/lib/api'
import { AdminOrder, PaginationMeta } from '@/lib/types'
import { allowedNext, OrderStatus } from '@/lib/order_status'
import { formatDate, formatPickupTime, formatPrice, ORDER_STATUS_COLOR, ORDER_STATUS_LABEL, toJstDateKey } from '@/lib/utils'
import AdminSidebar from '@/components/admin/AdminSidebar'
import { usePolling } from '@/hooks/usePolling'
import { useSetNewOrderCount } from '@/components/admin/NewOrdersContext'
import { downloadCsv, toCsv } from '@/lib/csv'
import { buildCsvFilename, ordersToCsvRows } from '@/lib/order_csv'

const STATUSES = ['', 'received', 'preparing', 'ready', 'completed', 'cancelled']
const STATUS_LABELS: Record<string, string> = {
  '': '全て', received: '受付済み', preparing: '調理中',
  ready: '受取可能', completed: '完了', cancelled: 'キャンセル',
}

// 新着強調を自動解除するまでの時間 (ms)
const NEW_ORDER_HIGHLIGHT_MS = 30_000

type OrdersResponse = { orders: AdminOrder[]; pagination: PaginationMeta }

// 未ログインは proxy.ts で /admin/login に弾かれるため、ページ側で
// isAuthenticated を見て redirect する必要はない。
export default function AdminOrdersPage() {
  const [selectedStatus, setSelectedStatus] = useState('')
  const [pickupDate, setPickupDate] = useState('') // '' = 全日
  const [sort, setSort] = useState<'created_at' | 'pickup_at'>('created_at')
  const [page, setPage] = useState(1)

  // ステータス変更中 (API 呼び出し中) は定期取得を止めて一覧の並び替えを避ける
  const [isMutating, setIsMutating] = useState(false)

  const [newIds, setNewIds] = useState<Set<string>>(new Set())
  const [overdueNow, setOverdueNow] = useState<number>(() => Date.now())
  const setGlobalNewCount = useSetNewOrderCount()

  const filterKey = `${selectedStatus}|${pickupDate}|${sort}|${page}`

  // SWR polling: key に filter を含めて、変更で自動的に新しいキーに切り替え
  const { data, error, isLoading, lastUpdatedAt, mutate } = usePolling<OrdersResponse>(
    ['/admin-orders', selectedStatus, pickupDate, sort, page],
    () => adminOrderApi.list({
      status: selectedStatus || undefined,
      pickupDate: pickupDate || undefined,
      sort,
      page,
    }),
    { pausedByCaller: isMutating },
  )

  // filter / sort が変わったら 1 ページ目に戻す (他のフィルタ条件で page 2 を
  // 開いたまま別フィルタに切り替えると「存在しないページ」になり空になるため)。
  //
  // React 公式の「adjusting state during render」パターンを使う。
  // useEffect 内の setState は `react-hooks/set-state-in-effect` で禁止
  // されているため、render 中に filter 変化を検知して直接 setPage する。
  // https://react.dev/reference/react/useState#storing-information-from-previous-renders
  const filterBase = `${selectedStatus}|${pickupDate}|${sort}`
  const [prevFilterBase, setPrevFilterBase] = useState(filterBase)
  if (prevFilterBase !== filterBase) {
    setPrevFilterBase(filterBase)
    setPage(1)
  }

  // 新着検知: data の変化と filter の変化を 1 本の effect で管理する。
  // 「初回取得 or filter 変更直後」の取得は seen に全 ID を入れて新着 0 件に。
  // それ以降は seen に無い ID を newIds に追加する。
  const seenIdsRef = useRef<Set<string>>(new Set())
  const seenFilterKeyRef = useRef<string | null>(null)
  useEffect(() => {
    if (!data) return
    const ids = data.orders.map((o) => o.id)
    const filterChanged = seenFilterKeyRef.current !== filterKey
    if (filterChanged) {
      seenIdsRef.current = new Set(ids)
      seenFilterKeyRef.current = filterKey
      setNewIds(new Set()) // 前フィルタの新着をクリア
      return
    }
    const added = ids.filter((id) => !seenIdsRef.current.has(id))
    if (added.length > 0) {
      setNewIds((prev) => {
        const next = new Set(prev)
        for (const id of added) next.add(id)
        return next
      })
      for (const id of added) seenIdsRef.current.add(id)
    }
  }, [data, filterKey])

  // newIds の件数を Context に反映 (Sidebar バッジ + タブタイトル用)
  useEffect(() => {
    setGlobalNewCount(newIds.size)
  }, [newIds, setGlobalNewCount])

  // Orders ページから離れるとき (unmount) に Context をクリアする
  useEffect(() => {
    return () => setGlobalNewCount(0)
  }, [setGlobalNewCount])

  // 新着強調を 30s 後に自動解除 (newIds に入ってからの時間計測は面倒なので、
  // "newIds の集合が変化してから 30s 経ったら一括クリア" の簡易実装)
  useEffect(() => {
    if (newIds.size === 0) return
    const id = setTimeout(() => setNewIds(new Set()), NEW_ORDER_HIGHLIGHT_MS)
    return () => clearTimeout(id)
  }, [newIds])

  // overdue 判定用の now を 30s ごとに更新 (既存挙動の維持)
  useEffect(() => {
    const id = setInterval(() => setOverdueNow(Date.now()), 30_000)
    return () => clearInterval(id)
  }, [])

  async function updateStatus(orderId: string, status: string) {
    setIsMutating(true)
    try {
      await adminOrderApi.updateStatus(orderId, status)
      await mutate()
    } catch (err) {
      console.error(err)
    } finally {
      setIsMutating(false)
    }
  }

  function clearNew() {
    setNewIds(new Set())
  }

  // "受け取り時刻を過ぎても ready/completed になっていない" = 強調対象
  function isOverdue(order: AdminOrder): boolean {
    if (!order.pickupAt) return false
    if (order.status === 'ready' || order.status === 'completed' || order.status === 'cancelled') return false
    return new Date(order.pickupAt).getTime() < overdueNow
  }

  const orders = data?.orders ?? []
  const pagination = data?.pagination ?? null
  const lastUpdatedLabel = useMemo(() => {
    if (!lastUpdatedAt) return '—'
    const d = new Date(lastUpdatedAt)
    return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}:${String(d.getSeconds()).padStart(2, '0')}`
  }, [lastUpdatedAt])

  return (
    <div className="flex min-h-screen">
      <AdminSidebar />
      <main className="flex-1 p-8">
        <div className="flex items-start justify-between flex-wrap gap-3 mb-6">
          <h1 className="text-2xl font-black">注文管理</h1>
          <div className="flex items-center gap-3 text-sm">
            {newIds.size > 0 && (
              <span className="flex items-center gap-2">
                <span
                  data-testid="new-orders-indicator"
                  className="bg-yellow-100 text-yellow-800 font-bold px-2 py-1 rounded"
                >
                  ✨ 新着 {newIds.size} 件
                </span>
                <button
                  data-testid="clear-new-orders"
                  onClick={clearNew}
                  className="text-xs text-gray-500 hover:underline"
                >
                  すべて確認
                </button>
              </span>
            )}
            <span className="text-xs text-gray-500" data-testid="last-updated">
              最終更新: {lastUpdatedLabel}
            </span>
            <button
              data-testid="manual-refresh"
              onClick={() => mutate()}
              disabled={isMutating}
              className="text-xs px-2 py-1 rounded bg-gray-100 hover:bg-gray-200 disabled:opacity-50"
            >
              🔄 更新
            </button>
            <button
              data-testid="export-csv"
              onClick={() => {
                // 現在表示中 (= filter 適用後) の orders のみを CSV 化。
                // 全期間が欲しい場合は filter を外して再取得してから export する。
                if (orders.length === 0) return
                downloadCsv(buildCsvFilename(), toCsv(ordersToCsvRows(orders)))
              }}
              disabled={orders.length === 0}
              className="text-xs px-2 py-1 rounded bg-primary text-white font-bold hover:bg-primary/90 disabled:opacity-50"
              title={orders.length === 0
                ? '表示中の注文がありません'
                : `現在の ${orders.length} 件を CSV エクスポート`}
            >
              📥 CSV
            </button>
          </div>
        </div>

        {error && orders.length > 0 && (
          <div className="mb-3 text-xs text-amber-700 bg-amber-50 border border-amber-200 rounded p-2">
            ⚠️ 更新に失敗しました (次回自動再試行します)。表示中のデータは直近の取得値です。
          </div>
        )}

        {/* ステータスフィルタ */}
        <div className="flex gap-2 mb-4 flex-wrap">
          {STATUSES.map((s) => (
            <button
              key={s}
              onClick={() => setSelectedStatus(s)}
              className={`px-4 py-2 rounded-xl text-sm font-bold transition-colors ${
                selectedStatus === s ? 'bg-primary text-white' : 'bg-white text-gray-600 hover:bg-gray-100'
              }`}
            >
              {STATUS_LABELS[s]}
            </button>
          ))}
        </div>

        {/* 受け取り日フィルタ + ソート */}
        <div className="flex items-center gap-3 mb-6 flex-wrap">
          <label className="text-sm text-gray-600">受け取り日:</label>
          <input
            type="date"
            value={pickupDate}
            onChange={(e) => setPickupDate(e.target.value)}
            className="border border-gray-200 rounded-lg px-3 py-1.5 text-sm"
          />
          {pickupDate && (
            <button onClick={() => setPickupDate('')} className="text-xs text-gray-500 hover:underline">
              クリア
            </button>
          )}
          <button
            onClick={() => setPickupDate(toJstDateKey())}
            className="text-xs px-2 py-1 bg-gray-100 rounded hover:bg-gray-200"
          >
            本日
          </button>
          <span className="mx-2 text-gray-300">|</span>
          <label className="text-sm text-gray-600">並び順:</label>
          <select
            value={sort}
            onChange={(e) => setSort(e.target.value as 'created_at' | 'pickup_at')}
            className="border border-gray-200 rounded-lg px-3 py-1.5 text-sm"
          >
            <option value="created_at">受付時刻 (新しい順)</option>
            <option value="pickup_at">受け取り時刻 (早い順)</option>
          </select>
        </div>

        {isLoading && orders.length === 0 ? (
          <div className="text-center py-20 text-gray-400">読み込み中...</div>
        ) : error && orders.length === 0 ? (
          <div className="text-center py-20">
            <p className="text-red-600 mb-2">読み込みに失敗しました</p>
            <button onClick={() => mutate()} className="btn-primary px-4 py-2 text-sm">
              再試行
            </button>
          </div>
        ) : (
          <div className="space-y-4">
            {orders.map((order) => {
              const overdue = isOverdue(order)
              const isNew = newIds.has(order.id)
              return (
                <div
                  key={order.id}
                  data-testid={`order-card-${order.id}`}
                  data-new={isNew ? '1' : '0'}
                  className={`card p-5 ${
                    isNew
                      ? 'bg-yellow-50 border-2 border-yellow-300'
                      : overdue
                        ? 'bg-red-50 border-2 border-red-300'
                        : ''
                  }`}
                >
                  <div className="flex items-start justify-between gap-4 flex-wrap">
                    <div>
                      <div className="font-bold text-lg flex items-center gap-2">
                        {order.orderNumber}
                        {isNew && <span className="badge bg-yellow-200 text-yellow-900 text-xs">✨ 新着</span>}
                      </div>
                      <div className="text-sm text-gray-500">
                        {order.userName} ({order.userEmail})
                      </div>
                      <div className="text-sm text-gray-400 mt-1">
                        受付: {formatDate(order.createdAt)}
                      </div>
                      {order.pickupAt && (
                        <div className={`text-sm mt-1 font-bold ${overdue ? 'text-red-600' : 'text-primary'}`}>
                          🕒 受け取り予定: {formatDate(order.pickupAt)} ({formatPickupTime(order.pickupAt)})
                          {overdue && <span className="ml-2 text-xs">超過</span>}
                        </div>
                      )}
                    </div>
                    <div className="text-right">
                      <div className="font-black text-xl text-primary">{formatPrice(order.totalAmount)}</div>
                      <span className={`badge ${ORDER_STATUS_COLOR[order.status]} mt-1`}>
                        {ORDER_STATUS_LABEL[order.status]}
                      </span>
                    </div>
                  </div>

                  <div className="mt-3 text-sm text-gray-600 space-y-1">
                    {(order.items ?? []).map((item) => (
                      <div key={item.id}>
                        <span className="font-semibold">{item.burgerName} ×{item.quantity}</span>
                        {item.options && item.options.length > 0 && (
                          <ul className="ml-4 text-xs text-gray-500">
                            {item.options.map((o) => (
                              <li key={o.id}>
                                └ {o.groupName}: {o.optionName}
                                {o.priceDelta > 0 && ` (+${Math.round(o.priceDelta)}円)`}
                              </li>
                            ))}
                          </ul>
                        )}
                      </div>
                    ))}
                  </div>

                  <div className="mt-3 flex gap-2 flex-wrap">
                    {allowedNext(order.status as OrderStatus).map((s) => (
                      <button
                        key={s}
                        data-testid={`status-btn-${s}`}
                        onClick={() => updateStatus(order.id, s)}
                        disabled={isMutating}
                        className="px-3 py-1 rounded-lg text-xs font-bold transition-colors bg-white border border-gray-200 hover:border-primary hover:text-primary disabled:opacity-50"
                      >
                        → {STATUS_LABELS[s]}
                      </button>
                    ))}
                    {allowedNext(order.status as OrderStatus).length === 0 && (
                      <span className="text-xs text-gray-400">終端ステータス</span>
                    )}
                  </div>
                </div>
              )
            })}
            {orders.length === 0 && (
              <div className="text-center py-20 text-gray-400">注文がありません</div>
            )}

            {pagination && pagination.pages > 1 && (
              <div className="mt-2 flex items-center justify-between text-sm">
                <span className="text-gray-500" data-testid="orders-pagination-info">
                  {pagination.page} / {pagination.pages} ページ (全 {pagination.total} 件)
                </span>
                <div className="flex gap-2">
                  <button
                    data-testid="orders-prev-page"
                    onClick={() => setPage((p) => Math.max(1, p - 1))}
                    disabled={pagination.page <= 1 || isMutating}
                    className="px-3 py-1 rounded-lg bg-gray-100 hover:bg-gray-200 disabled:opacity-40 disabled:cursor-not-allowed"
                  >
                    ← 前のページ
                  </button>
                  <button
                    data-testid="orders-next-page"
                    onClick={() => setPage((p) => Math.min(pagination.pages, p + 1))}
                    disabled={pagination.page >= pagination.pages || isMutating}
                    className="px-3 py-1 rounded-lg bg-gray-100 hover:bg-gray-200 disabled:opacity-40 disabled:cursor-not-allowed"
                  >
                    次のページ →
                  </button>
                </div>
              </div>
            )}
          </div>
        )}
      </main>
    </div>
  )
}
