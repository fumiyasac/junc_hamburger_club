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
      // React 19.2 で追加された React Compiler 系の新規ルール (全体)。
      //  - set-state-in-effect: /auth (useAuth) の localStorage hydration パターンが
      //    該当。認証仕様が未確定なので現状維持 (警告で件数の増加を検知する)。
      //  - purity: 全体では error、ただし useAuth 等で例外が出たら個別に
      //    override で緩める方針
      'react-hooks/set-state-in-effect': 'warn',
      'react-hooks/purity': 'error',
    },
  },
  {
    // 管理画面は認証改修 (#admin_auth_server_side_guard PR) で
    //  - useAdminAuth の localStorage hydration を排除
    //  - admin/orders の Date.now() は state + setInterval に変更
    // を完了した。admin 配下は 2 ルールとも error に戻す。
    files: [
      'src/app/(admin)/**/*.{ts,tsx}',
      'src/components/admin/**/*.{ts,tsx}',
      'src/hooks/useAdminAuth.ts',
    ],
    rules: {
      'react-hooks/set-state-in-effect': 'error',
      'react-hooks/purity': 'error',
    },
  },
]
