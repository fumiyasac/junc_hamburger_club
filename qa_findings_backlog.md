# QA Findings Backlog — コード鳥瞰 & 優先順

> 作成: 2026-12-28 (chore/qa-findings-and-automation)
> 対象: Mobile / Webfront (admin + public) / Backend (user-api + admin-api)
> 使い方: Phase 1〜3 の admin sweep 後の **残り課題** を 1 画面で俯瞰する。
> 各項目は PR 化の候補。完了したら ✅ に差し替え。

## 凡例
- 🔴 High = デモで致命 / セキュリティ関連 / 誤認を生む
- 🟠 Med = UX 低下 / 保守性低下
- 🟡 Low = 小さな改善 / 防御的実装
- 🟢 Polish = あれば良い程度

---

## 1. Public webfront (`/`, `/menu`, `/news`, `/auth`, `/mypage/**`) 未 QA

Mobile / Admin は既に sweep 済み。Public (ユーザ向け web) は **手付かず**。

| # | 項目 | 優先度 | 根拠 |
|---|---|---|---|
| 1.1 | `/mypage/*` ページ 4 本が `catch (err) { console.error }` の silent 失敗 | 🔴 | mobile と同じアンチパターン。/mypage, /mypage/profile, /mypage/orders, /mypage/orders/[id] |
| 1.2 | `/auth` 失敗時のユーザ可視エラー | 🔴 | register/login 失敗で画面に何も出ない疑い |
| 1.3 | `/news/[id]` 未存在時 404 対応確認 | 🟠 | mobile 側に news 詳細が無いのと対になるが public 側はルート存在 |
| 1.4 | `/menu` filter / search 機能有無 | 🟠 | 20 品一覧しか無ければ scale 時に困る |
| 1.5 | `/mypage/orders/[id]` の cancel UI | 🟠 | mobile 側は PR #212 で復旧、web 側は? |

**対処**: Phase 4 として public sweep を 1 PR に束ねる。pattern は admin sweep と同じ流儀で (`setError` state + 赤バナー)。

---

## 2. API shape drift 再発予防

