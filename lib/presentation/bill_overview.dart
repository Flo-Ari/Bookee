part of 'ledger_app.dart';

class BillBalanceCard extends StatelessWidget {
  final int year,undated;
  final CashFlow flow;
  const BillBalanceCard({super.key,required this.year,required this.flow,required this.undated});

  @override Widget build(BuildContext context) {
    final scheme=Theme.of(context).colorScheme;
    Widget amount(String label,int value)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(label,style:TextStyle(color:scheme.onPrimaryContainer,fontSize:13)),
      const SizedBox(height:4),
      FittedBox(alignment:Alignment.centerLeft,fit:BoxFit.scaleDown,
        child:Text('¥${money(value)}',style:TextStyle(color:scheme.onPrimaryContainer,fontWeight:FontWeight.w700,fontSize:18))),
    ]);
    return Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(
      color:scheme.primaryContainer,borderRadius:BorderRadius.circular(20)),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('$year 年结余',style:TextStyle(color:scheme.onPrimaryContainer,fontSize:14)),
        const SizedBox(height:5),
        FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,child:Text('¥${money(flow.balance)}',
          key:const ValueKey('annual-balance'),style:TextStyle(fontSize:32,fontWeight:FontWeight.w800,color:scheme.onPrimaryContainer))),
        const SizedBox(height:16),
        Row(children:[
          Expanded(child:amount('年收入',flow.income)),
          Container(width:1,height:36,color:scheme.onPrimaryContainer.withValues(alpha:.15)),
          const SizedBox(width:16),
          Expanded(child:amount('年支出',flow.expense)),
        ]),
        if(undated>0)...[
          const SizedBox(height:12),
          Text('含未分月的历史支出 ¥${money(undated)}',style:TextStyle(fontSize:12,color:scheme.onPrimaryContainer)),
        ],
      ]));
  }
}

class BillTable extends StatelessWidget {
  final List<BillRow> rows;
  final bool annual;
  final ValueChanged<LedgerPeriod> onSelect;
  const BillTable({super.key,required this.rows,required this.annual,required this.onSelect});
  @override Widget build(BuildContext context){
    final scheme=Theme.of(context).colorScheme;
    Widget cell(String value,{bool heading=false,bool first=false,bool negative=false})=>Expanded(
      flex:first?2:3,child:Align(alignment:first?Alignment.centerLeft:Alignment.centerRight,
        child:FittedBox(fit:BoxFit.scaleDown,alignment:first?Alignment.centerLeft:Alignment.centerRight,
          child:Text(value,style:TextStyle(fontSize:heading?12:14,
            fontWeight:heading?FontWeight.w400:FontWeight.w600,
            color:heading?scheme.onSurfaceVariant:negative?scheme.error:scheme.onSurface)))));
    final scope=annual?'年':'月';
    return Material(color:scheme.surfaceContainerLow,borderRadius:BorderRadius.circular(16),clipBehavior:Clip.antiAlias,
      child:Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(12,14,12,10),child:Row(children:[
          cell(annual?'年份':'月份',heading:true,first:true),
          cell('${scope}收入',heading:true),cell('${scope}支出',heading:true),cell('${scope}结余',heading:true),
          const SizedBox(width:20),
        ])),
        for(final row in rows)...[
          Divider(height:1,thickness:1,color:scheme.outlineVariant.withValues(alpha:.4)),
          InkWell(key:ValueKey('bill-${row.period.kind}-${dateKey(row.period.start)}'),
            onTap:()=>onSelect(row.period),child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:13),
              child:Row(children:[
                cell(row.label,first:true),cell(money(row.flow.income)),
                cell(money(row.flow.expense)),cell(money(row.flow.balance),negative:row.flow.balance<0),
                Icon(Icons.chevron_right,size:20,color:scheme.onSurfaceVariant),
              ]))),
        ],
      ]));
  }
}
