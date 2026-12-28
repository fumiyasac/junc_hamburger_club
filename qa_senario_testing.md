# QA シナリオテスト手順書

> 対象: モバイル (iOS / Android) + Webfront (public + admin) + Backend (user-api + admin-api)
> 目的: 画面単体ではなく **跨ぎシナリオ** (ユーザの 1 本の動作がどのコンポーネントを通って、どこに結果が反映されるか) で仕様が満たせていることを確認する
> 前段: 画面単位の細かい確認は [`verification_manual.md`](./verification_manual.md)、✓/✗ 記入チェックリストは [`qa_checklist.md`](./qa_checklist.md) を参照

## 検証前提

```
□ ./scripts/dev-up.sh  でバックエンド (3100 / 8081 / 3307) 起動済み
□ cd junc_hamburger_club_webfront && npm run dev  (webfront :3002)
□ Flutter: iOS シミュレータ or Android エミュレータでアプリ起動
   iOS:     flutter run -d "iPhone 17 Pro Max" --dart-define=API_HOST=localhost
   Android: flutter run -d emulator-5556         --dart-define=API_HOST=10.0.2.2
□ scripts/smoke.sh が全ステップ ✓ (基本契約の疎通確認)
□ admin: ADMIN_EMAIL / ADMIN_PASSWORD_PLAIN (backend .env) で /admin/login できる
```

---

## シナリオ一覧

| # | シナリオ | 主な通過コンポーネント | 想定時間 |
|---|---|---|---|
| S1 | 新規登録 → 注文完了 → 管理画面で status 進捗 → モバイルに即時反映 | Mobile / user-api / admin-api / Webfront admin | 10 min |
| S2 | ユーザ側キャンセル (`received` 中) | Mobile / user-api | 3 min |
| S3 | 管理側キャンセル + 不正遷移エラーの両確認 | Webfront admin / user-api / admin-api / Mobile | 5 min |
| S4 | カートの multi-device 永続化 | Mobile × 2 or Mobile + webfront 相当 API | 3 min |
| S5 | バーガーの availability off → Mobile で即「現在品切れ」 | Webfront admin / Mobile | 3 min |
| S6 | カテゴリ CRUD → Mobile 検索画面 chip に反映 | Webfront admin / Mobile | 3 min |
| S7 | お知らせ表示 (Mobile ホーム) と Web /news の整合 | Mobile / Webfront public | 2 min |
| S8 | 認証のライフサイクル (register → logout → login → refresh → logout 後失効) | Mobile / user-api | 5 min |
| S9 | iOS 強力パスワード / Android autofill 事故の防止確認 | Mobile | 3 min |
| S10 | CSV エクスポート (管理画面 orders) | Webfront admin | 2 min |
| S11 | 受け取り枠の満枠 → 代替選択 | Webfront admin / Mobile | 5 min |
| S12 | トークンのローテーション (TOKEN_EXPIRED 自動復帰) | Mobile / user-api | 3 min |

---

## S1. 新規登録 → 注文完了 → 管理側 status 進捗 → モバイル即時反映

**目的**: ユーザが注文した瞬間から店舗側の調理フローに乗り、終端ステータスまで漏れなく通知される一連の UX を担保する。3 source (mobile / user-api / admin) のステータス定義がずれていないことを間接的に確かめる。

**手順**:
1. (Mobile) ログアウト状態で `/register` → 新規登録 (`qa-s1+<timestamp>@example.com` / `password123`)
2. (Mobile) ホーム 🔥 メニューから任意のバーガー → 詳細 → 必須オプションを選び「カートに追加」
3. (Mobile) カートタブで「⏰ 受け取り時刻」を 1 枠選び「注文する」
4. (Mobile) 注文完了画面 → 「注文状況を確認する」
5. (Admin web :3002) `/admin/orders` を開き、最新注文 (orderNumber 一致) が **received** で表示されることを確認
6. (Admin web) ステータスを `received → preparing → ready → completed` の順に遷移
7. 各遷移後 1 秒以内に **Mobile 注文状況画面の emoji / ラベル** が追随することを確認 (polling 5〜15s)

