import 'package:shared_preferences/shared_preferences.dart';

/// 検索履歴の軽量ストア。
///
/// - SharedPreferences に `List<String>` で保存 (最大 [maxItems] 件)
/// - 重複追加は既存を取り除いて最新に昇順移動 (= 最近使ったものが先頭)
/// - UI 側では購読不要な頻度でしか変わらないので、使うたびに `all()` を
///   await で読み直す単純実装 (Repository 的な Provider 経由で DI する)
///
/// セッションを跨いだ user ごとのスコープ分けは行わない (ログアウト時に
/// 明示的に `clear()` を呼ぶ想定)。
class SearchHistoryService {
  static const _key = 'junc.searchHistory';
  static const int maxItems = 10;

  SharedPreferences? _prefsOverrideForTest;

  SearchHistoryService();

  /// テスト用: 既に初期化された SharedPreferences を差し込む。
  SearchHistoryService.forTest(SharedPreferences prefs)
      : _prefsOverrideForTest = prefs;

  Future<SharedPreferences> _prefs() async =>
      _prefsOverrideForTest ?? await SharedPreferences.getInstance();

  Future<List<String>> all() async {
    final prefs = await _prefs();
    return prefs.getStringList(_key) ?? const [];
  }

  /// `query` を先頭に追加する。空白のみは無視する。
  /// 既に存在する場合は一旦除去してから先頭に追加 (= 最新に昇順移動)。
  /// 最大 [maxItems] 件を超えたら末尾から切り捨て。
  Future<List<String>> add(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return all();
    final prefs = await _prefs();
    final current = <String>[...(prefs.getStringList(_key) ?? const <String>[])];
    current.removeWhere((s) => s == trimmed);
    current.insert(0, trimmed);
    if (current.length > maxItems) {
      current.removeRange(maxItems, current.length);
    }
    await prefs.setStringList(_key, current);
    return current;
  }

  Future<List<String>> remove(String query) async {
    final prefs = await _prefs();
    final current = <String>[...(prefs.getStringList(_key) ?? const <String>[])];
    current.removeWhere((s) => s == query);
    await prefs.setStringList(_key, current);
    return current;
  }

  Future<void> clear() async {
    final prefs = await _prefs();
    await prefs.remove(_key);
  }
}
