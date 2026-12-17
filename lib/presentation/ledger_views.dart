part of 'ledger_app.dart';

class FlowSummary extends StatelessWidget {
  final CashFlow flow;
  const FlowSummary(this.flow,{super.key});
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Theme.of(context).colorScheme.surfaceContainerLow,child:Padding(
    padding:const EdgeInsets.all(14),child:Row(children:[
      for(final item in [('收入',flow.income,Theme.of(context).colorScheme.primary),('支出',flow.expense,Theme.of(context).colorScheme.onSurface),('结余',flow.balance,flow.balance<0?Theme.of(context).colorScheme.error:Theme.of(context).colorScheme.onSurface)])
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(item.$1,style:const TextStyle(fontSize:12)),
          const SizedBox(height:5),
          FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,child:Text('¥${money(item.$2)}',
            style:TextStyle(fontWeight:FontWeight.w700,fontSize:17,color:item.$3))),
        ])),
    ])));
}

class EntryTile extends StatelessWidget {
  final LedgerEntry entry;
  final String? icon;
  final VoidCallback onEdit,onDelete;
  const EntryTile(this.entry,{super.key,this.icon,required this.onEdit,required this.onDelete});
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Theme.of(context).colorScheme.surfaceContainerLow,child:ListTile(
    leading:CircleAvatar(backgroundColor:Theme.of(context).colorScheme.primaryContainer,child:Icon(iconFor(entry.category,icon))),
    title:Text(entry.category),subtitle:Text(entry.note.isEmpty?entry.date:entry.note,maxLines:2,overflow:TextOverflow.ellipsis),
    trailing:Row(mainAxisSize:MainAxisSize.min,children:[
      Text('${entry.type=='expense'?'-':'+'}¥${money(entry.cents)}',style:TextStyle(fontWeight:FontWeight.w600,color:entry.type=='expense'?Theme.of(context).colorScheme.onSurface:Theme.of(context).colorScheme.primary)),
      PopupMenuButton<String>(position:PopupMenuPosition.under,offset:const Offset(0,6),constraints:const BoxConstraints(minWidth:112,maxWidth:144),onSelected:(v){if(v=='edit'){onEdit();}else{onDelete();}},itemBuilder:(c)=>const [
        PopupMenuItem(value:'edit',child:Center(child:Text('编辑'))),PopupMenuItem(value:'delete',child:Center(child:Text('删除')))]),
    ]),onTap:onEdit));
}

class MonthNavigator extends StatelessWidget {
  final DateTime month;
  final ValueChanged<DateTime> onChange;
  const MonthNavigator(this.month,this.onChange,{super.key});
  @override Widget build(BuildContext context)=>Row(children:[
    IconButton(tooltip:'上一月',onPressed:month.year==1900&&month.month==1?null:()=>onChange(DateTime(month.year,month.month-1)),icon:const Icon(Icons.chevron_left)),
    Expanded(child:Text('${month.year} 年 ${month.month} 月',textAlign:TextAlign.center,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w700))),
    IconButton(tooltip:'下一月',onPressed:month.year==2200&&month.month==12?null:()=>onChange(DateTime(month.year,month.month+1)),icon:const Icon(Icons.chevron_right)),
    IconButton(tooltip:'回到本月',onPressed:()=>onChange(DateTime.now()),icon:const Icon(Icons.today_outlined)),
  ]);
}

