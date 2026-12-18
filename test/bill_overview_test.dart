import 'package:flutter_test/flutter_test.dart';
import 'package:bookee/domain/models.dart';

void main(){
  test('annual and monthly bills preserve unknown dates and exact cents',(){
    const snapshot=LedgerSnapshot(
      [HistoricAmount(2026,'餐饮',1000),HistoricAmount(2025,'交通',200)],
      [
        LedgerEntry(id:'1',type:'income',category:'工资',note:'',date:'2026-12-01',cents:3000),
        LedgerEntry(id:'2',type:'expense',category:'餐饮',note:'',date:'2026-12-15',cents:400),
        LedgerEntry(id:'3',type:'expense',category:'交通',note:'',date:'2026-11-20',cents:200),
      ],
      {'expense':['餐饮','交通'],'income':['工资']});
    final rows=monthBills(snapshot,2026);
    expect(rows.length,2);
    expect(rows.first.label,'12月');
    expect(rows.first.flow.income,3000);
    expect(rows.first.flow.expense,400);
    expect(rows.first.flow.balance,2600);
    expect(rows[1].flow.expense,200);
    final annual=cashFlowForPeriod(snapshot,LedgerPeriod('年',DateTime(2026)));
    expect(annual.expense,1600);
    expect(annual.balance,1400);
    expect(undatedExpenseForYear(snapshot,2026),1000);
    final years=yearBills(snapshot);
    expect(years.map((r)=>r.label),['2026年','2025年']);
    expect(years.last.flow.expense,200);
    expect(yearBills(snapshot,from:2025,to:2025).single.label,'2025年');
    expect(monthBills(snapshot,2025),isEmpty);
    expect(cashFlowForPeriod(snapshot,LedgerPeriod('日',DateTime(2026,12,15))).expense,400);
    expect(yearBills(const LedgerSnapshot([],[],{})),isEmpty);
  });
  test('only the current and preceding weeks receive relative labels',(){
    final today=DateTime(2026,12,18);
    final week=LedgerPeriod('周',today);
    expect(week.labelAt(today),'本周');
    expect(week.shift(-1).labelAt(today),'上周');
    expect(week.shift(-2).labelAt(today),'11月30日 – 12月6日');
    expect(week.shift(1).labelAt(today),'12月21日 – 12月27日');
  });
}

