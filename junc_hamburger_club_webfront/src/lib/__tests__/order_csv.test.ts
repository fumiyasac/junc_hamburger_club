import { describe, test, expect } from 'vitest'
import type { AdminOrder } from '../types'
import { buildCsvFilename, ordersToCsvRows } from '../order_csv'

const sampleOrder: AdminOrder = {
  id: '101',
  orderNumber: 'JUNC-20261226-0001',
  status: 'received',
  totalAmount: 1430,
  taxAmount: 130,
  notes: null,
  estimatedReadyAt: null,
  pickupAt: '2026-12-26T12:30:00+09:00',
  createdAt: '2026-12-26T12:00:00+09:00',
  updatedAt: '2026-12-26T12:00:00+09:00',
  items: [
    {
      id: '1',
      burgerId: '1',
      burgerName: 'JUNCクラシックバーガー',
      burgerImageUrl: null,
      quantity: 2,
      unitPrice: 680,
      subtotal: 1360,
      options: [],
    },
    {
      id: '2',
      burgerId: '2',
      burgerName: 'ダブルチーズバーガー',
      burgerImageUrl: null,
      quantity: 1,
      unitPrice: 880,
      subtotal: 880,
      options: [],
    },
  ],
  userId: 42,
  userName: '佐藤 太郎',
  userEmail: 'sato@example.com',
}

describe('ordersToCsvRows', () => {
  test('ヘッダ行 + データ行の 2 次元配列を返す', () => {
    const rows = ordersToCsvRows([sampleOrder])
    expect(rows.length).toBe(2)
    expect(rows[0]).toEqual([
      '注文番号',
      '受付日時',
      '受け取り予定日時',
      'ステータス',
      '合計金額',
      '消費税',
      '注文者名',
      '注文者メール',
      '商品数',
      '商品内訳',
    ])
  })

  test('status は日本語ラベルに変換', () => {
    const [, row] = ordersToCsvRows([sampleOrder])
    expect(row[3]).toBe('受付済み')
  })

  test('商品内訳は "名前 x 数量" を "; " 区切りで結合', () => {
    const [, row] = ordersToCsvRows([sampleOrder])
    expect(row[9]).toBe('JUNCクラシックバーガー x 2; ダブルチーズバーガー x 1')
  })

  test('商品数 = items の quantity 合計', () => {
    const [, row] = ordersToCsvRows([sampleOrder])
    expect(row[8]).toBe(3)
  })

  test('pickupAt が null なら空文字列', () => {
    const [, row] = ordersToCsvRows([{ ...sampleOrder, pickupAt: null }])
    expect(row[2]).toBe('')
  })

  test('空配列ならヘッダ行のみ', () => {
    const rows = ordersToCsvRows([])
    expect(rows.length).toBe(1)
  })
})

describe('buildCsvFilename', () => {
  test('orders_YYYYMMDD_HHmmss.csv 形式', () => {
    const name = buildCsvFilename(new Date(2026, 11, 26, 9, 5, 7))
    expect(name).toBe('orders_20261226_090507.csv')
  })
})