class RecordsPane extends StatefulWidget {
  final LedgerSnapshot data;
  final String initialType,initialCategory;
  final LedgerPeriod? initialPeriod;
  final ValueChanged<LedgerEntry> onEdit,onDelete;
  const RecordsPane(this.data,{super.key,this.initialType='',this.initialCategory='',this.initialPeriod,required this.onEdit,required this.onDelete});
  @override State<RecordsPane> createState()=>_RecordsPaneState();
}
class _RecordsPaneState extends State<RecordsPane>{
  final search=TextEditingController();
  late String type,category;
  LedgerPeriod? period;
  @override void initState(){super.initState();type=widget.initialType;category=widget.initialCategory;period=widget.initialPeriod;}
  @override void dispose(){search.dispose();super.dispose();}
  void reset(){setState((){search.clear();type='';category='';period=null;});}
  @override Widget build(BuildContext context){
    final s=widget.data;
    final categories=<String>{if(type.isEmpty)...(s.categories['expense']??[]),if(type.isEmpty)...(s.categories['income']??[]),
      if(type.isNotEmpty)...(s.categories[type]??[]),if(category.isNotEmpty)category};
    final entries=filterEntries(s.entries,query:search.text,type:type,category:category,period:period);
    final groups=<String,List<LedgerEntry>>{};
    for(final e in entries){groups.putIfAbsent(e.date,()=>[]).add(e);}
    return ListView(padding:const EdgeInsets.fromLTRB(18,8,18,100),children:[
      TextField(controller:search,onChanged:(_)=>setState((){}),decoration:InputDecoration(hintText:'搜索备注、分类、日期或金额',
        prefixIcon:const Icon(Icons.search),suffixIcon:search.text.isEmpty?null:IconButton(tooltip:'清空搜索',onPressed:()=>setState(search.clear),icon:const Icon(Icons.close)))),
      const SizedBox(height:10),
      SegmentedButton<String>(segments:const [ButtonSegment(value:'',label:Text('全部')),ButtonSegment(value:'expense',label:Text('支出')),ButtonSegment(value:'income',label:Text('收入'))],
        selected:{type},showSelectedIcon:false,onSelectionChanged:(v)=>setState((){type=v.first;category='';})),
      const SizedBox(height:10),
      Row(children:[
        Expanded(child:CompactChoice<String>(value:category,values:['',...categories],label:(v)=>v.isEmpty?'全部分类':v,
          icon:(v)=>v.isEmpty?Icons.category_outlined:iconFor(v,s.icon(type.isEmpty?'expense':type,v)),
          onChange:(v)=>setState(()=>category=v))),
        const SizedBox(width:10),
        Expanded(child:CompactChoice<String>(value:period?.kind??'',values:const ['','周','月','年'],
          label:(v)=>v.isEmpty?'全部日期':'按$v',onChange:(v)=>setState(()=>period=v.isEmpty?null:LedgerPeriod(v,period?.anchor??DateTime.now())))),
      ]),
      if(period!=null)Row(children:[
        IconButton(tooltip:'明细上一周期',onPressed:()=>setState(()=>period=period!.shift(-1)),icon:const Icon(Icons.chevron_left)),
        Expanded(child:Text(period!.label,textAlign:TextAlign.center)),
        IconButton(tooltip:'明细下一周期',onPressed:()=>setState(()=>period=period!.shift(1)),icon:const Icon(Icons.chevron_right)),
      ]),
      FlowSummary(cashFlow(entries)),
      Row(children:[
        Expanded(child:Text('账单 · ${entries.length} 笔',style:const TextStyle(fontSize:17,fontWeight:FontWeight.w700))),
        TextButton(onPressed:reset,child:const Text('清除筛选')),
      ]),
      if(s.history.isNotEmpty)const Text('历史年度汇总没有逐笔日期，不计入明细。',style:TextStyle(fontSize:12)),
      if(entries.isEmpty)const Empty(icon:Icons.receipt_long_outlined,text:'没有符合条件的账单'),
      for(final group in groups.entries)...[
        Padding(padding:const EdgeInsets.fromLTRB(4,16,4,5),child:Row(children:[
          Expanded(child:Text(group.key,style:const TextStyle(fontWeight:FontWeight.bold))),
          Flexible(child:Text('支 ¥${money(cashFlow(group.value).expense)}  收 ¥${money(cashFlow(group.value).income)}',
            textAlign:TextAlign.end,style:const TextStyle(fontSize:12))),
        ])),
        for(final e in group.value)EntryTile(e,icon:s.icon(e.type,e.category),onEdit:()=>widget.onEdit(e),onDelete:()=>widget.onDelete(e)),
      ]
    ]);
  }
}

