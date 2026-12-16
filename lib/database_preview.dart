// Browser QA: deliberately in-memory. Reload resets demo data.
import 'models.dart';
import 'ledger_store.dart';

class LedgerDatabase implements LedgerStore {
  List<HistoricAmount> _history=[];
  final Map<String,LedgerEntry> _entries={};
  Map<String,List<String>> _cats={'expense':['餐饮','交通','购物','学习','娱乐','居家','健身','AI','其他'],'income':['工资','奖金','其他']};
  Future<void> open() async{
    final year=DateTime.now().year;
    _history=[
      HistoricAmount(year,'餐饮',32000),HistoricAmount(year,'交通',6800),HistoricAmount(year,'购物',15600),
      HistoricAmount(year,'学习',12000),HistoricAmount(year,'娱乐',9700),HistoricAmount(year,'居家',8400),
      HistoricAmount(year,'健身',11000),HistoricAmount(year,'AI',7000),
    ];
  }
  Future<LedgerSnapshot> snapshot() async {
    final list=_entries.values.toList()..sort((a,b)=>b.date.compareTo(a.date));
    return LedgerSnapshot(List.of(_history),list,_cats.map((k,v)=>MapEntry(k,List.of(v))));
  }
  Future<void> save(LedgerEntry e) async {
    _entries[e.id]=e;final c=_cats.putIfAbsent(e.type,()=>[]);if(!c.contains(e.category))c.add(e.category);
  }
  Future<void> remove(String id) async{_entries.remove(id);}
  Future<void> replace(LedgerSnapshot s) async {
    _history=List.of(s.history);_entries..clear()..addEntries(s.entries.map((e)=>MapEntry(e.id,e)));
    _cats=s.categories.map((k,v)=>MapEntry(k,List.of(v)));
  }
}
