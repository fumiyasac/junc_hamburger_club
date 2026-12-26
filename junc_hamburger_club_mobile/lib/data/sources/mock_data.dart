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
  static const List<BurgerCategory> categories = [
    BurgerCategory(id: '1', name: 'クラシック', emoji: '🍔', displayOrder: 0),
    BurgerCategory(id: '2', name: 'グルメ', emoji: '✨', displayOrder: 1),
    BurgerCategory(id: '3', name: 'チキン', emoji: '🐔', displayOrder: 2),
    BurgerCategory(id: '4', name: 'ベジタリアン', emoji: '🥗', displayOrder: 3),
    BurgerCategory(id: '5', name: 'サイド', emoji: '🍟', displayOrder: 4),
  ];

  static const List<Burger> burgers = [
    // Classic Burgers
    Burger(
      id: '1',
      categoryId: '1',
      name: 'JUNCクラシックバーガー',
      description: '定番のビーフパティに新鮮なレタス、トマト、オニオンをサンド。特製JUNCソースが絶妙な味わいを生み出します。',
      price: 680,
      imageUrl: 'assets/images/burgers/1.jpg',
      rating: 4.5,
      reviewCount: 234,
      isPopular: true,
      calories: 520,
      ingredients: ['ビーフパティ', 'レタス', 'トマト', 'オニオン', 'JUNC特製ソース', 'バンズ'],
      tags: ['定番', '人気'],
      optionGroups: _classicOptionGroups,
    ),
    Burger(
      id: '2',
      categoryId: '1',
      name: 'ダブルチーズバーガー',
      description: 'ジューシーなビーフパティを2枚重ね、とろけるチェダーチーズをたっぷりとトッピング。ボリューム満点の一品です。',
      price: 880,
      imageUrl: 'assets/images/burgers/2.jpg',
      rating: 4.7,
      reviewCount: 189,
      isPopular: true,
      calories: 780,
      ingredients: ['ビーフパティ×2', 'チェダーチーズ×2', 'ピクルス', 'マスタード', 'バンズ'],
      tags: ['ボリューム', '人気'],
      optionGroups: _classicOptionGroups,
    ),
    Burger(
      id: '3',
      categoryId: '1',
      name: 'ベーコンバーガー',
      description: 'カリッと焼いた厚切りベーコンと特製BBQソースの組み合わせが絶品。スモーキーな風味がクセになります。',
      price: 780,
      imageUrl: 'assets/images/burgers/3.jpg',
      rating: 4.4,
      reviewCount: 156,
      isPopular: false,
      calories: 650,
      ingredients: ['ビーフパティ', '厚切りベーコン', 'BBQソース', 'レタス', 'トマト', 'バンズ'],
      tags: ['スモーキー'],
      optionGroups: _classicOptionGroups,
    ),
    Burger(
      id: '4',
      categoryId: '1',
      name: 'アボカドバーガー',
      description: 'クリーミーなアボカドをたっぷり使用。レモン風味のソースと合わせて、さっぱりとした味わいに仕上げました。',
      price: 820,
      imageUrl: 'assets/images/burgers/4.jpg',
      rating: 4.6,
      reviewCount: 201,
      isPopular: true,
      calories: 580,
      ingredients: ['ビーフパティ', 'アボカド', 'レモンマヨ', 'レタス', 'トマト', 'バンズ'],
      tags: ['ヘルシー', '人気'],
      optionGroups: _classicOptionGroups,
    ),
    Burger(
      id: '5',
      categoryId: '1',
      name: 'テリヤキバーガー',
      description: '甘辛い照り焼きソースと照り焼きパティの絶妙なハーモニー。日本の心が込められた定番の味をお楽しみください。',
      price: 720,
      imageUrl: 'assets/images/burgers/5.jpg',
      rating: 4.3,
      reviewCount: 178,
      isPopular: false,
      calories: 560,
      ingredients: ['ビーフパティ', '照り焼きソース', 'マヨネーズ', 'レタス', 'バンズ'],
      tags: ['和風'],
      optionGroups: _classicOptionGroups,
    ),
    // Gourmet Burgers
    Burger(
      id: '6',
      categoryId: '2',
      name: 'トリュフマッシュルームバーガー',
      description: '贅沢なトリュフオイルとソテーしたポルチーニマッシュルームをトッピング。特別な日にふさわしい一品です。',
      price: 1280,
      imageUrl: 'assets/images/burgers/6.jpg',
      rating: 4.9,
      reviewCount: 98,
      isPopular: true,
      calories: 720,
      ingredients: ['プレミアムビーフパティ', 'トリュフオイル', 'ポルチーニマッシュルーム', 'グリュイエールチーズ', 'ルッコラ', 'バンズ'],
      tags: ['プレミアム', '贅沢'],
      optionGroups: _gourmetOptionGroups,
    ),
    Burger(
      id: '7',
      categoryId: '2',
      name: 'フォアグラバーガー',
      description: '最高級フォアグラをのせた究極のグルメバーガー。甘みのあるキャラメルオニオンとの相性が抜群です。',
      price: 1580,
      imageUrl: 'assets/images/burgers/7.jpg',
      rating: 4.8,
      reviewCount: 65,
      isPopular: false,
      calories: 890,
      ingredients: ['A5ビーフパティ', 'フォアグラ', 'キャラメルオニオン', 'バルサミコソース', 'ブリオッシュバンズ'],
      tags: ['プレミアム', '限定'],
      optionGroups: _gourmetOptionGroups,
    ),
    Burger(
      id: '8',
      categoryId: '2',
      name: 'ブルーチーズバーガー',
      description: '濃厚なゴルゴンゾーラチーズと蜂蜜の甘さが絶妙にマッチ。クルミのサクサク食感がアクセントになります。',
      price: 1080,
      imageUrl: 'assets/images/burgers/8.jpg',
      rating: 4.5,
      reviewCount: 112,
      isPopular: false,
      calories: 750,
      ingredients: ['ビーフパティ', 'ゴルゴンゾーラ', '蜂蜜', 'クルミ', 'ルッコラ', 'バンズ'],
      tags: ['個性的'],
      optionGroups: _gourmetOptionGroups,
    ),
    Burger(
      id: '9',
      categoryId: '2',
      name: 'スモークサーモンバーガー',
      description: '良質なスモークサーモンと爽やかなディルクリームのコンビネーション。まるで一流レストランの味わいです。',
      price: 1180,
      imageUrl: 'assets/images/burgers/9.jpg',
      rating: 4.7,
      reviewCount: 87,
      isPopular: true,
      calories: 640,
      ingredients: ['スモークサーモン', 'ディルクリームチーズ', 'ケッパー', 'レッドオニオン', '全粒粉バンズ'],
      tags: ['おしゃれ', 'プレミアム'],
      optionGroups: _gourmetOptionGroups,
    ),
    Burger(
      id: '10',
      categoryId: '2',
      name: 'ワギュウバーガー',
      description: '最高品質の和牛パティを使用した贅沢な一品。旨みたっぷりのジューシーさを存分にお楽しみください。',
      price: 1480,
      imageUrl: 'assets/images/burgers/10.jpg',
      rating: 4.9,
      reviewCount: 145,
      isPopular: true,
      calories: 820,
      ingredients: ['A5和牛パティ', 'トリュフマヨ', 'キャラメルオニオン', 'ルッコラ', 'ブリオッシュバンズ'],
      tags: ['最高級', '人気'],
      optionGroups: _gourmetOptionGroups,
    ),
    // Chicken Burgers
    Burger(
      id: '11',
      categoryId: '3',
      name: 'スパイシーチキンバーガー',
      description: 'サクサクのフライドチキンに特製スパイシーソースをかけた一品。辛さの中に旨みが詰まっています。',
      price: 680,
      imageUrl: 'assets/images/burgers/11.jpg',
      rating: 4.4,
      reviewCount: 267,
      isPopular: true,
      calories: 590,
      ingredients: ['フライドチキン', 'スパイシーソース', 'コールスロー', 'ピクルス', 'バンズ'],
      tags: ['辛い', '人気'],
      optionGroups: _chickenOptionGroups,
    ),
    Burger(
      id: '12',
      categoryId: '3',
      name: 'グリルドチキンバーガー',
      description: 'ヘルシーなグリルチキンとさっぱりレモンハーブマヨの組み合わせ。ヘルシー志向の方にもおすすめです。',
      price: 720,
      imageUrl: 'assets/images/burgers/12.jpg',
      rating: 4.3,
      reviewCount: 189,
      isPopular: false,
      calories: 440,
      ingredients: ['グリルチキン', 'レモンハーブマヨ', 'トマト', 'レタス', '全粒粉バンズ'],
      tags: ['ヘルシー', 'あっさり'],
      optionGroups: _chickenOptionGroups,
    ),
    Burger(
      id: '13',
      categoryId: '3',
      name: 'チキンアボカドバーガー',
      description: 'ジューシーなチキンパティとクリーミーアボカドの黄金コンビ。満足感たっぷりのボリューム感です。',
      price: 820,
      imageUrl: 'assets/images/burgers/13.jpg',
      rating: 4.6,
      reviewCount: 203,
      isPopular: true,
      calories: 560,
      ingredients: ['チキンパティ', 'アボカド', 'サルサ', 'コリアンダー', 'バンズ'],
      tags: ['ヘルシー', '人気'],
      optionGroups: _chickenOptionGroups,
    ),
    Burger(
      id: '14',
      categoryId: '3',
      name: 'バッファローチキンバーガー',
      description: 'バッファローソースでしっかり味付けしたフライドチキンにブルーチーズソースがたっぷり。',
      price: 780,
      imageUrl: 'assets/images/burgers/14.jpg',
      rating: 4.5,
      reviewCount: 134,
      isPopular: false,
      calories: 620,
      ingredients: ['フライドチキン', 'バッファローソース', 'ブルーチーズソース', 'セロリ', 'バンズ'],
      tags: ['辛い', '個性的'],
      optionGroups: _chickenOptionGroups,
    ),
    // Veggie Burgers
    Burger(
      id: '15',
      categoryId: '4',
      name: 'マッシュルームベジバーガー',
      description: '厚みのあるポルタベロマッシュルームをメインに、新鮮な野菜をたっぷりと。ヴィーガンの方にも対応しています。',
      price: 780,
      imageUrl: 'assets/images/burgers/15.jpg',
      rating: 4.4,
      reviewCount: 112,
      isPopular: false,
      calories: 380,
      ingredients: ['ポルタベロマッシュルーム', 'アボカドペースト', 'グリル野菜', 'バジルペスト', '全粒粉バンズ'],
      tags: ['ヴィーガン', 'ヘルシー'],
      optionGroups: _veggieOptionGroups,
    ),
    Burger(
      id: '16',
      categoryId: '4',
      name: 'キヌアベジバーガー',
      description: 'タンパク質豊富なキヌアと豆のパティ。栄養満点でヘルシーな食生活をサポートします。',
      price: 820,
      imageUrl: 'assets/images/burgers/16.jpg',
      rating: 4.2,
      reviewCount: 89,
      isPopular: false,
      calories: 420,
      ingredients: ['キヌアパティ', 'ひよこ豆', 'ビーツ', 'ハーブマヨ', '全粒粉バンズ'],
      tags: ['ヴィーガン', '栄養満点'],
      optionGroups: _veggieOptionGroups,
    ),
    Burger(
      id: '17',
      categoryId: '4',
      name: 'ビーツバーガー',
      description: '鮮やかな赤色が映えるビーツパティ。見た目も栄養も抜群のインスタ映えバーガーです。',
      price: 880,
      imageUrl: 'assets/images/burgers/17.jpg',
      rating: 4.5,
      reviewCount: 156,
      isPopular: true,
      calories: 390,
      ingredients: ['ビーツパティ', 'クリームチーズ', 'ルッコラ', 'ウォールナッツ', '全粒粉バンズ'],
      tags: ['ヴィーガン', 'インスタ映え'],
      optionGroups: _veggieOptionGroups,
    ),
    // Sides
    Burger(
      id: '18',
      categoryId: '5',
      name: 'クリスピーフライドポテト',
      description: '外はサクサク、中はほくほくの絶品フライドポテト。JUNCオリジナルスパイスで風味豊かに仕上げました。',
      price: 280,
      imageUrl: 'assets/images/burgers/18.jpg',
      rating: 4.6,
      reviewCount: 456,
      isPopular: true,
      calories: 320,
      ingredients: ['じゃがいも', 'JUNCスパイス', '塩'],
      tags: ['サイド', '人気'],
    ),
    Burger(
      id: '19',
      categoryId: '5',
      name: 'オニオンリング',
      description: 'サクサクの衣に包まれた甘みたっぷりのオニオンリング。ディップソース付きでご提供します。',
      price: 320,
      imageUrl: 'assets/images/burgers/19.jpg',
      rating: 4.4,
      reviewCount: 234,
      isPopular: false,
      calories: 280,
      ingredients: ['玉ねぎ', 'ビール衣', 'ディップソース'],
      tags: ['サイド'],
    ),
    Burger(
      id: '20',
      categoryId: '5',
      name: 'コールスロー',
      description: 'シャキシャキキャベツと人参の爽やかなコールスロー。バーガーとの相性バツグンのサイドメニューです。',
      price: 220,
      imageUrl: 'assets/images/burgers/20.jpg',
      rating: 4.2,
      reviewCount: 178,
      isPopular: false,
      calories: 120,
      ingredients: ['キャベツ', 'にんじん', 'マヨネーズドレッシング'],
      tags: ['サイド', 'ヘルシー'],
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
