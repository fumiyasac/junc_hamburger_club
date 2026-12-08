'use client'

import Link from 'next/link'
import { usePathname } from 'next/navigation'
import clsx from 'clsx'

// マイページ共通のサイドバー + content レイアウト。
// Header / Footer は (public)/layout.tsx が提供する。proxy.ts が未ログインを
// /auth?next=... に弾くため、この layout では認証チェックを書かない。

const NAV = [
  { href: '/mypage',         label: '概要',       icon: '🏠' },
  { href: '/mypage/orders',  label: '注文履歴',   icon: '📋' },
  { href: '/mypage/profile', label: 'プロフィール', icon: '👤' },
]

export default function MypageLayout({ children }: { children: React.ReactNode }) {
  const pathname = usePathname()
  return (
    <div className="max-w-6xl mx-auto px-4 py-8 w-full">
      <div className="grid grid-cols-1 md:grid-cols-[200px_1fr] gap-6">
        <aside>
          <nav className="card p-2 sticky top-20">
            {NAV.map((item) => {
              const active = item.href === '/mypage'
                ? pathname === '/mypage'
                : pathname.startsWith(item.href)
              return (
                <Link
                  key={item.href}
                  href={item.href}
                  data-testid={`mypage-nav-${item.href.split('/').pop()}`}
                  className={clsx(
                    'flex items-center gap-2 px-3 py-2.5 rounded-xl text-sm font-bold transition-colors',
                    active ? 'bg-primary-light text-primary' : 'text-gray-600 hover:bg-gray-50',
                  )}
                >
                  <span>{item.icon}</span>
                  <span>{item.label}</span>
                </Link>
              )
            })}
          </nav>
        </aside>
        <main className="min-w-0">{children}</main>
      </div>
    </div>
  )
}
