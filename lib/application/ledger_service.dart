import '../domain/category_rules.dart';
import '../domain/asset_totals.dart';
import '../domain/ledger_store.dart';
import '../domain/models.dart';

/// Coordinates domain operations with the repository's atomic snapshot replacement.
class LedgerService {
  final LedgerStore store;
  const LedgerService(this.store);
  Future<AssetTotals> loadAssetTotals()async=>AssetTotals.decode(await store.preference(AssetTotals.preferenceKey));
  Future<void> saveAssetTotals(AssetTotals totals)=>store.setPreference(AssetTotals.preferenceKey,totals.encode());

  Future<LedgerSnapshot> reorderCategory(String type,String source,String target) async{
    final order=CategoryRules.reorder(await store.snapshot(),type,source,target);
    await store.reorderCategories(type,order);
    return store.snapshot();
  }
  Future<LedgerSnapshot> editCategory(String type,String? old,String name,String icon) async {
    final next=CategoryRules.edit(await store.snapshot(),type,old,name,icon);
    await store.replace(next);
    return next;
  }
  Future<LedgerSnapshot> removeCategory(String type,String name,{String? target}) async {
    final next=CategoryRules.remove(await store.snapshot(),type,name,target:target);
    await store.replace(next);
    return next;
  }
}
