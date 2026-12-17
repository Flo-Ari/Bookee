import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../application/ledger_service.dart';
import '../domain/category_rules.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:file_selector/file_selector.dart' as selector;
import 'package:share_plus/share_plus.dart';
import 'package:pocket_ledger/infrastructure/database.dart';
import 'package:pocket_ledger/domain/ledger_store.dart';
import 'package:pocket_ledger/domain/models.dart';
import 'package:pocket_ledger/infrastructure/workbook.dart';
import 'package:pocket_ledger/infrastructure/cloud.dart';
import 'package:pocket_ledger/infrastructure/updater.dart';

part 'ledger_views.dart';
part 'category_widgets.dart';

const accent=Color(0xFF297D70);

Future<void> startApp() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db=LedgerDatabase();
  try { await db.open(); runApp(LedgerApp(db)); }
  catch(e) { runApp(MaterialApp(home:Scaffold(body:Center(child:Padding(padding:const EdgeInsets.all(24),child:Text('数据库打开失败：$e')))))); }
}

class LedgerApp extends StatefulWidget {
  final LedgerStore db;
  const LedgerApp(this.db,{super.key});
  @override State<LedgerApp> createState()=>_LedgerAppState();
}
class _LedgerAppState extends State<LedgerApp>{
  ThemeMode mode=ThemeMode.system;
  @override void initState(){super.initState();widget.db.preference('theme').then((v){if(mounted)setState(()=>mode=ThemeMode.values.firstWhere((m)=>m.name==v,orElse:()=>ThemeMode.system));});}
  ThemeData theme(Brightness brightness){
    final scheme=ColorScheme.fromSeed(seedColor:const Color(0xFF80A69A),brightness:brightness);
    return ThemeData(useMaterial3:true,colorScheme:scheme,scaffoldBackgroundColor:scheme.surface,
      appBarTheme:AppBarTheme(backgroundColor:scheme.surface,foregroundColor:scheme.onSurface,elevation:0),
      inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:scheme.surfaceContainerLow,
        border:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:BorderSide.none)));
  }
  @override Widget build(BuildContext context)=>MaterialApp(
    title:'步齐记账',debugShowCheckedModeBanner:false,locale:const Locale('zh','CN'),
    supportedLocales:const [Locale('zh','CN'),Locale('en','US')],localizationsDelegates:GlobalMaterialLocalizations.delegates,
    theme:theme(Brightness.light),darkTheme:theme(Brightness.dark),themeMode:mode,
    home:Home(widget.db,mode:mode,onTheme:(v){setState(()=>mode=v);widget.db.setPreference('theme',v.name);}),
  );
}
class Home extends StatefulWidget {
  final LedgerStore db;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onTheme;
  const Home(this.db,{super.key,required this.mode,required this.onTheme});
  @override State<Home> createState()=>_HomeState();
}

