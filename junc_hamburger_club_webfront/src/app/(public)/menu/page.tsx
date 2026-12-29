import { burgerApi } from '@/lib/api'
import type { Category } from '@/lib/types'
import MenuBrowser from './MenuBrowser'

// RSC でデータ fetch + ISR 60s。filter / 検索はクライアント側 (MenuBrowser) で処理。
// 20 品前後の small data なので client に全件渡しても問題なし。
export const revalidate = 60

async function getData() {
  const [burgersResult, categories] = await Promise.all([
    burgerApi.list({ limit: '100' }).catch(() => ({
      burgers: [],
      pagination: { total: 0, page: 1, limit: 100, pages: 1 },
    })),
    burgerApi.categories().catch(() => [] as Category[]),
  ])
  return { burgers: burgersResult.burgers, categories }
}

export default async function MenuPage() {
  const { burgers, categories } = await getData()

  if (burgers.length === 0) {
    return (
      <div className="max-w-6xl mx-auto px-4 py-20 text-center text-gray-400">
        <div className="text-5xl mb-4">🍔</div>
        <p>メニューを読み込み中...</p>
      </div>
    )
  }

  return <MenuBrowser burgers={burgers} categories={categories} />
}
