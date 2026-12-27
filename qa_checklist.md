# QA チェックリスト (demo-ready)

> 対象: Mobile / Webfront (public + admin) / Backend の 3 コンポーネント
> 用法: デモや release 候補の直前に印刷 / PR に貼って ✓ / ✗ を記入する
> 詳細手順: [`qa_senario_testing.md`](./qa_senario_testing.md) と [`verification_manual.md`](./verification_manual.md)
> 自動疎通: `scripts/smoke.sh` が ✅ 全 step 緑であることを前提にする

凡例: ✓ = 動作確認済み / ✗ = 不具合 / — = 未確認 or 当デモ対象外

---

## 0. 事前セットアップ

| # | 項目 | 期待 | 結果 |
|---|---|---|---|
| 0.1 | `docker compose ps` で user-api / admin-api / mysql が Up & Healthy | 3/3 Up | ☐ |
| 0.2 | `curl http://localhost:3100/health` → `{"status":"ok"}` | 200 | ☐ |
| 0.3 | `curl http://localhost:8081/health` → `{"status":"ok"}` | 200 | ☐ |
| 0.4 | webfront が http://localhost:3002 で起動 | 200 (TOP) | ☐ |
| 0.5 | `./scripts/smoke.sh` 全 step ✅ | 全 step 成功 | ☐ |

---

## 1. Mobile (iOS / Android 共通で確認)

### 1-A. オンボーディング / 認証

| # | 項目 | 期待 | iOS | Android |
|---|---|---|---|---|
| 1A.1 | 新規登録が成功して /home に遷移 | 登録 + 自動ログイン | ☐ | ☐ |
| 1A.2 | 同じメールで再登録 → 「既に登録されています」 | 409 を文言で提示 | ☐ | ☐ |
| 1A.3 | ログアウト → ログイン画面に戻る | 遷移 OK | ☐ | ☐ |
| 1A.4 | 正しい認証情報でログイン成功 | /home 遷移 | ☐ | ☐ |
| 1A.5 | 誤パスワードで login → 「メール/パスワードが違います」 | error 文言 | ☐ | ☐ |
| 1A.6 | パスワード欄で iOS 「強力なパスワード」が勝手に発動しない | 入力そのまま POST | ☐ | — |
| 1A.7 | Android autofill で正しい保存済みパスワードが先頭に出る | 正しいサジェスト | — | ☐ |
| 1A.8 | アプリ再起動後にログイン状態が復元 (refresh 自動) | 無言で /home | ☐ | ☐ |

### 1-B. ホーム

| # | 項目 | 期待 | iOS | Android |
|---|---|---|---|---|
| 1B.1 | 「JUNC 🍔」ヘッダー表示 | テキスト | ☐ | ☐ |
| 1B.2 | 🔥 メニュー (人気バーガー grid) 2 列表示 | 画像 + 名前 + ¥ + ⭐ | ☐ | ☐ |
| 1B.3 | 📰 お知らせ 3 件表示 | カテゴリ pill + 日付 + タイトル + excerpt | ☐ | ☐ |
| 1B.4 | 人気バーガーに「人気」バッジ (画像左上) | バッジ表示 | ☐ | ☐ |
| 1B.5 | pull-to-refresh で両セクション再取得 | スピナ + 再取得 | ☐ | ☐ |
| 1B.6 | グリッドで BOTTOM OVERFLOWED 警告なし | overflow 無し | ☐ | ☐ |

### 1-C. 検索 (メニュー)

| # | 項目 | 期待 | iOS | Android |
|---|---|---|---|---|
| 1C.1 | 入力無し: 🕘 最近の検索 / 🏷 タグから探す / 📋 カテゴリ / 全商品 grid | 4 セクション並ぶ | ☐ | ☐ |
| 1C.2 | カテゴリ chip タップで grid が絞り込まれる | API 再取得 + 表示更新 | ☐ | ☐ |
| 1C.3 | 「すべて」chip で全件に戻る | 20 件表示 | ☐ | ☐ |
| 1C.4 | タグ chip (DB 由来のみ) タップで該当商品 | search 結果 | ☐ | ☐ |
| 1C.5 | 検索入力 → debounce 後に結果 | 検索実行 | ☐ | ☐ |
| 1C.6 | 履歴 chip が白地の板にならない | pill 視認 OK | ☐ | ☐ |
| 1C.7 | 履歴 × ボタン単独削除 / 「すべて消す」クリア | 期待通り | ☐ | ☐ |

### 1-D. バーガー詳細