**期待結果**:
- orderNumber が admin / mobile で完全一致
- モバイル側で `ready` 到達時にアプリ内 MaterialBanner (Haptic 付き) が出る
- `completed` でポーリングが停止する (CPU プロファイラで確認可、または 60s 待って API ログが増えないこと)

**チェック項目**:
- [ ] orderNumber 一致
- [ ] 4 段階遷移すべて反映
- [ ] 完了後にポーリング停止
- [ ] 注文履歴 (マイページ) にも完了として残る

---

## S2. ユーザ側キャンセル (`received` 中)

**目的**: 受付中だけユーザ自身がキャンセルできる仕様 (他ステータスでは不可) と、キャンセル後の表示崩れが無いことを確認。

**手順**:
1. S1 の手順 1〜4 と同じで新規注文 → 注文状況画面で `received`
2. 「注文をキャンセル」ボタン → 確認ダイアログ → 「キャンセルする」
3. 成功 SnackBar が出て emoji / badge が「キャンセル」に変わる
4. (Admin web) 同じ orderNumber が **cancelled** になっている
5. (Mobile) マイページ → 注文履歴に ❌ アイコン + キャンセルバッジで出る

**期待結果**:
- 成功 SnackBar のみ (エラー SnackBar が併発しない)
- `GET /orders/current` が null に戻る (ホームに戻って他タブへ切り替えてもバナーが出ない)

**チェック項目**:
- [ ] 成功 SnackBar のみ
- [ ] admin 側で cancelled 同期
- [ ] 注文履歴に正しくバッジ付きで表示
- [ ] キャンセル後、同画面で戻るボタンで前画面に戻れる (注文完了 or マイページ)

---

## S3. 管理側キャンセル + 不正遷移エラーの両確認

**目的**: admin 側の遷移ガード (received→ready 等の不正遷移が 409 で弾かれる) が UI + API 両方で守られることを確認。

**手順**:
1. S1 の 1〜4 で 新規注文作成
2. (Admin web) orders 一覧 → 対象注文の card
3. 「ready にする」を押す (本来 `received → preparing → ready` だが、admin UI は不正遷移をブロックしているはず → ボタン非活性 or 400 エラー notif)
4. 正しい順 `preparing → cancelled` で遷移させる
5. (Mobile) 注文状況画面が「キャンセル」で止まる

**期待結果**:
- 不正遷移はクライアント側で選択肢が出ない / もしくは server 側 `ORDER_INVALID_STATUS_TRANSITION` 409 で拒否される
- モバイルは polling で cancelled を受けて MaterialBanner 表示

**チェック項目**:
- [ ] 不正遷移が UI で選択不可 or エラー表示
- [ ] 正常遷移は 2xx
- [ ] モバイル側で status 同期

---

## S4. カートの multi-device 永続化

**目的**: カートがサーバ (DB) 側で保持されるため、アプリ再起動 / 別端末ログインでも復元される仕様を確認。

**手順**:
1. (Mobile A) ログイン → バーガー 2 種類を各 1 個追加
2. (Mobile A) `q` でアプリ停止 → 再度 `flutter run`
3. ログイン状態が維持 (refresh token 復活) + カートタブを開くと **2 種類がそのまま残っている**
4. 可能なら (Mobile B = 別シミュレータ or Android エミュレータ) 同じアカウントでログイン → カートが同一内容

**期待結果**:
- 再起動後もカート復元
- 複数端末ログインで同期

**チェック項目**:
- [ ] 再起動後の復元
- [ ] 注文確定でカート 0 件
- [ ] (任意) multi-device 同期

---

## S5. バーガー availability off → Mobile に即「現在品切れ」