class _HomeState extends State<Home> {
  LedgerSnapshot? data;
  int page=0;
  DateTime selectedDay=DateTime.now();
  String recordCategory='',recordType='';
  LedgerPeriod? recordPeriod;
  int recordScope=0;
  bool showDistribution=false;
  LedgerPeriod period=LedgerPeriod('年',DateTime.now());
  String type='expense';
  bool busy=false;
  String? error;
  @override void initState(){super.initState();period=LedgerPeriod('年',DateTime.now());_load();widget.db.preference('cloud').then((v){if(mounted&&v!=null)setState(()=>cloudProvider=v);});}
  Future<void> _load() async {
    try {
      final s=await widget.db.snapshot();
      if(mounted) setState((){data=s;error=null;});
    } catch(e){if(mounted)setState(()=>error=e.toString());}
  }
  void notice(String s){if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
  Future<void> action(Future<void> Function() f) async {
    if(busy)return;
    setState(()=>busy=true);
    try{await f();}catch(e){notice('操作失败：$e');}
    finally{if(mounted)setState((){busy=false;updateProgress=null;});}
  }
  Future<bool> confirm(String title,String description) async =>
    await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(title),content:Text(description),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('取消')),
      FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('确认'))]))??false;
  Future<void> edit([LedgerEntry? initial,DateTime? date]) async {
    if(data==null)return;
    final result=await showModalBottomSheet<LedgerEntry>(context:context,isScrollControlled:true,
      useSafeArea:true,isDismissible:false,enableDrag:false,builder:(c)=>Editor(data!,LedgerService(widget.db),initial:initial,initialDate:date));
    await _load();
    if(result!=null) await action(()async{await widget.db.save(result);await _load();notice('已保存到本机');});
  }
  Future<void> delete(LedgerEntry e) async {
    if(await confirm('删除账单？','${e.category} · ¥${money(e.cents)} 将从本机删除。')) {
      await action(()async{await widget.db.remove(e.id);await _load();notice('已删除');});
    }
  }
  Future<void> exportWorkbook() async => action(()async {
    final bytes=LedgerWorkbook.encode(data!);
    final name='账本_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    await Share.shareXFiles([XFile.fromData(bytes,mimeType:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',name:name)],
      fileNameOverrides:[name],text:'步齐记账 Excel 备份');
  });
  Future<void> restore(Uint8List bytes) async {
    final s=LedgerWorkbook.decode(bytes);
    if(!mounted)return;
    if(!await confirm('恢复并替换本机账本？',
      '文件包含 ${s.entries.length} 条明细、${s.history.length} 条历史分类汇总、${s.budgets.length} 条预算。确认后将替换本机所有数据，请先单独导出当前账本。')) return;
    await widget.db.replace(s);await _load();notice('恢复成功');
  }
  Future<void> importWorkbook() async=>action(()async{
    final picked=await selector.openFile(acceptedTypeGroups:const [selector.XTypeGroup(
      label:'Excel',extensions:['xlsx'],mimeTypes:['application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'])]);
    if(picked==null)return;
    await restore(await picked.readAsBytes());
  });
  String cloudProvider='Cloudflare';
  Future<void> configureCloud() async {
    final picked=await showDialog<String>(context:context,builder:(c)=>SimpleDialog(title:const Text('配置云'),children:[
      for(final provider in ['Cloudflare','Google Drive','OneDrive'])SimpleDialogOption(onPressed:()=>Navigator.pop(c,provider),
        child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(provider=='Cloudflare'?Icons.cloud_outlined:Icons.folder_outlined),const SizedBox(width:10),Text(provider)]))
    ]));
    if(picked==null||!mounted)return;
    await action(()async{
      if(picked=='Cloudflare'){
        final (url,token)=await CloudBackup.config();
        if(!mounted)return;
        final config=await showDialog<(String,String)>(context:context,builder:(c)=>CloudConfigDialog(url,token));
        if(config==null)return;
        await CloudBackup.configure(config.$1,config.$2);
      }
      await widget.db.setPreference('cloud',picked);
      if(mounted)setState(()=>cloudProvider=picked);
    });
  }
  Future<void> uploadCloud()async{
    if(!await confirm('备份到 $cloudProvider？','账本含私人数据，请选择自己的私有云空间。'))return;
    await action(()async{
      final bytes=LedgerWorkbook.encode(data!);
      if(cloudProvider=='Cloudflare'){await CloudBackup.upload(bytes);notice('云端备份成功');}
      else {
        final saved=await const MethodChannel('pocket_ledger/installer').invokeMethod<bool>('saveWorkbook',
          {'bytes':bytes,'name':'bookee_${DateTime.now().millisecondsSinceEpoch}.xlsx'});
        if(saved==true)notice('已保存备份');
      }
    });
  }
  Future<void> openReleases()async=>action(AppUpdater.openReleases);
  Future<void> checkUpdate() async => action(()async {
    final manifest=await AppUpdater.check();
    if(!manifest.newerThan(await AppUpdater.installedCode())){notice('当前已是最新版本');return;}
    if(!mounted)return;
    final ok=await confirm('发现新版本 ${manifest.version}',
      '${manifest.tag} · ${(manifest.size/1024/1024).toStringAsFixed(1)} MB\n下载后验证 SHA-256 和应用签名。建议先备份。');
    if(!ok)return;
    final status=await AppUpdater.downloadAndInstall(manifest,onProgress:(value){
      if(mounted)setState(()=>updateProgress=value);
    });
    if(status=='permission_required'){notice('请允许本应用安装未知应用，然后返回重新检查更新');}
    else if(status=='installer_opened'){notice('已打开 Android 安装确认页面');}
  });
  double? updateProgress;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar:AppBar(title:Text(kIsWeb?'步齐记账 · 预览':['步齐记账','账单明细','收支日历','预算管理','数据与备份'][page],style:const TextStyle(fontWeight:FontWeight.w700)),
        actions:[if(page==0) IconButton(tooltip:'回到今天',onPressed:()=>setState(()=>period=LedgerPeriod(period.kind,DateTime.now())),icon:const Icon(Icons.today_outlined))]),
      body:data==null
        ? Center(child:error==null?const CircularProgressIndicator():Text('读取失败：$error'))
        : IndexedStack(index:page,children:[
          overview(),
          RecordsPane(data!,key:ValueKey(recordScope),initialType:recordType,initialCategory:recordCategory,initialPeriod:recordPeriod,
            onEdit:edit,onDelete:delete),
          CalendarPane(data!,selected:selectedDay,onChange:(d)=>setState(()=>selectedDay=d),onEdit:edit,onDelete:delete,
            add:()=>edit(null,selectedDay)),
          BudgetPane(data!,onSave:(b)=>action(()async{await widget.db.saveBudget(b);await _load();notice('预算已保存');}),
            onDelete:(b)async{if(await confirm('删除预算？','仅移除预算，不影响账单。'))await action(()async{
              await widget.db.removeBudget(b.month,b.category);await _load();notice('预算已删除');});}),
          settings(),
        ]),
      floatingActionButton:page<=2&&data!=null?FloatingActionButton.extended(
        onPressed:busy?null:()=>edit(null,page==2?selectedDay:null),
        icon:const Icon(Icons.add),label:const Text('记一笔')):null,
      bottomNavigationBar:NavigationBar(selectedIndex:page,
        onDestinationSelected:(v)=>setState(()=>page=v),
        destinations:const [
          NavigationDestination(icon:Icon(Icons.insights_outlined),selectedIcon:Icon(Icons.insights),label:'概览'),
          NavigationDestination(icon:Icon(Icons.receipt_long_outlined),selectedIcon:Icon(Icons.receipt_long),label:'明细'),
          NavigationDestination(icon:Icon(Icons.calendar_month_outlined),selectedIcon:Icon(Icons.calendar_month),label:'日历'),
          NavigationDestination(icon:Icon(Icons.savings_outlined),selectedIcon:Icon(Icons.savings),label:'预算'),
          NavigationDestination(icon:Icon(Icons.storage_outlined),selectedIcon:Icon(Icons.storage),label:'备份'),
        ]),
    );
  }

  Widget overview(){
    final s=data!;
    final sums=totalsFor(s,period,type);
    final rows=sums.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
    final total=rows.fold<int>(0,(n,e)=>n+e.value);
    final annual=period.kind=='年'&&type=='expense'?s.history.where((h)=>h.year==period.anchor.year).fold<int>(0,(n,h)=>n+h.cents):0;
    final other=s.history.any((h)=>h.year==period.anchor.year);
    return ListView(padding:const EdgeInsets.fromLTRB(18,4,18,100),children:[
      Row(children:[
        Expanded(child:SegmentedButton<String>(segments:const [
          ButtonSegment(value:'expense',label:Text('支出')),
          ButtonSegment(value:'income',label:Text('收入'))],
          selected:{type},onSelectionChanged:(v)=>setState(()=>type=v.first),showSelectedIcon:false)),
        const SizedBox(width:12),CompactChoice<String>(value:period.kind,values:const ['周','月','年'],label:(v)=>v,onChange:(v)=>setState(()=>period=LedgerPeriod(v,period.anchor))),
      ]),
      const SizedBox(height:8),
      Row(children:[
        IconButton(tooltip:'上一周期',onPressed:()=>setState(()=>period=period.shift(-1)),icon:const Icon(Icons.chevron_left)),
        Expanded(child:Text(period.label,textAlign:TextAlign.center,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w600))),
        IconButton(tooltip:'下一周期',onPressed:()=>setState(()=>period=period.shift(1)),icon:const Icon(Icons.chevron_right)),
      ]),
      Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(color:Theme.of(context).colorScheme.primaryContainer,borderRadius:BorderRadius.circular(24)),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('累计${type=='expense'?'支出':'收入'}',style:const TextStyle(fontSize:14)),
          const SizedBox(height:6),
          Text('¥ ${money(total)}',style:const TextStyle(fontSize:34,fontWeight:FontWeight.w700)),
          const SizedBox(height:12),
          Text('${rows.length} 个分类${annual>0?' · 含历史汇总 ¥${money(annual)}':''}',style:const TextStyle(fontSize:13)),
        ])),
      if(other&&type=='expense') Padding(padding:const EdgeInsets.fromLTRB(2,14,2,0),child:Text(
        period.kind=='年'?'历史汇总来自原账本，仅计入年度统计；不含逐笔日期。':'原账本年度汇总不能拆分到月份或周；此处只统计已录入的明细。',
        style:const TextStyle(fontSize:12))),
      const SizedBox(height:12),
      SegmentedButton<bool>(segments:const [ButtonSegment(value:false,label:Text('趋势')),ButtonSegment(value:true,label:Text('占比'))],
        selected:{showDistribution},showSelectedIcon:false,onSelectionChanged:(v)=>setState(()=>showDistribution=v.first)),
      if(showDistribution&&total>0)DistributionRing(rows,total),
      if(showDistribution&&total==0)const Empty(icon:Icons.donut_large,text:'本周期没有可展示的分类数据'),
      if(!showDistribution)TrendBars(trendFor(s,period,type)),
      Padding(padding:const EdgeInsets.fromLTRB(2,20,2,10),child:Row(children:[
        const Expanded(child:Text('分类统计',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold))),
        Text('按金额排序',style:TextStyle(color:Theme.of(context).colorScheme.onSurfaceVariant,fontSize:12)),
      ])),
      if(rows.isEmpty) const Empty(icon:Icons.bar_chart_rounded,text:'本周期还没有记录。可在备份页导入 Excel 或直接记一笔。'),
      for(final row in rows) InkWell(onTap:()=>setState((){
        recordCategory=row.key;recordType=type;recordPeriod=period;recordScope++;page=1;
      }),borderRadius:BorderRadius.circular(16),child:CategoryRow(name:row.key,icon:s.icon(type,row.key),cents:row.value,percent:row.value/total*100,max:rows.first.value)),
    ]);
  }

  Widget settings()=>ListView(padding:const EdgeInsets.fromLTRB(18,10,18,30),children:[
    const Text('外观',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
    ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.brightness_6_outlined),title:const Text('主题'),
      trailing:CompactChoice<ThemeMode>(value:widget.mode,values:ThemeMode.values,
        label:(v)=>switch(v){ThemeMode.system=>'跟随系统',ThemeMode.light=>'浅色',ThemeMode.dark=>'深色'},
        icon:(v)=>switch(v){ThemeMode.system=>Icons.brightness_auto,ThemeMode.light=>Icons.light_mode_outlined,ThemeMode.dark=>Icons.dark_mode_outlined},onChange:widget.onTheme)),
    const SizedBox(height:12),
    const Text('文件迁移',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
    item(Icons.file_upload_outlined,'导出账本',exportWorkbook),
    item(Icons.file_download_outlined,'导入账本',importWorkbook),
    if(!kIsWeb)...[
      const SizedBox(height:16),const Text('云备份',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
      item(Icons.settings_outlined,'配置云 · $cloudProvider',configureCloud),
      item(Icons.cloud_upload_outlined,'手动备份',uploadCloud),
      item(Icons.cloud_download_outlined,'恢复云备份',()=>cloudProvider=='Cloudflare'?action(()async{await restore(await CloudBackup.download());}):importWorkbook()),
      const SizedBox(height:16),
      FutureBuilder<String>(future:AppUpdater.installedVersion(),builder:(c,s)=>Text('应用版本 ${s.data??''}',style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold))),
      item(Icons.system_update_alt,'检查更新',checkUpdate),
      item(Icons.open_in_browser,'发布页',openReleases),
    ],
    if(busy) LinearProgressIndicator(value:updateProgress),
  ]);
  Widget item(IconData icon,String title,VoidCallback f)=>ListTile(contentPadding:EdgeInsets.zero,
    leading:Icon(icon),title:Text(title),trailing:const Icon(Icons.chevron_right),onTap:busy?null:f);
}

