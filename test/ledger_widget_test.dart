import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/database_preview.dart';
import 'package:pocket_ledger/main.dart';
import 'package:pocket_ledger/domain/models.dart';

void main() {
  testWidgets('preview stats, period switches, manual entry', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420,900));
    final store=LedgerDatabase(seedTransactions:false);
    await store.open();
    await tester.pumpWidget(LedgerApp(store));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('annual-balance')), findsOneWidget);
    expect(find.text('月账单'), findsOneWidget);
    expect(find.text('月收入'), findsOneWidget);
    await tester.tap(find.text('年账单'));
    await tester.pumpAndSettle();
    expect(find.text('年支出'), findsWidgets);
    await tester.scrollUntilVisible(find.text('分类统计'),200,scrollable:find.byType(Scrollable).first);
    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    expect(find.text('今天'), findsOneWidget);
    expect(find.byKey(const ValueKey('amount-keypad')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('entry-date')));
    await tester.pumpAndSettle();
    final dateDialog=find.byType(DatePickerDialog);
    expect(dateDialog,findsOneWidget);
    final ok=MaterialLocalizations.of(tester.element(dateDialog)).okButtonLabel;
    await tester.tap(find.descendant(of:dateDialog,matching:find.text(ok)).last);
    await tester.pumpAndSettle();
    expect(find.text(dateKey(DateTime.now())), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('choose-category-餐饮')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('amount-keypad')), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget); // only the optional note, not the amount
    expect(tester.testTextInput.isVisible,false);
    for(final key in ['1','2','.','3','0']){
      await tester.tap(find.byKey(ValueKey('amount-key-$key')));
      await tester.pump();
    }
    expect(find.text('¥12.30'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('amount-key-done')));
    await tester.pumpAndSettle();
    final stored=await store.snapshot();
    expect(stored.entries.single.cents,1230);
    expect(stored.entries.single.type,'expense');
    await tester.tap(find.text('明细').last);
    await tester.pumpAndSettle();
    expect(find.text('-¥12.30'),findsOneWidget);
    await tester.enterText(find.byType(TextField).first,'不存在的账单');
    await tester.pumpAndSettle();
    expect(find.text('没有符合条件的账单'),findsOneWidget);
    await tester.tap(find.text('日历').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 笔'),findsWidgets);
    await tester.tap(find.text('预算').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('尚未设置总预算'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last,'100');
    await tester.tap(find.text('保存预算'));
    await tester.pumpAndSettle();
    expect((await store.snapshot()).budgets.single.cents,10000);
    expect(find.text('剩余 ¥87.70'),findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });
  testWidgets('custom category dialog closes cleanly and persists icon', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420,900));
    final store=LedgerDatabase(seedTransactions:false);
    await store.open();
    await tester.pumpWidget(LedgerApp(store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('记一笔'));await tester.pumpAndSettle();
    await tester.tap(find.text('自定义'));await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of:find.byType(AlertDialog),matching:find.byType(TextField)),'新分类');
    await tester.tap(find.text('保存').last);await tester.pumpAndSettle();
    expect(tester.takeException(),isNull);
    final data=await store.snapshot();
    expect(data.categories['expense'],contains('新分类'));
    expect(data.icon('expense','新分类'),'category');
    await tester.tap(find.text('设置'));await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-grid')),findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });
}
