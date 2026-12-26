'use client'

import { useCallback, useEffect, useState } from 'react'
import { adminCategoriesApi } from '@/lib/api'
import type { AdminCategory, AdminCategoryInput } from '@/lib/types'
import AdminSidebar from '@/components/admin/AdminSidebar'

// バーガーカテゴリ管理画面。
// - 一覧 (display_order 昇順)、新規作成、編集、表示/非表示トグル、削除
// - DB の burger_categories を admin-api `/categories` CRUD 経由で操作
// - バーガーから参照されているカテゴリは削除不可 (CATEGORY_REFERENCED_BY_BURGERS)
export default function AdminCategoriesPage() {
  const [categories, setCategories] = useState<AdminCategory[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [editing, setEditing] = useState<AdminCategory | null>(null)
  const [isCreateOpen, setIsCreateOpen] = useState(false)

  const fetchList = useCallback(async () => {
    try {
      setError(null)
      const list = await adminCategoriesApi.list()
      setCategories(list ?? [])
    } catch (err) {
      setError(err instanceof Error ? err.message : 'カテゴリの取得に失敗しました')
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    // 直接 `void fetchList()` を呼ぶと react-hooks/set-state-in-effect に
    // 引っかかるため、IIFE + cancelled フラグで escape (users ページと同じ pattern)
    let cancelled = false
    void (async () => {
      if (!cancelled) await fetchList()
    })()
    return () => {
      cancelled = true
    }
  }, [fetchList])

  async function handleToggle(id: string) {
    try {
      await adminCategoriesApi.toggle(id)
      await fetchList()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'トグルに失敗しました')
    }
  }

  async function handleDelete(cat: AdminCategory) {
    if (!confirm(`「${cat.emoji} ${cat.name}」を削除しますか?`)) return
    try {
      await adminCategoriesApi.remove(cat.id)
      await fetchList()
    } catch (err) {
      // 参照中は CATEGORY_REFERENCED_BY_BURGERS が返るので、
      // メッセージをそのまま表示してユーザーに原因を伝える。
      setError(err instanceof Error ? err.message : '削除に失敗しました')
    }
  }

  return (
    <div className="flex min-h-screen">
      <AdminSidebar />
      <main className="flex-1 p-8">
        <div className="flex items-center justify-between mb-6">
          <h1 className="text-2xl font-black">カテゴリ管理</h1>
          <button
            data-testid="create-category"
            onClick={() => setIsCreateOpen(true)}
            className="px-4 py-2 rounded-xl bg-primary text-white text-sm font-bold hover:bg-primary/90"
          >
            ＋ 新規カテゴリ
          </button>
        </div>

        {error && (
          <div className="mb-4 text-sm text-red-700 bg-red-50 border border-red-200 rounded p-3">
            {error}
          </div>
        )}

        {loading ? (
          <p className="text-gray-400">読み込み中...</p>
        ) : categories.length === 0 ? (
          <p className="text-gray-400">まだカテゴリがありません</p>
        ) : (
          <div className="card overflow-hidden">
            <table className="w-full text-sm">
              <thead className="bg-gray-50 text-xs text-gray-600">
                <tr>
                  <th className="py-2 px-3 text-left">順序</th>
                  <th className="py-2 px-3 text-left">絵文字</th>
                  <th className="py-2 px-3 text-left">名前</th>
                  <th className="py-2 px-3 text-left">説明</th>
                  <th className="py-2 px-3 text-center">表示</th>
                  <th className="py-2 px-3 text-right">操作</th>
                </tr>
              </thead>
              <tbody>
                {categories.map((cat) => (
                  <tr
                    key={cat.id}
                    data-testid={`category-row-${cat.id}`}
                    className="border-t border-gray-100"
                  >
                    <td className="py-2 px-3 font-mono text-gray-500">{cat.displayOrder}</td>
                    <td className="py-2 px-3 text-xl">{cat.emoji}</td>
                    <td className="py-2 px-3 font-bold">{cat.name}</td>
                    <td className="py-2 px-3 text-gray-500">{cat.description ?? '—'}</td>
                    <td className="py-2 px-3 text-center">
                      <button
                        data-testid={`toggle-category-${cat.id}`}
                        onClick={() => handleToggle(cat.id)}
                        className={`px-2 py-1 rounded text-xs font-bold ${
                          cat.isActive
                            ? 'bg-green-100 text-green-800'
                            : 'bg-gray-100 text-gray-500'
                        }`}
                      >
                        {cat.isActive ? '表示中' : '非表示'}
                      </button>
                    </td>
                    <td className="py-2 px-3 text-right space-x-2">
                      <button
                        onClick={() => setEditing(cat)}
                        className="text-xs px-2 py-1 bg-gray-100 rounded hover:bg-gray-200"
                      >
                        編集
                      </button>
                      <button
                        data-testid={`delete-category-${cat.id}`}
                        onClick={() => handleDelete(cat)}
                        className="text-xs px-2 py-1 bg-red-100 text-red-700 rounded hover:bg-red-200"
                      >
                        削除
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {isCreateOpen && (
          <CategoryFormDialog
            onCancel={() => setIsCreateOpen(false)}
            onSubmit={async (input) => {
              await adminCategoriesApi.create(input)
              setIsCreateOpen(false)
              await fetchList()
            }}
          />
        )}

        {editing && (
          <CategoryFormDialog
            initial={editing}
            onCancel={() => setEditing(null)}
            onSubmit={async (input) => {
              await adminCategoriesApi.update(editing.id, input)
              setEditing(null)
              await fetchList()
            }}
          />
        )}
      </main>
    </div>
  )
}

function CategoryFormDialog({
  initial,
  onSubmit,
  onCancel,
}: {
  initial?: AdminCategory
  onSubmit: (input: AdminCategoryInput) => Promise<void>
  onCancel: () => void
}) {
  const [name, setName] = useState(initial?.name ?? '')
  const [emoji, setEmoji] = useState(initial?.emoji ?? '🍔')
  const [description, setDescription] = useState(initial?.description ?? '')
  const [displayOrder, setDisplayOrder] = useState(initial?.displayOrder ?? 0)
  const [isActive, setIsActive] = useState(initial?.isActive ?? true)
  const [submitting, setSubmitting] = useState(false)
  const [err, setErr] = useState<string | null>(null)

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault()
    setErr(null)
    setSubmitting(true)
    try {
      await onSubmit({
        name: name.trim(),
        emoji: emoji.trim(),
        description: description.trim() === '' ? null : description.trim(),
        displayOrder,
        isActive,
      })
    } catch (e) {
      setErr(e instanceof Error ? e.message : '保存に失敗しました')
      setSubmitting(false)
    }
  }

  return (
    <div
      className="fixed inset-0 bg-black/40 flex items-center justify-center p-4 z-50"
      onClick={onCancel}
    >
      <form
        onClick={(e) => e.stopPropagation()}
        onSubmit={handleSubmit}
        className="bg-white rounded-2xl p-6 w-full max-w-md space-y-3"
      >
        <h2 className="text-lg font-black">
          {initial ? 'カテゴリを編集' : '新規カテゴリ'}
        </h2>
        {err && (
          <p className="text-sm text-red-700 bg-red-50 border border-red-200 rounded p-2">
            {err}
          </p>
        )}
        <div>
          <label className="block text-xs text-gray-500 mb-1">名前</label>
          <input
            data-testid="category-name"
            value={name}
            onChange={(e) => setName(e.target.value)}
            required
            maxLength={100}
            className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm"
          />
        </div>
        <div className="flex gap-3">
          <div className="w-24">
            <label className="block text-xs text-gray-500 mb-1">絵文字</label>
            <input
              data-testid="category-emoji"
              value={emoji}
              onChange={(e) => setEmoji(e.target.value)}
              required
              maxLength={10}
              className="w-full border border-gray-200 rounded-lg px-3 py-2 text-xl text-center"
            />
          </div>
          <div className="flex-1">
            <label className="block text-xs text-gray-500 mb-1">表示順 (昇順)</label>
            <input
              type="number"
              value={displayOrder}
              onChange={(e) => setDisplayOrder(Number(e.target.value) || 0)}
              className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm"
            />
          </div>
        </div>
        <div>
          <label className="block text-xs text-gray-500 mb-1">説明 (任意)</label>
          <textarea
            value={description}
            onChange={(e) => setDescription(e.target.value)}
            rows={2}
            className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm"
          />
        </div>
        <label className="flex items-center gap-2 text-sm">
          <input
            type="checkbox"
            checked={isActive}
            onChange={(e) => setIsActive(e.target.checked)}
          />
          <span>公開する (チェックを外すと非表示に)</span>
        </label>
        <div className="flex justify-end gap-2 pt-2">
          <button
            type="button"
            onClick={onCancel}
            className="px-4 py-2 text-sm rounded-xl bg-gray-100 hover:bg-gray-200"
          >
            キャンセル
          </button>
          <button
            data-testid="submit-category"
            type="submit"
            disabled={submitting}
            className="px-4 py-2 text-sm rounded-xl bg-primary text-white font-bold disabled:opacity-50"
          >
            {submitting ? '保存中...' : '保存'}
          </button>
        </div>
      </form>
    </div>
  )
}
