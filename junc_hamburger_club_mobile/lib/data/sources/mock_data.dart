import '../models/burger.dart';
import '../models/burger_option.dart';
import '../models/category.dart';
import '../models/news.dart';

/// ホームのお知らせセクション用モックデータ。
/// publishedAt 降順で一覧 3 件を切り出すのを想定し、意図的に日付をばらけさせている。
final List<News> mockNews = [
  News(
    id: '1',
    title: '年末年始の営業時間のお知らせ',
    category: NewsCategory.store,
    excerpt: '12/30-1/3 は 11:00-20:00 の短縮営業となります。1/4 より通常営業に戻ります。',
    publishedAt: DateTime.parse('2026-12-20T10:00:00Z'),
  ),
  News(
    id: '2',
    title: '新作: 和牛プレミアムバーガー販売開始',
    category: NewsCategory.menu,
    excerpt: 'A5 ランク和牛 100% パティに、JUNC 秘伝ソースを合わせた季節限定商品が登場。',
    publishedAt: DateTime.parse('2026-12-15T09:00:00Z'),
  ),
  News(
    id: '3',
    title: '冬季キャンペーン: 2 個目半額',
    category: NewsCategory.campaign,
    excerpt: 'お持ち帰り限定で 2 個目のバーガーが半額に。終了日は 2027/1/31。',
    publishedAt: DateTime.parse('2026-12-10T12:00:00Z'),
  ),
  News(
    id: '4',
    title: 'アプリをアップデートしました (v1.2)',
    category: NewsCategory.app,
    excerpt: 'ホーム画面をお知らせとメニュー中心にリニューアル。ピックアップ時刻の選び直しも可能に。',
    publishedAt: DateTime.parse('2026-12-05T18:00:00Z'),
  ),
];

class MockData {
  // クラシックカテゴリー (id=1): 定番 + ダブル / トッピング / バンズ変更
  static const List<OptionGroup> _classicOptionGroups = [
    OptionGroup(
      id: 'cg1',
      name: 'パティ',
      isRequired: true,
      minSelect: 1,
      maxSelect: 1,
      displayOrder: 10,
      options: [
        OptionItem(id: 'cp1', name: 'シングル', priceDelta: 0),
        OptionItem(id: 'cp2', name: 'ダブル', priceDelta: 600),
      ],
    ),
    OptionGroup(
      id: 'cg2',
      name: '追加トッピング',
      maxSelect: 3,
      displayOrder: 20,
      options: [
        OptionItem(id: 'ct1', name: 'チェダーチーズ', priceDelta: 150),
        OptionItem(id: 'ct2', name: 'ベーコン', priceDelta: 200),
        OptionItem(id: 'ct3', name: 'アボカド', priceDelta: 250, isAvailable: false),
        OptionItem(id: 'ct4', name: '目玉焼き', priceDelta: 150),
      ],
    ),
    OptionGroup(
      id: 'cg3',
      name: 'バンズ変更',
      maxSelect: 1,
      displayOrder: 30,
      options: [
        OptionItem(id: 'cb1', name: 'ブリオッシュ', priceDelta: 0),
        OptionItem(id: 'cb2', name: '全粒粉', priceDelta: 100),
      ],
    ),
  ];

