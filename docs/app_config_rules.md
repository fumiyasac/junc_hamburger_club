# アプリ設定 (`app_config`) のルール

> `app_config` は DB の単一行 (`id=1`) で管理される共有設定。User API `GET /api/v1/app-config` と Admin API `GET/PUT /api/v1/admin/app-config` の仕様を規定する。
>
> 本ドキュメントは **バージョン比較のルール** と **アプリ側の判定ロジック** の正本。Flutter (`junc_hamburger_club_mobile`) / webfront (管理画面) / admin-api / user-api は全てこのルールに従う。

## 1. バージョン文字列の形式

- 正規表現: `^(0|[1-9]\d{0,3})\.(0|[1-9]\d{0,3})\.(0|[1-9]\d{0,3})$`
- 要件:
  - **x.y.z の 3 要素** (必ず 3 つ)
  - 各要素は **0 または 1-9 で始まる非負整数**、**最大 9999**
  - **先頭ゼロ禁止** (`0` 単体のみ許容。`01`, `007` は不可)
  - **プレリリース表記は禁止** (`-beta.1`, `-rc.1`, `+build.5` 等はすべて不可)
  - 空文字・`v` prefix・空白混入は不可

### なぜプレリリースを許さないか

- アプリストア配信前のプレリリース版を `min` や `latest` に指定できてしまうと、エンドユーザーが取得できないバージョンを強制アップデート対象にする事故を防げない
- 比較ロジックが semver 準拠レベルで複雑化する保守コストを避ける
- 開発中のデバッグビルドは `--dart-define` などで判定するほうが自然

## 2. 比較ルール (`CompareVersion(a, b)`)

a と b を `.` で split し、各要素を **整数に変換して辞書比較** する。文字列比較ではないことに注意。

- `a < b` → **-1**
- `a == b` → **0**
- `a > b` → **1**
- どちらかが不正な形式 → **エラー** (呼び出し側は事前に `IsValidVersion` で検証する)

### 誤りやすい境界ケース

| 比較 | 結果 | 文字列比較だと... |
|---|---|---|
| `1.10.0` vs `1.9.0` | **1.10.0 が大きい** (10 > 9) | 誤って `1.9.0` のほうが大きいと判定される |
| `0.9.9` vs `0.10.0` | **0.10.0 が大きい** | 誤って `0.9.9` のほうが大きいと判定される |
| `9999.0.0` vs `1.0.0` | **9999.0.0 が大きい** | 文字列比較でもたまたま OK |

**実装例**:

```typescript
// TypeScript (webfront)
function compareVersion(a: string, b: string): -1 | 0 | 1 {
  const [ax, ay, az] = a.split('.').map(Number)
  const [bx, by, bz] = b.split('.').map(Number)
  if (ax !== bx) return ax < bx ? -1 : 1
  if (ay !== by) return ay < by ? -1 : 1
  if (az !== bz) return az < bz ? -1 : 1
  return 0
}
```

```go
// Go (admin-api/appconfig/version.go)
// CompareVersions("1.10.0", "1.9.0") == 1
func CompareVersions(a, b string) (int, error) { ... }
```

```dart
// Dart (Flutter 側、実装時にこのドキュメントを参照)
int compareVersion(String a, String b) {
  final ax = a.split('.').map(int.parse).toList();
  final bx = b.split('.').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    if (ax[i] != bx[i]) return ax[i] < bx[i] ? -1 : 1;
  }
  return 0;
}
```

## 3. アプリ側の判定ロジック

Flutter / webfront の管理画面プレビューは共通で以下の判定を使う:

| 条件 | 期待する動作 |
|---|---|
| `maintenance.enabled == true` | **メンテナンス画面** を表示し、`maintenance.message` を文言として見せる (すべてのユーザー) |
| `current < min` | **強制アップデート** (アプリをブロック、ストアへの誘導のみ可能) |
| `min <= current < latest` | **任意アップデート** (バナーで「新しいバージョンがあります」を表示、通常利用は継続可能) |
| `current >= latest` | 何もしない (最新) |

- `current` は端末のアプリバージョン (iOS: `CFBundleShortVersionString` / Android: `versionName`)
- プラットフォーム判定は `Platform.isIOS` / `Platform.isAndroid` で分岐し、該当する `min` / `latest` を参照する
- メンテナンスとアップデートが両方該当する場合は **メンテナンスを優先** (ユーザーがアップデートしても使えないため)

## 4. Admin API `PUT /api/v1/admin/app-config` のバリデーション

- 送信フィールドだけ上書きする部分更新
  - **キー未送信** → そのフィールドは変更なし
  - **空文字 `""` を送信** → クリア (特に `maintenanceMessage` を空にリセットしたいとき)
  - **`null` 送信は受け付けない** (swagger では `nullable` を付けず、空文字でクリアに一本化)
- **保存後の値** (現在値 + 送信値のマージ) に対して以下を検証:
  1. 各バージョンが `IsValidVersion`
  2. `iosMinVersion <= iosLatestVersion` / `androidMinVersion <= androidLatestVersion`
  3. `maintenance.enabled == true` のとき `maintenance.message` が空でない
  4. `maintenance.message` は **500 文字以内** (Unicode コードポイント数カウント。grapheme cluster 数ではない)
- 失敗時: `400 VALIDATION_FAILED` + `details.issues: [{field, code, message}]`
  - `code`: `VERSION_FORMAT` / `VERSION_ORDER` / `MAINTENANCE_MESSAGE_REQUIRED` / `MAINTENANCE_MESSAGE_TOO_LONG`

## 5. 楽観的ロック

- 送信 body に `updatedAt` を含めると、サーバー側で以下の順で比較する:
  1. `time.Parse(time.RFC3339, received)` で受信値を parse (失敗なら `VALIDATION_FAILED`)
  2. サーバー側の現在値と受信値を **秒精度に切り詰めてから `time.Time.Equal`** で判定
  3. 不一致なら `409 APP_CONFIG_CONFLICT` + `details: {current, received}` (どちらも ISO8601)
- 省略時はスキップ (後方互換)
- 管理画面は常に送る前提で実装
- **クライアントは GET レスポンスの `updatedAt` 文字列をそのまま往復させること**。
  - `new Date(x).toISOString()` で再整形すると `+09:00` → `Z` に変換され、文字列比較ではないので動作するが、意味的にブレるため避ける
  - 独自に秒切り詰めは不要 (サーバー側で揃える)
- スキーマ (`app_config.updated_at`) は現状 `TIMESTAMP` 秒精度。ミリ秒精度 (`TIMESTAMP(3)` 等) に変更する場合は、切り詰めロジックも合わせて再設計する必要がある

## 6. User API `GET /api/v1/app-config`

- 認証不要
- `Cache-Control: no-store` 固定 (メンテナンス切替を即時反映するため、CDN / ブラウザキャッシュ禁止)
- レスポンス形: Admin API の `GET` と同じ。ただし現時点では `updatedAt` を含めない (Flutter の利用予定なし、必要になったら追加)

## 7. 参考

- 実装: [`junc_hamburger_club_backend/admin-api/appconfig/version.go`](../junc_hamburger_club_backend/admin-api/appconfig/version.go) (+ `version_test.go`)
- OpenAPI: [`junc_hamburger_club_backend/admin-api/docs/swagger.yaml`](../junc_hamburger_club_backend/admin-api/docs/swagger.yaml) 内の `/app-config` セクション
- エラーコード: [`error_codes.md`](error_codes.md)
