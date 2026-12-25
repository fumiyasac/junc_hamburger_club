# E2E (Maestro) 所感・知見レポート

> 作成: 2026-12-26
> スコープ: Issue #31 で導入した Maestro E2E CI (`.github/workflows/maestro.yml` / `.maestro/`) の構築〜運用 (PR #187 / 関連 Flutter 変更) で得た知見のまとめ。
> 現状: ショーケース完成を優先するため PR #187 は **Draft に退避**。E2E の本格安定化はプロダクト完成後に再評価する。

---

## 1. 結果サマリー

| 項目 | 内容 |
|---|---|
| 構築した flow 数 | 16 本 (うち 3 本は `.maestro/flows/_disabled/` に退避中) |
| CI pass 率 (ピーク) | 13 中 11〜12 (= 85〜92%) |
| CI 1 run の所要時間 | 25〜30 分 (macos-latest / iOS シミュレータ) |
| CI 失敗の性質 | **間欠的 (flaky)**。同じコードで run ごとに合格 flow が変わる |
| 最難関の根本原因 | iOS 26 シミュレータ + Flutter + Maestro の組合せで、生 `Text` ウィジェットが XCUITest の a11y ツリーに公開されないこと |

## 2. 時系列で踏んだ落とし穴と修正

CI を走らせるたびに違う原因で落ち、都度対応していった。主な節目を時系列で整理する。

### 2.1 iOS シミュレータの device 名ハードコード問題

- **症状**: `xcrun simctl boot "iPhone 16 Pro"` で device not found
- **原因**: macos-latest ランナーの provisioning により iPhone 17 Pro 系しか用意されていなかった
- **解決**: `xcrun simctl list devices available -j | jq ...` で「`iPhone ` で始まる最初の available」を自動選択
- **教訓**: ランナー image の更新で device 名は変わる。ハードコードしない

### 2.2 `maestro test .maestro` がサブディレクトリ配下の flow を拾わない

- **症状**: `Top-level directories do not contain any Flows: /.../.maestro`
- **原因**: 新しめの Maestro CLI は top-level dir のサブディレクトリ (`.maestro/flows/`) を自動検出しない
- **解決**: `maestro test .maestro/flows` と flows ディレクトリを直接指定
- **教訓**: CLI バージョン差で挙動が変わる。ローカルで通っても CI で動くとは限らない

### 2.3 Hardware Keyboard 接続で `hideKeyboard` が失敗

- **症状**: 全 flow が「Couldn't hide the keyboard」で落ちる
- **原因**: CI シミュレータは macOS の HW キーボードに自動接続され、ソフトキーボードが表示されない
- **試行 1 (失敗)**: `defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool false` → Simulator.app 用の設定で headless simctl には届かない
- **解決**: 全 flow から `hideKeyboard` を削除。次の TextField を tap すれば iOS が自動でフォーカス遷移するので dismiss 不要
- **教訓**: `defaults` ドメインには GUI 用 と booted-sim 用 がある

### 2.4 Flutter 生 `Text` ウィジェットが iOS a11y ツリーに公開されない (**最大の原因**)

- **症状**: `visible: "JUNCクラシックバーガー"` 等の text ベース判定が全滅
- **artifact の `screen-hierarchy.json` を dump** して確定 — 画面には映っているのに XCUITest の tree には label が無い
- **試行 1 (部分解)**: `SemanticsBinding.instance.ensureSemantics()` を main で呼ぶ → semantics 生成は強制されるが、tree に出るのは `Semantics(identifier:)` ラップ済みのものと built-in の RatingBar 等のみ
- **最終解 (全面書換)**: BurgerCard / CategoryChip / ActiveOrderBanner / BottomNav / 各種タイトル / 各種ボタンに `Semantics(identifier:)` を体系的に追加。flow を text-match から id-match に **全書換 (29 ファイル / 1393 行差分)**
- **教訓**:
  - **「ローカルで動く E2E」と「CI で動く E2E」は別物**。ローカルは偶発的に Semantics が有効化されているだけ
  - **設計初期から Semantics(identifier:) を主要 widget に仕込む**のが正しい。後付けは痛い

