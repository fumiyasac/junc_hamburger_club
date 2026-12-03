'use client'

import { useState, useEffect, useCallback } from 'react'
import { adminAuthApi, ApiError } from '@/lib/api'

interface AdminUser {
  email: string
  role: string
}

// 管理画面の認証状態は **サーバー** (HttpOnly Cookie + proxy.ts + /api/admin/me) が正。
// クライアントは /me をフェッチしてそのレスポンスだけを UI 状態として保持する。
// token は返さない (ブラウザからは直接扱えないため)。
export function useAdminAuth() {
  const [user, setUser] = useState<AdminUser | null>(null)
  const [isLoading, setIsLoading] = useState(true)

  useEffect(() => {
    let cancelled = false
    adminAuthApi
      .me()
      .then((u) => {
        if (!cancelled) setUser(u)
      })
      .catch((err: unknown) => {
        // 401 は未ログイン想定。それ以外 (ネットワーク等) はコンソールに出すだけ
        if (!(err instanceof ApiError) || err.httpStatus !== 401) {
          console.error('[useAdminAuth] /api/admin/me failed:', err)
        }
        if (!cancelled) setUser(null)
      })
      .finally(() => {
        if (!cancelled) setIsLoading(false)
      })
    return () => {
      cancelled = true
    }
  }, [])

  const logout = useCallback(async () => {
    try {
      await adminAuthApi.logout()
    } catch (err) {
      console.error('[useAdminAuth] logout failed:', err)
    }
    setUser(null)
  }, [])

  return {
    user,
    isLoading,
    isAuthenticated: !!user,
    logout,
  }
}
