'use client'

import { Suspense, useState } from 'react'
import { useSearchParams } from 'next/navigation'
import { ApiError, authApi } from '@/lib/api'
import { useAuth } from '@/hooks/useAuth'

// オープンリダイレクト対策: /mypage で始まる相対パスのみ next として許可
function safeNext(raw: string | null, fallback: string): string {
  if (!raw) return fallback
  if (raw.length > 512) return fallback
  if (!raw.startsWith('/mypage')) return fallback
  if (raw.startsWith('//')) return fallback
  if (/[\r\n]/.test(raw)) return fallback
  return raw
}

export default function AuthPage() {
  return (
    <Suspense fallback={<div className="min-h-[80vh]" />}>
      <AuthForm />
    </Suspense>
  )
}

function AuthForm() {
  const [isLogin, setIsLogin] = useState(true)
  const [name, setName] = useState('')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(false)
  const { setLoggedIn } = useAuth()
  const searchParams = useSearchParams()

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault()
    setError('')
    setLoading(true)

    try {
      const user = isLogin
        ? await authApi.login(email, password)
        : await authApi.register(name, email, password)

      setLoggedIn(user)
      const next = safeNext(searchParams.get('next'), '/mypage')
      // Cookie が反映された状態で遷移するため hard navigation
      window.location.assign(next)
    } catch (err) {
      const msg = err instanceof ApiError ? err.message : err instanceof Error ? err.message : '認証に失敗しました'
      setError(msg)
      setLoading(false)
    }
  }

  return (
    <div className="min-h-[80vh] flex items-center justify-center px-4 py-10">
      <div className="w-full max-w-md">
        <div className="text-center mb-8">
          <div className="text-5xl mb-3">🍔</div>
          <h1 className="text-2xl font-black">JUNC Hamburger Club</h1>
          <p className="text-gray-500 mt-1">
            {isLogin ? 'ログインしてマイページへ' : '新規会員登録'}
          </p>
        </div>

        <div className="card p-6">
          {/* Toggle */}
          <div className="flex bg-gray-100 rounded-xl p-1 mb-6">
            <button
              onClick={() => setIsLogin(true)}
              data-testid="auth-tab-login"
              className={`flex-1 py-2 rounded-lg font-bold text-sm transition-colors ${isLogin ? 'bg-white text-primary shadow-sm' : 'text-gray-500'}`}
            >
              ログイン
            </button>
            <button
              onClick={() => setIsLogin(false)}
              data-testid="auth-tab-register"
              className={`flex-1 py-2 rounded-lg font-bold text-sm transition-colors ${!isLogin ? 'bg-white text-primary shadow-sm' : 'text-gray-500'}`}
            >
              新規登録
            </button>
          </div>

          <form onSubmit={handleSubmit} className="space-y-4">
            {!isLogin && (
              <div>
                <label className="block text-sm font-bold mb-1">お名前</label>
                <input
                  type="text"
                  value={name}
                  onChange={(e) => setName(e.target.value)}
                  required
                  data-testid="auth-name"
                  className="w-full border border-gray-200 rounded-xl px-4 py-3 focus:outline-none focus:border-primary"
                  placeholder="田中 太郎"
                />
              </div>
            )}
            <div>
              <label className="block text-sm font-bold mb-1">メールアドレス</label>
              <input
                type="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                required
                data-testid="auth-email"
                className="w-full border border-gray-200 rounded-xl px-4 py-3 focus:outline-none focus:border-primary"
                placeholder="tanaka@example.com"
              />
            </div>
            <div>
              <label className="block text-sm font-bold mb-1">パスワード</label>
              <input
                type="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                required
                minLength={8}
                data-testid="auth-password"
                className="w-full border border-gray-200 rounded-xl px-4 py-3 focus:outline-none focus:border-primary"
                placeholder="8文字以上"
              />
            </div>

            {error && (
              <p className="text-red-500 text-sm bg-red-50 p-3 rounded-xl" data-testid="auth-error">{error}</p>
            )}

            <button type="submit" disabled={loading} data-testid="auth-submit" className="btn-primary w-full">
              {loading ? '処理中...' : isLogin ? 'ログイン' : '登録する'}
            </button>
          </form>
        </div>
      </div>
    </div>
  )
}