class CalendarPane extends StatelessWidget{
  final LedgerSnapshot data;
  final DateTime selected;
  final ValueChanged<DateTime> onChange;
  final ValueChanged<LedgerEntry> onEdit,onDelete;
  final VoidCallback add;
  const CalendarPane(this.data,{super.key,required this.selected,required this.onChange,required this.onEdit,required this.onDelete,required this.add});
  @override Widget build(BuildContext context){
    final month=DateTime(selected.year,selected.month);
    final days=DateTime(month.year,month.month+1,0).day;
    final offset=month.weekday-1;
    final monthly=filterEntries(data.entries,month:monthKey(month));
    final flow=dailyCashFlow(monthly);
    final daily=filterEntries(monthly,day:dateKey(selected));
    return ListView(padding:const EdgeInsets.fromLTRB(12,6,12,100),children:[
      MonthNavigator(month,(d)=>onChange(DateTime(d.year,d.month,1))),
      FlowSummary(cashFlow(monthly)),
      const SizedBox(height:12),
      Card(elevation:0,color:Theme.of(context).colorScheme.surfaceContainerLow,child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[
        Row(children:[for(final d in ['一','二','三','四','五','六','日'])Expanded(child:Center(child:Text(d,style:const TextStyle(fontSize:12))))]),
        const SizedBox(height:6),
        GridView.count(crossAxisCount:7,childAspectRatio:.76,crossAxisSpacing:2,mainAxisSpacing:3,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),children:[
          for(var i=0;i<offset;i++)const SizedBox(),
          for(var day=1;day<=days;day++) Builder(builder:(context){
            final date=DateTime(month.year,month.month,day);
            final k=dateKey(date);
            final f=flow[k];
            final active=k==dateKey(selected);
            return Semantics(button:true,label:'${month.month}月$day日',selected:active,child:InkWell(
              onTap:()=>onChange(date),borderRadius:BorderRadius.circular(10),
              child:Container(padding:const EdgeInsets.symmetric(horizontal:2,vertical:3),
                decoration:BoxDecoration(color:active?Theme.of(context).colorScheme.primaryContainer:Theme.of(context).colorScheme.surfaceContainerLow,borderRadius:BorderRadius.circular(10),
                  border:active?Border.all():null),
                child:Column(children:[
                  Text('$day',style:TextStyle(fontWeight:active?FontWeight.w800:FontWeight.w500)),
                  if(f!=null&&f.expense>0)Expanded(child:FittedBox(fit:BoxFit.scaleDown,child:Text('-${money(f.expense)}',style:const TextStyle(fontSize:11)))),
                  if(f!=null&&f.income>0)Expanded(child:FittedBox(fit:BoxFit.scaleDown,child:Text('+${money(f.income)}',style:const TextStyle(fontSize:11)))),
                ]))));
          }),
        ]),
      ]))),
      const SizedBox(height:14),
      Row(children:[Expanded(child:Text('${dateKey(selected)} · ${daily.length} 笔',style:const TextStyle(fontWeight:FontWeight.w700,fontSize:16))),
        TextButton.icon(onPressed:add,icon:const Icon(Icons.add),label:const Text('补记'))]),
      if(daily.isEmpty)const Empty(icon:Icons.calendar_today_outlined,text:'这一天没有账单'),
      for(final e in daily)EntryTile(e,icon:data.icon(e.type,e.category),onEdit:()=>onEdit(e),onDelete:()=>onDelete(e)),
    ]);
  }
}

