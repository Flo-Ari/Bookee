import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/models.dart';
import 'package:pocket_ledger/workbook.dart';
void main(){
  test('金额转换避免浮点误差',(){
    expect(parseMoney('12.35'),1235);expect(parseMoney('0.01'),1);
    expect(parseMoney('1.2'),120);expect(parseMoney('1.234'),isNull);expect(parseMoney('0'),isNull);
  });
  final s=LedgerSnapshot([const HistoricAmount(2026,'旅行',10000)],
    [const LedgerEntry(id:'abc',type:'expense',category:'旅行',note:'测试',date:'2026-12-16',cents:1234)],
    {'expense':['旅行'],'income':['工资']});
  test('历史汇总只加入年度支出，不伪造月份',(){
    expect(totalsFor(s,LedgerPeriod('年',DateTime(2026)),'expense')['旅行'],11234);
    expect(totalsFor(s,LedgerPeriod('月',DateTime(2026,12)),'expense')['旅行'],1234);
    expect(totalsFor(s,LedgerPeriod('年',DateTime(2027)),'expense'),isEmpty);
  });
  test('Excel 导出导入往返',(){
    final restored=LedgerWorkbook.decode(LedgerWorkbook.encode(s));
    expect(restored.history.single.cents,10000);
    expect(restored.entries.single.note,'测试');
    expect(restored.entries.single.cents,1234);
    expect(restored.categories['income'],['工资']);
  });
  test('筛选、日历、预算和趋势只计算有日期的实际流水',(){
    final snap=LedgerSnapshot(s.history,[
      ...s.entries,
      const LedgerEntry(id:'2',type:'income',category:'工资',note:'年末工资',date:'2026-12-16',cents:500000),
      const LedgerEntry(id:'3',type:'expense',category:'餐饮',note:'午餐',date:'2026-11-30',cents:2500),
    ],s.categories,budgets:const [LedgerBudget('2026-12','',20000),LedgerBudget('2026-12','旅行',5000)]);
    expect(filterEntries(snap.entries,query:'测试').single.id,'abc');
    expect(filterEntries(snap.entries,type:'expense',month:'2026-12').single.id,'abc');
    final day=dailyCashFlow(snap.entries)['2026-12-16']!;
    expect(day.income,500000);expect(day.expense,1234);
    expect(day.balance,498766);
    expect(budgetSpent(snap,snap.budgets.first),1234);
    expect(budgetSpent(snap,snap.budgets.last),1234);
    final trend=trendFor(snap,LedgerPeriod('年',DateTime(2026)),'expense');
    expect(trend.last.value,1234);expect(trend[10].value,2500);
    expect(recentNotes(snap.entries,'expense','旅行'),['测试']);
    final rt=LedgerWorkbook.decode(LedgerWorkbook.encode(snap));
    expect(rt.budgets.length,2);expect(rt.budgets.last.cents,5000);
  });
  test('v1 Excel 仍可读取，v2 缺少预算表时拒绝',(){
    final b=Excel.decodeBytes(LedgerWorkbook.encode(s));
    b.delete('Budgets');
    expect(()=>LedgerWorkbook.decode(Uint8List.fromList(b.encode()!)),throwsFormatException);
    b['Meta'].cell(CellIndex.indexByString('B2')).value=IntCellValue(1);
    final restored=LedgerWorkbook.decode(Uint8List.fromList(b.encode()!));
    expect(restored.entries.single.id,'abc');expect(restored.budgets,isEmpty);
  });
}
