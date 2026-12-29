'use client'

import { useEffect, useState, useCallback } from 'react'
import Image from 'next/image'
import Link from 'next/link'
import { adminBurgerApi } from '@/lib/api'
import { Burger, PaginationMeta } from '@/lib/types'
import { formatPrice, resolveBurgerImage } from '@/lib/utils'
import AdminSidebar from '@/components/admin/AdminSidebar'

export default function AdminBurgersPage() {
  const [burgers, setBurgers] = useState<Burger[]>([])
  const [pagination, setPagination] = useState<PaginationMeta | null>(null)
  const [page, setPage] = useState(1)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const fetchBurgers = useCallback(async () => {
    try {
      setError(null)
      const result = await adminBurgerApi.list(page)
      setBurgers(result.burgers)
      setPagination(result.pagination)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'バーガー一覧の取得に失敗しました')
    } finally {
      setLoading(false)
    }
  }, [page])

  useEffect(() => {
    let cancelled = false
    void (async () => { if (!cancelled) await fetchBurgers() })()
    return () => { cancelled = true }
  }, [fetchBurgers])

  // 件数ヘッダは API の pagination.total を優先 (page=1 の表示件数 20 より正確)。
  // pagination がまだ無い初回だけ暫定で burgers.length を使う。
  const totalLabel = pagination ? pagination.total : burgers.length

  async function toggleAvailability(id: string) {
    try {
      await adminBurgerApi.toggleAvailability(id)
      await fetchBurgers()
    } catch (err) {
      setError(err instanceof Error ? err.message : '販売状態の切替に失敗しました')
    }
  }

  async function deleteBurger(id: string, name: string) {
    if (!confirm(`「${name}」を削除しますか？`)) return
    try {
      await adminBurgerApi.delete(id)
      await fetchBurgers()
    } catch (err) {
      setError(err instanceof Error ? err.message : '削除に失敗しました')
    }
  }

  return (
    <div className="flex min-h-screen">
      <AdminSidebar />
      <main className="flex-1 p-8">
        <div className="flex items-center justify-between mb-6">
          <h1 className="text-2xl font-black">バーガー管理</h1>
          <div className="flex items-center gap-3">
            <span className="text-gray-500 text-sm" data-testid="burgers-total">全 {totalLabel} 品</span>
            <Link
              href="/admin/burgers/new"
              data-testid="create-burger"
              className="px-4 py-2 rounded-xl bg-primary text-white text-sm font-bold hover:bg-primary/90"
            >
              ＋ 新規バーガー
            </Link>
          </div>
        </div>

        {error && (
          <div className="mb-4 text-sm text-red-700 bg-red-50 border border-red-200 rounded p-3" data-testid="burgers-error">
            ⚠️ {error}
          </div>
        )}

        {loading ? (
          <div className="text-center py-20 text-gray-400">読み込み中...</div>
        ) : (
          <>
          <div className="card overflow-hidden">
            <table className="w-full text-sm">
              <thead className="bg-gray-50 text-gray-500 text-xs uppercase">
                <tr>
                  <th className="text-left px-4 py-3">商品</th>
                  <th className="text-left px-4 py-3 hidden md:table-cell">カテゴリ</th>
                  <th className="text-right px-4 py-3">価格</th>
                  <th className="text-center px-4 py-3">評価</th>
                  <th className="text-center px-4 py-3">状態</th>
                  <th className="text-center px-4 py-3">操作</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-100">
                {burgers.map((burger) => (
                  <tr key={burger.id} className="hover:bg-gray-50">
                    <td className="px-4 py-3">
                      <div className="flex items-center gap-3">
                        <div className="relative w-10 h-10 rounded-lg overflow-hidden bg-gray-100 flex-shrink-0">
                          {resolveBurgerImage(burger.id, burger.imageUrl) ? (
                            <Image src={resolveBurgerImage(burger.id, burger.imageUrl)!} alt={burger.name} fill sizes="40px" className="object-cover" />
                          ) : (
                            <div className="flex items-center justify-center h-full text-lg">🍔</div>
                          )}
                        </div>
                        <div>
                          <div className="font-bold">{burger.name}</div>
                          {burger.isPopular && (
                            <span className="badge bg-primary-light text-primary text-xs">人気</span>
                          )}
                        </div>
                      </div>
                    </td>
                    <td className="px-4 py-3 hidden md:table-cell text-gray-500">
                      {burger.categoryEmoji} {burger.categoryName}
                    </td>
                    <td className="px-4 py-3 text-right font-bold text-primary">
                      {formatPrice(burger.price)}
                    </td>
                    <td className="px-4 py-3 text-center text-gray-600">
                      ⭐ {burger.rating.toFixed(1)}
                    </td>
                    <td className="px-4 py-3 text-center">
                      <span className={`badge ${burger.isAvailable ? 'bg-green-100 text-green-700' : 'bg-red-100 text-red-700'}`}>
                        {burger.isAvailable ? '販売中' : '停止中'}
                      </span>
                    </td>
                    <td className="px-4 py-3">
                      <div className="flex items-center justify-center gap-2 flex-wrap">
                        <Link
                          href={`/admin/burgers/${burger.id}/edit`}
                          data-testid={`edit-burger-${burger.id}`}
                          className="px-2 py-1 text-xs rounded-lg bg-gray-100 hover:bg-gray-200 font-medium"
                        >
                          編集
                        </Link>
                        <Link
                          href={`/admin/burgers/${burger.id}/options`}
                          className="px-2 py-1 text-xs rounded-lg bg-primary-light text-primary-dark hover:bg-primary hover:text-white font-medium"
                        >
                          オプション
                        </Link>
                        <button
                          onClick={() => toggleAvailability(burger.id)}
                          className="px-2 py-1 text-xs rounded-lg bg-gray-100 hover:bg-gray-200 font-medium"
                        >
                          {burger.isAvailable ? '停止' : '再開'}
                        </button>
                        <button
                          onClick={() => deleteBurger(burger.id, burger.name)}
                          className="px-2 py-1 text-xs rounded-lg bg-red-50 text-red-600 hover:bg-red-100 font-medium"
                        >
                          削除
                        </button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          {pagination && pagination.pages > 1 && (
            <div className="mt-4 flex items-center justify-between text-sm">
              <span className="text-gray-500" data-testid="burgers-pagination-info">
                {pagination.page} / {pagination.pages} ページ (全 {pagination.total} 品)
              </span>
              <div className="flex gap-2">
                <button
                  data-testid="burgers-prev-page"
                  onClick={() => setPage((p) => Math.max(1, p - 1))}
                  disabled={pagination.page <= 1}
                  className="px-3 py-1 rounded-lg bg-gray-100 hover:bg-gray-200 disabled:opacity-40 disabled:cursor-not-allowed"
                >
                  ← 前のページ
                </button>
                <button
                  data-testid="burgers-next-page"
                  onClick={() => setPage((p) => Math.min(pagination.pages, p + 1))}
                  disabled={pagination.page >= pagination.pages}
                  className="px-3 py-1 rounded-lg bg-gray-100 hover:bg-gray-200 disabled:opacity-40 disabled:cursor-not-allowed"
                >
                  次のページ →
                </button>
              </div>
            </div>
          )}
          </>
        )}
      </main>
    </div>
  )
}
