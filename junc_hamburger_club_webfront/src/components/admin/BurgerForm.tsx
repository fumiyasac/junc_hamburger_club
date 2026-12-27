'use client'

import { useEffect, useState } from 'react'
import { adminCategoriesApi } from '@/lib/api'
import type { AdminCategory } from '@/lib/types'

/** 管理画面 新規作成 / 編集で使う共通フォーム state (API の CreateBurgerRequest と対応)。 */
export type BurgerFormState = {
  categoryId: string
  name: string
  description: string
  price: number
  imageUrl: string
  isPopular: boolean
  calories: number | null
  ingredients: string[]
  tags: string[]
}

export const emptyBurger: BurgerFormState = {
  categoryId: '',
  name: '',
  description: '',
  price: 0,
  imageUrl: '',
  isPopular: false,
  calories: null,
  ingredients: [],
  tags: [],
}

/**
 * ざっくりクライアント検証 (詳細な検証は admin-api 側で行う)。
 * 空配列を返せばエラー無し。失敗したメッセージ配列を返す。
 */
export function validateBurger(f: BurgerFormState): string[] {
  const errs: string[] = []
  if (!f.categoryId) errs.push('カテゴリを選択してください')
  if (f.name.trim() === '') errs.push('商品名を入力してください')
  if (f.description.trim() === '') errs.push('説明文を入力してください')
  if (!Number.isFinite(f.price) || f.price <= 0) errs.push('価格は 0 より大きい数値で入力してください')
  if (f.calories != null && (!Number.isInteger(f.calories) || f.calories < 0)) {
    errs.push('カロリーは 0 以上の整数で入力してください')
  }
  return errs
}

/**
 * CreateBurgerRequest 形式の payload に整える (admin-api `/burgers` の
 * 期待 shape: categoryId は string で送る、imageUrl / calories は null 可)。
 */
export function toPayload(f: BurgerFormState): Record<string, unknown> {
  return {
    categoryId: f.categoryId,
    name: f.name.trim(),
    description: f.description.trim(),
    price: f.price,
    imageUrl: f.imageUrl.trim() === '' ? null : f.imageUrl.trim(),
    isPopular: f.isPopular,
    calories: f.calories,
    ingredients: f.ingredients.map((s) => s.trim()).filter((s) => s !== ''),
    tags: f.tags.map((s) => s.trim()).filter((s) => s !== ''),
  }
}

type Props = {
  initial: BurgerFormState
  onSubmit: (payload: ReturnType<typeof toPayload>) => Promise<void>
  submitLabel: string
  cancelHref: string
}

