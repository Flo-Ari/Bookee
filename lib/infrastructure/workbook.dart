import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:bookee/domain/models.dart';
import 'package:bookee/domain/asset_totals.dart';

class LedgerWorkbook {
  static const headers = {
    'Meta':['key','value'],
    'History':['year','category','amount_yuan'],
    'Transactions':['id','type','category','amount_yuan','date','note'],
    'Categories':['type','category'],
    'Budgets':['month','category','amount_yuan'],
    'CategoryIcons':['type','category','icon'],
    'Assets':['assets_yuan','liabilities_yuan'],
    'AnnualBudgets':['year','category','amount_yuan'],
  };
  static Uint8List encode(LedgerSnapshot snapshot) {
    final book=Excel.createExcel();
    for(final e in headers.entries) {
      book[e.key].appendRow(e.value.map((v)=>TextCellValue(v)).toList());
    }
    book['Meta'].appendRow([TextCellValue('format_version'),IntCellValue(5)]);
    for(final h in snapshot.history) {
      book['History'].appendRow([IntCellValue(h.year),TextCellValue(h.category),DoubleCellValue(h.cents / 100)]);
    }
    for(final e in snapshot.entries) {
      book['Transactions'].appendRow([TextCellValue(e.id),TextCellValue(e.type),TextCellValue(e.category),DoubleCellValue(e.cents / 100),TextCellValue(e.date),TextCellValue(e.note)]);
    }
    for(final kv in snapshot.categories.entries) {
      for(final c in kv.value) { book['Categories'].appendRow([TextCellValue(kv.key),TextCellValue(c)]); }
    }
    for(final b in snapshot.budgets){
      book['Budgets'].appendRow([TextCellValue(b.month),TextCellValue(b.category),DoubleCellValue(b.cents/100)]);
    }
    for(final b in snapshot.annualBudgets??<AnnualBudget>[]){
      if(!b.valid)throw ArgumentError('Invalid annual budget');
      book['AnnualBudgets'].appendRow([IntCellValue(b.year),TextCellValue(b.category),DoubleCellValue(b.cents/100)]);
    }
    for(final t in snapshot.categoryIcons.entries){for(final e in t.value.entries){book['CategoryIcons'].appendRow([TextCellValue(t.key),TextCellValue(e.key),TextCellValue(e.value)]);}}
    final assets=snapshot.assetTotals??AssetTotals.zero;
    assets.encode(); // validate before exporting
    book['Assets'].appendRow([DoubleCellValue(assets.assetCents/100),DoubleCellValue(assets.liabilityCents/100)]);
    book.setDefaultSheet('History');
    book.delete('Sheet1');
    return Uint8List.fromList(book.encode()!);
  }