class Empty extends StatelessWidget {
  final IconData icon;final String text;const Empty({super.key,required this.icon,required this.text});
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:35,horizontal:10),
    child:Column(children:[Icon(icon,size:38),const SizedBox(height:12),Text(text,textAlign:TextAlign.center,style:const TextStyle())]));
}

class CategoryRow extends StatelessWidget{
  final String name;final String? icon;final int cents,max;final double percent;
  const CategoryRow({super.key,required this.name,this.icon,required this.cents,required this.max,required this.percent});
  @override Widget build(BuildContext context)=>Container(margin:const EdgeInsets.only(bottom:7),
    padding:const EdgeInsets.fromLTRB(12,13,12,13),decoration:BoxDecoration(color:Theme.of(context).colorScheme.surfaceContainerLow,borderRadius:BorderRadius.circular(16)),
    child:Row(children:[
      Container(width:43,height:43,decoration:BoxDecoration(color:Theme.of(context).colorScheme.primaryContainer,borderRadius:BorderRadius.circular(13)),
        child:Icon(iconFor(name,icon),color:Theme.of(context).colorScheme.onPrimaryContainer,size:23)),
      const SizedBox(width:12),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(name,style:const TextStyle(fontWeight:FontWeight.w600,fontSize:15))),
          Text('¥${money(cents)}',style:const TextStyle(fontSize:15,fontWeight:FontWeight.w600))]),
        const SizedBox(height:8),Row(children:[Expanded(child:ClipRRect(borderRadius:BorderRadius.circular(4),
          child:LinearProgressIndicator(minHeight:6,value:cents/max,backgroundColor:Theme.of(context).colorScheme.surfaceContainerHighest,color:Theme.of(context).colorScheme.primary))),
          const SizedBox(width:10),SizedBox(width:46,child:Text('${percent.toStringAsFixed(1)}%',textAlign:TextAlign.right,
            style:const TextStyle(fontSize:12)))]),
      ])),
    ]));
}

