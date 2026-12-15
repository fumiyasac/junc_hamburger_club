import '../models/burger.dart';
import '../models/category.dart';

abstract class BurgerRepository {
  Future<List<Burger>> getBurgers();
  Future<List<Burger>> getPopularBurgers();
  Future<List<Burger>> getBurgersByCategory(String categoryId);
  Future<List<Burger>> searchBurgers(String query);
  Future<Burger?> getBurgerById(String id);
  Future<List<BurgerCategory>> getCategories();
}
