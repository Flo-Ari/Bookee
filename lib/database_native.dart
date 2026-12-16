import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'models.dart';
import 'ledger_store.dart';

const expenseCategories=['旅行','餐饮','娱乐','交通','购物','健身','医疗','对象','零食','AI','居家','服饰','日用','基金','礼','数码','厨房','生理','社交','服务','学习','宠物','发型','住房','摄影','学业','美容','快递','工作','亲友','税','利息','其他'];
const incomeCategories=['工资','奖金','兼职','退款','其他'];

class LedgerDatabase implements LedgerStore {
  late final Database db;
  Future<void> open() async {
    db=await openDatabase(p.join(await getDatabasesPath(),'pocket_ledger.db'),version:1,onCreate:(d,_) async {
      await d.execute("CREATE TABLE entries(id TEXT PRIMARY KEY,type TEXT NOT NULL CHECK(type IN ('expense','income')),category TEXT NOT NULL,cents INTEGER NOT NULL CHECK(cents>0),date TEXT NOT NULL,note TEXT NOT NULL)");
      await d.execute('CREATE INDEX entries_date ON entries(date DESC)');
      await d.execute('CREATE TABLE history(year INTEGER NOT NULL,category TEXT NOT NULL,cents INTEGER NOT NULL CHECK(cents>0),PRIMARY KEY(year,category))');
      await d.execute("CREATE TABLE categories(type TEXT NOT NULL CHECK(type IN ('expense','income')),name TEXT NOT NULL,PRIMARY KEY(type,name))");
      final b=d.batch();
      for(final c in expenseCategories){b.insert('categories',{'type':'expense','name':c});}
      for(final c in incomeCategories){b.insert('categories',{'type':'income','name':c});}
      await b.commit(noResult:true);
    });
  }
  Future<LedgerSnapshot> snapshot()=>db.transaction((txn) async {
    final h=(await txn.query('history',orderBy:'year DESC,cents DESC')).map(HistoricAmount.fromMap).toList();
    final e=(await txn.query('entries',orderBy:'date DESC,id DESC')).map(LedgerEntry.fromMap).toList();
    final cats=<String,List<String>>{'expense':[],'income':[]};
    for(final c in await txn.query('categories',orderBy:'rowid')){
      cats[c['type']]!.add(c['name'] as String);
    }
    return LedgerSnapshot(h,e,cats);
  });
  Future<void> save(LedgerEntry e)=>db.transaction((txn) async{
    await txn.insert('categories',{'type':e.type,'name':e.category},conflictAlgorithm:ConflictAlgorithm.ignore);
    await txn.insert('entries',e.toMap(),conflictAlgorithm:ConflictAlgorithm.replace);
  });
  Future<void> remove(String id) async{await db.delete('entries',where:'id=?',whereArgs:[id]);}
  Future<void> replace(LedgerSnapshot s)=>db.transaction((txn) async{
    await txn.delete('entries');await txn.delete('history');await txn.delete('categories');
    for(final h in s.history){await txn.insert('history',h.toMap());}
    for(final e in s.entries){await txn.insert('entries',e.toMap());}
    final cats=<String,Set<String>>{'expense':{...?s.categories['expense']},'income':{...?s.categories['income']}};
    for(final e in s.entries){cats[e.type]!.add(e.category);}
    for(final h in s.history){cats['expense']!.add(h.category);}
    for(final c in cats.entries){for(final name in c.value){await txn.insert('categories',{'type':c.key,'name':name});}}
  });
}
