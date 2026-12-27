'use client'

import { useEffect, useState } from 'react'
import { useParams, useRouter } from 'next/navigation'
import AdminSidebar from '@/components/admin/AdminSidebar'
import BurgerForm, { BurgerFormState } from '@/components/admin/BurgerForm'
import { adminBurgerApi } from '@/lib/api'
import type { Burger } from '@/lib/types'

/**
 * `GET /admin/burgers/:id` の返却 shape (Burger) を Form state に変換。
 * - imageUrl / calories は nullable なので '' / null に正規化
 * - ingredients / tags は配列をそのまま
 */
function toFormState(b: Burger): BurgerFormState {
  return {
    categoryId: b.categoryId,
    name: b.name,
    description: b.description,
    price: b.price,
    imageUrl: b.imageUrl ?? '',
    isPopular: b.isPopular,
    calories: b.calories ?? null,
    ingredients: b.ingredients ?? [],
    tags: b.tags ?? [],
  }
}

export default function AdminBurgerEditPage() {
  const params = useParams<{ id: string }>()
  const router = useRouter()
  const [initial, setInitial] = useState<BurgerFormState | null>(null)
  const [loadError, setLoadError] = useState<string | null>(null)

  useEffect(() => {
    let cancelled = false
    void (async () => {
      try {
        setLoadError(null)
        const burger = await adminBurgerApi.get(params.id)
        if (!cancelled) setInitial(toFormState(burger))
      } catch (err) {
        if (!cancelled) setLoadError(err instanceof Error ? err.message : 'バーガー情報の取得に失敗しました')
      }
    })()
    return () => { cancelled = true }
  }, [params.id])

  return (
    <div className="flex min-h-screen">
      <AdminSidebar />
      <main className="flex-1 p-8">
        <div className="flex items-center gap-3 mb-6">
          <a href="/admin/burgers" className="text-sm text-gray-500 hover:text-gray-700">
            ← バーガー管理
          </a>
          <h1 className="text-2xl font-black">バーガー編集</h1>
        </div>

        {loadError ? (
          <div className="card p-6 max-w-2xl">
            <p className="text-red-600 mb-3" data-testid="burger-edit-load-error">⚠️ {loadError}</p>
            <a href="/admin/burgers" className="btn-primary px-4 py-2 text-sm inline-block">
              一覧に戻る
            </a>
          </div>
        ) : !initial ? (
          <div className="text-center py-20 text-gray-400">読み込み中...</div>
        ) : (
          <BurgerForm
            initial={initial}
            cancelHref="/admin/burgers"
            submitLabel="更新する"
            onSubmit={async (payload) => {
              await adminBurgerApi.update(params.id, payload)
              router.push('/admin/burgers')
            }}
          />
        )}
      </main>
    </div>
  )
}

