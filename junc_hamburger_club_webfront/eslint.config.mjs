// ESLint 9 flat config
// Next.js 16 では next lint が削除され、ESLint CLI 直接利用 + flat config が推奨。
// eslint-config-next@16 は flat config の配列を直接 export する (FlatCompat 不要)。
// https://nextjs.org/docs/app/guides/upgrading/version-16#eslint-flat-config

import nextCoreWebVitals from 'eslint-config-next/core-web-vitals'

export default [
  ...nextCoreWebVitals,
  {
    ignores: [
      '.next/**',
      'node_modules/**',
      'coverage/**',
      'playwright-report/**',
      'test-results/**',
    ],
  },
  {
    rules: {
      // React 19.2 で追加された React Compiler 系の新規ルール。
      //  - set-state-in-effect: localStorage からの hydration パターン
      //    (useAuth / useAdminAuth) で 8 件。次タスクの認証改修で
      //    useSyncExternalStore 等に書き換え予定
      //  - purity: admin/orders の isOverdue 内で Date.now() を呼ぶ 1 件。
      //    UI 上は正しく動くが "render 中の不純関数呼び出し" と検知される。
      //    now を state + interval で持つ refactor が必要
      // それまでは warn で件数を可視化 (lint 失敗にしない)。
      'react-hooks/set-state-in-effect': 'warn',
      'react-hooks/purity': 'warn',
    },
  },
]
