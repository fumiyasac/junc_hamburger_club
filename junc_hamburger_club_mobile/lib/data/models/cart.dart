import 'cart_item.dart';

/// カートエンベロープ。API (/cart) のレスポンス形状に揃える:
///   { items: [...], subtotal, tax, total }
///
/// subtotal / tax / total は **サーバー計算値**。Flutter 側ではこれを
/// そのまま表示し、再計算しない。クライアント側の加減算 (items の合計)
/// は丸めや税率変更、クーポン適用などで乖離する可能性があるため。
///
/// Mock 側は items から subtotal/tax/total を同じルール (税率 10%) で合成する。
class Cart {
  final List<CartItem> items;
  final double subtotal;
  final double tax;
  final double total;

  const Cart({
    this.items = const [],
    this.subtotal = 0,
    this.tax = 0,
    this.total = 0,
  });

  bool get isEmpty => items.isEmpty;

  int get itemCount => items.fold(0, (sum, i) => sum + i.quantity);

  Cart copyWith({
    List<CartItem>? items,
    double? subtotal,
    double? tax,
    double? total,
  }) {
    return Cart(
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      tax: tax ?? this.tax,
      total: total ?? this.total,
    );
  }

  factory Cart.fromJson(Map<String, dynamic> json) {
    return Cart(
      items: (json['items'] as List<dynamic>?)
              ?.map((e) => CartItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
      tax: (json['tax'] as num?)?.toDouble() ?? 0,
      total: (json['total'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'items': items.map((e) => e.toJson()).toList(),
        'subtotal': subtotal,
        'tax': tax,
        'total': total,
      };
}