  // グルメカテゴリー (id=2): プレミアム食材
  static const List<OptionGroup> _gourmetOptionGroups = [
    OptionGroup(
      id: 'gg1',
      name: 'パティ',
      isRequired: true,
      minSelect: 1,
      maxSelect: 1,
      displayOrder: 10,
      options: [
        OptionItem(id: 'gp1', name: 'プレミアム 150g', priceDelta: 0),
        OptionItem(id: 'gp2', name: 'プレミアム 250g', priceDelta: 800),
      ],
    ),
    OptionGroup(
      id: 'gg2',
      name: '追加トッピング',
      maxSelect: 3,
      displayOrder: 20,
      options: [
        OptionItem(id: 'gt1', name: 'トリュフソルト', priceDelta: 300),
        OptionItem(id: 'gt2', name: '生ハム', priceDelta: 250),
        OptionItem(id: 'gt3', name: 'ブルーチーズ', priceDelta: 200),
        OptionItem(id: 'gt4', name: 'フォアグラ', priceDelta: 500, isAvailable: false),
      ],
    ),
    OptionGroup(
      id: 'gg3',
      name: 'ソース',
      isRequired: true,
      minSelect: 1,
      maxSelect: 1,
      displayOrder: 30,
      options: [
        OptionItem(id: 'gs1', name: 'ガーリックバター', priceDelta: 0),
        OptionItem(id: 'gs2', name: 'マスタード粒', priceDelta: 0),
        OptionItem(id: 'gs3', name: 'BBQ スモーク', priceDelta: 50),
      ],
    ),
  ];

  // チキンカテゴリー (id=3): 辛さと追加トッピング
  static const List<OptionGroup> _chickenOptionGroups = [
    OptionGroup(
      id: 'kg1',
      name: '辛さ',
      isRequired: true,
      minSelect: 1,
      maxSelect: 1,
      displayOrder: 10,
      options: [
        OptionItem(id: 'ks1', name: 'マイルド', priceDelta: 0),
        OptionItem(id: 'ks2', name: 'スパイシー', priceDelta: 0),
        OptionItem(id: 'ks3', name: '激辛', priceDelta: 100),
      ],
    ),
    OptionGroup(
      id: 'kg2',
      name: '追加トッピング',
      maxSelect: 2,
      displayOrder: 20,
      options: [
        OptionItem(id: 'kt1', name: 'チーズ', priceDelta: 150),
        OptionItem(id: 'kt2', name: 'ピクルス追加', priceDelta: 50),
        OptionItem(id: 'kt3', name: 'ハラペーニョ', priceDelta: 100),
      ],
    ),
    OptionGroup(
      id: 'kg3',
      name: 'サイドディップ',
      maxSelect: 1,
      displayOrder: 30,
      options: [
        OptionItem(id: 'kd1', name: 'ハニーマスタード', priceDelta: 50),
        OptionItem(id: 'kd2', name: 'BBQ', priceDelta: 50),
      ],
    ),
  ];

  // ベジタリアンカテゴリー (id=4): 植物性パティ + ソース
  static const List<OptionGroup> _veggieOptionGroups = [
    OptionGroup(
      id: 'vg1',
      name: 'パティ',
      isRequired: true,
      minSelect: 1,
      maxSelect: 1,
      displayOrder: 10,
      options: [
        OptionItem(id: 'vp1', name: 'ソイパティ', priceDelta: 0),
        OptionItem(id: 'vp2', name: 'ポートベロー (きのこ)', priceDelta: 100),
        OptionItem(id: 'vp3', name: 'ブラックビーン', priceDelta: 100),
      ],
    ),
    OptionGroup(
      id: 'vg2',
      name: 'ソース',
      isRequired: true,
      minSelect: 1,
      maxSelect: 1,
      displayOrder: 20,
      options: [
        OptionItem(id: 'vs1', name: 'ビーガンマヨ', priceDelta: 0),
        OptionItem(id: 'vs2', name: 'サウザンアイランド', priceDelta: 0),
        OptionItem(id: 'vs3', name: 'ワサビマヨ', priceDelta: 50),
      ],
    ),
  ];
  // DB seed (`init-db/02_seed_data.sql`) と 1:1 で揃える。
  // ここに存在しない category_id のバーガーは mock にも置かない。
  static const List<BurgerCategory> categories = [
    BurgerCategory(
      id: '1',
      name: 'クラシック',
      emoji: '🍔',
      description: '定番の美味しさを届ける王道バーガー',
      displayOrder: 1,
    ),
    BurgerCategory(
      id: '2',
      name: 'スパイシー',
      emoji: '🌶️',
      description: '刺激的な辛さがクセになるホットバーガー',
      displayOrder: 2,
    ),
    BurgerCategory(
      id: '3',
      name: 'チーズ',
      emoji: '🧀',
      description: 'とろけるチーズが贅沢なチーズバーガー',
      displayOrder: 3,
    ),
    BurgerCategory(
      id: '4',
      name: 'ベジタブル',
      emoji: '🥗',
      description: '新鮮な野菜たっぷりのヘルシーバーガー',
      displayOrder: 4,
    ),
    BurgerCategory(
      id: '5',
      name: 'プレミアム',
      emoji: '⭐',
      description: '厳選素材を使った特別感のあるバーガー',
      displayOrder: 5,
    ),
  ];