**手順**:
1. (Admin web) `/admin/burgers` → 任意のバーガーの「販売中」トグルを OFF
2. (Mobile) 検索タブで該当バーガーのカードを確認: 画像オーバーレイに「現在品切れ」の旨
3. 詳細画面 → 「カートに入れる」ボタンが非活性
4. Admin トグルを戻す → Mobile で状態が戻る

**期待結果**: 両方の isAvailable 変更が ~20s 以内に反映 (ポーリング or 画面再訪)

**チェック項目**:
- [ ] 一覧カードの表示
- [ ] 詳細画面のボタン無効化
- [ ] 元に戻すと復活

---

## S6. カテゴリ CRUD → Mobile 検索画面 chip に反映

**手順**:
1. (Admin web) `/admin/categories` → 「サイド」など新カテゴリを追加 (emoji + displayOrder)
2. (Mobile) 検索タブで 📋 カテゴリから選ぶ chip 行に新規カテゴリが現れる
3. 新カテゴリを選択 → `GET /burgers?category=<id>` → 0 件 (未割当) の空状態が出る
4. (Admin web) 新カテゴリを削除 → Mobile でも chip から消える

**チェック項目**:
- [ ] 追加時に chip 増加
- [ ] 選択で絞り込み
- [ ] 削除時に chip から消失

---

## S7. お知らせ (Mobile ホーム) と Web /news の整合

**手順**:
1. (Web public) http://localhost:3002/news → 最新 3 件を確認
2. (Mobile) ホーム 📰 お知らせセクション → 同じタイトル / カテゴリ / 日付の 3 件が並ぶ
3. 1 件タップしても画面遷移しない (詳細未実装 = 本 PR のスコープ外、無反応は仕様)

**チェック項目**:
- [ ] 件数一致 (3 件)
- [ ] タイトル / カテゴリ pill / 日付が揃う

---

## S8. 認証のライフサイクル

**手順**:
1. (Mobile) `qa-s8+<ts>@example.com` で新規登録 → 自動で `/home`
2. マイページ → 「ログアウト」→ login 画面に戻る
3. 同じメール/パスワードで login → `/home`
4. マイページ → ログアウト → **(ここで scripts で 15 分経過をシミュレートしなくてよい)** → 再 login
5. 登録時に iOS が「強力なパスワード」を提案してこないこと (S9 参照)

**期待結果**: 全遷移で `TOKEN_MISSING` / `TOKEN_INVALID` の error SnackBar が出ない (AuthInterceptor が自動復帰)

**チェック項目**:
- [ ] 登録 → ログアウト → ログインが連続して通る
- [ ] アプリ再起動後にログイン状態が復元される (refresh)

---

## S9. iOS 強力パスワード / Android autofill 事故の防止

**目的**: 過去事故 (iOS Strong Password が勝手に発動してユーザー意図と異なる値で登録される) の再発防止確認。

**手順**:
1. (iOS) 登録画面を開き、パスワード欄にフォーカス
2. iOS が「強力なパスワードを自動生成」オーバーレイを出さないこと (hint が newPassword に明示されているが、ユーザが任意入力したい場面では overlay は出なくなるはず)
3. 任意の 8 文字以上を入力して登録 → ログアウト → 同じパスワードで login 成功
4. (Android) autofill から以前の候補が最優先サジェストされないこと

**チェック項目**:
- [ ] 登録 → ログイン が同じパスワードで成功
- [ ] 保存済みパスワードが autofill 候補に出る (正しいサジェスト)

---

## S10. CSV エクスポート (管理画面 orders)

**手順**:
1. (Admin web) `/admin/orders` → filter で日付 / status を絞る
2. 「📥 CSV」ボタン → csv ファイルがダウンロード
3. csv を開き、列: `orderNumber` / `status` / `totalAmount` / `createdAt` / `items[].burgerName` 相当が含まれる

**チェック項目**:
- [ ] 現在の filter 状態の件数と csv 行数が一致
- [ ] 日本語 (バーガー名) が文字化けしない

> 自動チェック: `scripts/smoke.sh` の "csv shape" ステップで、admin orders API が CSV 生成に必要なフィールドを全て返すことを常時監視している。

