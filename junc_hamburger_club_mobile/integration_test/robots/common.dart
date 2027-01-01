import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Semantics(identifier: ...) を使う Finder。
/// Flutter SDK バージョンに `find.bySemanticsIdentifier` が無い環境でも動かすため、
/// WidgetPredicate で明示的に照合する。
Finder findBySemanticsIdentifier(String identifier) {
  return find.byWidgetPredicate(
    (widget) =>
        widget is Semantics && widget.properties.identifier == identifier,
    description: 'Semantics(identifier: $identifier)',
  );
}
