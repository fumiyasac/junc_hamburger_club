import { describe, test, expect } from 'vitest'
import { toCsv } from '../csv'

describe('toCsv', () => {
  test('単純な値は quote しない', () => {
    const csv = toCsv([['a', 'b'], ['c', 'd']])
    expect(csv).toBe('a,b\r\nc,d\r\n')
  })

  test('カンマを含む値は double quote で囲む', () => {
    const csv = toCsv([['foo,bar', 'baz']])
    expect(csv).toBe('"foo,bar",baz\r\n')
  })

  test('改行を含む値は double quote で囲む', () => {
    const csv = toCsv([['foo\nbar']])
    expect(csv).toBe('"foo\nbar"\r\n')
  })

  test('内部の double quote は "" にエスケープ', () => {
    const csv = toCsv([['say "hi"']])
    expect(csv).toBe('"say ""hi"""\r\n')
  })

  test('null / undefined は空セル', () => {
    const csv = toCsv([[null, undefined, 'x']])
    expect(csv).toBe(',,x\r\n')
  })

  test('数値は文字列化してそのまま', () => {
    const csv = toCsv([['total', 1234]])
    expect(csv).toBe('total,1234\r\n')
  })
})