class Editor extends StatefulWidget{
  final LedgerSnapshot data;
  final LedgerService service;
  final LedgerEntry? initial;
  final DateTime? initialDate;
  const Editor(this.data,this.service,{super.key,this.initial,this.initialDate});
  @override State<Editor> createState()=>_EditorState();
}
class _EditorState extends State<Editor>{
  late LedgerSnapshot data=widget.data;
  late String type,category;late DateTime date;late TextEditingController amount,note;
  bool editing=false,changing=false;
  String? error;final random=Random.secure();
  List<String> get categories=>data.categories[type]??[];
  @override void initState(){super.initState();final e=widget.initial;type=e?.type??'expense';
    category=e?.category??(categories.isNotEmpty?categories.first:'其他');
    date=e==null?(widget.initialDate??DateTime.now()):DateTime.parse(e.date);
    amount=TextEditingController(text:e==null?'':money(e.cents));note=TextEditingController(text:e?.note??'');}
  @override void dispose(){amount.dispose();note.dispose();super.dispose();}
  Future<void> change(Future<void> Function() fn)async{
    if(changing)return;setState(()=>changing=true);
    try{await fn();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}
    finally{if(mounted)setState(()=>changing=false);}
  }
  Future<void> custom([String? old])=>change(()async{
    FocusScope.of(context).unfocus();
    final result=await showDialog<(String,String)>(context:context,builder:(c)=>CategoryDialog(
      name:old,icon:old==null?'category':data.icon(type,old)??defaultIcon(old),existing:categories));
    if(result==null||!mounted)return;
    final next=await widget.service.editCategory(type,old,result.$1,result.$2);
    if(mounted)setState((){data=next;if(old==null||category==old)category=result.$1;});
  });
  Future<void> removeCategory(String name)=>change(()async{
    FocusScope.of(context).unfocus();
    final choices=categories.where((c)=>c!=name).toList();
    if(choices.isEmpty)throw StateError('至少保留一个分类');
    final used=CategoryRules.used(data,type,name);
    String? target;
    if(used){
      target=await showDialog<String>(context:context,builder:(c)=>SimpleDialog(title:Text('迁移「$name」的数据？'),children:[
        const Padding(padding:EdgeInsets.fromLTRB(20,0,20,8),child:Text('账单、历史金额和预算将合并到目标分类。')),
        for(final v in choices)SimpleDialogOption(onPressed:()=>Navigator.pop(c,v),
          child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(iconFor(v,data.icon(type,v))),const SizedBox(width:8),Text(v)])),
        SimpleDialogOption(onPressed:()=>Navigator.pop(c),child:const Center(child:Text('取消'))),
      ]));
      if(target==null)return;
    }else{
      final yes=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text('删除「$name」？'),actions:[
        TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('取消')),
        FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('删除'))]));
      if(yes!=true)return;
    }
    final next=await widget.service.removeCategory(type,name,target:target);
    if(mounted)setState((){data=next;if(category==name)category=target??choices.first;});
  });
  void save(){
    final cents=parseMoney(amount.text);
    if(cents==null){setState(()=>error='请输入大于0的金额，最多两位小数');return;}
    final id=widget.initial?.id??List.generate(16,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
    Navigator.pop(context,LedgerEntry(id:id,type:type,category:category,note:note.text.trim(),date:dateKey(date),cents:cents));
  }
  @override Widget build(BuildContext context){
    final cats=<String>{...categories,category};
    final notes=recentNotes(data.entries,type,category);
    final scheme=Theme.of(context).colorScheme;
    return PopScope(canPop:!changing,child:Padding(padding:EdgeInsets.only(bottom:MediaQuery.of(context).viewInsets.bottom),
      child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(18,16,18,20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Row(children:[Expanded(child:Text(widget.initial==null?'记一笔':'编辑账单',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:22))),IconButton(tooltip:'关闭',onPressed:changing?null:()=>Navigator.pop(context),icon:const Icon(Icons.close))]),
        const SizedBox(height:12),
        SegmentedButton<String>(segments:const [ButtonSegment(value:'expense',label:Text('支出')),ButtonSegment(value:'income',label:Text('收入'))],
          selected:{type},onSelectionChanged:changing?null:(v)=>setState((){type=v.first;category=categories.isNotEmpty?categories.first:'其他';})),
        const SizedBox(height:12),
        TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),style:const TextStyle(fontSize:26,fontWeight:FontWeight.w600),decoration:InputDecoration(labelText:'金额',prefixText:'¥ ',errorText:error)),
        Row(children:[
          Expanded(child:Text('分类 · $category',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w600))),
          TextButton(onPressed:changing?null:()=>setState(()=>editing=!editing),child:Text(editing?'完成':'设置')),
          TextButton.icon(onPressed:changing?null:()=>custom(),icon:const Icon(Icons.add,size:18),label:const Text('自定义')),
        ]),
        ConstrainedBox(constraints:const BoxConstraints(maxHeight:288),child:GridView.count(
          key:const ValueKey('category-grid'),crossAxisCount:4,childAspectRatio:1,crossAxisSpacing:7,mainAxisSpacing:7,shrinkWrap:true,children:[
            for(final c in cats)Stack(children:[
              Positioned.fill(child:Material(color:c==category?scheme.primaryContainer:scheme.surfaceContainerLow,borderRadius:BorderRadius.circular(12),
                child:InkWell(borderRadius:BorderRadius.circular(12),onTap:changing?null:(){if(editing){custom(c);}else{setState(()=>category=c);}},
                  child:Padding(padding:const EdgeInsets.all(5),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
                    Icon(iconFor(c,data.icon(type,c)),size:24),const SizedBox(height:5),
                    Text(c,maxLines:1,overflow:TextOverflow.ellipsis,textAlign:TextAlign.center,style:const TextStyle(fontSize:12)),
                  ]))))),
              if(editing)Positioned(top:1,right:1,child:Semantics(button:true,label:'删除 $c',child:InkWell(
                onTap:changing?null:()=>removeCategory(c),child:Container(width:24,height:24,decoration:BoxDecoration(color:scheme.error,shape:BoxShape.circle),
                  child:Icon(Icons.remove,color:scheme.onError,size:16))))),
            ])
          ],
        )),
        ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_month_outlined),title:Text(dateKey(date)),trailing:const Icon(Icons.chevron_right),
          onTap:()async{final d=await showDatePicker(context:context,initialDate:date,firstDate:DateTime(1900),lastDate:DateTime(2200));if(d!=null&&mounted)setState(()=>date=d);}),
        TextField(controller:note,maxLength:200,decoration:const InputDecoration(labelText:'备注（选填）')),
        if(notes.isNotEmpty)Wrap(spacing:6,children:[
          for(final n in notes)ActionChip(label:Text(n,maxLines:1,overflow:TextOverflow.ellipsis),onPressed:()=>setState(()=>note.text=n)),
        ]),
        FilledButton(onPressed:changing?null:save,child:const Text('保存到账本')),
      ]))));
  }
}
