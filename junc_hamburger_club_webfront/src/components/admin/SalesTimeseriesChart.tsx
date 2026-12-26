'use client'

import { useMemo, useState } from 'react'
import type { SalesTimeseriesPoint } from '@/lib/types'
import { formatPrice } from '@/lib/utils'

/**
 * 日次売上の棒グラフ (pure SVG、外部ライブラリ無し)。
 *
 * 要件:
 * - X 軸: 日付 (YYYY-MM-DD の MM/dd 表示)。points の順序をそのまま保つ
 * - Y 軸: 売上 (revenue)。最大値で自動スケール。全日 0 のときは目盛 0 のみ
 * - hover (マウス位置) で該当バーの数値 tooltip 表示
 * - 本日バーは視覚的に差別化 (濃い色)
 * - 空状態 (points=[]) はプレースホルダ表示
 *
 * 補足: 外部グラフライブラリを入れなかったのは (1) 依存を増やさない、
 * (2) ショーケース用の軽量棒グラフで十分、という判断。
 * もし積み上げ / 線 / 複数系列が必要になれば Recharts 等への置換候補。
 */
export default function SalesTimeseriesChart({
  points,
  todayDate,
}: {
  points: SalesTimeseriesPoint[]
  /** JST の今日 YYYY-MM-DD。本日バーをハイライトするのに使う。 */
  todayDate: string
}) {
  const [hoverIndex, setHoverIndex] = useState<number | null>(null)

  const maxRevenue = useMemo(
    () => Math.max(1, ...points.map((p) => p.revenue)),
    [points],
  )

  if (points.length === 0) {
    return (
      <p className="text-gray-400 text-sm">データがありません</p>
    )
  }

  // SVG viewport: 固定 400x180 で親 CSS で伸縮
  const vbW = 400
  const vbH = 180
  const padL = 36 // Y 軸ラベル用
  const padR = 8
  const padT = 8
  const padB = 24 // X 軸ラベル用
  const chartW = vbW - padL - padR
  const chartH = vbH - padT - padB
  const barGap = 4
  const barW = (chartW - barGap * (points.length - 1)) / points.length

  // 目盛り (3 本: 最大値 / 中央 / 0)
  const ticks = [maxRevenue, maxRevenue / 2, 0]

  return (
    <div className="w-full">
      <svg
        viewBox={`0 0 ${vbW} ${vbH}`}
        className="w-full h-auto"
        role="img"
        aria-label="日次売上グラフ"
      >
        {/* 目盛線 + ラベル */}
        {ticks.map((t, i) => {
          const y = padT + (chartH * i) / (ticks.length - 1)
          return (
            <g key={t}>
              <line
                x1={padL}
                x2={vbW - padR}
                y1={y}
                y2={y}
                stroke="#e5e7eb"
                strokeDasharray={i === ticks.length - 1 ? '0' : '2 2'}
              />
              <text
                x={padL - 4}
                y={y + 3}
                textAnchor="end"
                fontSize="9"
                fill="#9ca3af"
              >
                ¥{Math.round(t).toLocaleString()}
              </text>
            </g>
          )
        })}

        {/* バー */}
        {points.map((p, i) => {
          const h = maxRevenue > 0 ? (p.revenue / maxRevenue) * chartH : 0
          const x = padL + i * (barW + barGap)
          const y = padT + chartH - h
          const isToday = p.date === todayDate
          const isHover = hoverIndex === i
          const fill = isToday ? '#FF6B6B' : isHover ? '#FF9494' : '#FFBFBF'
          return (
            <g key={p.date}>
              <rect
                x={x}
                y={y}
                width={barW}
                height={h}
                rx={2}
                fill={fill}
                onMouseEnter={() => setHoverIndex(i)}
                onMouseLeave={() => setHoverIndex(null)}
                style={{ cursor: 'pointer', transition: 'fill 120ms' }}
              />
              {/* X 軸ラベル (MM/dd) */}
              <text
                x={x + barW / 2}
                y={vbH - 10}
                textAnchor="middle"
                fontSize="9"
                fill={isToday ? '#FF6B6B' : '#6b7280'}
                fontWeight={isToday ? 700 : 400}
              >
                {formatMonthDay(p.date)}
              </text>
            </g>
          )
        })}

        {/* X 軸 */}
        <line
          x1={padL}
          x2={vbW - padR}
          y1={padT + chartH}
          y2={padT + chartH}
          stroke="#d1d5db"
        />
      </svg>

      {/* tooltip (hover 時のみ表示) */}
      <div className="mt-2 min-h-[2rem] text-xs text-gray-600">
        {hoverIndex !== null ? (
          <HoverDetail p={points[hoverIndex]} />
        ) : (
          <span className="text-gray-400">
            バーにマウスを乗せると日付・売上・注文件数が表示されます
          </span>
        )}
      </div>
    </div>
  )
}

function HoverDetail({ p }: { p: SalesTimeseriesPoint }) {
  return (
    <span>
      <span className="font-mono">{p.date}</span>
      <span className="mx-2">売上 <span className="font-bold text-primary">{formatPrice(p.revenue)}</span></span>
      <span>注文 <span className="font-bold">{p.orderCount}</span> 件</span>
    </span>
  )
}

function formatMonthDay(iso: string): string {
  // iso = YYYY-MM-DD
  const parts = iso.split('-')
  if (parts.length !== 3) return iso
  return `${parts[1]}/${parts[2]}`
}
