'use client'

import { Suspense, useState } from 'react'
import { useSearchParams } from 'next/navigation'
import { adminAuthApi, ApiError } from '@/lib/api'

// `next` の安全チェック: /admin/ で始まる相対パスのみ許可。
// proxy.ts 側と同じ基準。ログイン後の遷移先をここでも検証して多層防御。
function safeNext(raw: string | null, fallback: string): string {
  if (!raw) return fallback
  if (!raw.startsWith('/admin/')) return fallback
  if (raw.startsWith('//')) return fallback
  if (/[\r\n]/.test(raw)) return fallback
  return raw
}

export default function AdminLoginPage() {
  // Next.js 16 では useSearchParams を使うとそのコンポーネントが Suspense 境界を
  // 要求する。login は interactive なので Suspense で包むのみで OK。
  return (
    <Suspense fallback={<div className="min-h-screen bg-gray-900" />}>
      <LoginForm />
    </Suspense>
  )
}

function LoginForm() {
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(false)
  const searchParams = useSearchParams()

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault()
    setError('')
    setLoading(true)
    try {
      await adminAuthApi.login(email, password)
      const next = safeNext(searchParams.get('next'), '/admin/dashboard')
      // Cookie が反映された状態で遷移するため push ではなく hard navigation。
      // proxy.ts が Cookie を見るタイミングを確実にするのと、/api/admin/me を
      // 初期ロードさせるのが目的。
      window.location.assign(next)
    } catch (err) {
      const msg =
        err instanceof ApiError
          ? err.message
          : err instanceof Error
            ? err.message
            : 'ログインに失敗しました'
      setError(msg)
      setLoading(false)
    }
  }

  return (
    <div className="min-h-screen flex items-center justify-center px-4 bg-gray-900">
      <div className="w-full max-w-sm">
        <div className="text-center mb-8">
          <div className="text-5xl mb-3">⚙️</div>
          <h1 className="text-2xl font-black text-white">JUNC Admin</h1>
          <p className="text-gray-400 text-sm mt-1">管理者ログイン</p>
        </div>

        <div className="bg-gray-800 rounded-2xl p-6">
          <form onSubmit={handleSubmit} className="space-y-4">
            <div>
              <label className="block text-sm font-bold mb-1 text-gray-300">メールアドレス</label>
              <input
                type="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                required
                className="w-full bg-gray-700 border border-gray-600 text-white rounded-xl px-4 py-3 focus:outline-none focus:border-primary"
                placeholder="admin@junc-hamburger.com"
              />
            </div>
            <div>
              <label className="block text-sm font-bold mb-1 text-gray-300">パスワード</label>
              <input
                type="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                required
                className="w-full bg-gray-700 border border-gray-600 text-white rounded-xl px-4 py-3 focus:outline-none focus:border-primary"
              />
            </div>

            {error && (
              <p className="text-red-400 text-sm bg-red-900/30 p-3 rounded-xl">{error}</p>
            )}

            <button type="submit" disabled={loading} className="btn-primary w-full">
              {loading ? 'ログイン中...' : 'ログイン'}
            </button>
          </form>
        </div>
      </div>
    </div>
  )
}
