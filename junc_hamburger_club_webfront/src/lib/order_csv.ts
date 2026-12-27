// 管理画面の注文一覧を CSV 行列に変換する。
// utils の ORDER_STATUS_LABEL を使ってステータスを日本語化し、
// 日付は JST ISO (サーバが返す +09:00 形式) をそのまま列として出す。

import type { AdminOrder } from './types'
import { ORDER_STATUS_LABEL } from './utils'

const CSV_HEADERS = [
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
] as const

/**
 * 1 注文を 1 CSV 行に変換する。
 * `商品内訳` は `バーガー名 x 数量; バーガー名 x 数量; ...` の形で結合。
 */
function orderToRow(order: AdminOrder): (string | number)[] {
  // items は API shape 上は必須だが、admin /orders list (slim shape) 相当
  // が将来 items 省略を返す可能性もあるため null 安全に扱う。
  // (本画面は orders list 直で描画しているので現状は必ず present。)
  const items = order.items ?? []
  const itemsText = items
    .map((item) => `${item.burgerName} x ${item.quantity}`)
    .join('; ')
  return [
    order.orderNumber,
    order.createdAt,
    order.pickupAt ?? '',
    ORDER_STATUS_LABEL[order.status] ?? order.status,
    order.totalAmount,
    order.taxAmount,
    order.userName,
    order.userEmail,
    items.reduce((sum, i) => sum + i.quantity, 0),
    itemsText,
  ]
}

/** ヘッダ行を含めた 2 次元配列を返す (toCsv に渡す形) */
export function ordersToCsvRows(
  orders: AdminOrder[],
): (string | number)[][] {
  return [CSV_HEADERS as unknown as string[], ...orders.map(orderToRow)]
}

/**
 * ファイル名を生成する。例: `orders_20261226_153012.csv`
 * ブラウザの現地時間で YYYYMMDD_HHmmss を組み立てる。
 */
export function buildCsvFilename(now: Date = new Date()): string {
  const pad = (n: number): string => String(n).padStart(2, '0')
  return (
    `orders_${now.getFullYear()}${pad(now.getMonth() + 1)}${pad(now.getDate())}` +
    `_${pad(now.getHours())}${pad(now.getMinutes())}${pad(now.getSeconds())}.csv`
  )
}