export default function BurgerForm({ initial, onSubmit, submitLabel, cancelHref }: Props) {
  const [form, setForm] = useState<BurgerFormState>(initial)
  const [categories, setCategories] = useState<AdminCategory[]>([])
  const [ingredientsText, setIngredientsText] = useState(initial.ingredients.join('\n'))
  const [tagsText, setTagsText] = useState(initial.tags.join(', '))
  const [errors, setErrors] = useState<string[]>([])
  const [submitting, setSubmitting] = useState(false)

  useEffect(() => {
    let cancelled = false
    void (async () => {
      try {
        const list = await adminCategoriesApi.list()
        if (!cancelled) setCategories(list ?? [])
      } catch (err) {
        // カテゴリ取得失敗は致命ではない (空 dropdown + 下で validation が止める)
        console.error(err)
      }
    })()
    return () => { cancelled = true }
  }, [])

  function update<K extends keyof BurgerFormState>(key: K, value: BurgerFormState[K]) {
    setForm((prev) => ({ ...prev, [key]: value }))
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault()
    const normalised: BurgerFormState = {
      ...form,
      ingredients: ingredientsText.split('\n'),
      tags: tagsText.split(','),
    }
    const errs = validateBurger(normalised)
    if (errs.length > 0) {
      setErrors(errs)
      return
    }
    setErrors([])
    setSubmitting(true)
    try {
      await onSubmit(toPayload(normalised))
    } catch (err) {
      setErrors([err instanceof Error ? err.message : '保存に失敗しました'])
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <form onSubmit={handleSubmit} className="card p-6 max-w-2xl space-y-5" data-testid="burger-form">
      {errors.length > 0 && (
        <div className="text-sm text-red-700 bg-red-50 border border-red-200 rounded p-3" data-testid="burger-form-errors">
          <ul className="list-disc list-inside space-y-1">
            {errors.map((e, i) => <li key={i}>⚠️ {e}</li>)}
          </ul>
        </div>
      )}

      <Field label="カテゴリ (必須)">
        <select
          data-testid="burger-category"
          value={form.categoryId}
          onChange={(e) => update('categoryId', e.target.value)}
          className="w-full border border-gray-200 rounded-lg px-3 py-2"
        >
          <option value="">— 選択してください —</option>
          {categories.map((c) => (
            <option key={c.id} value={c.id}>{c.emoji} {c.name}</option>
          ))}
        </select>
      </Field>

      <Field label="商品名 (必須)">
        <input
          data-testid="burger-name"
          value={form.name}
          onChange={(e) => update('name', e.target.value)}
          className="w-full border border-gray-200 rounded-lg px-3 py-2"
          placeholder="例: ダブルチーズバーガー"
        />
      </Field>

      <Field label="説明 (必須)">
        <textarea
          data-testid="burger-description"
          value={form.description}
          onChange={(e) => update('description', e.target.value)}
          rows={3}
          className="w-full border border-gray-200 rounded-lg px-3 py-2"
          placeholder="商品の売り文句や材料の特徴を 100 文字程度で"
        />
      </Field>

      <div className="grid grid-cols-2 gap-4">
        <Field label="価格 (円, 必須)">
          <input
            data-testid="burger-price"
            type="number"
            min={1}
            value={form.price || ''}
            onChange={(e) => update('price', Number(e.target.value))}
            className="w-full border border-gray-200 rounded-lg px-3 py-2"
          />
        </Field>
        <Field label="カロリー (kcal, 任意)">
          <input
            data-testid="burger-calories"
            type="number"
            min={0}
            value={form.calories ?? ''}
            onChange={(e) =>
              update('calories', e.target.value === '' ? null : Number(e.target.value))
            }
            className="w-full border border-gray-200 rounded-lg px-3 py-2"
          />
        </Field>
      </div>

      <Field label="画像 URL (任意)">
        <input
          data-testid="burger-image-url"
          value={form.imageUrl}
          onChange={(e) => update('imageUrl', e.target.value)}
          className="w-full border border-gray-200 rounded-lg px-3 py-2"
          placeholder="/burgers/21.jpg や https://..."
        />
        <p className="text-xs text-gray-500 mt-1">
          webfront の `public/burgers/{'{id}'}.jpg` 配置と合わせるか、公開 CDN URL を指定
        </p>
      </Field>

      <label className="flex items-center gap-2 text-sm">
        <input
          data-testid="burger-is-popular"
          type="checkbox"
          checked={form.isPopular}
          onChange={(e) => update('isPopular', e.target.checked)}
          className="w-4 h-4"
        />
        <span className="font-semibold">人気商品 (ホームの TOP6 に表示)</span>
      </label>

      <Field label="材料 (任意、1 行 1 項目)">
        <textarea
          data-testid="burger-ingredients"
          value={ingredientsText}
          onChange={(e) => setIngredientsText(e.target.value)}
          rows={4}
          className="w-full border border-gray-200 rounded-lg px-3 py-2 font-mono text-sm"
          placeholder={'ビーフパティ (150g)\nブリオッシュバンズ\nフレッシュレタス'}
        />
      </Field>

      <Field label="タグ (任意、カンマ区切り)">
        <input
          data-testid="burger-tags"
          value={tagsText}
          onChange={(e) => setTagsText(e.target.value)}
          className="w-full border border-gray-200 rounded-lg px-3 py-2"
          placeholder="定番, 人気, おすすめ"
        />
      </Field>

      <div className="flex items-center justify-end gap-3 pt-2">
        <a href={cancelHref} className="px-4 py-2 rounded-xl bg-gray-100 hover:bg-gray-200 font-bold">
          キャンセル
        </a>
        <button
          type="submit"
          data-testid="burger-submit"
          disabled={submitting}
          className="btn-primary px-6 py-2 disabled:opacity-50"
        >
          {submitting ? '保存中...' : submitLabel}
        </button>
      </div>
    </form>
  )
}

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <label className="block">
      <span className="block mb-1 text-sm font-bold text-gray-700">{label}</span>
      {children}
    </label>
  )
}
