import 'package:bookee/domain/models.dart';
abstract interface class LedgerStore {
  Future<void> open();
  Future<String?> preference(String key);
  Future<void> setPreference(String key,String value);
  Future<LedgerSnapshot> snapshot();
  Future<void> save(LedgerEntry entry);
  Future<void> remove(String id);
  Future<void> saveBudget(LedgerBudget budget);
  Future<void> removeBudget(String month,String category);
  Future<void> saveAnnualBudget(AnnualBudget budget);
  Future<void> removeAnnualBudget(int year,String category);
  Future<void> reorderCategories(String type,List<String> order);
  Future<void> replace(LedgerSnapshot snapshot);
}