class BudgetPane extends StatefulWidget{
  final LedgerSnapshot data;
  final Future<void> Function(LedgerBudget) onSave,onDelete;
  const BudgetPane(this.data,{super.key,required this.onSave,required this.onDelete});
  @override State<BudgetPane> createState()=>_BudgetPaneState();
}
class _BudgetPaneState extends State<BudgetPane>{
  DateTime month=DateTime.now();
  Future<void> edit({LedgerBudget? budget,bool overall=false})async{
    final key=monthKey(month);
    final owned=widget.data.budgets.where((b)=>b.month==key).map((b)=>b.category).toSet();
    final cats=<String>{...?widget.data.categories['expense'],if(budget!=null)budget.category}
      ..removeWhere((c)=>c.isEmpty||(owned.contains(c)&&c!=budget?.category));
    if(!overall&&cats.isEmpty){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('所有支出分类都已经设置预算')));return;
    }
    final result=await showDialog<LedgerBudget>(context:context,builder:(context)=>BudgetDialog(month:key,category:overall?'':(budget?.category??cats.first),
      categories:cats.toList(),budget:budget,overall:overall));
    if(result!=null&&mounted)await widget.onSave(result);
  }
  @override Widget build(BuildContext context){
    final key=monthKey(month);
    final budgets=widget.data.budgets.where((b)=>b.month==key).toList()..sort((a,b)=>a.category.compareTo(b.category));
    final hasOverall=budgets.any((b)=>b.category.isEmpty);
    final monthly=filterEntries(widget.data.entries,month:key);
    return ListView(padding:const EdgeInsets.fromLTRB(18,8,18,24),children:[
      MonthNavigator(month,(d)=>setState(()=>month=d)),
      FlowSummary(cashFlow(monthly)),
      const SizedBox(height:10),
      Text('本月支出预算',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),
      const SizedBox(height:6),
      if(!hasOverall)Card(elevation:0,color:Theme.of(context).colorScheme.surfaceContainerLow,child:ListTile(title:const Text('尚未设置总预算'),subtitle:const Text('设定本月可支出的金额'),trailing:const Icon(Icons.add_circle_outline),onTap:()=>edit(overall:true))),
      for(final b in budgets)BudgetCard(b,spent:budgetSpent(widget.data,b),onEdit:()=>edit(budget:b,overall:b.category.isEmpty),onDelete:()=>widget.onDelete(b)),
      const SizedBox(height:10),
      OutlinedButton.icon(onPressed:()=>edit(),icon:const Icon(Icons.add),label:const Text('添加分类预算')),
      const SizedBox(height:12),
      const Text('预算按自然月独立保存；超支时标记剩余额度。年度汇总没有月度日期，不计入预算。',style:TextStyle(fontSize:12,height:1.5)),
    ]);
  }
}

class BudgetDialog extends StatefulWidget {
  final String month,category;
  final List<String> categories;
  final LedgerBudget? budget;
  final bool overall;
  const BudgetDialog({super.key,required this.month,required this.category,required this.categories,required this.budget,required this.overall});
  @override State<BudgetDialog> createState()=>_BudgetDialogState();
}
class _BudgetDialogState extends State<BudgetDialog>{
  late String category;
  late TextEditingController amount;
  String? error;
  @override void initState(){super.initState();category=widget.category;amount=TextEditingController(text:widget.budget==null?'':money(widget.budget!.cents));}
  @override void dispose(){amount.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:Text(widget.overall?'月度总预算':'分类预算'),
    content:Column(mainAxisSize:MainAxisSize.min,children:[
      if(!widget.overall&&widget.budget==null)CompactChoice<String>(value:category,values:widget.categories,label:(v)=>v,icon:iconFor,onChange:(v)=>setState(()=>category=v)),
      if(!widget.overall&&widget.budget!=null)Text(category),
      TextField(controller:amount,autofocus:true,keyboardType:const TextInputType.numberWithOptions(decimal:true),
        decoration:InputDecoration(labelText:'预算金额',prefixText:'¥ ',errorText:error)),
    ]),actions:[
      TextButton(onPressed:()=>Navigator.pop(context),child:const Text('取消')),
      FilledButton(onPressed:(){
        final cents=parseMoney(amount.text);
        if(cents==null){setState(()=>error='请输入大于 0 的金额');return;}
        Navigator.pop(context,LedgerBudget(widget.month,category,cents));
      },child:const Text('保存预算')),
    ]);
}

class BudgetCard extends StatelessWidget {
  final LedgerBudget budget;
  final int spent;
  final VoidCallback onEdit,onDelete;
  const BudgetCard(this.budget,{super.key,required this.spent,required this.onEdit,required this.onDelete});
  @override Widget build(BuildContext context){
    final remaining=budget.cents-spent;
    final color=remaining<0?Theme.of(context).colorScheme.error:Theme.of(context).colorScheme.primary;
    return Card(elevation:0,color:Theme.of(context).colorScheme.surfaceContainerLow,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        Expanded(child:Text(budget.category.isEmpty?'月度总预算':budget.category,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16))),
        IconButton(tooltip:'编辑预算',onPressed:onEdit,icon:const Icon(Icons.edit_outlined,size:19)),
        IconButton(tooltip:'删除预算',onPressed:onDelete,icon:const Icon(Icons.delete_outline,size:19)),
      ]),
      Text('已用 ¥${money(spent)} / ¥${money(budget.cents)}',style:const TextStyle()),
      const SizedBox(height:9),
      ClipRRect(borderRadius:BorderRadius.circular(5),child:LinearProgressIndicator(minHeight:8,value:(spent/budget.cents).clamp(0.0,1.0).toDouble(),color:color,backgroundColor:Theme.of(context).colorScheme.surfaceContainerHighest)),
      const SizedBox(height:8),
      Text(remaining<0?'超支 ¥${money(-remaining)}':'剩余 ¥${money(remaining)}',style:TextStyle(color:color,fontWeight:FontWeight.w700)),
    ])));
  }
}

