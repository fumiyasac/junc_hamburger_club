'use client'

import { useEffect, useState } from 'react'
import { adminAppConfigApi, ApiError } from '@/lib/api'
import type { AppConfig, AppConfigIssue, AppConfigUpdate } from '@/lib/types'
import AdminSidebar from '@/components/admin/AdminSidebar'

// ─── バージョン比較 (docs/app_config_rules.md と同一ロジック) ───────
const VERSION_RE = /^(0|[1-9]\d{0,3})\.(0|[1-9]\d{0,3})\.(0|[1-9]\d{0,3})$/

function isValidVersion(v: string): boolean {
  return VERSION_RE.test(v)
}

// a < b → -1, a == b → 0, a > b → 1。両者有効前提。
function compareVersion(a: string, b: string): -1 | 0 | 1 {
  const ax = a.split('.').map(Number)
  const bx = b.split('.').map(Number)
  for (let i = 0; i < 3; i++) {
    if (ax[i] !== bx[i]) return ax[i] < bx[i] ? -1 : 1
  }
  return 0
}

type FormState = {
  maintenanceMode: boolean
  maintenanceMessage: string
  iosMinVersion: string
  iosLatestVersion: string
  androidMinVersion: string
  androidLatestVersion: string
}

function toForm(cfg: AppConfig): FormState {
  return {
    maintenanceMode: cfg.maintenance.enabled,
    maintenanceMessage: cfg.maintenance.message ?? '',
    iosMinVersion: cfg.ios.minVersion,
    iosLatestVersion: cfg.ios.latestVersion,
    androidMinVersion: cfg.android.minVersion,
    androidLatestVersion: cfg.android.latestVersion,
  }
}

// クライアント側の事前バリデーション (サーバーと同じルール、UI の即時フィードバック用)。
// サーバー失敗時は details.issues を優先する。
function clientIssues(f: FormState): AppConfigIssue[] {
  const out: AppConfigIssue[] = []
  const ver = (field: keyof FormState, v: string) => {
    if (!isValidVersion(v)) {
      out.push({ field, code: 'VERSION_FORMAT', message: `${field} は x.y.z 形式で入力してください` })
    }
  }
  ver('iosMinVersion', f.iosMinVersion)
  ver('iosLatestVersion', f.iosLatestVersion)
  ver('androidMinVersion', f.androidMinVersion)
  ver('androidLatestVersion', f.androidLatestVersion)
  if (isValidVersion(f.iosMinVersion) && isValidVersion(f.iosLatestVersion)) {
    if (compareVersion(f.iosMinVersion, f.iosLatestVersion) > 0) {
      out.push({ field: 'iosMinVersion', code: 'VERSION_ORDER',
        message: `iOS: 最低バージョン (${f.iosMinVersion}) は最新バージョン (${f.iosLatestVersion}) 以下にしてください` })
    }
  }
  if (isValidVersion(f.androidMinVersion) && isValidVersion(f.androidLatestVersion)) {
    if (compareVersion(f.androidMinVersion, f.androidLatestVersion) > 0) {
      out.push({ field: 'androidMinVersion', code: 'VERSION_ORDER',
        message: `Android: 最低バージョン (${f.androidMinVersion}) は最新バージョン (${f.androidLatestVersion}) 以下にしてください` })
    }
  }
  if (f.maintenanceMode && f.maintenanceMessage.trim() === '') {
    out.push({ field: 'maintenanceMessage', code: 'MAINTENANCE_MESSAGE_REQUIRED',
      message: 'メンテナンスモードを有効にする場合はメッセージを入力してください' })
  }
  if ([...f.maintenanceMessage].length > 500) {
    out.push({ field: 'maintenanceMessage', code: 'MAINTENANCE_MESSAGE_TOO_LONG',
      message: 'メンテナンスメッセージは 500 文字以内で入力してください' })
  }
  return out
}

