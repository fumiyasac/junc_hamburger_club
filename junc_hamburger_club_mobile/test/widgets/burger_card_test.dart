// Widget テストのお手本。
// BurgerCard を 4 状態 (image あり / image なし / isAvailable=false / onTap タップ) で
// レンダリングして、必要な要素が出ることを検証する。
//
// 実際のスクリーン (HomeScreen 等) はネットワークや GoRouter / ProviderContainer の
// セットアップが重いため、画面全体のテストは別途 (本 PR のスコープ外、次タスクで追加)。
// ここでは単体 Widget のレンダリング責務を単純にテストする。

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/burger.dart';
import 'package:junc_hamburger_club/presentation/widgets/burger_card.dart';

void main() {
  const burger = Burger(
    id: '1',
    categoryId: '1',
    name: 'テストバーガー',
    description: '説明',
    price: 680,
    rating: 4.5,
    reviewCount: 234,
    isPopular: true,
  );

  Future<void> pumpCard(
    WidgetTester tester, {
    required Burger burger,
    VoidCallback? onTap,
    VoidCallback? onAddToCart,
    bool showRating = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          // BurgerCard は image + 情報縦積みで高さを取るので SizedBox で十分な領域を与える
          body: Center(
            child: SizedBox(
              width: 300,
              height: 500,
              child: BurgerCard(
                burger: burger,
                onTap: onTap,
                onAddToCart: onAddToCart,
                showRating: showRating,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('成功状態: バーガー名・価格・人気バッジが表示される', (tester) async {
    await pumpCard(tester, burger: burger);
    expect(find.text('テストバーガー'), findsOneWidget);
    expect(find.textContaining('680'), findsOneWidget);
    // 人気バッジ (isPopular=true のときだけ出る "人気" ラベル) を確実に
    // assert する。Maestro `popular_badge.yaml` 代替。
    expect(find.text('人気'), findsOneWidget);
  });

  testWidgets('isPopular=false のときは人気バッジが出ない', (tester) async {
    const notPopular = Burger(
      id: '3',
      categoryId: '1',
      name: 'ふつうのバーガー',
      description: '',
      price: 500,
      isPopular: false,
    );
    await pumpCard(tester, burger: notPopular);
    expect(find.text('人気'), findsNothing);
  });

  testWidgets('空状態: 名前が空文字でもクラッシュしない (lint 的な回帰防止)', (tester) async {
    const empty = Burger(
      id: '0',
      categoryId: '0',
      name: '',
      description: '',
      price: 0,
    );
    await pumpCard(tester, burger: empty);
    // 名前が空でも Text widget 自体は存在する。クラッシュしない事を確認。
    expect(tester.takeException(), isNull);
  });

  testWidgets('販売停止 (isAvailable=false) でも描画は落ちない', (tester) async {
    const unavailable = Burger(
      id: '2',
      categoryId: '1',
      name: '売切れバーガー',
      description: '',
      price: 500,
      isAvailable: false,
    );
    await pumpCard(tester, burger: unavailable);
    expect(find.text('売切れバーガー'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('タップ: onTap が呼ばれる', (tester) async {
    var tapped = false;
    await pumpCard(tester, burger: burger, onTap: () => tapped = true);
    await tester.tap(find.text('テストバーガー'));
    expect(tapped, isTrue);
  });
}