| # | 項目 | 期待 | iOS | Android |
|---|---|---|---|---|
| 1D.1 | 画像 / 名前 / 価格 / description / 材料 / カロリー | 全て表示 | ☐ | ☐ |
| 1D.2 | 必須オプションが未選択だと「カートに入れる」非活性 | disabled | ☐ | ☐ |
| 1D.3 | 必須オプション全選択 → ボタン活性 + 合計金額更新 | 価格差分反映 | ☐ | ☐ |
| 1D.4 | isAvailable=false のバーガーは追加ボタン非活性 | disabled + 「現在品切れ」 | ☐ | ☐ |
| 1D.5 | 人気商品に「人気」タグ | タグ表示 | ☐ | ☐ |

### 1-E. カート

| # | 項目 | 期待 | iOS | Android |
|---|---|---|---|---|
| 1E.1 | 詳細から追加 → カートタブに即反映 | items 更新 | ☐ | ☐ |
| 1E.2 | 失敗時は error SnackBar (成功 SnackBar は出ない) | 分岐表示 | ☐ | ☐ |
| 1E.3 | +/- で数量変更、合計 ¥ 更新 | リアルタイム | ☐ | ☐ |
| 1E.4 | 1 → 0 で自動削除 | 消える | ☐ | ☐ |
| 1E.5 | 「すべて削除」確認ダイアログ → 空 | 空状態画面 | ☐ | ☐ |
| 1E.6 | ⏰ 受け取り時刻が 15 分刻みで表示 (JST 今日) | chip 行 | ☐ | ☐ |
| 1E.7 | 満枠は strike + 「満」バッジ | disabled | ☐ | ☐ |
| 1E.8 | 「注文する」→ 注文完了画面に遷移 | push OK | ☐ | ☐ |
| 1E.9 | アプリ再起動後もサーバ保存 cart が復元 | 起動時 GET /cart | ☐ | ☐ |

### 1-F. 注文完了 / 注文状況

| # | 項目 | 期待 | iOS | Android |
|---|---|---|---|---|
| 1F.1 | 注文完了画面に orderNumber / pickup 時刻 | 表示 | ☐ | ☐ |
| 1F.2 | 「注文状況を確認する」で push、戻るボタンで完了画面に戻れる | pop OK | ☐ | ☐ |
| 1F.3 | ホームに戻ると「オーダー中」バナーは出ない (ホーム改修後の仕様) | バナー無し | ☐ | ☐ |
| 1F.4 | 注文状況画面のステータス更新が admin 操作後 ≤15s で反映 | polling | ☐ | ☐ |
| 1F.5 | received 中は「注文をキャンセル」ボタン表示 → 押すとキャンセル | status cancelled | ☐ | ☐ |
| 1F.6 | preparing 以降はキャンセルボタン非表示 (409 で弾かれる) | ボタン無し | ☐ | ☐ |
| 1F.7 | キャンセル成功 SnackBar のみ (error SnackBar 併発しない) | 成功のみ | ☐ | ☐ |

### 1-G. マイページ

| # | 項目 | 期待 | iOS | Android |
|---|---|---|---|---|
| 1G.1 | プロフィール (名前 / メール / アイコン) | 表示 | ☐ | ☐ |
| 1G.2 | 「プロフィール編集」で /profile/edit に遷移 | push OK | ☐ | ☐ |
| 1G.3 | 注文履歴カードが右方向オーバーフロー無し | 全情報収まる | ☐ | ☐ |
| 1G.4 | 長い orderNumber / 商品名もちゃんと ellipsis | 崩れない | ☐ | ☐ |
| 1G.5 | 履歴 card タップ → /order-status で同じ注文 | 遷移 OK | ☐ | ☐ |
| 1G.6 | テーマ (システム / ライト / ダーク) 切替 → 即反映 | 動的切替 | ☐ | ☐ |
| 1G.7 | 「ヘルプ・お問い合わせ」で /support | 遷移 | ☐ | ☐ |
| 1G.8 | ログアウト確認ダイアログ → ログアウト → /login | 遷移 OK | ☐ | ☐ |
| 1G.9 | GlobalKey 衝突エラーの overlay が出ない | エラー無し | ☐ | ☐ |

### 1-H. プロフィール編集

| # | 項目 | 期待 | iOS | Android |
|---|---|---|---|---|
| 1H.1 | 名前変更 → 成功 SnackBar + ヘッダに反映 | 更新 OK | ☐ | ☐ |
| 1H.2 | パスワード変更 (現在 + 新 + 確認) → 成功 | 変更後 login 可 | ☐ | ☐ |
| 1H.3 | 現在のパスワードが誤りだと 401 で error 文言 | validation 表示 | ☐ | ☐ |
| 1H.4 | アカウント削除は「DELETE」入力が必須 | 誤入力で非活性 | ☐ | ☐ |

### 1-I. サポート / ライセンス