---

## S11. 受け取り枠の満枠 → 代替選択

**手順**:
1. (Admin web) `/admin/pickup-settings` で枠容量を 1 に下げる
2. (Mobile A) 11:00 枠で注文確定 → 成功
3. (Mobile B 別アカウント) 11:00 枠を選ぶと「満」バッジ付きで disabled、他の時刻のみ選択可
4. (Admin web) 容量を戻す

**チェック項目**:
- [ ] 満枠の UI (線 strike + 満バッジ) が出る
- [ ] 他枠は選択可能
- [ ] 設定変更が Mobile 側の refresh ボタンで反映される

---

## S12. トークンのローテーション (TOKEN_EXPIRED 自動復帰)

**目的**: 15 分の accessToken 期限切れを自動で refresh して裏で復帰することを確認。

**手順**:
1. (Mobile) ログイン → マイページ → 15 分放置 (または env で `ACCESS_TOKEN_TTL_SEC=10` に短縮して再起動)
2. 15 分経過後にカートタブへ切り替え → バックグラウンドで refresh → 画面に error が出ないまま動作継続
3. docker log で `/auth/refresh` が 1 回だけ呼ばれていることを確認

**チェック項目**:
- [ ] 画面にエラー無く継続
- [ ] refresh が 1 回のみ (mutex)
- [ ] 並列リクエスト中の refresh も 1 回だけ (他 API 呼び出しが不要なエラーを起こさない)

---

## 補足: 自動チェック

### `scripts/smoke.sh` — 単体 API 疎通

各エンドポイント個別の契約確認。CI 想定:

| 項目 | 対応シナリオ |
|---|---|
| register / login / me / refresh / logout | S8, S9 |
| burgers list / detail / categories | S5, S6 |
| cart add / preview / order (idempotency) | S1, S4 |
| order current / user cancel | S2 |
| admin login / admin invalid transition / admin status update | S1, S3 |
| admin orders CSV shape (field 保証) | S10 |

### `scripts/scenario_test.sh` — 跨ぎシナリオの API 層自動化

本ドキュメントの跨ぎシナリオのうち、**データフロー (admin 側変更 → user 側で反映 / セッション跨ぎ 等)** を自動化。UI タップが必要な箇所は人手確認に残す:

| シナリオ | 自動カバー | 手動確認が残る部分 |
|---|---|---|
| S1 | 注文作成 → admin 3 段遷移 → user status 追随 → current null | モバイル画面の emoji 反映 / MaterialBanner |
| S2 | user cancel + Order shape 保証 + preparing 中は 409 | モバイル SnackBar / status badge |
| S3 | admin 不正遷移 409 → 正常キャンセル → user 側反映 | admin UI のボタン非活性 |
| S4 | 別セッションで同一カート共有 / 一方 clear で両方空 | モバイル再起動後の表示 |
| S5 | admin availability off → user /burgers から消える → 戻す | モバイルの「現在品切れ」overlay |
| S6 | admin カテゴリ追加 → user /categories +1 → 削除で元 | モバイル検索画面の chip 反映 |
| S7 | /news エンベロープの field 保証 | モバイル 📰 お知らせ 3 件の見た目 |
| S8 | register→logout→login→refresh→post-logout TOKEN_INVALID + 90s grace | モバイル autofill 事故防止 (S9) |
| S11 | capacity 下げ → 対象 slot available=false | モバイル slot chip の「満」表示 |

### `scripts/qa_all.sh` — 3 段ゲートの統合 runner

smoke + scenario を 1 コマンドで通し、失敗したゲートを明示:

```bash
./scripts/qa_all.sh
# → Gate1/smoke OK → Gate2/scenario OK → 全自動ゲート通過
# (2026-12-28 時点: smoke 24 step + scenario 38 step = 62 step 全緑)
```

Smoke → Scenario → 手動チェックリスト (`qa_checklist.md`) の 3 段で品質ゲート。
