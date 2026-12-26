'use client'

import Link from 'next/link'
import { usePathname } from 'next/navigation'
import { useAdminAuth } from '@/hooks/useAdminAuth'
import { useNewOrders } from '@/components/admin/NewOrdersContext'
import clsx from 'clsx'

const NAV = [
  { href: '/admin/dashboard',        label: 'ダッシュボード', icon: '📊' },
  { href: '/admin/orders',           label: '注文管理',       icon: '📋' },
  { href: '/admin/burgers',          label: 'バーガー管理',   icon: '🍔' },
  { href: '/admin/categories',       label: 'カテゴリ管理',   icon: '🏷️' },
  { href: '/admin/options',          label: 'オプション管理', icon: '🧩' },
  { href: '/admin/users',            label: 'ユーザー管理',   icon: '👥' },
  { href: '/admin/pickup-settings',  label: '枠設定',         icon: '🕒' },
  { href: '/admin/app-config',       label: 'アプリ設定',     icon: '⚙️' },
]

export default function AdminSidebar() {
  const pathname = usePathname()
  const { logout } = useAdminAuth()
  // 新着注文バッジ (Orders ページがポーリングで更新する)
  const { newOrderCount } = useNewOrders()

  async function handleLogout() {
    await logout()
    // Cookie が消えた状態で /admin/login に遷移させるため hard navigation。
    // router.push だと Cookie 消失前のレンダリング状態が残る競合がありうる。
    window.location.assign('/admin/login')
  }

  return (
    <aside className="w-56 bg-gray-900 text-white min-h-screen flex flex-col flex-shrink-0">
      <div className="p-4 border-b border-gray-700">
        <div className="flex items-center gap-2 font-black text-lg">
          <span>🍔</span>
          <span>JUNC Admin</span>
        </div>
      </div>

      <nav className="flex-1 p-3 space-y-1">
        {NAV.map((item) => {
          const showBadge = item.href === '/admin/orders' && newOrderCount > 0
          return (
            <Link
              key={item.href}
              href={item.href}
              className={clsx(
                'flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-bold transition-colors',
                pathname.startsWith(item.href)
                  ? 'bg-primary text-white'
                  : 'text-gray-400 hover:bg-gray-800 hover:text-white'
              )}
            >
              <span>{item.icon}</span>
              <span className="flex-1">{item.label}</span>
              {showBadge && (
                <span
                  data-testid="sidebar-new-orders-badge"
                  className="bg-red-500 text-white text-xs font-black rounded-full min-w-5 h-5 px-1.5 flex items-center justify-center"
                >
                  {newOrderCount > 99 ? '99+' : newOrderCount}
                </span>
              )}
            </Link>
          )
        })}
      </nav>

      <div className="p-3 border-t border-gray-700">
        <button
          onClick={handleLogout}
          className="w-full flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-bold text-gray-400 hover:bg-gray-800 hover:text-white transition-colors"
        >
          <span>🚪</span>
          <span>ログアウト</span>
        </button>
      </div>
    </aside>
  )
}
