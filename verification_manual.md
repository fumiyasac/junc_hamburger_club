# JUNC Hamburger Club — 検証手順書

> 対象読者：アプリの動作を確認したい方（初心者向け）  
> 目的：各画面・機能が正しく動作することをスクリーンショット付きで確認する

---

## 目次

1. [検証の前提条件](#1-検証の前提条件)
2. [Mobileアプリの画面検証](#2-mobileアプリの画面検証)
   - [2-1 オンボーディング画面](#2-1-オンボーディング画面)
   - [2-2 ホーム画面](#2-2-ホーム画面)
   - [2-3 検索画面](#2-3-検索画面)
   - [2-4 バーガー詳細画面](#2-4-バーガー詳細画面)
   - [2-5 カート画面](#2-5-カート画面)
   - [2-6 注文完了・注文状況画面](#2-6-注文完了注文状況画面)
   - [2-7 マイページ (プロフィール + 注文履歴 + ログアウト)](#2-7-マイページ)
   - [2-8 プロフィール編集 (名前 / パスワード / アカウント削除)](#2-8-プロフィール編集)
   - [2-9 ヘルプ・お問い合わせ画面](#2-9-ヘルプお問い合わせ画面)
   - [2-10 検索履歴 + ステータス通知 + Maestro](#2-10-検索履歴--ステータス通知の補足)
3. [バックエンドAPIの検証](#3-バックエンドapiの検証)
4. [Webフロントエンドの検証](#4-webフロントエンドの検証)
5. [Android エミュレーター検証手順](#5-android-エミュレーター検証手順)
6. [iOS シミュレーター検証手順](#6-ios-シミュレーター検証手順)
7. [検証チェックリスト（一覧表）](#7-検証チェックリスト一覧表)

---

## 1. 検証の前提条件

検証を始める前に、以下が完了していることを確認してください。

```
□ バックエンド起動済み（docker compose up -d）
□ curl http://localhost:3100/health → {"status":"ok","service":"junc-user-api"}
□ curl http://localhost:8081/health → {"status":"ok","service":"junc-admin-api"}
□ Webフロントエンド起動済み（npm run dev）
□ http://localhost:3002 にアクセスできることを確認
□ Flutterアプリがシミュレーター/エミュレーターで起動済み
```

詳細な起動手順は [procedure_manual.md](procedure_manual.md) を参照してください。

### 1-1. Flutter アプリの起動モード (`USE_MOCK` 切替)

Flutter アプリは **USE_MOCK dart-define** で以下 2 モードを切り替える:

| モード | 起動コマンド (iOS) | 起動コマンド (Android) | 用途 |
|---|---|---|---|
| **Mock モード** (default: false → true 指定) | `flutter run -d "iPhone 17 Pro Max" --dart-define=USE_MOCK=true` | `flutter run -d emulator-5556 --dart-define=USE_MOCK=true` | バックエンド不要。Maestro E2E や UI 単体の見た目確認 |
| **実 API モード** (default) | `flutter run -d "iPhone 17 Pro Max" --dart-define=API_HOST=localhost` | `flutter run -d emulator-5556 --dart-define=API_HOST=10.0.2.2` | user-api に直接接続。本検証の基本モード |

- 実 API モードは下表の **Repository 層がすべて `Api*Repository` 実装に切り替わる** (burger / category / user / cart / order / pickup_slot)
- Mock モードは `mock_data.dart` と `Mock*Repository` ベースで動作し、サーバーに届かない
- 2 モードを 1 日のうちで切り替える場合は、ターミナルを分けて `--dart-define=` の値ごとにインスタンスを使い分けるのが分かりやすい

### 1-2. 認証とトークンの前提 (実 API モード時のみ)

- アクセストークン: **メモリ保持** (15 分 TTL)。アプリを kill すると消える
- リフレッシュトークン: **flutter_secure_storage (OS キーチェーン)** に保存 (30 日 TTL)
- 401 `TOKEN_EXPIRED` は Dio AuthInterceptor が自動 refresh → 元リクエストを再送
- 401 `TOKEN_INVALID` / `TOKEN_REUSE_DETECTED` / `USER_DEACTIVATED` および refresh 失敗時は **強制ログアウト** → `/onboarding` に遷移
- 詳細設計は [`docs/flutter_auth_guide.md`](docs/flutter_auth_guide.md) を参照

---

## 2. Mobileアプリの画面検証

### 2-1 オンボーディング画面

**検証シナリオ:** 初めてアプリを起動した際に表示されるウェルカム画面の確認

#### 検証手順

```
1. アプリのデータをリセットする
   - Android: 設定 → アプリ → JUNC → ストレージ → データを消去
   - iOS シミュレーター: アプリを長押し → 削除 → flutter run で再インストール

2. アプリを起動する

3. 以下を確認する:
   □ JUNC ロゴ・タイトルが表示される
   □ アプリの説明テキストが表示される
   □ 横スワイプでページが切り替わる（インジケーター連動）
   □ 最後のページで「はじめる」ボタンが表示される
   □ 「はじめる」ボタンをタップすると登録・ログイン画面へ遷移する
```

#### 期待する表示

```
┌────────────────────────┐
│                        │
│     🍔 JUNC            │
│  Hamburger Club        │
│                        │
│  本格バーガーをあなた  │
│  のスマホから。        │
│                        │
│     ● ○ ○             │  ← ページインジケーター
│                        │
│  ┌──────────────────┐  │
│  │    はじめる      │  │  ← 3ページ目のみ表示
│  └──────────────────┘  │
│                        │
└────────────────────────┘
```

---

### 2-2 ホーム画面

**検証シナリオ:** ログイン後のメイン画面の各要素を確認する

#### スクリーンショット

![ホーム画面](screenshots/screen_home.png)

#### 確認項目

```
□ ローディング
   □ データ取得中にシマー（骨格）アニメーションが表示される

□ ヘッダー
   □ 「こんにちは、〇〇さん 👋」というグリーティングが表示される
   □ 「JUNC 🍔」タイトルが表示される
   □ 右上にユーザーアイコン（アバター）が表示される

□ 検索バー (#120 で追加)
   □ ヘッダー直下に「🔍 バーガーを検索」の検索バーが表示される
   □ タップすると `/search` (検索画面) に遷移する
   □ Semantics identifier: `home_search_bar`

□ 進行中注文バナー (currentOrder あり時のみ)
   □ ステータス絵文字 + 注文番号 + ステータスラベル
   □ タップで注文状況画面 `/order-status/:orderId` に遷移

□ 人気バーガーセクション
   □ 「🔥 人気バーガー」タイトルが表示される
   □ バーガーのサムネイル画像が表示される
   □ バーガー名・価格が表示される
   □ 「すべて見る」で検索画面に遷移

□ カテゴリセクション
   □ 「📋 カテゴリから探す」タイトルが表示される
   □ **先頭に「🍔 すべて」チップ (#120)** が表示される
   □ カテゴリチップ（クラシック・グルメ・チキン・ベジタリアン）が表示される
   □ 「すべて」タップで全バーガー、カテゴリタップでそのカテゴリのバーガー
   □ 選択チップはプライマリ色でハイライト + 影がつく
   □ Semantics identifier: `home_category_all_chip`

□ グリッド表示
   □ 2 列 x アスペクト比 0.75 の商品カード
   □ **カテゴリ別一覧が空のとき** 「🍽 このカテゴリの商品はまだありません」を表示

□ ボトムナビゲーション
   □ 「ホーム」「検索」「カート」の3タブが表示される
   □ 現在のタブがハイライトされる（コーラルカラー）
```

---

### 2-3 検索画面

**検証シナリオ:** バーガーをキーワードで検索する機能を確認する

#### スクリーンショット

![検索画面](screenshots/screen_search.png)

#### 確認項目

```
□ 初期表示
   □ 「🔍 バーガーを探す」タイトルが表示される
   □ 検索バーが表示される
   □ タグチップが表示される（人気・ヘルシー・辛い・プレミアム・ヴィーガン）

□ キーワード検索（400ms デバウンス）
   □ 「チーズ」と入力 → チーズを含むバーガーが表示される
   □ バーガー名・価格・説明が表示される

□ タグ検索
   □ 「人気」タグをタップ → 人気タグが付いたバーガーが表示される

□ 検索結果ゼロ
   □ `xxxxx` など存在しないキーワードを入力
   → 「該当するバーガーが見つかりませんでした」が表示される

□ クリア
   □ 検索バーをクリアすると初期状態に戻る
```

#### キーワード検索テストケース

| 検索キーワード | 期待する結果 |
|---|---|
| `チーズ` | チーズを含むバーガーが表示 |
| `チキン` | チキン系バーガーが表示 |
| `ヴィーガン` | ヴィーガン対応バーガーが表示 |
| `xxxxx` | 「見つかりませんでした」メッセージが表示 |
| （空白） | 初期状態に戻る |

---

### 2-4 バーガー詳細画面

**検証シナリオ:** バーガーをタップして詳細情報を確認する

#### スクリーンショット

![バーガー詳細画面](screenshots/screen_detail.png)

#### 確認項目

```
□ ヘッダー
   □ SliverAppBar でバーガーの画像が大きく表示される
   □ スクロールダウンすると AppBar が収縮してタイトルが表示される
   □ 「←」戻るボタンが表示される

□ バーガー情報
   □ タグ（定番・人気など）が表示される
   □ バーガー名が表示される
   □ 星評価・レビュー数が表示される
   □ バーガーの説明文が表示される
   □ カロリー情報が表示される

□ 材料セクション
   □ 「材料」タイトルが表示される
   □ 材料チップが表示される（ビーフパティ・レタス・トマト・オニオン等）

□ オプション選択 (#121)
   □ 詳細取得時に optionGroups が降ってきたら、グループ単位でセクションが表示される
   □ 必須グループは「必須」バッジ + 単一選択 (ラジオ)、任意グループは「任意」バッジ
   □ maxSelect >= 2 のグループは複数選択 (チェック) で「最大 N 個」の説明
   □ 売り切れオプション (isAvailable=false) は disable + 取り消し線 + 「売切」
   □ priceDelta は「+¥150」のように右側に表示
   □ 必須が未選択のときは下部ボタンが「必須オプションを選択」で無効化される

□ カートに追加
   □ 数量調整ボタン（−・＋）が表示される
   □ 「−」で数量が減る（1未満にはならない）
   □ 「＋」で数量が増える
   □ 「カートに入れる ¥XXX」ボタン: 価格は (burgerPrice + 選択オプション合計) × 数量
   □ ボタンをタップするとスナックバーで「XXX をカートに追加しました」が表示される
   □ ボトムナビのカートアイコンにバッジ（数量）が表示される
   □ 同じバーガーをカートに追加済みの場合、「カートに入っています」状態になる
   □ **同じオプション組** で追加 → カートで数量加算、**違うオプション組** → 別行として追加される (#122)
```

---

### 2-5 カート画面

**検証シナリオ:** カートの内容を確認・変更して注文する

#### スクリーンショット

![カート画面](screenshots/screen_cart.png)

#### 確認項目

```
□ カートの内容表示
   □ 「🛒 カート」タイトルが表示される
   □ 商品名・画像が表示される
   □ **選択オプション名** が「ダブル / チェダー」のように「/」区切りで小さく表示される (#122)
   □ 単価は (burgerPrice + optionsDelta) × 数量

□ 受け取り時刻セクション (#124)
   □ 「⏰ 受け取り時刻」タイトル、右端にリロード (`refresh`) ボタン
   □ 時刻チップが水平スクロールで並ぶ (HH:mm 表示)
   □ 満枠は disable + 取り消し線 + 「満」、残 1 は「残1」警告色
   □ 休業時は closedReason、全満枠は「本日は予約枠に空きがありません」
   □ 初期ロード時は最初の available な時刻が選択済み (プライマリ色)
   □ Semantics identifier: `pickup_slot_HH:mm`

□ 数量変更
   □ 「＋」ボタンで数量が1増える
   □ 「−」ボタンで数量が1減る
   □ 数量が1のとき「−」を押すと商品がカートから削除される
   □ 🗑 ボタンで商品を個別に削除できる
   □ 「すべて削除」でカートが空になる

□ 料金計算 (#123 以降はサーバー計算値をそのまま表示)
   □ 「小計」「消費税 (10%)」「合計」がサーバー計算値で表示される
   □ 実 API モードでは `/cart` レスポンスの `subtotal / tax / total`、Mock モードでは Mock 内で同じルール (税率 10%, 税は floor) で合成
   □ 選択オプションの priceDelta が反映されている

□ 注文ボタン
   □ 「🍴 注文する（¥XXX）」ボタンが表示される
   □ タップすると注文完了画面へ遷移する (Mock モード)、または `/orders` に Idempotency-Key UUID v4 付きで POST (実 API モード)
   □ **PICKUP_SLOT_FULL / CART_EMPTY / OPTION_OUT_OF_STOCK_AT_ORDER** などのエラーはエラー SnackBar で表示される (ユーザーが別時間を選ぶか、カートを修正する)

□ カートが空の場合
   □ 「カートは空です」メッセージが表示される
   □ 「メニューを見る」ボタンが表示される
```

#### 料金計算の確認例

| 商品 | 単価 | 数量 | 小計 |
|---|---|---|---|
| JUNCクラシックバーガー | ¥680 | 1 | ¥680 |
| 消費税（10%） | — | — | ¥68 |
| **合計** | — | — | **¥748** |

---

### 2-6 注文完了・注文状況画面

**検証シナリオ:** 注文を確定して注文状況を確認する

#### 確認項目

```
□ 注文完了画面
   □ ✅ アイコンと「ご注文ありがとうございます！」メッセージが表示される
   □ 注文番号が表示される
   □ **受け取り予定 (pickupAt)** または準備完了予定 (estimatedReadyAt) が HH:mm で表示される (#125)
   □ 注文内容の概要が表示される（商品名・合計金額）
   □ 「注文状況を確認する」ボタンが表示される

□ 注文状況画面 (#125 で 15 秒ポーリング)
   □ 注文ステータス + 絵文字が表示される
   □ 進行ステッパーが current index までハイライト
   □ ヘッダーに注文時刻 (`注文 MM/dd HH:mm`) と **受け取り予定** を表示
   □ **最終更新 (updatedAt)** が createdAt より新しければ表示される
   □ 受け取りまでの残り時間 (pickupAt 優先、無ければ estimatedReadyAt)
      - 1 時間以上残っていれば「約 N 時間 N 分」
      - 過ぎていたら「お越しください」
   □ 各 item に選択オプション (fat shape) または optionCount (slim) が表示される
   □ ポーリング間隔は 15 秒。completed / cancelled に達したら停止
   □ Pull-to-refresh / 右上リロードボタンで即時更新可能
```

#### 注文ステータスの遷移

実 API モードでは管理画面経由でステータス遷移。Mock モードでは経過時間で擬似遷移:

| 経過時間 (Mock) | ステータス | 表示 |
|---|---|---|
| 0〜15秒 | 受付済み (received) | 📋 |
| 15〜40秒 | 調理中 (preparing) | 👨‍🍳 |
| 40〜60秒 | 受取可能 (ready) | 🔔 |
| 60秒〜 | 完了 (completed) | ✅ |

実 API モードでのステータス遷移は管理画面経由 (§9-5 参照)。 不正遷移は `ORDER_INVALID_STATUS_TRANSITION` で 409 が返り、details に current / requested / allowed が入る。

#### アプリ内ステータス通知 (#147)

- ホームや他タブに居るときでも、ポーリングで status が変化したら
  **MaterialBanner** が画面上部に表示される
- 絵文字 + 注文番号 + 新ステータス名 + 「確認する」「閉じる」アクション
- 「確認する」で `/order-status/:orderId` に遷移
- HapticFeedback.mediumImpact で軽い触覚フィードバック
- 初回観測 / 同一 status の再 notify では発火しない
- バックグラウンド (アプリが閉じている) 時の OS プッシュは未実装 (別タスク)

---

### 2-7 マイページ

**検証シナリオ:** ボトムナビ 4 つ目のタブで、プロフィール・注文履歴・ログアウトを確認する (#141)

#### 確認項目

```
□ ボトムナビに「マイページ」タブがある (person アイコン)
□ タブを開くと「👤 マイページ」タイトル
□ プロフィールカード
   □ ログイン中ユーザーの name がアバター + 名前で表示される
   □ email が小さく表示される
□ 「プロフィール編集」TextButton が右下にあり、タップで /profile/edit に遷移
□ 「📋 注文履歴」セクション
   □ 初回表示時に /orders を叩き (API 実モード) ロード完了
   □ 注文なし: 「🧾 まだ注文履歴がありません」
   □ 注文あり: 各カードに 絵文字 + 注文番号 + ステータスバッジ +
     item 要約 + createdAt (MM/dd HH:mm) + 合計金額 + chevron
   □ カードタップで /order-status/:orderId に push (既存画面を再利用)
   □ Pull-to-refresh でリスト再取得
   □ Semantics identifier: `order_history_card_<id>`
□ 「ヘルプ・お問い合わせ」LinkRow (ログアウト直上、chevron 付き)
□ 「ログアウト」ボタン (赤枠)
   □ タップで確認ダイアログ → 「ログアウト」押下で /onboarding に戻る
   □ SharedPreferences の user キャッシュ + 検索履歴 + AuthStore が全てクリア
```

---

### 2-8 プロフィール編集

**検証シナリオ:** 名前変更 / パスワード変更 / アカウント削除を確認する (#142 / #144)

#### 確認項目

```
□ /profile/edit に遷移できる (マイページから)
□ 名前変更セクション
   □ 現在の name が TextField に初期セットされている
   □ 空文字で保存 → 「名前を入力してください」エラー表示
   □ 新しい名前で「名前を保存」→ SnackBar 「名前を更新しました ✅」
   □ 保存後にマイページに戻ると新しい name が表示される
   □ ApiException.VALIDATION_FAILED → エラー文言表示

□ パスワード変更セクション
   □ 現在 / 新規 / 確認 の 3 入力
   □ 新規 8 文字未満 → 「8 文字以上で入力してください」クライアント validate
   □ 新規と確認が不一致 → 「一致しません」クライアント validate
   □ 成功時に SnackBar 「パスワードを変更しました ✅」+ 入力クリア
   □ サーバー側 VALIDATION_FAILED は ValidationFailedException として表示
   □ (手動) 変更後に旧パスワードでログイン不可、新パスワードでログイン可

□ ⚠️ アカウント削除セクション
   □ 「アカウントを削除」をタップ → 確認ダイアログ
   □ ダイアログ内で「DELETE」と入力しないと「削除する」が有効化されない
   □ 削除実行で DELETE /users/me → clearUser → setLoggedOut →
     /onboarding に戻る
   □ (手動) 削除後に同じメールで再ログイン不可 (is_active=0)
```

---

### 2-9 ヘルプ・お問い合わせ画面

**検証シナリオ:** 静的な FAQ / 会社情報 / 規約 / ライセンスページを確認する (#148)

#### 確認項目

```
□ /support に遷移できる (マイページから)
□ ❓ よくある質問
   □ 5 件の ExpansionTile (キャンセル / 受け取り遅延 / 支払い /
     アカウント削除 / 通知)
   □ タップで展開して回答文が読める
□ 📮 お問い合わせ
   □ サポート用メールアドレスが SelectableText で表示
   □ コピーアイコンで Clipboard にコピー + SnackBar で告知
□ ℹ️ 会社情報 / 規約
   □ 運営会社 / 所在地 / アプリバージョン (静的)
   □ プライバシーポリシー: ボトムシートで本文表示 (サンプル文言)
   □ 利用規約: ボトムシートで本文表示 (サンプル文言)
   □ オープンソースライセンス: showLicensePage で Flutter 標準画面
```

---

### 2-10 検索履歴 + ステータス通知の補足

これらは画面を跨ぐ機能として検証する。

```
□ 検索履歴 (#146)
   □ 検索画面で成功した検索 (0 件ヒット含む) は自動で履歴に追加
   □ 空クエリに戻ると「🕘 最近の検索」chip 一覧が表示 (最大 10 件、最新順)
   □ 履歴 chip タップで即検索、× で個別削除、「すべて消す」で一括
   □ ログアウトで履歴もクリア (他人が端末を触るシナリオ対策)

□ Maestro E2E (#149 / #150)
   □ .maestro/flows/pickup_and_order.yaml: pickup_slot_12:00 を選んで
     注文確定、完了画面に「受け取り予定：12:00」
   □ .maestro/flows/options_and_order.yaml: ダブル + チェダーを選択、
     売切アボカドは選べない、カートで「ダブル / チェダーチーズ」+ 合計 ¥1573
   □ .maestro/flows/mypage_and_signout.yaml: 登録 → 注文 → マイページ →
     プロフィール編集 → ヘルプ → ログアウト
   □ 全て USE_MOCK=true 前提 (バックエンド不要)
```

---

## 3. バックエンドAPIの検証

### curlコマンドを使った確認

以下のコマンドは **上から順番に** 実行してください。ログインで取得したトークンを自動的に次のコマンドで使います。

#### ヘルスチェック

```bash
curl -s http://localhost:3100/health | jq .
# 期待: {"status":"ok","service":"junc-user-api"}

curl -s http://localhost:8081/health | jq .
# 期待: {"status":"ok","service":"junc-admin-api"}
```

#### ユーザー登録

```bash
curl -s -X POST http://localhost:3100/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "name": "テストユーザー",
    "email": "test@example.com",
    "password": "password123"
  }' | jq .
```

**期待するレスポンス:**
```json
{
  "data": {
    "token": "eyJhbGciOiJIUzI1NiJ9...",
    "user": {
      "id": 1,
      "name": "テストユーザー",
      "email": "test@example.com"
    }
  }
}
```

#### ログイン（トークンを変数に自動保存）

```bash
# ログインして TOKEN 変数に自動格納
TOKEN=$(curl -s -X POST http://localhost:3100/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"password123"}' \
  | jq -r '.data.token')

echo "TOKEN: $TOKEN"
```

#### バーガー情報の取得（認証不要）

```bash
# カテゴリ一覧
curl -s http://localhost:3100/api/v1/burgers/categories \
  | jq '.data.categories[].name'

# バーガー一覧（20件確認）
curl -s http://localhost:3100/api/v1/burgers \
  | jq '.data.burgers | length'
# 期待: 20

# バーガー検索
curl -s "http://localhost:3100/api/v1/burgers/search?q=チーズ" \
  | jq '.data.burgers[].name'
```

#### カートと注文（認証が必要）

```bash
# カートにバーガーを追加
curl -s -X POST http://localhost:3100/api/v1/cart \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $TOKEN" \
  -d '{"burgerId":"1","quantity":2}' | jq .

# カート内容を確認
curl -s http://localhost:3100/api/v1/cart \
  -H "Authorization: Bearer $TOKEN" | jq .

# 注文を作成
curl -s -X POST http://localhost:3100/api/v1/orders \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $TOKEN" \
  -d '{"notes":"ソース多めでお願いします"}' | jq .

# 注文履歴を確認
curl -s http://localhost:3100/api/v1/orders \
  -H "Authorization: Bearer $TOKEN" \
  | jq '.data.orders[0].status'
# 期待: "received" または "pending"
```

#### Swagger UIでの確認

ブラウザで `http://localhost:3100/api-docs` を開くと、全APIをGUIで試すことができます。

```
手順:
1. http://localhost:3100/api-docs を開く
2. POST /api/v1/auth/login を展開する
3. "Try it out" ボタンをクリック
4. リクエストボディにメール・パスワードを入力
5. "Execute" ボタンをクリック
6. レスポンスの token をコピー
7. 画面上部の "Authorize" ボタンで Bearer <token> を設定
8. 認証が必要なAPIも試せるようになる
```

---

## 4. Webフロントエンドの検証

### 一般ユーザー向けページ

#### トップページ（`http://localhost:3002`）

```
確認項目:
□ ヘッダー（JUNC ロゴ・ナビゲーション）が表示される
□ ヒーローセクション（バーガー画像・キャッチコピー）が表示される
□ 「メニューを見る」ボタンがある
□ フッターが表示される
```

#### メニュー一覧（`http://localhost:3002/menu`）

```
確認項目:
□ バーガーの一覧が表示される（20件）
□ カテゴリでフィルタリングできる
□ バーガーをクリックすると詳細ページへ遷移する
```

### 管理者ページ

#### 管理者ログイン（`http://localhost:3002/admin/login`）

```
確認項目:
□ メール・パスワードの入力フォームが表示される
□ 正しい認証情報でログインできる
  - メール: admin@junc.com
  - パスワード: admin123
□ ログイン後、ダッシュボードへリダイレクトされる
□ 誤った認証情報ではエラーメッセージが表示される
□ 未認証で /admin/dashboard にアクセスすると /admin/login へリダイレクトされる
```

#### 管理者ダッシュボード（`http://localhost:3002/admin/dashboard`）

```
確認項目:
□ 総売上・注文数・ユーザー数のサマリーが表示される
□ 最近の注文一覧が表示される
□ 左サイドバーにナビゲーションメニューがある
```

#### 注文管理（`http://localhost:3002/admin/orders`）

```
確認項目:
□ 注文一覧が表示される (limit=50)
□ ステータスフィルターが動作する
□ 注文ステータスを更新できる
□ 10 秒以内に一覧が自動更新される (別タブで注文作成→ /admin/orders 側は
  リロード不要で表示)。NEXT_PUBLIC_ADMIN_POLL_INTERVAL_MS 未設定時は 10 秒
□ 新着注文が黄色強調 +「✨ 新着 N 件」バッジ、30 秒で自動解除
□ サイドバー「注文管理」に新着件数の赤バッジ
□ ブラウザタブタイトルに (N) JUNC Admin が付く (他 admin ページでも同様)
□ 「最終更新 HH:mm:ss」が自動更新ごとに進む
□ 「🔄 更新」ボタンで手動再取得できる (ステータス変更中は非活性)
□ ステータス変更中は定期取得が一時停止し、変更後に即時反映される
```

#### マイページ（`http://localhost:3002/mypage`）

```
確認項目:
□ 未ログインで /mypage/orders を開くと /auth?next=/mypage/orders に戻される
□ /auth で登録 or ログインすると next 先 (または /mypage) に遷移
□ /mypage: プロフィール概要 + 直近 3 件の注文 + 進行中注文バナー (received/preparing/ready)
□ /mypage/orders: ページネーション (page / limit=10)、Prev/Next ボタン
□ /mypage/orders/:id: 明細 + ステータスタイムライン、進行中は 10 秒間隔で自動更新
□ received 状態の注文を自分でキャンセルできる (confirm ダイアログ)
□ preparing 以降はキャンセルボタンが表示されない
□ /mypage/profile: 名前変更・パスワード変更
□ Header の「ログアウト」で Cookie が消え、トップページに戻る
□ 開発者ツール: localStorage に junc_token / junc_user / junc_admin_token が残っていない
□ 開発者ツール: Cookie に junc_user_access (HttpOnly) / junc_user_refresh (HttpOnly) が存在
□ access token 期限切れ (ACCESS_TOKEN_TTL_SEC=10 で backend 起動) でも操作を続けられる
```

---

### 4-8 受け取り枠 (Pickup Slot) の検証

**事前条件**
- `04_pickup_slot_migration.sql` を適用済み、または `docker compose down -v && up -d --build` 済み
- user-api / admin-api が稼働中
- JST 午前中 (リードタイム判定の確認に午後では当日枠が全て埋まる)

#### 4-8-1 User API: 枠一覧と注文

```bash
TODAY=$(TZ=Asia/Tokyo date +%Y-%m-%d)
TOMORROW=$(TZ=Asia/Tokyo date -v+1d +%Y-%m-%d 2>/dev/null || TZ=Asia/Tokyo date -d "+1 day" +%Y-%m-%d)

# 枠一覧 (明日の全 40 枠)
curl -s "http://localhost:3100/api/v1/pickup-slots?date=$TOMORROW" | jq '.data | {closed, count: (.slots | length), first: .slots[0], last: .slots[-1]}'
# 期待: closed=false, count=40, first=11:00, last=20:45

# lookahead 超過
curl -s "http://localhost:3100/api/v1/pickup-slots?date=$(TZ=Asia/Tokyo date -v+10d +%Y-%m-%d)" | jq '.data.closedReason'
# 期待: "past_lookahead"

# date 未指定で 400
curl -s -w "\n%{http_code}" "http://localhost:3100/api/v1/pickup-slots"
# 期待: 400

# 注文の pickupAt エラーケース (ユーザー作成 + カート追加後)
curl -s -X POST http://localhost:3100/api/v1/orders -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"pickupAt\":\"${TOMORROW}T11:07:00+09:00\"}" | jq .
# 期待: { success:false, error:"Invalid pickupAt", code:"pickup_boundary" } + 400

curl -s -X POST http://localhost:3100/api/v1/orders -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"pickupAt\":\"${TOMORROW}T10:00:00+09:00\"}" | jq .
# 期待: code=pickup_out_of_hours + 400

# 正常系
curl -s -X POST http://localhost:3100/api/v1/orders -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"pickupAt\":\"${TOMORROW}T12:00:00+09:00\"}" | jq '.data.pickupAt'
# 期待: "2026-11-17T12:00:00+09:00" (指定時刻がそのまま返る)
```

確認項目:
- [ ] 枠は 11:00〜20:45 まで 15 分刻み・計 40 枠
- [ ] 定休日は `closed: true, closedReason: "closed_weekday"`
- [ ] lookahead_days=3 で 3 日先は `past_lookahead`
- [ ] 境界不一致・営業時間外・リードタイム・枠満杯の各ケースで `code` 付きの 400/409 が返る
- [ ] 正常作成時に `pickupAt` が ISO 8601 (+09:00 offset) で保存・返却される

#### 4-8-2 並列定員超過テスト

10 並列で定員 4 の枠に注文を送信し、**4 件のみ成功 (201) / 6 件が枠満杯 (409)** となることを確認。

```bash
# 10 ユーザー準備
for i in $(seq 1 10); do
  TS=$(date +%s%N)
  curl -s -X POST http://localhost:3100/api/v1/auth/register -H "Content-Type: application/json" \
    -d "{\"name\":\"u$i\",\"email\":\"par${TS}@example.com\",\"password\":\"password123\"}" > "/tmp/r_$i.json"
  TOKEN=$(jq -r .data.token "/tmp/r_$i.json")
  echo "$TOKEN" > "/tmp/tok_$i.txt"
  curl -s -X POST http://localhost:3100/api/v1/cart -H "Content-Type: application/json" -H "Authorization: Bearer $TOKEN" -d '{"burgerId":"1","quantity":1}' > /dev/null
done

# 並列送信
SLOT="${TOMORROW}T15:30:00+09:00"
rm -f /tmp/par_results.log
seq 1 10 | xargs -P 10 -I{} bash -c '
  TOKEN=$(cat /tmp/tok_{}.txt)
  curl -s -w "%{http_code}\n" -o /dev/null -X POST http://localhost:3100/api/v1/orders \
    -H "Content-Type: application/json" -H "Authorization: Bearer $TOKEN" \
    -d "{\"pickupAt\":\"'"$SLOT"'\"}"
' >> /tmp/par_results.log

sort /tmp/par_results.log | uniq -c
# 期待: 4 201 + 6 409
```

#### 4-8-3 Admin API: 枠設定と反映

```bash
# admin ログインしてトークン取得 (事前に ADMIN_EMAIL / ADMIN_PASSWORD_HASH env が設定されていること)
ATOKEN=...

# 現在の設定取得
curl -s -H "Authorization: Bearer $ATOKEN" http://localhost:8081/api/v1/admin/pickup-settings | jq

# slot_capacity を 8 に更新
curl -s -X PUT -H "Authorization: Bearer $ATOKEN" -H "Content-Type: application/json" \
  -d '{"slotIntervalMin":15,"slotCapacity":8,"leadTimeMin":20,"lookaheadDays":3,"openTime":"11:00:00","closeTime":"21:00:00","closedWeekdays":""}' \
  http://localhost:8081/api/v1/admin/pickup-settings

# User API の枠一覧に反映
curl -s "http://localhost:3100/api/v1/pickup-slots?date=$TOMORROW" | jq '.data.slots[0]'
# 期待: remaining=8 (元 4 → 8)

# 不正値 (open >= close) で 400
curl -s -w "\n%{http_code}" -X PUT -H "Authorization: Bearer $ATOKEN" -H "Content-Type: application/json" \
  -d '{"slotIntervalMin":15,"slotCapacity":4,"leadTimeMin":20,"lookaheadDays":3,"openTime":"21:00:00","closeTime":"11:00:00","closedWeekdays":""}' \
  http://localhost:8081/api/v1/admin/pickup-settings
# 期待: 400
```

#### 4-8-4 Web 管理画面

| URL | 確認項目 |
|---|---|
| `http://localhost:3002/admin/dashboard` | 「本日の受け取り予定」セクションに枠タイムライン表示。混雑度で色分け |
| `http://localhost:3002/admin/orders` | 受け取り時刻列 / 受け取り日フィルタ / 時刻順ソートが機能。時刻超過 かつ ready/completed でない注文が赤枠で強調 |
| `http://localhost:3002/admin/pickup-settings` | 設定フォーム。保存→成功メッセージ。不正値で 400 のエラー表示 |
| サイドバーの「枠設定」リンク | 現在ページでハイライト |

---

### 4-7 お知らせ (News) の検証

**事前条件**
- `03_news_migration.sql` を適用済み、または `docker compose down -v && up -d --build` 済み
- user-api / webfront が稼働中 (`http://localhost:3002`)
- `date` が 2026-11-01 〜 2026-12-14 の範囲 (未来日時 #8 のテストに必要)

#### 4-7-1 API レベル検証 (user-api)

```bash
# 一覧 (未来の #8 を除く 7 件のうちページネーション分)
curl -s http://localhost:3100/api/v1/news | jq '.data.pagination'
# 期待: { total: 6, page: 1, limit: 20, pages: 1 }
# (未来日時 #8 を含まないため total は 6)

# カテゴリフィルタ (店舗のみ)
curl -s "http://localhost:3100/api/v1/news?category=store" | jq '.data.news[].id'
# 期待: ["1", "2"]

# ページネーション (menu カテゴリで limit=1)
curl -s "http://localhost:3100/api/v1/news?category=menu&limit=1&page=2" | jq '.data.pagination'
# 期待: { total: 2, page: 2, limit: 1, pages: 2 }

# カテゴリコード一覧
curl -s http://localhost:3100/api/v1/news/categories | jq
# 期待: { success: true, data: ["store","menu","campaign","app"] }

# 詳細 (改行 \n が保持されていること)
curl -s http://localhost:3100/api/v1/news/1 | jq '.data.body'
# 期待: "いつも JUNC Hamburger Club をご愛顧いただきありがとうございます。\n\n年末年始の..."

# 未来日時の予約公開は 404
curl -s -w "\n%{http_code}" http://localhost:3100/api/v1/news/8
# 期待: { success: false, error: "News not found" } + 404

# 存在しない ID は 404
curl -s -w "\n%{http_code}" http://localhost:3100/api/v1/news/999
# 期待: { success: false, error: "News not found" } + 404

# 不正な category 値は 400
curl -s -w "\n%{http_code}" "http://localhost:3100/api/v1/news?category=invalid"
# 期待: { success: false, error: "Invalid category" } + 400
```

確認項目:
- [ ] 一覧の `total` が 6 (= 8 件中、未来 #8 を除く 7 件のうち 1 件も除かれない)。公開日時降順
- [ ] カテゴリフィルタで store のみ返る
- [ ] ページネーションで menu が `pages: 2` になる
- [ ] 詳細レスポンスの `body` に改行 `\n` が保持されている
- [ ] 未来 #8 が一覧にも詳細にも出ない
- [ ] 存在しない ID で 404
- [ ] 不正カテゴリで 400

#### 4-7-2 Web 画面検証

| URL | 確認項目 |
|---|---|
| `http://localhost:3002/` | トップに「お知らせ」セクションが表示され、最新 3 件 (公開日・カテゴリバッジ・タイトル) が見える。「もっと見る」クリックで `/news` へ遷移 |
| `http://localhost:3002/news` | 一覧ページ。カテゴリタブ (すべて / 店舗 / 新メニュー / キャンペーン / アプリ) が機能する。公開済み 6 件のみ表示 (#8 未表示) |
| `http://localhost:3002/news?category=store` | store カテゴリのみ 2 件 |
| `http://localhost:3002/news/1` | 詳細。タイトル + カテゴリバッジ + 公開日 + 本文 (改行反映) |
| `http://localhost:3002/news/8` | not-found ページ (Next.js の 404) |
| `http://localhost:3002/news/999` | not-found ページ |
| 画面上部のヘッダー | 「お知らせ」リンクが NAV に追加され、現在ページの時に primary 色でハイライト |

確認項目:
- [ ] カテゴリーごとにバッジ色が変わる (店舗=青、新メニュー=primary、キャンペーン=secondary、アプリ=緑)
- [ ] 詳細ページの本文で改行が正しく表示される (`white-space: pre-wrap`)
- [ ] 一覧のページネーション (`pages > 1` のとき番号リンクが出る)

---

## 5. Android エミュレーター検証手順

### エミュレーター起動からアプリ確認までの手順

```bash
# Step 1: Android SDK パスを設定
export PATH="$PATH:$HOME/Library/Android/sdk/platform-tools"
export PATH="$PATH:$HOME/Library/Android/sdk/emulator"

# Step 2: エミュレーターを起動
emulator -avd Pixel_9_API_35 &

# Step 3: 起動完了を確認
adb wait-for-device
adb shell getprop sys.boot_completed
# "1" が返ってきたら起動完了

# Step 4: Flutterアプリをビルド＆インストール
cd junc_hamburger_club_mobile
flutter run -d emulator-5554
```

### エミュレーターでの確認ポイント

| 確認項目 | 手順 | 期待する結果 |
|---|---|---|
| アプリ起動 | エミュレーターでアプリアイコンをタップ | スプラッシュ後にオンボーディングが表示される |
| ユーザー登録 | 名前・メール・パスワードを入力 | ホーム画面へ遷移する |
| バーガー画像 | ホーム画面を表示 | バーガーの写真が表示される |
| カート操作 | バーガー詳細で「カートに追加」をタップ | カートアイコンにバッジが付く |
| 注文 | カート画面で「注文する」ボタンをタップ | 注文完了画面へ遷移する |
| ステータス自動更新 | 注文状況画面を15秒以上表示 | ステータスが「調理中」に自動更新される |

### スクリーンショットの取り方

```bash
adb shell screencap -p /sdcard/screenshot.png
adb pull /sdcard/screenshot.png ~/Desktop/screenshot.png
echo "スクリーンショットをデスクトップに保存しました"
```

### ログの確認方法

```bash
# Flutterのデバッグログ
adb logcat | grep -E "flutter|JUNC"

# クラッシュログ
adb logcat -s AndroidRuntime:E
```

---

## 6. iOS シミュレーター検証手順

### シミュレーター起動からアプリ確認までの手順

```bash
# Step 1: シミュレーターを起動
open -a Simulator

# Step 2: 起動中のデバイスを確認
xcrun simctl list devices booted

# Step 3: Flutterアプリをビルド＆インストール
cd junc_hamburger_club_mobile
flutter run -d "iPhone 16 Pro"
```

### iOS シミュレーターでの確認ポイント

| 確認項目 | 手順 | 期待する結果 |
|---|---|---|
| アプリ起動 | Simulator でアプリアイコンをタップ | スプラッシュ画面が表示される |
| Safe Area | iPhone の画面上下 | ノッチ・ダイナミックアイランドにコンテンツが被らない |
| フォント | テキスト表示 | 日本語フォント（Nunito）が正しく表示される |
| 画像 | バーガー画像 | loremflickr から画像が読み込まれる |
| ステータスバー | 画面上部 | 透明になっている |

### iOS シミュレーターでのスクリーンショット

```bash
# コマンドラインで撮影
xcrun simctl io booted screenshot ~/Desktop/ios_screenshot.png

# または Simulator のメニューから
# File → Save Screen Shot（Command + S）
```

### iOS でのデータリセット方法

```bash
# アプリを完全削除
xcrun simctl uninstall booted com.junc.junc-hamburger-club-mobile

# 再インストール
flutter install -d booted
```

---

## 7. 検証チェックリスト（一覧表）

### Mobileアプリ 全機能チェックリスト

#### オンボーディング

| # | 確認内容 | Android | iOS |
|---|---|---|---|
| 1 | アプリ初回起動でオンボーディング画面が表示される | □ | □ |
| 2 | 横スワイプでページが切り替わる（インジケーター連動） | □ | □ |
| 3 | 「はじめる」ボタンで登録・ログイン画面に遷移する | □ | □ |

#### ユーザー登録・認証

| # | 確認内容 | Android | iOS |
|---|---|---|---|
| 4 | 名前・メール・パスワードを入力して登録できる | □ | □ |
| 5 | 登録後、ホーム画面に遷移する | □ | □ |
| 6 | アプリを再起動しても自動でホーム画面が表示される（ログイン状態維持） | □ | □ |
| 7 | パスワード7文字未満などバリデーションエラーが表示される | □ | □ |

#### ホーム画面

| # | 確認内容 | Android | iOS |
|---|---|---|---|
| 8 | データ取得中にシマーローディングが表示される | □ | □ |
| 9 | 人気バーガーセクションにバーガーが表示される | □ | □ |
| 10 | バーガー画像が表示される | □ | □ |
| 11 | カテゴリチップでフィルタリングできる | □ | □ |
| 11a | 検索バーをタップすると /search に遷移する (#120) | □ | □ |
| 11b | 「🍔 すべて」チップで全バーガーが表示される (#120) | □ | □ |
| 11c | currentOrder があれば進行中注文バナーが表示され、タップで /order-status に遷移 | □ | □ |

#### 検索画面

| # | 確認内容 | Android | iOS |
|---|---|---|---|
| 12 | キーワードでバーガーを検索できる（400msデバウンス） | □ | □ |
| 13 | タグチップをタップして絞り込みできる | □ | □ |
| 14 | 検索結果が0件の場合、適切なメッセージが表示される | □ | □ |

#### バーガー詳細画面

| # | 確認内容 | Android | iOS |
|---|---|---|---|
| 15 | バーガー画像・名前・説明が表示される | □ | □ |
| 16 | スクロールするとSliverAppBarが収縮する | □ | □ |
| 17 | カロリー・材料情報が表示される | □ | □ |
| 18 | 数量調整ボタン（−/+）が正しく動作する | □ | □ |
| 19 | カートに追加するとスナックバーが表示される | □ | □ |
| 20 | カートアイコンにバッジ（数量）が表示される | □ | □ |
| 20a | optionGroups 必須グループは初期選択あり、未選択時はボタン無効 (#121) | □ | □ |
| 20b | 売り切れオプションが disable + 「売切」表示 | □ | □ |
| 20c | 選択オプションの priceDelta が合計金額に反映される | □ | □ |

#### カート画面

| # | 確認内容 | Android | iOS |
|---|---|---|---|
| 21 | カート内の商品一覧が表示される | □ | □ |
| 22 | 「＋」「−」ボタンで数量が変更できる | □ | □ |
| 23 | 数量1で「−」を押すと商品が削除される | □ | □ |
| 24 | 「すべて削除」でカートが空になる | □ | □ |
| 25 | 小計・消費税（10%）・合計が正しく計算される (サーバー計算値を反映, #123) | □ | □ |
| 25a | 選択オプション名が「/」区切りで item に表示される (#122) | □ | □ |
| 25b | 受け取り時刻セクションが表示され、満枠は disable + 「満」(#124) | □ | □ |
| 25c | 時刻のリロードボタンで /pickup-slots が再取得される | □ | □ |
| 26 | 「注文する」で /orders POST が送られる (Idempotency-Key 付き) | □ | □ |
| 27 | 注文確定で注文完了画面へ遷移する | □ | □ |
| 27a | PICKUP_SLOT_FULL / CART_EMPTY のエラーが SnackBar で表示される | □ | □ |
| 28 | カートが空のとき適切なメッセージが表示される | □ | □ |

#### 注文完了・注文状況

| # | 確認内容 | Android | iOS |
|---|---|---|---|
| 29 | 注文完了画面に注文番号と受け取り予定時刻 (HH:mm) が表示される (#125) | □ | □ |
| 30 | 注文状況画面にステータス + 絵文字が表示される | □ | □ |
| 30a | ヘッダーに注文時刻 + 受け取り予定 + (更新あれば) 最終更新が表示される | □ | □ |
| 30b | 残り時間が pickupAt 優先で表示される (1 時間以上なら「N 時間 N 分」) | □ | □ |
| 30c | 各 item に選択オプション (fat) または optionCount (slim) が表示される | □ | □ |
| 31 | Mock モード: 15秒後にステータスが「調理中」に更新される | □ | □ |
| 32 | 実 API モード: ポーリング 15 秒で管理画面側のステータス遷移が反映される | □ | □ |
| 32a | completed / cancelled に達するとポーリングが停止する | □ | □ |
| 32b | ステータス変化時に MaterialBanner + haptic が発火する (#147) | □ | □ |

#### マイページ・プロフィール・ヘルプ

| # | 確認内容 | Android | iOS |
|---|---|---|---|
| 33 | ボトムナビ 4 つ目のタブで /mypage が開く (#141) | □ | □ |
| 33a | プロフィールカードに name + email が表示される | □ | □ |
| 33b | 注文履歴カードのタップで /order-status に遷移する | □ | □ |
| 33c | pull-to-refresh で履歴が再取得される | □ | □ |
| 34 | 名前変更 (PUT /users/me) が反映される (#142) | □ | □ |
| 34a | パスワード変更 (8 文字以上 + 一致チェック) が成功する | □ | □ |
| 35 | アカウント削除で DELETE 入力確認後 /onboarding に戻る (#144) | □ | □ |
| 36 | /support で FAQ / 会社情報 / 規約 / ライセンスが表示される (#148) | □ | □ |

#### 検索履歴

| # | 確認内容 | Android | iOS |
|---|---|---|---|
| 37 | 成功 search は履歴に追加、空クエリで chip 一覧表示 (#146) | □ | □ |
| 37a | 履歴 chip タップで即検索、× で個別削除、「すべて消す」で一括 | □ | □ |
| 37b | ログアウトで履歴もクリア | □ | □ |

#### Maestro E2E (USE_MOCK=true)

| # | 確認内容 | 結果 |
|---|---|---|
| 38 | happy_path.yaml が成功 | □ |
| 38a | pickup_and_order.yaml が成功 (#149) | □ |
| 38b | options_and_order.yaml が成功 (#150) | □ |
| 38c | mypage_and_signout.yaml が成功 | □ |

---

### バックエンドAPI チェックリスト

| # | エンドポイント | 確認内容 | 結果 |
|---|---|---|---|
| 1 | `GET /health` | `{"status":"ok","service":"junc-user-api"}` が返る | □ |
| 2 | `POST /api/v1/auth/register` | 正常に登録できる | □ |
| 3 | `POST /api/v1/auth/login` | JWTトークンが返る | □ |
| 4 | `GET /api/v1/burgers` | バーガー一覧が20件返る | □ |
| 5 | `GET /api/v1/burgers/search?q=チーズ` | チーズ系バーガーが返る | □ |
| 6 | `GET /api/v1/burgers/categories` | カテゴリ一覧が返る | □ |
| 7 | `GET /api/v1/burgers/:id` | バーガー詳細が返る | □ |
| 8 | `POST /api/v1/cart` | カートに追加できる（要認証） | □ |
| 9 | `GET /api/v1/cart` | カート内容が取得できる（要認証） | □ |
| 10 | `POST /api/v1/orders` | 注文が作成できる（要認証） | □ |
| 11 | `GET /api/v1/orders` | 注文履歴が取得できる（要認証） | □ |
| 12 | Swagger UI | `http://localhost:3100/api-docs` にアクセスできる | □ |

---

### Webフロントエンド チェックリスト

| # | URL | 確認内容 | 結果 |
|---|---|---|---|
| 1 | `http://localhost:3002` | トップページが表示される | □ |
| 2 | `http://localhost:3002/menu` | メニュー一覧が表示される（20件） | □ |
| 3 | `http://localhost:3002/menu/1` | バーガー詳細が表示される | □ |
| 4 | `http://localhost:3002/auth` | ログイン・登録画面が表示される | □ |
| 5 | `http://localhost:3002/admin/login` | 管理者ログイン画面が表示される | □ |
| 6 | 管理者ログイン | `admin@junc.com` でログインできる | □ |
| 7 | `http://localhost:3002/admin/dashboard` | ダッシュボードが表示される | □ |
| 8 | `http://localhost:3002/admin/orders` | 注文管理画面が表示される | □ |
| 9 | `http://localhost:3002/admin/burgers` | バーガー管理画面が表示される | □ |
| 10 | `http://localhost:3002/admin/users` | ユーザー管理画面が表示される | □ |
| 11 | 未認証でのアクセス | `/admin/dashboard` → `/admin/login` にリダイレクトされる | □ |

---

## 参考情報

### スクリーンショット一覧

このドキュメントで参照しているスクリーンショットは `screenshots/` ディレクトリに保存されています。

| ファイル名 | 画面 |
|---|---|
| `screenshots/screen_home.png` | ホーム画面 |
| `screenshots/screen_search.png` | 検索画面 |
| `screenshots/screen_detail.png` | バーガー詳細画面 |
| `screenshots/screen_cart.png` | カート画面 |

### 関連ドキュメント

- [README.md](README.md) — プロジェクト概要・セットアップ
- [architecture_guideline.md](architecture_guideline.md) — アーキテクチャガイド
- [procedure_manual.md](procedure_manual.md) — 環境動作手順

---

## 8. トッピング・オプション選択機能の検証

> 共通ルールは [`docs/options_rules.md`](docs/options_rules.md) を参照。本節は API / 管理画面を使って、オプション付き注文フローが期待通りに動くかを確認する手順。

### 8-1. 既存環境へのマイグレーション

初回セットアップで volume が空なら `init-db/01_schema.sql` + `02_seed_data.sql` が再適用されるので不要。既存 DB にオプション機能を追加する場合:

```bash
cd junc_hamburger_club_backend
docker compose exec -T mysql sh -c 'mysql -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE"' \
  < init-db/05_options_migration.sql
```

以下を確認:

```bash
docker compose exec -T mysql mysql -ujunc_user -pjunc_password junc_hamburger -e \
  "SELECT COUNT(*) FROM option_groups; SELECT COUNT(*) FROM options;
   SHOW COLUMNS FROM cart_items LIKE 'option_hash';"
```

- `option_groups` が 4 件 (パティ / 追加トッピング / 抜き / バンズ変更)
- `options` が 13 件
- `cart_items.option_hash` カラムが存在する

### 8-2. user-api: カート追加の正常系と境界値

ログイン済み token を取得してから:

```bash
# 詳細取得: optionGroups が含まれる
curl -s http://localhost:3100/api/v1/burgers/1 | jq '.data.optionGroups'

# 必須グループ未選択 → option_group_required
curl -s -X POST http://localhost:3100/api/v1/cart \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"burgerId":"1","quantity":1,"selectedOptionIds":[]}' | jq '{code}'

# 最大超過 (トッピング 4 件, max=3) → option_group_max_violation
curl -s -X POST http://localhost:3100/api/v1/cart \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"burgerId":"1","quantity":1,"selectedOptionIds":["1","3","4","6","7"]}' | jq '{code}'

# 売り切れ (id=5 アボカド) → option_out_of_stock
curl -s -X POST http://localhost:3100/api/v1/cart \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"burgerId":"1","quantity":1,"selectedOptionIds":["1","5"]}' | jq '{code}'

# 正常: パティ=ダブル + ベーコン
curl -s -X POST http://localhost:3100/api/v1/cart \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"burgerId":"1","quantity":1,"selectedOptionIds":["2","4"]}' | jq '.data'

# 同じ組み合わせを再度 → quantity が加算される (別行にならない)
curl -s -X POST http://localhost:3100/api/v1/cart \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"burgerId":"1","quantity":2,"selectedOptionIds":["2","4"]}' | jq '{quantity: .data.quantity}'

# 違う組み合わせ (同じバーガー) → 別行として追加される
curl -s -X POST http://localhost:3100/api/v1/cart \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"burgerId":"1","quantity":1,"selectedOptionIds":["1","3"]}' | jq
```

### 8-3. 注文確定とスナップショット

```bash
# スロット取得 → 注文確定
SLOT=$(curl -s "http://localhost:3100/api/v1/pickup-slots?date=$(date +%Y-%m-%d)" \
  -H "Authorization: Bearer $TOKEN" | jq -r '.data.slots[] | select(.available==true) | .startAt' | head -1)
curl -s -X POST http://localhost:3100/api/v1/orders \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"pickupAt\":\"$SLOT\"}" | \
  jq '.data.items[] | {name: .burgerName, options: [.options[] | {g: .groupName, o: .optionName, d: .priceDelta}]}'
```

- 各 `items[].options[]` に `groupName` / `optionName` / `priceDelta` のスナップショットが残る
- 以降、options マスタを変更しても注文詳細の表示は変わらない (凍結済み)

### 8-4. admin-api / 管理画面

```bash
# オプショングループ一覧
curl -s http://localhost:8081/api/v1/admin/option-groups \
  -H "Authorization: Bearer $ADMIN_TOKEN" | jq

# バーガー ↔ グループ紐付け取得
curl -s http://localhost:8081/api/v1/admin/burgers/1/option-groups \
  -H "Authorization: Bearer $ADMIN_TOKEN" | jq

# 売り切れトグル
curl -s -X PUT http://localhost:8081/api/v1/admin/options/5/availability \
  -H "Authorization: Bearer $ADMIN_TOKEN" | jq

# 注文一覧に options スナップショットが含まれる
curl -s "http://localhost:8081/api/v1/admin/orders?page=1" \
  -H "Authorization: Bearer $ADMIN_TOKEN" | jq '.data.orders[0].items[].options'
```

Web 管理画面 (http://localhost:3002/admin):

- `/admin/options` でグループ/オプションの作成・編集・売切トグル
- `/admin/burgers` → 「オプション」ボタン → `/admin/burgers/:id/options` で紐付け
- `/admin/orders` の各注文項目下にオプション内訳が表示される

---

## 9. バックエンド API 整備 (feature/impprove_backend_api) の検証

> 詳細仕様は [`docs/error_codes.md`](docs/error_codes.md)

### 9-1. 統一エラーレスポンス形式

すべてのエラーは `{success:false, error:{code:"UPPER_SNAKE_CASE", message:"日本語", details:{...}}}` で返る。

```bash
# 認証なし
curl -s http://localhost:3100/api/v1/orders | jq
# → AUTH_TOKEN_MISSING

# 存在しないバーガー
curl -s http://localhost:3100/api/v1/burgers/9999 | jq
# → BURGER_NOT_FOUND, details.burgerId

# バリデーション
curl -s -X POST http://localhost:3100/api/v1/auth/register -H "Content-Type: application/json" -d '{}' | jq
# → VALIDATION_FAILED, details.issues[]
```

### 9-2. 注文作成の冪等性 (Idempotency-Key)

```bash
KEY=$(uuidgen)
# 同じキーで 2 回送信 → 同じ注文番号
curl -X POST .../orders -H "Idempotency-Key: $KEY" ... # 1 回目: 新規作成
curl -X POST .../orders -H "Idempotency-Key: $KEY" ... # 2 回目: 保存レスポンス再生
# 同じキーで異なる body → ORDER_IDEMPOTENCY_CONFLICT (422)
# 並列 5 本で同じキー送信 → 1 本だけ成功、残りは ORDER_IDEMPOTENCY_IN_PROGRESS (409)
```

### 9-3. 注文プレビュー

```bash
curl -s -X POST http://localhost:3100/api/v1/orders/preview \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"pickupAt\":\"$SLOT\"}" | jq
# 返却: items[], subtotal, tax, total, pickup, canPlaceOrder, warnings[]
# 売り切れオプションを含む行は warnings に BURGER_UNAVAILABLE / OPTION_OUT_OF_STOCK で列挙
# カート空のみ CART_EMPTY エラー、他は 200 で返す
```

### 9-4. 店舗情報・アプリ設定

```bash
curl -s http://localhost:3100/api/v1/store | jq
# → openingHours (曜日別), closedWeekdays, todayStatus=OPEN|OUTSIDE_HOURS|CLOSED_DAY
#    営業時間の正本は pickup_settings。店舗名・住所・電話は環境変数 STORE_NAME/STORE_ADDRESS/STORE_PHONE

curl -s http://localhost:3100/api/v1/app-config | jq
# → maintenance.enabled/message, ios.{minVersion,latestVersion}, android.{...}
# Cache-Control: no-store が付与されており、PUT 直後の反映はキャッシュに邪魔されない

# 管理画面経由だと BFF (/api/admin/app-config) が Cookie を Authorization に展開して
# admin-api に転送する。ブラウザから直接 8081 を叩かない。
curl -s -H "Authorization: Bearer $ADMIN_TOKEN" http://localhost:8081/api/v1/admin/app-config | jq
# → data.{maintenance, ios, android, updatedAt}
#   updatedAt は楽観ロック用。PUT 時にそのまま body に乗せるのが正しい使い方。

curl -s -X PUT http://localhost:8081/api/v1/admin/app-config \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{"iosLatestVersion":"1.2.0","maintenanceMode":false,"updatedAt":"<直前のGETで取得したupdatedAt>"}' | jq
# 部分更新 (送ったキーだけ更新)。詳細ルールは docs/app_config_rules.md
# - バージョンは x.y.z 形式 (プレリリース不可、各要素 0-9999)
# - 保存後の min <= latest を ios/android それぞれで検証
# - maintenanceMode=true のとき maintenanceMessage (<=500 文字) 必須
# - updatedAt が現在値と不一致なら 409 APP_CONFIG_CONFLICT
```

管理画面 `/admin/app-config` の確認:

| URL | 確認項目 |
|---|---|
| `http://localhost:3002/admin/app-config` | フォーム表示、変更 → 保存で成功メッセージ、不正値でフィールドにエラー、メンテ ON 切替時に確認ダイアログ |
| 全管理ページ | メンテ ON のとき上部に赤帯 (AdminMaintenanceBanner) が出る、OFF で消える |
| `http://localhost:3002/admin/dashboard` | アプリ設定サマリのミニカードが表示される |

### 9-5. 注文ステータス遷移制御

遷移表 (user-api `src/lib/order_status.ts` + admin-api `models/order_status.go` で同期):

```
received  → preparing, cancelled
preparing → ready, cancelled
ready     → completed             (キャンセル不可 — 調理完了廃棄回避)
completed, cancelled → 終端
```

```bash
# 不正遷移 → ORDER_INVALID_STATUS_TRANSITION with details.{current,requested,allowed}
curl -X PUT /admin/orders/:id/status -d '{"status":"ready"}' # from received → 409
```

管理画面 `/admin/orders` は `allowedNext(status)` から導く許可遷移先ボタンだけを描画。

### 9-6. 既存環境への追加マイグレーション

```bash
cd junc_hamburger_club_backend
docker compose exec -T mysql sh -c 'mysql -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE"' < init-db/06_idempotency.sql
docker compose exec -T mysql sh -c 'mysql -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE"' < init-db/07_app_config.sql
```

### 9-7. テスト

- user-api: `npx jest` → **53 テスト pass** (options 17 / pickup_rules 27 / order_status 9)
- admin-api: `go test ./models/...` → **OrderStatus 遷移表 3 テスト pass**
- webfront: `npx tsc --noEmit` + `next build` クリーン
