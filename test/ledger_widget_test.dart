import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/database_preview.dart';
import 'package:pocket_ledger/main.dart';

void main() {
  testWidgets('preview stats, period switches, manual entry', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420,900));
    final store=LedgerDatabase();
    await store.open();
    await tester.pumpWidget(LedgerApp(store));
    await tester.pumpAndSettle();
    expect(find.text('分类统计'), findsOneWidget);
    expect(find.text('餐饮'), findsWidgets);
    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '12.30');
    await tester.ensureVisible(find.text('保存到账本'));
    await tester.tap(find.text('保存到账本'));
    await tester.pumpAndSettle();
    final stored=await store.snapshot();
    expect(stored.entries.single.cents,1230);
    expect(stored.entries.single.type,'expense');
    await tester.tap(find.text('明细').last);
    await tester.pumpAndSettle();
    expect(find.text('-¥12.30'),findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });
}