Mobile / Webfront の Repository が `res.data['data']` を直接参照している箇所が **19 本**。cart (#211) / order cancel (#212) / pickup-slots (#212) で既に 3 回ハマっており、構造的に危険。

| # | 項目 | 優先度 | 根拠 |
|---|---|---|---|
| 2.1 | `scripts/smoke.sh` / `scenario_test.sh` に **レスポンス shape 検証** を追加 | 🟠 | 現状 status code と subset field しか見ていない。次 drift を事前検知 |
| 2.2 | 契約テスト (`test/contracts/<endpoint>_contract_test.dart`) が Mobile 側のみ。Webfront 側にも追加 | 🟠 | Playwright 以外に軽量な fixture 検証層が無い |
| 2.3 | OpenAPI → TypeScript 型自動生成 (openapi-typescript 等) | 🟡 | 将来の shape drift を型で止める構造的解決 |
| 2.4 | Admin-api にも OpenAPI spec を書く (Go 側 swag コメント or docs/swagger.yaml 手書き) | 🟡 | 現状 User-api だけ swagger.yaml 完備 |

---

## 3. Rate limit / セキュリティ

| # | 項目 | 優先度 | 根拠 |
|---|---|---|---|
| 3.1 | `POST /orders` に rate limit 無し | 🟠 | 重複注文 DoS が通る (Idempotency-Key で完全保護はされているが、連打で DB 負荷) |
| 3.2 | admin login にも rate limit 無し (Go 側) | 🟠 | ブルートフォース余地。user-api は `loginRateLimit` 付き |
| 3.3 | `/admin/burgers` CSV 相当の admin 一覧に `limit` 上限ガード無し | 🟡 | CLAUDE.md にも既知制約として記載済み |
| 3.4 | `.env` の `ADMIN_PASSWORD_HASH` が平文で bcrypt hash を直書き | 🟡 | demo 用途なら OK、本番移行時は secret manager |
| 3.5 | パスワードリセット API 未実装 | 🟠 | 現状 DB 直書きでしか password 復旧できない (#213 の事故契機) |

---

## 4. Mobile 側 (既知の棚上げ)

| # | 項目 | 優先度 | 根拠 |
|---|---|---|---|
| 4.1 | `/news/:id` 詳細画面未実装 (ホーム NewsCard タップ無反応) | 🟠 | お知らせ機能として詳細文を読めない |
| 4.2 | Cart 画面に pull-to-refresh 無し | 🟡 | 別端末で cart 変更後の手動更新手段が無い (#211 の宿題) |
| 4.3 | `.maestro/flows/_disabled/` に退避中のフロー複数 | 🟡 | DB 更新後に期待値が古い。復活 or 削除の判断 |
| 4.4 | TS 7 本格移行 (user-api) | 🟡 | 現 TS 5.9 でも動くが、将来 TS 7 features を使いたくなった時に備える |
| 4.5 | Mobile Burger model の `rating` / `reviewCount` のソース | 🟡 | DB seed には有るが、web admin から編集不可。レビュー機能実装 or admin form に追加 |

---

## 5. Webfront admin (Phase 1/2 の残)

| # | 項目 | 優先度 | 根拠 |
|---|---|---|---|
| 5.1 | options モーダル ESC / backdrop click で入力ロスト保護 | 🟢 | 誤タップで作業消失 |
| 5.2 | pickup-settings 時刻バリデーション (`openTime` < `closeTime`) | 🟡 | server は多分 bind で止めるが UI roundtrip |
| 5.3 | pickup-settings / options 数値 input の 0/負値ガード | 🟡 | server でガードされるが UI roundtrip |
| 5.4 | admin 一覧系に pagination UI (orders / burgers) | 🟠 | users だけ対応済み (PR #217)。orders は 50 件決め打ち、burgers はそもそも pagination 無し |
| 5.5 | admin 側「新着注文バッジ」の clear UX | 🟢 | 一覧を開いても自動で消えないケース疑い |

---

## 6. Tests / Infrastructure

| # | 項目 | 優先度 | 根拠 |
|---|---|---|---|
| 6.1 | mobile Flutter test 108 本の coverage 可視化 | 🟡 | `flutter test --coverage` は回しているが、% 目標・バジリーは無し |
| 6.2 | Webfront Playwright E2E を smoke/scenario パイプに統合 | 🟡 | 現状独立。CI で gate する |
| 6.3 | CI (`.github/workflows/`) で scenario_test.sh を自動実行 | 🟡 | 現状手動。backend compose + wait → scenario の順で組める |
| 6.4 | Docker ビルド速度改善 (user-api 毎回 `npm install`) | 🟢 | dev loop の時短 |
| 6.5 | Node 16 環境でも最低限のチェックが回る fallback | 🟡 | 現 setup だと Next.js build / Playwright 走らず、CI も壊れる懸念 |

---

## 7. Documentation drift

| # | 項目 | 優先度 | 根拠 |
|---|---|---|---|
| 7.1 | `qa_checklist.md` に Phase 1〜3 の修正で変わった項目を反映 | 🟡 | 例: users 全 70 人表示できるようになった = ✓ 固定可能 |
| 7.2 | `verification_manual.md` が 1352 行で画面個別。本 PR の scenario 跨ぎ版と役割重複 | 🟡 | 統合 or 整理 |
| 7.3 | `.claude/skills/*/SKILL.md` に Phase 1〜3 で確立した QA pattern を追記 | 🟢 | 次任者がすぐ使えるように |

---

## 優先度ごとの PR 案

### 次 (優先度順)

1. 🔴 **Public webfront silent 失敗一掃** (`/mypage/*` + `/auth`) → Phase 4 PR
2. 🟠 **smoke.sh に shape 検証ステップ追加** → 本 PR で同梱
3. 🟠 **パスワードリセット API** (user-api + mobile UI)
4. 🟠 **admin orders / burgers に pagination UI** (users の pattern を転用)
5. 🟡 **CI で scenario_test.sh を回す workflow**
6. 🟢 **options モーダル UX 保護 + pickup 数値ガード**

### 本 PR 同梱 (今回: 自動 QA 強化)

- `scripts/qa_all.sh` 新規: smoke + scenario を 1 コマンドで通し、失敗 step だけサマリ
- `scripts/scenario_test.sh` 強化:
  - **S2 user cancel** 追加
  - **S8 auth lifecycle** 追加 (register → logout → re-login → refresh → post-logout)
  - **S12 refresh rotation** 追加 (TOKEN_EXPIRED 擬似再現 → refresh → retry)
  - shape 検証 (Order / Cart エンベロープのフィールド存在ガード)
- `qa_findings_backlog.md` 本文書
