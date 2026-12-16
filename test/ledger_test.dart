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
}
