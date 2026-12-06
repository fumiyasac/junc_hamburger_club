import type { Metadata } from 'next'
import AdminMaintenanceBanner from '@/components/admin/AdminMaintenanceBanner'
import { NewOrdersProvider } from '@/components/admin/NewOrdersContext'

export const metadata: Metadata = {
  title: 'JUNC Admin',
  description: 'JUNC Hamburger Club 管理画面',
}

export default function AdminLayout({ children }: { children: React.ReactNode }) {
  return (
    <NewOrdersProvider>
      <div className="min-h-screen bg-gray-50">
        <AdminMaintenanceBanner />
        {children}
      </div>
    </NewOrdersProvider>
  )
}
