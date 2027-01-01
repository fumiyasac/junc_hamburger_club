# .maestro/flows/_disabled/

ここに置かれた `.yaml` は Maestro の実行対象から**除外**する。

`.maestro/config.yaml` の `executionOrder.flowsOrder` から外すのと同義だが、
意図を**明示的に表現**するためにディレクトリ単位で分離している。

## 2027-01-01 時点の disabled 一覧

| flow | disable 理由 | 代替検証 | 復活の条件 |
|---|---|---|---|
| `category_filter.yaml` | iOS 26 Simulator の a11y tree 不安定 (詳細は `docs/testing/current_test_audit.md` §Maestro) | **Widget Test (提案のみ、未実装)** / `docs/testing/test_scenario_matrix.md` WT-003 | HomeScreen のカテゴリ chip が Widget Test で網羅された時点で削除 |
| `active_order_banner.yaml` | 現行 lib/ に "オーダー中" インラインバナーが存在しない (`lib/presentation/screens/home/home_screen.dart` 冒頭コメントで明示)。PR #230 で `tags: [broken]` 付与 → 本 PR (post-poc-cleanup) で `_disabled/` に移動。`config.yaml` の executionOrder からも除外済 | **integration_test IT-004** (OrderCompleteScreen → /order-status 遷移) | lib/ 側に常駐バナー UI が再実装されたら復活検討 |

## 既に integration_test へ移行済 (Maestro 側も残置可能、縮退は Phase 10 の後続 PR で検討)

| flow | 代替テスト | 削除判断 |
|---|---|---|
| `existing_user_login.yaml` | IT-001 | 保留 (Maestro は真の black-box smoke としての価値あり) |
| `cart_quantity_and_clear.yaml` | IT-002 | 保留 |
| `options_and_order.yaml` | IT-005 | 保留 |
| `pickup_and_order.yaml` | IT-006 | 保留 |
| `mypage_and_signout.yaml` | IT-007 | 保留 |
| `invalid_email.yaml` / `short_password.yaml` / `password_mismatch.yaml` | WT-005〜007 (test/widgets/register_screen_test.dart) | **削除候補** (Widget Test は秒単位、Maestro は分単位でコスト差大) |
| `duplicate_registration.yaml` / `wrong_password_login.yaml` | WT-008〜009 (同上) | **削除候補** |

削除は別 PR で `docs/testing/migration_report.md` 更新と併せて実施する。
本 PR (Phase 10) は `_disabled/README.md` への意図記録のみに留める。
