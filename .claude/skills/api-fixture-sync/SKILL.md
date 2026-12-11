---
name: api-fixture-sync
description: Flutter アプリ (junc_hamburger_club_mobile) が参照する API 契約フィクスチャ (`test/fixtures/api/*.json`) を、user-api / admin-api のレスポンスから再生成する。バックエンドの rename / 追加 / 削除を Flutter 側の model テストで検知する仕組みを担う。「フィクスチャを更新」「Flutter の契約テストが壊れた」「record-fixtures.sh」「API を変えたから Flutter の fixture を再録する」などの依頼で使用する。
---

# API 契約フィクスチャの再生成

Flutter 側の `test/fixtures/api/*.json` は、**user-api の実レスポンスを正規化したもの** で、Dart model の `fromJson` と Repository の `http_mock_adapter` テストが読み込む。バックエンドで API を変更したら、ここも更新してコミットする必要がある。

## いつ回すか

- user-api / admin-api のレスポンス形を変えた (フィールド追加・rename・型変更)
- `init-db/01_schema.sql` を変えて API 出力が変わった
- CI (`.github/workflows/mobile-fixture-sync.yml`) で drift を検出した

## 前提

- Docker が起動している
- Repository ルート直下から実行する
- `jq` / `curl` がインストールされている (macOS: `brew install jq`)

## 手順

### 1. バックエンド起動

```bash
cd junc_hamburger_club_backend
# .env を用意 (git 管理外)。未作成なら cp .env.example .env + JWT_SECRET を 32 文字以上で埋める
docker compose up -d
# health 待ち
curl -sf http://localhost:3100/health && curl -sf http://localhost:8081/health
```

### 2. フィクスチャ再生成

```bash
# リポジトリルートから
./scripts/record-fixtures.sh
```

このスクリプトは:
- user-api の主要 19 エンドポイント (burgers / categories / news / store / app_config / pickup_slots / auth / cart / order / errors) に順に curl
- jq で ID・タイムスタンプ・トークン・メールなど非決定値を placeholder に正規化
- `junc_hamburger_club_mobile/test/fixtures/api/*.json` を上書き

### 3. 差分を確認

```bash
git diff junc_hamburger_club_mobile/test/fixtures/api/
```

- **想定内 (バックエンドの意図的な変更)** → 差分をコミット + Flutter model / UI を追従
- **想定外 (消えてはいけないフィールドが消えた等)** → 契約違反。バックエンド側を revert するか、Flutter の仕様も更新する判断が必要

### 4. Flutter のテストを回す

```bash
cd junc_hamburger_club_mobile
flutter test
```

- `test/models/*_test.dart` が落ちた → `fromJson` の必須キーが消えた / rename された
- `test/contracts/*_test.dart` が落ちた → API 契約の約束 (pickupAt など) が壊れた
- `test/repositories/*_test.dart` が落ちた → Api 実装が想定するレスポンス構造と乖離

落ちたテストが backend 変更の意図通りなら、model / contract / repository の方を更新。意図しない破壊なら backend 側を revert。

## 正規化ポリシー

`scripts/record-fixtures.sh` の jq フィルタは以下を置換する:

| フィールド | 置換後 |
|---|---|
| `id`, `*Id` (UUID / 数値) | `"<id>"` |
| `createdAt`, `updatedAt`, `pickupAt`, `estimatedReadyAt`, `lastUsedAt`, `expiresAt`, `issuedAt`, `startAt` | `"2026-12-01T12:00:00+09:00"` (ISO8601 / `DateTime.parse` 互換) |
| `orderNumber` | `"JUNC-20261201-0001"` |
| `email` | `"fixture-user@example.com"` |
| `accessToken` | `"<access_token>"` |
| `refreshToken` | `"<refresh_token>"` |
| `accessTokenExpiresIn`, `refreshTokenExpiresIn`, `iat`, `exp` | `0` |

**プレースホルダは `DateTime.parse` で読める形を維持する**。`<timestamp>` のような文字列を入れると model テストが Dart 側で例外を投げる。

## CI 連携

`.github/workflows/mobile-fixture-sync.yml` が backend 変更 PR で自動実行:

1. docker compose up でバックエンド起動
2. `scripts/record-fixtures.sh` を回す
3. `git diff --exit-code junc_hamburger_club_mobile/test/fixtures/api` で差分があれば fail
4. 差分なしなら `flutter test` を回して契約テストがグリーンであることを確認

CI が落ちたら、ローカルで本 Skill の手順を回し、差分をコミットして再 push する。

## 新規エンドポイントを追加した場合

1. `scripts/record-fixtures.sh` に curl 呼び出しを追加 (既存のパターンを踏襲)
2. 必要なら正規化対象フィールドを jq フィルタに追加
3. 再生成して `test/fixtures/api/<new>.json` が作られることを確認
4. Flutter 側で model / repository / contract テストを追加

## 禁止事項

- **フィクスチャに実在のシークレット / 個人情報 / 本番 ID を入れない** — スクリプト経由でのみ生成する
- **手動で `test/fixtures/api/*.json` を編集しない** — 差分が backend の実態と乖離する
- **`.env` をコミットしない** — backend 起動用の `JWT_SECRET` は手元の値に留める