// 破壊的変更の洗い出し (保存前確認ダイアログ用)
function destructiveChanges(current: AppConfig, form: FormState): string[] {
  const out: string[] = []
  if (!current.maintenance.enabled && form.maintenanceMode) {
    out.push('メンテナンスモード: OFF → ON (全ユーザーがアプリを使えなくなります)')
  }
  const minBumped = (osLabel: string, before: string, after: string) => {
    if (isValidVersion(before) && isValidVersion(after) && compareVersion(after, before) > 0) {
      out.push(`${osLabel} 最低バージョン: ${before} → ${after} (${after} 未満のユーザーは強制アップデート)`)
    }
  }
  minBumped('iOS', current.ios.minVersion, form.iosMinVersion)
  minBumped('Android', current.android.minVersion, form.androidMinVersion)
  return out
}

function formatUpdatedAt(iso: string): string {
  // "2026-12-06T10:30:00+09:00" → "2026-12-06 10:30:00"
  return iso.slice(0, 19).replace('T', ' ')
}

export default function AdminAppConfigPage() {
  const [original, setOriginal] = useState<AppConfig | null>(null)
  const [form, setForm] = useState<FormState | null>(null)
  const [serverIssues, setServerIssues] = useState<AppConfigIssue[]>([])
  const [message, setMessage] = useState<{ kind: 'ok' | 'err'; text: string } | null>(null)
  const [saving, setSaving] = useState(false)
  const [loadError, setLoadError] = useState<string | null>(null)

  async function loadConfig(): Promise<void> {
    try {
      setLoadError(null)
      const c = await adminAppConfigApi.get()
      setOriginal(c)
      setForm(toForm(c))
    } catch (err) {
      // 初回 load が silent に失敗すると「読み込み中...」で永久停止するため
      // 失敗を loadError に露出させて再試行できるようにする。
      setLoadError(err instanceof Error ? err.message : 'アプリ設定の取得に失敗しました')
    }
  }

  useEffect(() => {
    let cancelled = false
    void (async () => { if (!cancelled) await loadConfig() })()
    return () => { cancelled = true }
  }, [])

  function update<K extends keyof FormState>(key: K, value: FormState[K]) {
    setForm(prev => (prev ? { ...prev, [key]: value } : prev))
    setServerIssues([])
    setMessage(null)
  }

  async function save() {
    if (!original || !form) return
    setMessage(null)
    setServerIssues([])

    // クライアント検証
    const issues = clientIssues(form)
    if (issues.length > 0) {
      setServerIssues(issues)
      return
    }

    // 破壊的変更の確認
    const changes = destructiveChanges(original, form)
    if (changes.length > 0) {
      const ok = window.confirm(
        '以下の変更が行われます:\n' +
          changes.map(s => '  ・ ' + s).join('\n') +
          '\n\n続行しますか?',
      )
      if (!ok) return
    }

    setSaving(true)
    try {
      const body: AppConfigUpdate = {
        maintenanceMode: form.maintenanceMode,
        maintenanceMessage: form.maintenanceMessage,
        iosMinVersion: form.iosMinVersion,
        iosLatestVersion: form.iosLatestVersion,
        androidMinVersion: form.androidMinVersion,
        androidLatestVersion: form.androidLatestVersion,
        updatedAt: original.updatedAt, // 楽観ロック
      }
      const updated = await adminAppConfigApi.update(body)
      setOriginal(updated)
      setForm(toForm(updated))
      setMessage({ kind: 'ok', text: '保存しました' })
    } catch (err) {
      if (err instanceof ApiError && err.code === 'VALIDATION_FAILED') {
        const issues = (err.details?.issues as AppConfigIssue[] | undefined) ?? []
        setServerIssues(issues)
        setMessage({ kind: 'err', text: '入力値を確認してください' })
      } else if (err instanceof ApiError && err.code === 'APP_CONFIG_CONFLICT') {
        const reload = window.confirm(
          '他の管理者が先に更新しています。再読み込みしますか? (未保存の変更は失われます)',
        )
        if (reload) {
          try {
            const latest = await adminAppConfigApi.get()
            setOriginal(latest)
            setForm(toForm(latest))
            setMessage({ kind: 'err', text: '最新の値を読み込みました。再入力してください' })
          } catch (reloadErr) {
            console.error(reloadErr)
          }
        }
      } else {
        setMessage({ kind: 'err', text: err instanceof Error ? err.message : '保存に失敗しました' })
      }
    } finally {
      setSaving(false)
    }
  }

  if (!form || !original) {
    return (
      <div className="flex min-h-screen">
        <AdminSidebar />
        <main className="flex-1 min-w-0 p-8">
          {loadError ? (
            <div className="text-center py-20">
              <p className="text-red-600 mb-3" data-testid="app-config-load-error">⚠️ {loadError}</p>
              <button
                onClick={() => loadConfig()}
                className="btn-primary px-4 py-2 text-sm"
              >
                再試行
              </button>
            </div>
          ) : (
            <div className="text-center py-20 text-gray-400">読み込み中...</div>
          )}
        </main>
      </div>
    )
  }

  const issuesByField = (field: string) => serverIssues.filter(i => i.field === field)

  return (
    <div className="flex min-h-screen">
      <AdminSidebar />
      <main className="flex-1 min-w-0 p-8 max-w-3xl">
        <h1 className="text-2xl font-black mb-6">アプリ設定</h1>

        {/* メンテナンス */}
        <section className="card p-6 mb-5">
          <h2 className="font-bold text-lg mb-3">メンテナンスモード</h2>
          <label className="flex items-center gap-3 mb-3">
            <input
              type="checkbox"
              data-testid="maintenance-toggle"
              checked={form.maintenanceMode}
              onChange={(e) => update('maintenanceMode', e.target.checked)}
              className="w-5 h-5"
            />
            <span className="font-bold">
              {form.maintenanceMode ? 'ON (アプリは利用不可)' : 'OFF (通常稼働)'}
            </span>
          </label>
          <label className="block text-sm">
            <span className="block mb-1 font-semibold text-gray-700">メッセージ (500 文字以内)</span>
            <textarea
              data-testid="maintenance-message"
              value={form.maintenanceMessage}
              onChange={(e) => update('maintenanceMessage', e.target.value)}
              rows={3}
              className="w-full border border-gray-200 rounded-lg px-3 py-2"
              placeholder="例: システムメンテナンス中です。XX:XX ごろ再開予定です。"
            />
            <div className="mt-1 text-xs text-gray-400">
              {[...form.maintenanceMessage].length} / 500
            </div>
          </label>
          <FieldErrors issues={issuesByField('maintenanceMessage')} />
        </section>

        {/* iOS */}
        <section className="card p-6 mb-5">
          <h2 className="font-bold text-lg mb-3">📱 iOS バージョン</h2>
          <div className="grid grid-cols-2 gap-4">
            <VersionField
              label="最低バージョン"
              testid="ios-min-version"
              value={form.iosMinVersion}
              onChange={(v) => update('iosMinVersion', v)}
              issues={issuesByField('iosMinVersion')}
            />
            <VersionField
              label="最新バージョン"
              testid="ios-latest-version"
              value={form.iosLatestVersion}
              onChange={(v) => update('iosLatestVersion', v)}
              issues={issuesByField('iosLatestVersion')}
            />
          </div>
        </section>

        {/* Android */}
        <section className="card p-6 mb-5">
          <h2 className="font-bold text-lg mb-3">🤖 Android バージョン</h2>
          <div className="grid grid-cols-2 gap-4">
            <VersionField
              label="最低バージョン"
              testid="android-min-version"
              value={form.androidMinVersion}
              onChange={(v) => update('androidMinVersion', v)}
              issues={issuesByField('androidMinVersion')}
            />
            <VersionField
              label="最新バージョン"
              testid="android-latest-version"
              value={form.androidLatestVersion}
              onChange={(v) => update('androidLatestVersion', v)}
              issues={issuesByField('androidLatestVersion')}
            />
          </div>
        </section>

        {/* アプリでの振る舞い */}
        <section className="card p-6 mb-5">
          <h2 className="font-bold text-lg mb-3">アプリでの振る舞い (現在の設定)</h2>
          {form.maintenanceMode ? (
            <p className="text-red-600 font-bold">
              🚧 メンテナンス中: 全ユーザーがアプリを使えません
            </p>
          ) : (
            <div className="space-y-3 text-sm">
              <BehaviorBlock os="📱 iOS" min={form.iosMinVersion} latest={form.iosLatestVersion} />
              <BehaviorBlock os="🤖 Android" min={form.androidMinVersion} latest={form.androidLatestVersion} />
              <p className="text-xs text-gray-400 pt-2">
                判定ルールの詳細は <code>docs/app_config_rules.md</code> 参照
              </p>
            </div>
          )}
        </section>

        {/* メタ情報 */}
        <p className="text-xs text-gray-400 mb-4">
          最終更新: <span data-testid="updated-at">{formatUpdatedAt(original.updatedAt)}</span>
        </p>

        {message && (
          <div
            data-testid="message"
            className={`mb-4 p-3 rounded-lg text-sm ${
              message.kind === 'ok' ? 'bg-green-100 text-green-700' : 'bg-red-100 text-red-700'
            }`}
          >
            {message.text}
          </div>
        )}

        <div className="flex items-center gap-3">
          <button
            onClick={save}
            disabled={saving}
            data-testid="save-button"
            className="btn-primary px-6 py-2"
          >
            {saving ? '保存中...' : '保存'}
          </button>
          <button
            onClick={() => setForm(toForm(original))}
            disabled={saving}
            className="text-gray-500 hover:text-gray-700 text-sm"
          >
            変更を破棄
          </button>
        </div>
      </main>
    </div>
  )
}