| # | 項目 | 期待 | iOS | Android |
|---|---|---|---|---|
| 1I.1 | FAQ ExpansionTile が開閉する | 展開 OK | ☐ | ☐ |
| 1I.2 | 問い合わせ用メールアドレスコピー → SnackBar | クリップ反映 | ☐ | ☐ |
| 1I.3 | プライバシーポリシー / 利用規約 bottom sheet で読める | スクロール OK | ☐ | ☐ |
| 1I.4 | オープンソースライセンスが自前画面 (他画面と同じ Nunito / cardShadow) | デザイン一致 | ☐ | ☐ |
| 1I.5 | ライセンス画面で GlobalKey 衝突エラーが出ない | エラー無し | ☐ | ☐ |

---

## 2. Webfront - 公開サイト (:3002)

| # | 項目 | 期待 | 結果 |
|---|---|---|---|
| 2.1 | TOP (/) Hero + Popular TOP 6 + News 3 件 | 全セクション | ☐ |
| 2.2 | メニュー (/menu) カテゴリ別グルーピング表示 | カテゴリ見出し + grid | ☐ |
| 2.3 | 品切れバーガーに overlay 表示 | 黒半透明 + 文言 | ☐ |
| 2.4 | メニュー詳細 (/menu/:id) 画像 + optionGroups 表示 | 全フィールド | ☐ |
| 2.5 | お知らせ (/news) 一覧 + カテゴリ絞り込み | pagination 動作 | ☐ |
| 2.6 | お知らせ詳細 (/news/:id) 本文 markdown 表示 | スタイル OK | ☐ |
| 2.7 | 会員登録 (/auth) で新規登録 → HttpOnly cookie セット | DevTools で確認 | ☐ |
| 2.8 | /mypage へ unauthenticated で行くと /auth?next=/mypage にリダイレクト | proxy ガード | ☐ |

---

## 3. Webfront - 管理画面 (:3002/admin)

### 3-A. 認証 / 共通

| # | 項目 | 期待 | 結果 |
|---|---|---|---|
| 3A.1 | /admin/login → 正しい admin creds でログイン → /admin/dashboard | 遷移 OK | ☐ |
| 3A.2 | 誤 creds で 401 → フォームにエラー | validation | ☐ |
| 3A.3 | unauthenticated で /admin/orders → /admin/login?next=/admin/orders にリダイレクト | proxy ガード | ☐ |
| 3A.4 | 全管理画面上部に AdminMaintenanceBanner (ON 時) | バナー表示 | ☐ |

### 3-B. ダッシュボード

| # | 項目 | 期待 | 結果 |
|---|---|---|---|
| 3B.1 | 本日の売上 / 注文数 / 平均単価 | 数字表示 | ☐ |
| 3B.2 | 売上推移 (直近 N 日) SVG チャート | 描画 OK | ☐ |

### 3-C. 注文

| # | 項目 | 期待 | 結果 |
|---|---|---|---|
| 3C.1 | /admin/orders が 10 秒ポーリングで新着を検知 | バッジ更新 | ☐ |
| 3C.2 | filter (status / 日付) 適用で件数更新 | API 再呼び出し | ☐ |
| 3C.3 | status 変更ボタンが allowed 遷移のみ活性 | 不正遷移は disabled | ☐ |
| 3C.4 | 不正遷移を試みた場合に toast / notification | エラー表示 | ☐ |
| 3C.5 | 「📥 CSV」で現在表示中 (filter 適用後) をダウンロード | ファイル生成 | ☐ |
| 3C.6 | CSV 日本語 (バーガー名) 文字化けなし | UTF-8 BOM | ☐ |

### 3-D. バーガー

| # | 項目 | 期待 | 結果 |
|---|---|---|---|
| 3D.1 | 一覧 + 画像 + status (販売中/停止中) | 全件表示 | ☐ |
| 3D.2 | 新規作成フォームで保存 → 一覧に増える | POST 成功 | ☐ |
| 3D.3 | 編集 (名前 / 価格 / 画像 URL / description) 保存 | 反映 | ☐ |
| 3D.4 | 販売可/停止 trigger → Mobile 側で即「現在品切れ」 | 同期 | ☐ |
| 3D.5 | 削除 → 確認ダイアログ → 一覧から消える | OK | ☐ |

### 3-E. カテゴリ

| # | 項目 | 期待 | 結果 |
|---|---|---|---|
| 3E.1 | 新規カテゴリ追加 → Mobile 検索 chip に反映 | 跨ぎ同期 | ☐ |
| 3E.2 | displayOrder 変更 → chip 並び順が変わる | 反映 | ☐ |
| 3E.3 | 使用中 (バーガーが紐づいている) カテゴリ削除は 409 で拒否 | エラー表示 | ☐ |

### 3-F. ユーザ

| # | 項目 | 期待 | 結果 |
|---|---|---|---|
| 3F.1 | 一覧 + 名前 / メール / is_active | 表示 | ☐ |
| 3F.2 | toggle で is_active=false → 当該ユーザが login 失敗 (USER_DEACTIVATED) | ブロック | ☐ |

