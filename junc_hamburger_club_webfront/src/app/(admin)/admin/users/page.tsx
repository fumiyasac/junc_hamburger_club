'use client'

import { useCallback, useEffect, useState } from 'react'
import { adminUserApi } from '@/lib/api'
import { AdminUser, PaginationMeta } from '@/lib/types'
import { formatDate } from '@/lib/utils'
import AdminSidebar from '@/components/admin/AdminSidebar'

export default function AdminUsersPage() {
  const [users, setUsers] = useState<AdminUser[]>([])
  const [pagination, setPagination] = useState<PaginationMeta | null>(null)
  const [page, setPage] = useState(1)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const fetchUsers = useCallback(async () => {
    try {
      setError(null)
      const result = await adminUserApi.list(page)
      setUsers(result.users)
      setPagination(result.pagination)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'ユーザー一覧の取得に失敗しました')
    } finally {
      setLoading(false)
    }
  }, [page])

  useEffect(() => {
    let cancelled = false
    void (async () => { if (!cancelled) await fetchUsers() })()
    return () => { cancelled = true }
  }, [fetchUsers])

  async function toggleUser(id: string) {
    try {
      await adminUserApi.toggle(id)
      await fetchUsers()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'ユーザーの有効/無効切替に失敗しました')
    }
  }

  // ページ総件数 (API `pagination.total`)。pagination がまだ無い初回だけ
  // users.length を暫定表示に使う。
  const totalLabel = pagination ? pagination.total : users.length

  return (
    <div className="flex min-h-screen">
      <AdminSidebar />
      <main className="flex-1 p-8">
        <div className="flex items-center justify-between mb-6">
          <h1 className="text-2xl font-black">ユーザー管理</h1>
          <span className="text-gray-500 text-sm" data-testid="users-total">全 {totalLabel} 人</span>
        </div>

        {error && (
          <div className="mb-4 text-sm text-red-700 bg-red-50 border border-red-200 rounded p-3" data-testid="users-error">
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
                    <th className="text-left px-4 py-3">ユーザー</th>
                    <th className="text-left px-4 py-3 hidden md:table-cell">メール</th>
                    <th className="text-left px-4 py-3 hidden lg:table-cell">登録日</th>
                    <th className="text-center px-4 py-3">状態</th>
                    <th className="text-center px-4 py-3">操作</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-100">
                  {users.map((user) => (
                    <tr key={user.id} className="hover:bg-gray-50">
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-3">
                          <div className="w-8 h-8 bg-primary-light rounded-full flex items-center justify-center text-primary font-bold flex-shrink-0">
                            {user.name.charAt(0)}
                          </div>
                          <span className="font-medium">{user.name}</span>
                        </div>
                      </td>
                      <td className="px-4 py-3 hidden md:table-cell text-gray-500">{user.email}</td>
                      <td className="px-4 py-3 hidden lg:table-cell text-gray-500">
                        {formatDate(user.createdAt)}
                      </td>
                      <td className="px-4 py-3 text-center">
                        <span className={`badge ${user.isActive ? 'bg-green-100 text-green-700' : 'bg-red-100 text-red-700'}`}>
                          {user.isActive ? '有効' : '無効'}
                        </span>
                      </td>
                      <td className="px-4 py-3 text-center">
                        <button
                          onClick={() => toggleUser(user.id)}
                          className="px-3 py-1 text-xs rounded-lg bg-gray-100 hover:bg-gray-200 font-medium"
                        >
                          {user.isActive ? '無効化' : '有効化'}
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            {pagination && pagination.pages > 1 && (
              <div className="mt-4 flex items-center justify-between text-sm">
                <span className="text-gray-500" data-testid="users-pagination-info">
                  {pagination.page} / {pagination.pages} ページ (全 {pagination.total} 人)
                </span>
                <div className="flex gap-2">
                  <button
                    data-testid="users-prev-page"
                    onClick={() => setPage((p) => Math.max(1, p - 1))}
                    disabled={pagination.page <= 1}
                    className="px-3 py-1 rounded-lg bg-gray-100 hover:bg-gray-200 disabled:opacity-40 disabled:cursor-not-allowed"
                  >
                    ← 前のページ
                  </button>
                  <button
                    data-testid="users-next-page"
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
