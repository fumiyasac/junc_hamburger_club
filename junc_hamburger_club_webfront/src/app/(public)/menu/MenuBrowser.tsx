'use client'

import { useMemo, useState } from 'react'
import Image from 'next/image'
import Link from 'next/link'
import { formatPrice, resolveBurgerImage } from '@/lib/utils'
import type { Burger, Category } from '@/lib/types'

/**
 * メニュー画面のクライアント側本体。
 * - keyword 検索 (name / description / tags で case-insensitive 包含一致)
 * - カテゴリ chip でフィルタ (「すべて」+ 各カテゴリ)
 * - 結果はカテゴリごとに grouping して表示 (フィルタ適用後の件数が 0 の
 *   カテゴリは非表示)
 *
 * SSR データ (burgers / categories) は親 (page.tsx) で fetch して props で
 * 受ける。これにより ISR (`revalidate = 60`) を維持しつつ、filter 部分だけ
 * クライアントで動かす。
 */
export default function MenuBrowser({
  burgers,
  categories,
}: {
  burgers: Burger[]
  categories: Category[]
}) {
  const [keyword, setKeyword] = useState('')
  const [categoryId, setCategoryId] = useState<string | null>(null)

  const filtered = useMemo(() => {
    const kw = keyword.trim().toLowerCase()
    return burgers.filter((b) => {
      if (categoryId && b.categoryId !== categoryId) return false
      if (kw === '') return true
      if (b.name.toLowerCase().includes(kw)) return true
      if (b.description.toLowerCase().includes(kw)) return true
      if (Array.isArray(b.tags) && b.tags.some((t) => t.toLowerCase().includes(kw))) return true
      return false
    })
  }, [burgers, categoryId, keyword])

  return (
    <div className="max-w-6xl mx-auto px-4 py-10">
      <h1 className="text-3xl font-black mb-2">メニュー</h1>
      <p className="text-gray-500 mb-6" data-testid="menu-count">
        {filtered.length} / 全 {burgers.length} 品
      </p>

      {/* キーワード検索 */}
      <div className="mb-4">
        <label className="block text-sm font-semibold text-gray-700 mb-1">
          🔍 キーワードで絞り込む
        </label>
        <input
          data-testid="menu-search"
          type="text"
          value={keyword}
          onChange={(e) => setKeyword(e.target.value)}
          placeholder="バーガー名 / 説明 / タグで検索..."
          className="w-full border border-gray-200 rounded-xl px-4 py-2 focus:outline-none focus:border-primary"
        />
      </div>

      {/* カテゴリ chip */}
      <div className="flex gap-2 mb-8 flex-wrap">
        <button
          data-testid="menu-category-all"
          onClick={() => setCategoryId(null)}
          className={`px-4 py-2 rounded-xl text-sm font-bold transition-colors ${
            categoryId === null ? 'bg-primary text-white' : 'bg-white text-gray-600 hover:bg-gray-100 border border-gray-200'
          }`}
        >
          🍔 すべて
        </button>
        {categories.map((c) => (
          <button
            key={c.id}
            data-testid={`menu-category-${c.id}`}
            onClick={() => setCategoryId(c.id)}
            className={`px-4 py-2 rounded-xl text-sm font-bold transition-colors ${
              categoryId === c.id ? 'bg-primary text-white' : 'bg-white text-gray-600 hover:bg-gray-100 border border-gray-200'
            }`}
          >
            {c.emoji} {c.name}
          </button>
        ))}
      </div>

      {/* 結果: カテゴリ毎に grouping (選択カテゴリ 1 つの時も見出しは出す) */}
      {categories.map((cat) => {
        const catBurgers = filtered.filter((b) => b.categoryId === cat.id)
        if (catBurgers.length === 0) return null
        return (
          <div key={cat.id} className="mb-12">
            <h2 className="text-2xl font-black mb-6 flex items-center gap-2">
              <span>{cat.emoji}</span>
              <span>{cat.name}</span>
              <span className="text-sm text-gray-400 font-normal">({catBurgers.length})</span>
            </h2>
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-5">
              {catBurgers.map((burger) => (
                <MenuCard key={burger.id} burger={burger} />
              ))}
            </div>
          </div>
        )
      })}

      {filtered.length === 0 && (
        <div className="text-center py-20 text-gray-400" data-testid="menu-empty">
          <div className="text-5xl mb-4">🔍</div>
          <p className="mb-1">該当するバーガーが見つかりませんでした</p>
          <p className="text-xs">別のキーワード / カテゴリをお試しください</p>
        </div>
      )}
    </div>
  )
}

function MenuCard({ burger }: { burger: Burger }) {
  return (
    <Link href={`/menu/${burger.id}`} className="card hover:shadow-lg transition-shadow group flex flex-col">
      <div className="relative h-44 bg-gray-100 flex-shrink-0">
        {resolveBurgerImage(burger.id, burger.imageUrl) ? (
          <Image
            src={resolveBurgerImage(burger.id, burger.imageUrl)!}
            alt={burger.name}
            fill
            sizes="(min-width: 1024px) 384px, (min-width: 640px) 50vw, 100vw"
            className="object-cover group-hover:scale-105 transition-transform duration-300"
          />
        ) : (
          <div className="flex items-center justify-center h-full text-5xl">🍔</div>
        )}
        {!burger.isAvailable && (
          <div className="absolute inset-0 bg-black/50 flex items-center justify-center">
            <span className="text-white font-bold">現在品切れ</span>
          </div>
        )}
        {burger.isPopular && (
          <span className="absolute top-2 left-2 badge bg-primary text-white">人気</span>
        )}
      </div>
      <div className="p-4 flex flex-col flex-1">
        <h3 className="font-bold text-base mb-1 line-clamp-2 flex-1">{burger.name}</h3>
        <p className="text-gray-400 text-xs mb-3 line-clamp-2">{burger.description}</p>
        <div className="flex items-center justify-between mt-auto">
          <span className="text-primary font-black text-lg">{formatPrice(burger.price)}</span>
          <div className="flex items-center gap-0.5 text-xs text-gray-400">
            <span>⭐ {burger.rating.toFixed(1)}</span>
          </div>
        </div>
        {burger.calories && (
          <div className="text-xs text-gray-400 mt-1">{burger.calories} kcal</div>
        )}
      </div>
    </Link>
  )
}
