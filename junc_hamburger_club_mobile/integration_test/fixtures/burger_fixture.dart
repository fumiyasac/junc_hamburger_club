import 'package:junc_hamburger_club/data/models/burger.dart';
import 'package:junc_hamburger_club/data/models/burger_option.dart';
import 'package:junc_hamburger_club/data/models/category.dart';

/// Burger / Category の固定テストデータ。
///
/// - 実行順序 / 実行日時 / 乱数に依存しない。
/// - `lib/data/sources/mock_data.dart` のシングルトンは**触らない**
///   (テスト間の状態共有を避けるため)。
abstract final class BurgerFixture {
  BurgerFixture._();

  static const categoryClassic = BurgerCategory(
    id: 'classic',
    name: 'クラシック',
    emoji: '🍔',
  );

  /// オプション無しの定番バーガー。IT-001〜IT-003 の PoC で使用。
  /// 単価 ¥980 / 税率 10% 前提 (= subtotal 980 → tax 98 → total 1078)。
  static final Burger classic = Burger(
    id: 'burger-classic-1',
    categoryId: categoryClassic.id,
    categoryName: categoryClassic.name,
    categoryEmoji: categoryClassic.emoji,
    name: 'JUNC クラシックバーガー',
    description: 'ビーフ 100% パティに自家製ソース。',
    price: 980,
    rating: 4.5,
    reviewCount: 234,
    isPopular: true,
    isAvailable: true,
    calories: 520,
    ingredients: const ['ビーフパティ', 'チェダー', 'レタス', 'トマト'],
    tags: const ['定番', '人気'],
  );

  /// オプション付きバーガー (IT-005 で使用)。
  ///
  /// Maestro `options_and_order.yaml` が期待する金額と選択肢構成を踏襲:
  /// - 基準 ¥680
  /// - パティ (必須 / single) : シングル ¥0, ダブル +¥600
  /// - 追加トッピング (任意 / max 3): チェダー +¥150, ベーコン +¥200, アボカド (売切)
  ///
  /// 「ダブル + チェダー」で +¥750 → subtotal ¥1430 → tax ¥143 → total ¥1573。
  ///
  /// `isPopular: true` にして HomeScreen の人気グリッドに並ばせる (= BurgerCard
  /// ValueKey 経由で tap 可能にする)。本番仕様は未決定でも、テスト導線として
  /// "ホーム → バーガーカード tap → 詳細" を安定させるのが目的。
  static final Burger withOptions = Burger(
    id: 'burger-option-1',
    categoryId: categoryClassic.id,
    categoryName: categoryClassic.name,
    categoryEmoji: categoryClassic.emoji,
    name: 'JUNC オプションバーガー',
    description: 'パティとトッピングを選べる。',
    price: 680,
    rating: 4.3,
    reviewCount: 120,
    isPopular: true,
    isAvailable: true,
    calories: 460,
    ingredients: const ['ビーフパティ', 'バンズ', 'レタス'],
    tags: const ['カスタム'],
    optionGroups: const [
      OptionGroup(
        id: 'g-patty',
        name: 'パティ',
        isRequired: true,
        minSelect: 1,
        maxSelect: 1,
        displayOrder: 0,
        options: [
          OptionItem(id: 'opt-single', name: 'シングル', priceDelta: 0),
          OptionItem(
            id: 'opt-double',
            name: 'ダブル',
            priceDelta: 600,
            displayOrder: 1,
          ),
        ],
      ),
      OptionGroup(
        id: 'g-topping',
        name: '追加トッピング',
        isRequired: false,
        minSelect: 0,
        maxSelect: 3,
        displayOrder: 1,
        options: [
          OptionItem(id: 'opt-cheddar', name: 'チェダーチーズ', priceDelta: 150),
          OptionItem(
            id: 'opt-bacon',
            name: 'ベーコン',
            priceDelta: 200,
            displayOrder: 1,
          ),
          OptionItem(
            id: 'opt-avocado',
            name: 'アボカド',
            priceDelta: 180,
            isAvailable: false,
            displayOrder: 2,
          ),
        ],
      ),
    ],
  );

  static List<Burger> get all => [classic, withOptions];
  // withOptions も isPopular: true なので `popular` に含める (home grid 表示用)。
  static List<Burger> get popular => [classic, withOptions];
  static List<BurgerCategory> get categories => const [categoryClassic];
}
