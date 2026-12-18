import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/domain/amount_draft.dart';

AmountDraft enter(List<String> keys)=>keys.fold(const AmountDraft(),(d,k)=>d.press(k));

void main(){
  test('decimal keypad validates and computes integer cents',(){
    expect(enter(['.','1','0','9']).validCents,10);
    expect(enter(['1','2','.','3','0','+','2','.','0','5','-','0','.','3']).validCents,1405);
    expect(enter(['0','0','4','.','.','8']).expression,'4.8');
    expect(enter(['1','2','backspace']).validCents,100);
    expect(enter(['1','clear']).validCents,isNull);
  });
  test('reject unfinished, zero, negative and oversized totals',(){
    expect(enter(['1','+']).validCents,isNull);
    expect(enter(['1','-','2']).validCents,isNull);
    expect(enter(['0']).validCents,isNull);
    expect(const AmountDraft('9999999999.99+1').validCents,isNull);
    expect(enter(['2','+','-','1']).validCents,100);
  });
}