### 2.5 `USE_MOCK=false` (デフォルト) で register が通信エラー

- **症状**: artifact のスクリーンショットに「INTERNAL_ERROR: 通信エラーが発生しました」
- **原因**: Repository の切替フラグ `_useMock` のデフォルトが `false` (= 実 API 呼び出し)。CI には backend が無い
- **解決**: `flutter build ios --simulator --debug --dart-define=USE_MOCK=true`
- **教訓**: フィーチャーフラグのデフォルトは本番優先が一般的だが、CI/テスト用に明示的に切替えるオプションを用意すること

### 2.6 `button: true` + Semantics + ElevatedButton の tap 伝搬問題

- **症状**: Semantics で包んだボタンの tap が onPressed を呼ばず、画面が進まない
- **仮説**: iOS XCUITest が `button: true` の a11y element に対して a11y activate 経由で tap を実行する場合があり、Semantics 側に `onTap` が無いと空振り
- **部分解**: Semantics に `onTap: cb` を明示的に追加 → 一部改善
- **根本回避**: PageView をめくる箇所は「スキップ」ボタン 1 回 tap で /register に飛ばして onboarding 自体をバイパス
- **教訓**: Semantics で button 系をラップする時は `onTap` も忘れず設定する

### 2.7 PageView の tap / swipe が iOS 26 シミュレータで安定しない

- **症状**: 「次へ」ボタンを tap しても PageView が進まない / swipe LEFT も効かない
- **仮説**: `waitForAnimationToEnd` が Flutter 内部の `PageController` animation を検知できず、連続 tap が animation in-flight で drop される
- **解決**: onboarding は「スキップ」ボタンで一発バイパスに切替。PageView 操作を完全に捨てる
- **教訓**: Maestro の wait 系 primitive は Flutter 内部の Animation には届かない

### 2.8 ソフトキーボードで下側フィールドが off-screen になる

- **症状**: `register_password_field` が「No visible element found」で scroll が無限ループ
- **解決**: `scrollUntilVisible` に `visibilityPercentage: 10` を付与して「少しでも見えていれば OK」に緩める
- **教訓**: 厳密 100% 可視を要求すると CI では永久に見つからない

### 2.9 Flutter dynamic Semantics identifier の切替が不安定

- **症状**: `isRegister ? 'register_submit_button' : 'login_submit_button'` 型の動的 id で、toggle 後に新 id が tree に現れない (screenshot ではボタン描画自体も欠落するケース確認)
- **仮説**: `_formKey.currentState?.reset()` 後の rebuild タイミングと動的 identifier の相性
- **暫定対処**: 該当 flow (existing_user_login / wrong_password_login / duplicate_registration) を `.maestro/flows/_disabled/` に退避
- **TODO**: register / login 別々の静的 identifier (`register_submit_button` / `login_submit_button` を**両方常時**存在させる) に分けるか、login モード専用の別 Scaffold に分離

### 2.10 CI の cold-start 遅延

- **症状**: alphabetically 最初に走る `active_order_banner` が simulator cold-start の遅延で scroll/tap が間に合わず不安定
- **部分解**: subflow に `waitForAnimationToEnd` を厚めに挿入 + scroll timeout を 20s に延長
- **教訓**: alphabet 順で最初の flow には余分なバッファを想定する

### 2.11 flakiness の総括

上記対応を全部入れた最終状態でも、1 run に 1〜2 本は間欠的に失敗する。
失敗箇所は run ごとに変わり、同一コードで再 run すれば通る (=典型的 flaky)。

---

## 3. 本質的な知見

### 3.1 Flutter + iOS XCUITest + Maestro は想像以上に難しい

- iOS XCUITest の a11y 探索と Flutter の Semantics の相性が良くない
- ローカルで通ったからといって CI で通るわけではない (ローカル環境でだけ a11y が有効化されていることが多い)
- iOS シミュレータは real device より animation / layout タイミングが不安定

