'use client'

import { useCallback, useEffect, useState } from 'react'
import { ApiError, authApi } from '@/lib/api'
import type { User } from '@/lib/types'

interface AuthState {
  user: User | null
  isLoading: boolean
}

// 公開サイトの認証状態は **サーバー** (HttpOnly Cookie + /api/auth/me) が正。
// クライアントは /me をフェッチしてそのレスポンスだけを UI 状態として保持する。
// access token はブラウザから直接扱わない (Cookie)。
export function useAuth() {
  const [auth, setAuth] = useState<AuthState>({ user: null, isLoading: true })

  useEffect(() => {
    // 旧 localStorage ベースの認証から移行してきたユーザー向けに、古いキーを掃除する
    if (typeof window !== 'undefined') {
      try {
        window.localStorage.removeItem('junc_token')
        window.localStorage.removeItem('junc_user')
      } catch {
        // SSR / private mode などで失敗しても握りつぶす
      }
    }
    let cancelled = false
    authApi
      .me()
      .then((user) => {
        if (!cancelled) setAuth({ user, isLoading: false })
      })
      .catch((err: unknown) => {
        if (!(err instanceof ApiError) || err.httpStatus !== 401) {
          console.error('[useAuth] /api/auth/me failed:', err)
        }
        if (!cancelled) setAuth({ user: null, isLoading: false })
      })
    return () => {
      cancelled = true
    }
  }, [])

  // ログイン・登録成功時に page 側から呼ぶ。body の user 情報を即座に state に反映。
  const setLoggedIn = useCallback((user: User) => {
    setAuth({ user, isLoading: false })
  }, [])

  // 呼び出し元 (Header) が window.location.assign('/') を続けて実行する前提で
  // state も即座に user=null にする。マイページ滞在中にログアウトされた場合でも、
  // 直後の hard navigation で /mypage 由来の client 側 401 ループに陥らない。
  const logout = useCallback(async () => {
    try {
      await authApi.logout()
    } catch (err) {
      console.error('[useAuth] logout failed:', err)
    }
    setAuth({ user: null, isLoading: false })
  }, [])

  return {
    user: auth.user,
    isLoading: auth.isLoading,
    isAuthenticated: !!auth.user,
    setLoggedIn,
    logout,
  }
}