function VersionField({
  label,
  testid,
  value,
  onChange,
  issues,
}: {
  label: string
  testid: string
  value: string
  onChange: (v: string) => void
  issues: AppConfigIssue[]
}) {
  const invalid = issues.length > 0
  return (
    <label className="block text-sm">
      <span className="block mb-1 font-semibold text-gray-700">{label}</span>
      <input
        type="text"
        inputMode="decimal"
        data-testid={testid}
        value={value}
        onChange={(e) => onChange(e.target.value)}
        className={`w-full border rounded-lg px-3 py-2 ${invalid ? 'border-red-400' : 'border-gray-200'}`}
        placeholder="例: 1.2.0"
      />
      <FieldErrors issues={issues} />
    </label>
  )
}

function FieldErrors({ issues }: { issues: AppConfigIssue[] }) {
  if (issues.length === 0) return null
  return (
    <ul className="mt-1 text-xs text-red-600 space-y-0.5">
      {issues.map((i, idx) => (
        <li key={`${i.code}-${idx}`}>・ {i.message}</li>
      ))}
    </ul>
  )
}

function BehaviorBlock({ os, min, latest }: { os: string; min: string; latest: string }) {
  if (!isValidVersion(min) || !isValidVersion(latest)) {
    return (
      <div>
        <div className="font-bold">{os}</div>
        <div className="text-gray-400 ml-5">バージョン形式が不正です (保存後に判定可能になります)</div>
      </div>
    )
  }
  return (
    <div>
      <div className="font-bold">{os}</div>
      <ul className="ml-5 text-gray-600 space-y-0.5">
        <li>{min} 未満 → 強制アップデート</li>
        <li>
          {compareVersion(min, latest) === 0
            ? `${min} 以上 → 最新 (min と latest が同値のため任意アップデートなし)`
            : `${min} 以上 ${latest} 未満 → 任意アップデート (バナー表示)`}
        </li>
        <li>{latest} 以上 → 最新</li>
      </ul>
    </div>
  )
}
