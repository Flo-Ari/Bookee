import 'package:pocket_ledger/domain/models.dart';
abstract interface class LedgerStore {
  Future<void> open();
  Future<String?> preference(String key);
  Future<void> setPreference(String key,String value);
  Future<LedgerSnapshot> snapshot();
  Future<void> save(LedgerEntry entry);
  Future<void> remove(String id);
  Future<void> saveBudget(LedgerBudget budget);
  Future<void> removeBudget(String month,String category);
  Future<void> replace(LedgerSnapshot snapshot);
}
