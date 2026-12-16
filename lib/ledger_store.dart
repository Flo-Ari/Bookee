import 'models.dart';
abstract interface class LedgerStore {
  Future<void> open();
  Future<LedgerSnapshot> snapshot();
  Future<void> save(LedgerEntry entry);
  Future<void> remove(String id);
  Future<void> replace(LedgerSnapshot snapshot);
}
