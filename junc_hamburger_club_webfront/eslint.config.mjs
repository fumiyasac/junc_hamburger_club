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
      // React 19.2 で追加された React Compiler 系のルール。
      // 認証を BFF + /api/auth/me ベースに移行した時点で useAuth の違反は消えたため、
      // 全体で error に戻す (admin / 公開 どちらも同じ厳しさで運用)。
      'react-hooks/set-state-in-effect': 'error',
      'react-hooks/purity': 'error',
    },
  },
]
