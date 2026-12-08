'use client'

import { useState } from 'react'
import { ApiError, userApi } from '@/lib/api'
import { useAuth } from '@/hooks/useAuth'

export default function ProfilePage() {
  const { user, isLoading } = useAuth()
  // user が確定したタイミングで name の初期値を user.name に同期する。
  // "Adjusting state during render" パターンで useEffect 内 setState を避ける。
  const [name, setName] = useState('')
  const [prevUserName, setPrevUserName] = useState<string | null>(null)
  if (user && user.name !== prevUserName) {
    setPrevUserName(user.name)
    setName(user.name)
  }
  const [savingName, setSavingName] = useState(false)
  const [nameMsg, setNameMsg] = useState<{ kind: 'ok' | 'err'; text: string } | null>(null)

  const [currentPassword, setCurrentPassword] = useState('')
  const [newPassword, setNewPassword] = useState('')
  const [newPasswordConfirm, setNewPasswordConfirm] = useState('')
  const [savingPw, setSavingPw] = useState(false)
  const [pwMsg, setPwMsg] = useState<{ kind: 'ok' | 'err'; text: string } | null>(null)

  async function saveName(e: React.FormEvent) {
    e.preventDefault()
    setNameMsg(null)
    setSavingName(true)
    try {
      await userApi.updateProfile({ name: name.trim() })
      setNameMsg({ kind: 'ok', text: '保存しました (ヘッダー表示は次回のページ読み込みで反映されます)' })
    } catch (err) {
      setNameMsg({ kind: 'err', text: err instanceof ApiError ? err.message : '保存に失敗しました' })
    } finally {
      setSavingName(false)
    }
  }

  async function changePassword(e: React.FormEvent) {
    e.preventDefault()
    setPwMsg(null)
    if (newPassword !== newPasswordConfirm) {
      setPwMsg({ kind: 'err', text: '新しいパスワードが一致しません' })
      return
    }
    if (newPassword.length < 8) {
      setPwMsg({ kind: 'err', text: '新しいパスワードは 8 文字以上にしてください' })
      return
    }
    setSavingPw(true)
    try {
      await userApi.changePassword(currentPassword, newPassword)
      setCurrentPassword('')
      setNewPassword('')
      setNewPasswordConfirm('')
      setPwMsg({ kind: 'ok', text: 'パスワードを更新しました' })
    } catch (err) {
      setPwMsg({ kind: 'err', text: err instanceof ApiError ? err.message : '変更に失敗しました' })
    } finally {
      setSavingPw(false)
    }
  }

  if (isLoading) return <p className="text-gray-400 text-sm">読み込み中...</p>
  if (!user) return null

  return (
    <div className="space-y-5">
      <h1 className="text-2xl font-black">プロフィール</h1>

      <section className="card p-5">
        <h2 className="font-bold text-lg mb-3">基本情報</h2>
        <form onSubmit={saveName} className="space-y-3">
          <div>
            <label className="block text-sm font-bold mb-1">お名前</label>
            <input
              type="text"
              value={name}
              onChange={(e) => setName(e.target.value)}
              required
              data-testid="profile-name"
              className="w-full border border-gray-200 rounded-xl px-4 py-2 focus:outline-none focus:border-primary"
            />
          </div>
          <div>
            <label className="block text-sm font-bold mb-1">メールアドレス</label>
            <input
              type="email"
              value={user.email}
              disabled
              className="w-full border border-gray-200 rounded-xl px-4 py-2 bg-gray-50 text-gray-500"
            />
            <p className="text-xs text-gray-400 mt-1">メールアドレスは変更できません</p>
          </div>
          {nameMsg && (
            <p className={`text-sm p-2 rounded ${nameMsg.kind === 'ok' ? 'bg-green-50 text-green-700' : 'bg-red-50 text-red-600'}`} data-testid="profile-name-msg">
              {nameMsg.text}
            </p>
          )}
          <button type="submit" disabled={savingName} data-testid="profile-save-name" className="btn-primary px-4 py-2">
            {savingName ? '保存中...' : '名前を保存'}
          </button>
        </form>
      </section>

      <section className="card p-5">
        <h2 className="font-bold text-lg mb-3">パスワード変更</h2>
        <form onSubmit={changePassword} className="space-y-3">
          <div>
            <label className="block text-sm font-bold mb-1">現在のパスワード</label>
            <input
              type="password"
              value={currentPassword}
              onChange={(e) => setCurrentPassword(e.target.value)}
              required
              data-testid="profile-current-password"
              className="w-full border border-gray-200 rounded-xl px-4 py-2 focus:outline-none focus:border-primary"
            />
          </div>
          <div>
            <label className="block text-sm font-bold mb-1">新しいパスワード (8 文字以上)</label>
            <input
              type="password"
              value={newPassword}
              onChange={(e) => setNewPassword(e.target.value)}
              required
              minLength={8}
              data-testid="profile-new-password"
              className="w-full border border-gray-200 rounded-xl px-4 py-2 focus:outline-none focus:border-primary"
            />
          </div>
          <div>
            <label className="block text-sm font-bold mb-1">新しいパスワード (確認)</label>
            <input
              type="password"
              value={newPasswordConfirm}
              onChange={(e) => setNewPasswordConfirm(e.target.value)}
              required
              minLength={8}
              data-testid="profile-new-password-confirm"
              className="w-full border border-gray-200 rounded-xl px-4 py-2 focus:outline-none focus:border-primary"
            />
          </div>
          {pwMsg && (
            <p className={`text-sm p-2 rounded ${pwMsg.kind === 'ok' ? 'bg-green-50 text-green-700' : 'bg-red-50 text-red-600'}`} data-testid="profile-pw-msg">
              {pwMsg.text}
            </p>
          )}
          <button type="submit" disabled={savingPw} data-testid="profile-save-password" className="btn-primary px-4 py-2">
            {savingPw ? '更新中...' : 'パスワードを更新'}
          </button>
        </form>
      </section>
    </div>
  )
}
