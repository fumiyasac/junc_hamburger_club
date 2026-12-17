/// カート内アイテムのオプションスナップショット。
///
/// API (/cart レスポンス) の `items[].options[]` 形状に合わせる:
///   { id, groupName, name, priceDelta }
///
/// 注文確定後の OrderItemOption と shape がやや異なる (API 側差分あり) ので
/// 別型として扱う。
class CartItemOption {
  final String id;
  final String groupName;
  final String name;
  final double priceDelta;

  const CartItemOption({
    required this.id,
    required this.groupName,
    required this.name,
    required this.priceDelta,
  });

  factory CartItemOption.fromJson(Map<String, dynamic> json) {
    return CartItemOption(
      id: json['id'].toString(),
      groupName: json['groupName'] as String,
      name: json['name'] as String,
      priceDelta: (json['priceDelta'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'groupName': groupName,
        'name': name,
        'priceDelta': priceDelta,
      };
}

/// CartItem は API の /cart レスポンス形状に合わせたフラット構造。
/// Burger の全情報は持たず、カート表示に必要なフィールドのみを保持する。
class CartItem {
  final String id;
  final String burgerId;
  final String burgerName;
  final double burgerPrice;
  final String? burgerImageUrl;
  final int quantity;

  /// 選択したオプションのスナップショット。API の cart.json に含まれるため
  /// 常に取得側で埋める。Mock では選択値を元に合成する。
  final List<CartItemOption> options;

  const CartItem({
    required this.id,
    required this.burgerId,
    required this.burgerName,
    required this.burgerPrice,
    this.burgerImageUrl,
    required this.quantity,
    this.options = const [],
  });

  /// オプションの priceDelta 合計 (1 個あたり)。
  double get optionsDelta =>
      options.fold(0.0, (sum, o) => sum + o.priceDelta);

  /// (burgerPrice + optionsDelta) × quantity の小計。
  double get subtotal => (burgerPrice + optionsDelta) * quantity;

  CartItem copyWith({
    String? id,
    String? burgerId,
    String? burgerName,
    double? burgerPrice,
    String? burgerImageUrl,
    int? quantity,
    List<CartItemOption>? options,
  }) {
    return CartItem(
      id: id ?? this.id,
      burgerId: burgerId ?? this.burgerId,
      burgerName: burgerName ?? this.burgerName,
      burgerPrice: burgerPrice ?? this.burgerPrice,
      burgerImageUrl: burgerImageUrl ?? this.burgerImageUrl,
      quantity: quantity ?? this.quantity,
      options: options ?? this.options,
    );
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['id'].toString(),
      burgerId: json['burgerId'].toString(),
      burgerName: json['burgerName'] as String,
      burgerPrice: (json['burgerPrice'] as num).toDouble(),
      burgerImageUrl: json['burgerImageUrl'] as String?,
      quantity: json['quantity'] as int,
      options: (json['options'] as List<dynamic>?)
              ?.map((e) => CartItemOption.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'burgerId': burgerId,
      'burgerName': burgerName,
      'burgerPrice': burgerPrice,
      'burgerImageUrl': burgerImageUrl,
      'quantity': quantity,
      'subtotal': subtotal,
      if (options.isNotEmpty) 'options': options.map((e) => e.toJson()).toList(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is CartItem && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