### 3.2 「text で特定する」設計は破綻する

初期の Maestro 公式サンプルは `tapOn: "日本語ラベル"` 中心だが、これは iOS では動くとは限らない。
**初期から Semantics(identifier:) を主要 widget に仕込む**ことが必須。

### 3.3 CI 時間の現実

macos-latest の 1 分 ≒ ubuntu-latest の 10 分のコスト。
13 flow で 25〜30 分。GitHub Actions の無料枠を考えると **ショーケースで常時回すコスト** は決して安くない。

### 3.4 「全部 green」を追い続ける罠

flaky な状態で毎回 1〜2 本違うところが落ち、都度対症療法を入れる → 他が壊れる → キャッチアップが延々続く。
**一定ラインで切り上げて disable することも含めた判断**が必要。

### 3.5 ドキュメント化が救いになる

落とし穴は再発するので、今回の修正で `junc_hamburger_club_mobile/CLAUDE.md` に Semantics identifier 一覧 と 注意書き (「CI の iOS 26 シミュレータでは plain Text は a11y に出ない」) を明記した。次に Maestro を触る人が同じ罠にハマらないように。

---

## 4. 残タスク (将来の安定化時に)

### 4.1 Flutter 側の実装改善

- **register_screen の login mode 分離**: 動的 Semantics identifier を止めて、register/login で別々の静的 id を付ける (もしくは別 Scaffold)
- **PageView の操作性**: Semantics に `scopesRoute: true` を付けて明示的に境界化、または PageView を Stepper 相当で置換
- **追加 Semantics**: エラー SnackBar / Toast / ProgressIndicator に identifier を付与

### 4.2 Maestro 側の構成改善

- `maestro/retry` 相当の仕組み (再試行 wrapper) を subflow で自前実装
- flow をカテゴリ別に小分けして fail 時のリトライコストを減らす
- `maestro test --parallel` で並列実行して時間短縮

### 4.3 代替検討

- **Patrol** (Flutter native E2E): Flutter の widget tree に直接アクセスできる。Semantics に依存しない。学習コストは低い
- **integration_test (Flutter 公式)**: Flutter プロジェクト内部で完結。CI 時間も短い
- **Maestro Cloud**: 並列実行 + リトライ + ベンダー最適化の恩恵。ただし有料

### 4.4 現在 `_disabled/` に退避中の 3 flow

- `existing_user_login`
- `wrong_password_login`
- `duplicate_registration`

→ `.maestro/flows/_disabled/README.md` に原因と復活手順を明記済み。

---

## 5. 「次に E2E を仕切り直す」ときの推奨アプローチ

今回の学びを踏まえ、ゼロからやり直すとしたら以下の順で進めるのを推奨:

1. **Semantics 設計を先に決める**: BurgerCard / 主要ボタン / 主要タイトル / 入力フィールド に識別子命名規則を決めて一括付与する PR を先に出す
2. **フレームワーク選定**: Maestro を続けるなら Semantics 前提、Flutter native (Patrol/integration_test) に切替えるならそちらで設計
3. **flow 単位を小さく**: 1 flow = 1 シナリオの最小単位。再利用は subflow へ
4. **CI は段階導入**: smoke (1 flow, 5 分) → regression (全 flow, 30 分) の 2 段構成
5. **flaky は即 disable**: 不安定な flow をそのままにすると CI が信用されなくなる。原因調査がついてなくても、disable して Issue に残す

---

## 6. 謝辞 & 次のステップ

試行錯誤に長時間お付き合いいただきありがとうございました。
今後は **ショーケースとして demo できる品質** を優先し、E2E は product 完成後に (今回の学びを活かして) 仕切り直します。

関連 PR / Issue:
- Issue #31: Maestro E2E のフォローアップ (元発端)
- PR #187: CI workflow 追加 (現在 Draft)
- `.maestro/flows/_disabled/README.md`: 退避 flow の復活手順