### 3-G. 受け取り設定 / app-config / option / option-group

| # | 項目 | 期待 | 結果 |
|---|---|---|---|
| 3G.1 | 受け取り設定の slot 容量変更 → Mobile 側で満枠条件が変わる | 反映 | ☐ |
| 3G.2 | app-config (maintenance ON) → Mobile で起動時メンテ画面 | 表示 | ☐ |
| 3G.3 | option-group CRUD & option CRUD | 保存 OK | ☐ |
| 3G.4 | burger に option-group を紐付け → Mobile 詳細で選択肢が出る | 反映 | ☐ |

---

## 4. Backend (user-api + admin-api)

| # | 項目 | 期待 | 結果 |
|---|---|---|---|
| 4.1 | `./scripts/smoke.sh` 全 step ✅ | 全 step 成功 | ☐ |
| 4.2 | curl /health 両 API 200 | OK | ☐ |
| 4.3 | Swagger UI http://localhost:3100/api-docs 開ける | ページ表示 | ☐ |
| 4.4 | docker logs user-api / admin-api にエラーログ無し (5 分監視) | クリーン | ☐ |
| 4.5 | 同一 Idempotency-Key で POST /orders 2 回 → 同じ orderNumber 返却 | replay | ☐ |
| 4.6 | 15 分経過後の accessToken で /users/me → TOKEN_EXPIRED → mobile は自動 refresh | 透過復帰 | ☐ |
| 4.7 | logout 後の accessToken で /users/me → TOKEN_INVALID (sid 失効) | 認証拒否 | ☐ |
| 4.8 | login 試行を 11 回 /10 秒で叩く → RATE_LIMIT_EXCEEDED | 429 返却 | ☐ |

---

## 5. 跨ぎシナリオ (抜粋 / 詳細は qa_senario_testing.md)

「自動」列: `scripts/scenario_test.sh` (API 層跨ぎ) と `scripts/smoke.sh` (単体契約) で
どこまでカバー済みかの印。手動では残りの UI 反映 (emoji / overlay / chip 等) を確認。

| # | シナリオ | 自動 | 結果 |
|---|---|---|---|
| 5.1 | S1: 新規登録 → 注文 → admin status 進捗 → mobile 反映 | ✅ scenario (user→admin→user 3 段遷移) | ☐ |
| 5.2 | S2: user 側キャンセル | ✅ smoke (user cancel + current=null) | ☐ |
| 5.3 | S3: admin キャンセル + 不正遷移エラー | ✅ scenario (invalid→正常→user 反映) | ☐ |
| 5.4 | S4: カート multi-device 永続化 | ✅ scenario (別セッション共有 + clear 伝播) | ☐ |
| 5.5 | S5: 販売停止 → Mobile 品切れ | ✅ scenario (admin off → /burgers 消失→戻す) | ☐ |
| 5.6 | S6: カテゴリ CRUD → Mobile chip | ✅ scenario (CRUD → /categories 追随) | ☐ |
| 5.7 | S7: お知らせ (mobile / web) 整合 | ✅ scenario (/news 必須 field 保証) | ☐ |
| 5.8 | S8: 認証ライフサイクル | ✅ smoke (register/login/me/refresh/logout) | ☐ |
| 5.9 | S9: autofill / 強力パスワード事故防止 | — 手動のみ (iOS/Android keyboard) | ☐ |
| 5.10 | S10: CSV エクスポート | ✅ smoke (csv shape, admin orders field 保証) | ☐ |
| 5.11 | S11: 受け取り満枠 | ✅ scenario (capacity=1 → available=false) | ☐ |
| 5.12 | S12: refresh 自動復帰 | ✅ smoke (refresh / post-logout TOKEN_INVALID) | ☐ |

> ワンコマンド: `./scripts/smoke.sh && ./scripts/scenario_test.sh` が緑なら
> 「自動」列は全て carrying。「結果」列は手動の UI 反映確認用 (demo 直前に埋める)。

---

## 6. 既知の制約 / デモ時の注意

| 項目 | 内容 |
|---|---|
| 画像配信 | モバイルの `/burgers/N.jpg` は webfront の静的配信 (`:3002/burgers/`) に依存。webfront が落ちていると 🍔 placeholder になる |
| プッシュ通知 | バックグラウンド通知は未実装。フォアグラウンド時のみ MaterialBanner が出る |
| お知らせ詳細 | `/news/:id` モバイル詳細画面は未実装 (タップ無反応は仕様) |
| ユーザ側パスワードリセット | API 未実装。デモで password を忘れた場合は DB 直書き換えが必要 |
| Maestro E2E | 実装側の動きに追随しきれていないフローが `.maestro/flows/_disabled/` に退避中 |
