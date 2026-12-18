import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bookee/models.dart';
import 'package:bookee/workbook.dart';
import 'package:bookee/database_preview.dart';

void main(){
  test('annual limits are independent, include annual history and survive old backups',()async{
    final store=LedgerDatabase(seedTransactions:false);
    await store.open();
    await store.saveBudget(const LedgerBudget('2026-01','餐饮',10000));
    await store.saveAnnualBudget(const AnnualBudget(2026,'餐饮',120000));
    final snap=await store.snapshot();
    final bytes=LedgerWorkbook.encode(snap);
    final restored=LedgerWorkbook.decode(bytes);
    expect(restored.annualBudgets!.single.cents,120000);
    expect(restored.budgets.single.cents,10000);
    final old=Excel.decodeBytes(bytes);
    old.delete('AnnualBudgets');
    expect(()=>LedgerWorkbook.decode(Uint8List.fromList(old.encode()!)),throwsFormatException);
    old['Meta'].cell(CellIndex.indexByString('B2')).value=IntCellValue(4);
    final legacy=LedgerWorkbook.decode(Uint8List.fromList(old.encode()!));
    expect(legacy.annualBudgets,isNull);
    await store.replace(legacy);
    expect((await store.snapshot()).annualBudgets!.single.cents,120000);
    await store.removeAnnualBudget(2026,'餐饮');
    expect((await store.snapshot()).budgets.single.cents,10000);
    await store.replace(restored);
    expect((await store.snapshot()).annualBudgets!.single.cents,120000);
  });
}
