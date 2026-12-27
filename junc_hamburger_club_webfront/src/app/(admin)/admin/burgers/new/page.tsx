'use client'

import { useRouter } from 'next/navigation'
import AdminSidebar from '@/components/admin/AdminSidebar'
import BurgerForm, { emptyBurger } from '@/components/admin/BurgerForm'
import { adminBurgerApi } from '@/lib/api'

export default function AdminBurgerNewPage() {
  const router = useRouter()

  return (
    <div className="flex min-h-screen">
      <AdminSidebar />
      <main className="flex-1 p-8">
        <div className="flex items-center gap-3 mb-6">
          <a href="/admin/burgers" className="text-sm text-gray-500 hover:text-gray-700">
            ← バーガー管理
          </a>
          <h1 className="text-2xl font-black">新規バーガー作成</h1>
        </div>
        <BurgerForm
          initial={emptyBurger}
          cancelHref="/admin/burgers"
          submitLabel="作成する"
          onSubmit={async (payload) => {
            await adminBurgerApi.create(payload)
            router.push('/admin/burgers')
          }}
        />
      </main>
    </div>
  )
}