  static LedgerSnapshot decode(Uint8List bytes) {
    if(bytes.length>20*1024*1024) throw const FormatException('文件超过20 MB');
    final book=Excel.decodeBytes(bytes);
    final rows=<String,List<List<String>>>{};
    for(final e in headers.entries) {
      final sheet=book.tables[e.key];
      if(sheet==null&&['Budgets','CategoryIcons','Assets','AnnualBudgets'].contains(e.key)) continue; // version 1 files did not contain budgets
      if(sheet==null) throw FormatException('缺少工作表 ${e.key}');
      final data=sheet.rows.map((row)=>row.map((c)=>c?.value?.toString()??'').toList()).toList();
      if(data.isEmpty || data.first.length<e.value.length) throw FormatException('工作表 ${e.key} 表头无效');
      for(var i=0;i<e.value.length;i++) {
        if(data.first[i]!=e.value[i]) throw FormatException('工作表 ${e.key} 表头不匹配');
      }
      rows[e.key]=data.skip(1).where((r)=>r.any((v)=>v.trim().isNotEmpty)).map((r)=>List.generate(e.value.length,(i)=>i<r.length?r[i]:'')).toList();
    }
    final versions=rows['Meta']!.where((r)=>r[0]=='format_version').map((r)=>r[1]).toList();
    if(versions.length!=1||!['1','2','3','4','5'].contains(versions.single)) throw const FormatException('不支持的备份版本');
    if(versions.single!='1'&&!rows.containsKey('Budgets')) throw const FormatException('缺少 Budgets 工作表');
    int positive(String value) {
      final v=parseMoney(value);
      if(v==null||v>999999999999) throw const FormatException('金额必须为正数（单位：元，最多两位小数）');
      return v;
    }
    String requiredText(String value) {
      if(value.trim().isEmpty) throw const FormatException('必填字段为空');
      return value.trim();
    }
    String type(String value) {
      if(value!='expense'&&value!='income') throw const FormatException('收支类型无效');
      return value;
    }
    final h=<HistoricAmount>[];
    final hKeys=<String>{};
    final transactions=<LedgerEntry>[];
    final ids=<String>{};
    final cats=<String,List<String>>{'expense':[],'income':[]};
    for(final r in rows['History']!) {
      final year=int.tryParse(r[0]);
      if(year==null||year<1900||year>2200) throw const FormatException('年份无效');
      final cat=requiredText(r[1]);
      if(!hKeys.add('$year|$cat')) throw const FormatException('历史汇总分类重复');
      h.add(HistoricAmount(year,cat,positive(r[2])));
    }
    for(final r in rows['Transactions']!) {
      final id=requiredText(r[0]);
      if(!ids.add(id)) throw const FormatException('账单编号重复');
      final date=DateTime.tryParse(r[4]);
      if(date==null||dateKey(date)!=r[4]) throw const FormatException('账单日期格式应为 YYYY-MM-DD');
      transactions.add(LedgerEntry(id:id,type:type(r[1]),category:requiredText(r[2]),cents:positive(r[3]),date:r[4],note:r[5]));
    }
    for(final r in rows['Categories']!) {
      final list=cats[type(r[0])]!;
      final name=requiredText(r[1]);
      if(!list.contains(name)) list.add(name);
    }
    final budgets=<LedgerBudget>[];
    final budgetKeys=<String>{};
    for(final r in rows['Budgets']??<List<String>>[]){
      if(!validMonth(r[0]))throw const FormatException('预算月份格式应为 YYYY-MM');
      final category=r[1].trim();
      if(!budgetKeys.add('${r[0]}|$category'))throw const FormatException('预算重复');
      budgets.add(LedgerBudget(r[0],category,positive(r[2])));
    }
    List<AnnualBudget>? annual;
    if(versions.single=='5'){
      final records=rows['AnnualBudgets'];
      if(records==null)throw const FormatException('缺少 AnnualBudgets 工作表');
      annual=[];
      final keys=<(int,String)>{};
      for(final r in records){
        final year=int.tryParse(r[0]),category=r[1].trim();
        if(year==null||year<1900||year>2200)throw const FormatException('年预算年份无效');
        if(!keys.add((year,category)))throw const FormatException('年预算重复');
        annual.add(AnnualBudget(year,category,positive(r[2])));
        if(category.isNotEmpty&&!cats['expense']!.contains(category))cats['expense']!.add(category);
      }
    }
    for(final e in transactions){if(!cats[e.type]!.contains(e.category))cats[e.type]!.add(e.category);}
    for(final item in h){if(!cats['expense']!.contains(item.category))cats['expense']!.add(item.category);}
    for(final b in budgets){if(b.category.isNotEmpty&&!cats['expense']!.contains(b.category))cats['expense']!.add(b.category);}
    for(final list in cats.values){if(list.isEmpty)list.add('其他');}
    final icons=<String,Map<String,String>>{};
    if(['3','4','5'].contains(versions.single)&&!rows.containsKey('CategoryIcons'))throw const FormatException('缺少 CategoryIcons 工作表');
    for(final r in rows['CategoryIcons']??<List<String>>[]){
      final t=type(r[0]),name=requiredText(r[1]);
      if(!cats[t]!.contains(name))throw const FormatException('图标对应分类不存在');
      icons.putIfAbsent(t,()=>{})[name]=requiredText(r[2]);
    }
    AssetTotals? assets;
    if(['4','5'].contains(versions.single)){
      final records=rows['Assets'];
      if(records==null||records.length!=1)throw const FormatException('Assets 工作表必须包含一行资产及负债');
      final a=AssetTotals.parseAmount(records.single[0]),d=AssetTotals.parseAmount(records.single[1]);
      if(a==null||d==null)throw const FormatException('资产及负债必须为非负金额（元，最多两位小数）');
      assets=AssetTotals(a,d);
    }
    return LedgerSnapshot(h,transactions,cats,budgets:budgets,annualBudgets:annual,categoryIcons:icons,assetTotals:assets);
  }
}