class TrendBars extends StatelessWidget {
  final List<MapEntry<String,int>> values;
  const TrendBars(this.values,{super.key});
  @override Widget build(BuildContext context){
    final maxValue=values.fold<int>(0,(a,b)=>max(a,b.value));
    return Card(elevation:0,color:Theme.of(context).colorScheme.surfaceContainerLow,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('明细趋势',style:Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight:FontWeight.w700)),
      if(maxValue==0)const Padding(padding:EdgeInsets.symmetric(vertical:18),child:Text('暂无带日期的记录',style:TextStyle())),
      if(maxValue>0)...[
        const SizedBox(height:10),
        Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
          for(var i=0;i<values.length;i++)Expanded(child:Tooltip(message:'${values[i].key} · ¥${money(values[i].value)}',child:Column(children:[
            SizedBox(height:86,child:Align(alignment:Alignment.bottomCenter,child:Container(
              margin:const EdgeInsets.symmetric(horizontal:2),height:values[i].value==0?2:8+78*values[i].value/maxValue,
              decoration:BoxDecoration(color:values[i].value==0?Theme.of(context).colorScheme.surfaceContainerHighest:Theme.of(context).colorScheme.primary,borderRadius:BorderRadius.circular(4))))),
            const SizedBox(height:4),
            if(values.length<=12||i==0||i==values.length-1||i%5==0)
              FittedBox(fit:BoxFit.scaleDown,child:Text(values[i].key,style:const TextStyle(fontSize:10)))
            else const SizedBox(height:12),
          ]))),
        ]),
      ],
    ])));
  }
}

class DistributionRing extends StatelessWidget {
  final List<MapEntry<String,int>> rows;
  final int total;
  const DistributionRing(this.rows,this.total,{super.key});
  static const palette=[accent,Color(0xFF90AB88),Color(0xFFE0AE78),Color(0xFF718EAE),Color(0xFFB99BCB),Color(0xFFC7CFC6)];
  @override Widget build(BuildContext context)=>Card(elevation:0,color:Theme.of(context).colorScheme.surfaceContainerLow,child:Padding(
    padding:const EdgeInsets.all(13),child:Row(children:[
      Semantics(label:'分类占比环形图',child:SizedBox(width:100,height:100,child:CustomPaint(painter:_RingPainter(rows,total)))),
      const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        for(var i=0;i<min(rows.length,5);i++)Padding(padding:const EdgeInsets.symmetric(vertical:3),child:Row(children:[
          Container(width:9,height:9,decoration:BoxDecoration(color:palette[i],shape:BoxShape.circle)),
          const SizedBox(width:6),Expanded(child:Text(rows[i].key,maxLines:1,overflow:TextOverflow.ellipsis)),
          Text('${(rows[i].value/total*100).toStringAsFixed(1)}%',style:const TextStyle(fontSize:12)),
        ])),
        if(rows.length>5)const Text('其余分类见下方完整排行',style:TextStyle(fontSize:11)),
      ]))
    ])));
}
class _RingPainter extends CustomPainter {
  final List<MapEntry<String,int>> rows;
  final int total;
  _RingPainter(this.rows,this.total);
  @override void paint(Canvas canvas,Size size){
    final rect=Rect.fromCircle(center:size.center(Offset.zero),radius:size.shortestSide/2-9);
    final paint=Paint()..style=PaintingStyle.stroke..strokeWidth=14;
    double angle=-pi/2;
    for(var i=0;i<rows.length;i++){
      final sweep=rows[i].value/total*2*pi;
      paint.color=DistributionRing.palette[min(i,5)];
      canvas.drawArc(rect,angle,sweep,false,paint);
      angle+=sweep;
    }
  }
  @override bool shouldRepaint(covariant _RingPainter oldDelegate)=>true;
}
