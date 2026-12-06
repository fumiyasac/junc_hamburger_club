'use client'

import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from 'react'

// 「新着注文の件数」を admin layout 全体で共有する軽量 Context。
//
// - Orders ページがポーリング結果に応じて setNewOrderCount(n) / clear() を呼ぶ
// - AdminSidebar は newOrderCount を読み取ってバッジを表示する
// - document.title も Provider 側で `(N) 注文管理 | JUNC Admin` 的に書き換える
//   (Orders ページ以外を開いているときも気づけるように)

interface NewOrdersContextValue {
  newOrderCount: number
  setNewOrderCount: (n: number) => void
}

const NewOrdersContext = createContext<NewOrdersContextValue | null>(null)

export function NewOrdersProvider({ children }: { children: ReactNode }) {
  const [newOrderCount, setNewOrderCount] = useState(0)

  // タブタイトル更新 (Orders ページ以外でも気づけるよう Provider 側に置く)
  useEffect(() => {
    if (typeof document === 'undefined') return
    const base = 'JUNC Admin'
    document.title = newOrderCount > 0 ? `(${newOrderCount}) ${base}` : base
    return () => {
      // unmount 時 (admin → 公開サイト遷移など) にタイトルを戻す
      document.title = base
    }
  }, [newOrderCount])

  return (
    <NewOrdersContext.Provider value={{ newOrderCount, setNewOrderCount }}>
      {children}
    </NewOrdersContext.Provider>
  )
}

export function useNewOrders(): NewOrdersContextValue {
  const ctx = useContext(NewOrdersContext)
  if (!ctx) {
    // Provider の外 (/admin/login など) ではダミー実装。
    // state の write は無視、read は 0。
    return {
      newOrderCount: 0,
      // eslint-disable-next-line @typescript-eslint/no-unused-vars
      setNewOrderCount: (_n: number) => {},
    }
  }
  return ctx
}

// Orders ページが使う setter 専用の便利フック (count を書き込むだけなら useNewOrders と同じ)
export function useSetNewOrderCount(): (n: number) => void {
  const { setNewOrderCount } = useNewOrders()
  return useCallback((n: number) => setNewOrderCount(n), [setNewOrderCount])
}
