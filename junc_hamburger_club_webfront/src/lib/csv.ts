// CSV エクスポート用の軽量ヘルパー。外部ライブラリ無し (Blob + URL.createObjectURL)。
//
// - 値のエスケープ: `"` `,` 改行 を含む場合はダブルクォートで囲み、内部の `"` は `""` に
// - 文字コード: Excel の日本語環境で化けないよう **UTF-8 BOM 付き** で出力
// - ファイル名は呼び出し側で指定 (タイムスタンプを含めるのを推奨)

/** 1 行分の値を CSV セルにエスケープ */
function escapeCell(v: string | number | null | undefined): string {
  if (v === null || v === undefined) return ''
  const s = String(v)
  if (s.includes('"') || s.includes(',') || s.includes('\n') || s.includes('\r')) {
    return `"${s.replace(/"/g, '""')}"`
  }
  return s
}

/**
 * 2 次元配列 (ヘッダ行 + データ行) を CSV 文字列に変換する。
 * 各行の最後に CRLF を付ける (Excel 互換)。
 */
export function toCsv(rows: (string | number | null | undefined)[][]): string {
  return rows.map((row) => row.map(escapeCell).join(',')).join('\r\n') + '\r\n'
}

/**
 * ブラウザで CSV をダウンロードさせる。
 * BOM 付き UTF-8 で書き出すので Excel (日本語 Windows) でも文字化けしない。
 */
export function downloadCsv(filename: string, content: string): void {
  const bom = '﻿'
  const blob = new Blob([bom + content], { type: 'text/csv;charset=utf-8' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = filename
  document.body.appendChild(a)
  a.click()
  document.body.removeChild(a)
  URL.revokeObjectURL(url)
}