  // DB seed (`init-db/02_seed_data.sql`) と 1:1 で揃える。
  // id / name / categoryId / price / rating / reviewCount / isPopular / calories /
  // ingredients / tags は seed と同一値。imageUrl は webfront と同じ `/burgers/N.jpg`
  // 形式 (アセットは未配置なので BurgerImage は placeholder にフォールバック)。
  // optionGroups は DB 側がまだ空なので、カテゴリ毎の mock 用テンプレートを流用する。
  static const List<Burger> burgers = [
    // ─── category 1: クラシック ─────────────────────────────────
    Burger(
      id: '1',
      categoryId: '1',
      name: 'JUNCクラシックバーガー',
      description: '肉汁あふれるビーフパティに新鮮レタス・トマト・特製ソース。JUNCの原点となる定番バーガー。',
      price: 980,
      imageUrl: '/burgers/1.jpg',
      rating: 4.5,
      reviewCount: 234,
      isPopular: true,
      calories: 520,
      ingredients: ['ビーフパティ (150g)', 'ブリオッシュバンズ', 'フレッシュレタス', 'トマト', '特製ソース', 'ピクルス'],
      tags: ['定番', '人気', 'おすすめ'],
      optionGroups: _classicOptionGroups,
    ),
    Burger(
      id: '2',
      categoryId: '1',
      name: 'ダブルスマッシュバーガー',
      description: '2枚の薄焼きパティをスマッシュして旨みを凝縮。外はカリカリ、中はジューシー。',
      price: 1280,
      imageUrl: '/burgers/2.jpg',
      rating: 4.7,
      reviewCount: 189,
      isPopular: true,
      calories: 780,
      ingredients: ['ビーフパティ×2 (100g×2)', 'アメリカンチーズ', 'キャラメライズドオニオン', 'ケチャップ', 'マスタード'],
      tags: ['ボリューム', 'ダブル', '肉肉しい'],
      optionGroups: _classicOptionGroups,
    ),
    Burger(
      id: '3',
      categoryId: '1',
      name: 'ベーコンクラシック',
      description: 'カリカリベーコンと特製BBQソースが絶妙なハーモニー。シンプルだけど飽きない味。',
      price: 1080,
      imageUrl: '/burgers/3.jpg',
      rating: 4.3,
      reviewCount: 156,
      calories: 610,
      ingredients: ['ビーフパティ (150g)', 'カリカリベーコン', '特製BBQソース', 'レタス', 'トマト'],
      tags: ['ベーコン', 'BBQ', 'スモーキー'],
      optionGroups: _classicOptionGroups,
    ),
    Burger(
      id: '4',
      categoryId: '1',
      name: 'マッシュルームスイスバーガー',
      description: 'ソテーしたマッシュルームとスイスチーズのコクが深いバーガー。',
      price: 1180,
      imageUrl: '/burgers/4.jpg',
      rating: 4.4,
      reviewCount: 98,
      calories: 580,
      ingredients: ['ビーフパティ (150g)', 'ソテーマッシュルーム', 'スイスチーズ', 'バター炒め玉ねぎ', 'マヨネーズ'],
      tags: ['マッシュルーム', 'スイスチーズ', 'コク'],
      optionGroups: _classicOptionGroups,
    ),
    // ─── category 2: スパイシー ─────────────────────────────────
    Burger(
      id: '5',
      categoryId: '2',
      name: 'ファイアークラッシュ',
      description: '3種の唐辛子をブレンドした激辛ソースと揚げ玉ねぎのサクサク食感。',
      price: 1150,
      imageUrl: '/burgers/5.jpg',
      rating: 4.6,
      reviewCount: 201,
      isPopular: true,
      calories: 640,
      ingredients: ['ビーフパティ (150g)', '3種チリソース', 'クリスピーオニオン', 'ハラペーニョ', 'レタス'],
      tags: ['辛い', 'チリ', '刺激的'],
      optionGroups: _chickenOptionGroups,
    ),
    Burger(
      id: '6',
      categoryId: '2',
      name: 'ハバネロビースト',
      description: '超激辛ハバネロペッパーと炙りパティの組み合わせ。辛さの限界に挑戦！',
      price: 1250,
      imageUrl: '/burgers/6.jpg',
      rating: 4.2,
      reviewCount: 87,
      calories: 670,
      ingredients: ['ビーフパティ (180g)', 'ハバネロペッパーソース', '炙り玉ねぎ', 'レタス', 'トマト'],
      tags: ['超辛', 'ハバネロ', 'チャレンジ'],
      optionGroups: _chickenOptionGroups,
    ),
    Burger(
      id: '7',
      categoryId: '2',
      name: 'スパイシーチキンクリスプ',
      description: 'スパイスをまとったクリスピーチキンと爽やかコールスロー。',
      price: 1050,
      imageUrl: '/burgers/7.jpg',
      rating: 4.5,
      reviewCount: 143,
      isPopular: true,
      calories: 590,
      ingredients: ['スパイシーチキン', 'コールスロー', 'チポトレマヨ', 'ピクルス', 'レタス'],
      tags: ['チキン', 'クリスピー', 'サクサク'],
      optionGroups: _chickenOptionGroups,
    ),
    Burger(
      id: '8',
      categoryId: '2',
      name: 'ペッパーベーコンバーガー',
      description: '黒胡椒たっぷりのベーコンと唐辛子マヨが効いたスパイシーな一品。',
      price: 1130,
      imageUrl: '/burgers/8.jpg',
      rating: 4.1,
      reviewCount: 67,
      calories: 620,
      ingredients: ['ビーフパティ (150g)', '黒胡椒ベーコン', '唐辛子マヨネーズ', 'フレッシュレタス'],
      tags: ['ブラックペッパー', '辛口', 'ビール'],
      optionGroups: _chickenOptionGroups,
    ),
    // ─── category 3: チーズ ────────────────────────────────────
    Burger(
      id: '9',
      categoryId: '3',
      name: 'トリプルチーズバーガー',
      description: 'チェダー・モッツァレラ・ゴーダの3種チーズが贅沢にとろける至高の一品。',
      price: 1380,
      imageUrl: '/burgers/9.jpg',
      rating: 4.8,
      reviewCount: 312,
      isPopular: true,
      calories: 820,
      ingredients: ['ビーフパティ (150g)', 'チェダーチーズ', 'モッツァレラチーズ', 'ゴーダチーズ', '特製チーズソース', 'キャラメライズドオニオン'],
      tags: ['チーズ好き', 'とろける', '三種チーズ'],
      optionGroups: _classicOptionGroups,
    ),
    Burger(
      id: '10',
      categoryId: '3',
      name: 'ブルーチーズ贅沢バーガー',
      description: '個性豊かなブルーチーズと蜂蜜の甘さが大人向けの味わい。',
      price: 1480,
      imageUrl: '/burgers/10.jpg',
      rating: 4.6,
      reviewCount: 124,
      calories: 760,
      ingredients: ['ビーフパティ (180g)', 'ブルーチーズ', '蜂蜜', 'ルッコラ', 'ウォルナット'],
      tags: ['ブルーチーズ', '大人向け', '蜂蜜'],
      optionGroups: _classicOptionGroups,
    ),
    Burger(
      id: '11',
      categoryId: '3',
      name: 'クリームチーズ＆サーモン',
      description: 'スモークサーモンとクリームチーズの上品なマリアージュ。',
      price: 1580,
      imageUrl: '/burgers/11.jpg',
      rating: 4.7,
      reviewCount: 98,
      calories: 680,
      ingredients: ['スモークサーモン', 'クリームチーズ', 'ケーパー', 'レモンバター', 'フレッシュディル', 'ベーグルバンズ'],
      tags: ['サーモン', 'クリームチーズ', '上品'],
      optionGroups: _classicOptionGroups,
    ),
    Burger(
      id: '12',
      categoryId: '3',
      name: 'チーズオニオンバーガー',
      description: 'じっくりキャラメライズした玉ねぎとチェダーチーズの甘い組み合わせ。',
      price: 1180,
      imageUrl: '/burgers/12.jpg',
      rating: 4.4,
      reviewCount: 176,
      isPopular: true,
      calories: 710,
      ingredients: ['ビーフパティ (150g)', 'キャラメライズドオニオン', 'チェダーチーズ', '特製オニオンソース'],
      tags: ['キャラメルオニオン', '甘口', 'チーズ'],
      optionGroups: _classicOptionGroups,
    ),
    // ─── category 4: ベジタブル ────────────────────────────────
    Burger(
      id: '13',
      categoryId: '4',
      name: 'アボカドグリーンバーガー',
      description: '濃厚アボカドと新鮮野菜をたっぷり使ったヘルシーバーガー。',
      price: 1180,
      imageUrl: '/burgers/13.jpg',
      rating: 4.3,
      reviewCount: 134,
      isPopular: true,
      calories: 480,
      ingredients: ['ビーフパティ (150g)', '完熟アボカド', 'フレッシュサルサ', 'フリルレタス', 'スプラウト', 'ライムマヨ'],
      tags: ['アボカド', 'ヘルシー', 'グリーン'],
      optionGroups: _veggieOptionGroups,
    ),
    Burger(
      id: '14',
      categoryId: '4',
      name: 'ポテト＆ビーンズバーガー',
      description: '豆とポテトのパティが肉に負けない食べ応え。ビーガン対応。',
      price: 1050,
      imageUrl: '/burgers/14.jpg',
      rating: 4.1,
      reviewCount: 76,
      calories: 420,
      ingredients: ['ブラックビーンパティ', 'マッシュポテト', 'サルサソース', 'レタス', 'トマト'],
      tags: ['ビーガン', 'ベジ', 'ヘルシー'],
      optionGroups: _veggieOptionGroups,
    ),
    Burger(
      id: '15',
      categoryId: '4',
      name: 'カプレーゼバーガー',
      description: 'フレッシュトマト・モッツァレラ・バジルのイタリアン風バーガー。',
      price: 1280,
      imageUrl: '/burgers/15.jpg',
      rating: 4.5,
      reviewCount: 89,
      calories: 510,
      ingredients: ['ビーフパティ (150g)', 'フレッシュモッツァレラ', 'フレッシュトマト', 'バジルペースト', 'バルサミコグレーズ'],
      tags: ['イタリアン', 'カプレーゼ', 'バジル'],
      optionGroups: _veggieOptionGroups,
    ),
    Burger(
      id: '16',
      categoryId: '4',
      name: 'きのこ山菜バーガー',
      description: '季節のきのことシャキシャキ山菜の和風仕立て。',
      price: 1150,
      imageUrl: '/burgers/16.jpg',
      rating: 4.2,
      reviewCount: 54,
      calories: 440,
      ingredients: ['ビーフパティ (150g)', '舞茸・椎茸・えのき', '季節の山菜', '和風醤油ダレ', '大葉'],
      tags: ['和風', 'きのこ', '山菜'],
      optionGroups: _veggieOptionGroups,
    ),
    // ─── category 5: プレミアム ────────────────────────────────
    Burger(
      id: '17',
      categoryId: '5',
      name: '和牛プレミアムバーガー',
      description: 'A5ランク和牛100%使用の究極のパティ。贅沢な旨みを堪能して。',
      price: 2480,
      imageUrl: '/burgers/17.jpg',
      rating: 4.9,
      reviewCount: 267,
      isPopular: true,
      calories: 890,
      ingredients: ['A5和牛パティ (180g)', 'フォアグラ', 'トリュフソース', 'ロケットサラダ', 'ゴールドフレーク', 'ブリオッシュバンズ'],
      tags: ['和牛', 'A5', 'プレミアム', '贅沢'],
      optionGroups: _gourmetOptionGroups,
    ),
    Burger(
      id: '18',
      categoryId: '5',
      name: 'フォアグラ特選バーガー',
      description: 'フォアグラのソテーとトリュフソースを纏ったラグジュアリーバーガー。',
      price: 2980,
      imageUrl: '/burgers/18.jpg',
      rating: 4.8,
      reviewCount: 143,
      calories: 950,
      ingredients: ['フォアグラソテー', 'ビーフパティ (200g)', 'トリュフマヨネーズ', 'キャビア', 'フォアグラソース', '金箔バンズ'],
      tags: ['フォアグラ', 'トリュフ', 'ラグジュアリー'],
      optionGroups: _gourmetOptionGroups,
    ),
    Burger(
      id: '19',
      categoryId: '5',
      name: '黒毛和牛バインミーバーガー',
      description: '黒毛和牛とベトナム風野菜のフュージョンバーガー。個性的な味わい。',
      price: 1980,
      imageUrl: '/burgers/19.jpg',
      rating: 4.7,
      reviewCount: 98,
      calories: 720,
      ingredients: ['黒毛和牛パティ (160g)', '大根なます', '人参なます', 'パクチー', 'ヌクチャムソース', 'バゲットスタイルバンズ'],
      tags: ['和牛', 'ベトナム', 'バインミー', 'フュージョン'],
      optionGroups: _gourmetOptionGroups,
    ),
    Burger(
      id: '20',
      categoryId: '5',
      name: 'JUNC署名バーガー',
      description: '料理長が厳選した素材のみを使用した、JUNC最高傑作。',
      price: 2280,
      imageUrl: '/burgers/20.jpg',
      rating: 4.9,
      reviewCount: 189,
      isPopular: true,
      calories: 830,
      ingredients: ['ドライエイジドビーフ (200g)', 'トリュフ風味チーズ', '黒トリュフスライス', 'キャラメライズドオニオン', 'JUNC秘伝ソース', 'プレミアムブリオッシュ'],
      tags: ['シグネチャー', '最高傑作', '限定', 'JUNC'],
      optionGroups: _gourmetOptionGroups,
    ),
  ];

  static List<Burger> getPopularBurgers() {
    return burgers.where((b) => b.isPopular).toList();
  }

  static List<Burger> getBurgersByCategory(String categoryId) {
    return burgers.where((b) => b.categoryId == categoryId).toList();
  }

  static List<Burger> searchBurgers(String query) {
    final q = query.toLowerCase();
    return burgers.where((b) {
      return b.name.toLowerCase().contains(q) ||
          b.description.toLowerCase().contains(q) ||
          b.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();
  }

  static Burger? getBurgerById(String id) {
    try {
      return burgers.firstWhere((b) => b.id == id);
    } catch (_) {
      return null;
    }
  }
}
