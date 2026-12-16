// バーガー詳細 (/burgers/:id) の `optionGroups` に対応するモデル。
// 一覧 (/burgers) の slim shape には含まれないので nullable / default empty 扱い。
//
// 契約: docs/options_rules.md の #56 options snapshot。
// 注文時は OrderItemOption として serialize され、`order_item_options` テーブルに
// 保存される。

class OptionItem {
  /// オプションのマスター ID。注文時に送るキー。
  final String id;
  final String name;

  /// 基準価格に対する差額。0 や負数 (割引) も許容。
  final double priceDelta;
  final bool isAvailable;
  final int displayOrder;

  const OptionItem({
    required this.id,
    required this.name,
    required this.priceDelta,
    this.isAvailable = true,
    this.displayOrder = 0,
  });

  factory OptionItem.fromJson(Map<String, dynamic> json) {
    return OptionItem(
      id: json['id'].toString(),
      name: json['name'] as String,
      priceDelta: (json['priceDelta'] as num?)?.toDouble() ?? 0,
      isAvailable: json['isAvailable'] as bool? ?? true,
      displayOrder: json['displayOrder'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'priceDelta': priceDelta,
        'isAvailable': isAvailable,
        'displayOrder': displayOrder,
      };
}

class OptionGroup {
  final String id;
  final String name;

  /// true なら最低 `minSelect` 件の選択が必須。
  final bool isRequired;

  /// 最小選択数 (0 なら無選択可)。
  final int minSelect;

  /// 最大選択数 (1 なら単一選択、2 以上なら複数選択可)。
  final int maxSelect;
  final int displayOrder;
  final List<OptionItem> options;

  const OptionGroup({
    required this.id,
    required this.name,
    this.isRequired = false,
    this.minSelect = 0,
    this.maxSelect = 1,
    this.displayOrder = 0,
    this.options = const [],
  });

  /// 単一選択か (ラジオボタン UI 相当)。
  bool get isSingleSelect => maxSelect == 1;

  factory OptionGroup.fromJson(Map<String, dynamic> json) {
    return OptionGroup(
      id: json['id'].toString(),
      name: json['name'] as String,
      isRequired: json['isRequired'] as bool? ?? false,
      minSelect: json['minSelect'] as int? ?? 0,
      maxSelect: json['maxSelect'] as int? ?? 1,
      displayOrder: json['displayOrder'] as int? ?? 0,
      options: (json['options'] as List<dynamic>?)
              ?.map((e) => OptionItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isRequired': isRequired,
        'minSelect': minSelect,
        'maxSelect': maxSelect,
        'displayOrder': displayOrder,
        'options': options.map((e) => e.toJson()).toList(),
      };
}
