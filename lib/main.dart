import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:file_selector/file_selector.dart' as selector;
import 'package:share_plus/share_plus.dart';
import 'database.dart';
import 'ledger_store.dart';
import 'models.dart';
import 'workbook.dart';
import 'cloud.dart';
import 'updater.dart';

part 'ledger_views.dart';

const ink=Color(0xFF183B36);
const accent=Color(0xFF297D70);
const canvas=Color(0xFFF5F7F3);
const muted=Color(0xFF62746F);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db=LedgerDatabase();
  try { await db.open(); runApp(LedgerApp(db)); }
  catch(e) { runApp(MaterialApp(home:Scaffold(body:Center(child:Padding(padding:const EdgeInsets.all(24),child:Text('数据库打开失败：$e')))))); }
}

class LedgerApp extends StatelessWidget {
  final LedgerStore db;
  const LedgerApp(this.db,{super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title:'日常账本', debugShowCheckedModeBanner:false,
    locale:const Locale('zh','CN'), supportedLocales:const [Locale('zh','CN'),Locale('en','US')],
    localizationsDelegates:GlobalMaterialLocalizations.delegates,
    theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:accent,
      surface:canvas,brightness:Brightness.light),scaffoldBackgroundColor:canvas,
      appBarTheme:const AppBarTheme(backgroundColor:canvas,foregroundColor:ink,elevation:0),
      inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:Colors.white,
        border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none))),
    home:Home(db),
  );
}

class Home extends StatefulWidget {
  final LedgerStore db;
  const Home(this.db,{super.key});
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
  @override void initState(){super.initState();period=LedgerPeriod('年',DateTime.now());_load();}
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
      useSafeArea:true,builder:(c)=>Editor(data!.categories,initial:initial,initialDate:date,entries:data!.entries));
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
      fileNameOverrides:[name],text:'日常账本 Excel 备份');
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
  Future<void> configureCloud() async => action(()async{
    final (url,token)=await CloudBackup.config();
    final a=TextEditingController(text:url),b=TextEditingController(text:token);
    if(!mounted){a.dispose();b.dispose();return;}
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:const Text('云端备份连接'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('仅配置自己部署的 HTTPS Worker；令牌保存在手机安全存储中。'),
        const SizedBox(height:12),TextField(controller:a,decoration:const InputDecoration(labelText:'Worker 地址'),keyboardType:TextInputType.url),
        const SizedBox(height:12),TextField(controller:b,obscureText:true,decoration:const InputDecoration(labelText:'私有访问令牌')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('取消')),
        FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('保存'))]));
    final u=a.text,t=b.text;a.dispose();b.dispose();
    if(ok==true){await CloudBackup.configure(u,t);notice('配置已保存');}
  });
  Future<void> checkUpdate() async => action(()async {
    final manifest=await AppUpdater.check();
    if(!manifest.newerThan(await AppUpdater.installedCode())){notice('当前已是最新版本');return;}
    if(!mounted)return;
    final ok=await confirm('发现新版本 ${manifest.version}',
      '${manifest.tag} · ${(manifest.size/1024/1024).toStringAsFixed(1)} MB\n${manifest.notes}\n下载后验证 SHA-1、SHA-256 与 Android 签名，再由系统确认安装。建议先导出备份。');
    if(!ok)return;
    final status=await AppUpdater.downloadAndInstall(manifest,onProgress:(value){
      if(mounted)setState(()=>updateProgress=value);
    });
    if(mounted)setState(()=>updateProgress=null);
    if(status=='permission_required'){notice('请允许本应用安装未知应用，然后返回重新检查更新');}
    else if(status=='installer_opened'){notice('已打开 Android 安装确认页面');}
    else{notice('更新安装状态：$status');}
  });
  double? updateProgress;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar:AppBar(title:Text(kIsWeb?'日常账本 · 预览':['日常账本','账单明细','收支日历','预算管理','数据与备份'][page],style:const TextStyle(fontWeight:FontWeight.w700)),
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
        backgroundColor:ink,foregroundColor:Colors.white,onPressed:busy?null:()=>edit(null,page==2?selectedDay:null),
        icon:const Icon(Icons.add),label:const Text('记一笔')):null,
      bottomNavigationBar:NavigationBar(backgroundColor:Colors.white,selectedIndex:page,
        indicatorColor:const Color(0xFFD5E9E3),onDestinationSelected:(v)=>setState(()=>page=v),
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
        const SizedBox(width:12),DropdownButton<String>(value:period.kind,
          items:['周','月','年'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
          onChanged:(v){if(v!=null)setState(()=>period=LedgerPeriod(v,period.anchor));}),
      ]),
      const SizedBox(height:8),
      Row(children:[
        IconButton(tooltip:'上一周期',onPressed:()=>setState(()=>period=period.shift(-1)),icon:const Icon(Icons.chevron_left)),
        Expanded(child:Text(period.label,textAlign:TextAlign.center,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w600))),
        IconButton(tooltip:'下一周期',onPressed:()=>setState(()=>period=period.shift(1)),icon:const Icon(Icons.chevron_right)),
      ]),
      Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(color:ink,borderRadius:BorderRadius.circular(24)),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('累计${type=='expense'?'支出':'收入'}',style:const TextStyle(color:Color(0xFFC1DAD2),fontSize:14)),
          const SizedBox(height:6),
          Text('¥ ${money(total)}',style:const TextStyle(color:Colors.white,fontSize:34,fontWeight:FontWeight.w700)),
          const SizedBox(height:12),
          Text('${rows.length} 个分类${annual>0?' · 含历史汇总 ¥${money(annual)}':''}',style:const TextStyle(color:Color(0xFFD1E3DC),fontSize:13)),
        ])),
      if(other&&type=='expense') Padding(padding:const EdgeInsets.fromLTRB(2,14,2,0),child:Text(
        period.kind=='年'?'历史汇总来自原账本，仅计入年度统计；不含逐笔日期。':'原账本年度汇总不能拆分到月份或周；此处只统计已录入的明细。',
        style:const TextStyle(fontSize:12,color:muted))),
      const SizedBox(height:12),
      SegmentedButton<bool>(segments:const [ButtonSegment(value:false,label:Text('趋势')),ButtonSegment(value:true,label:Text('占比'))],
        selected:{showDistribution},showSelectedIcon:false,onSelectionChanged:(v)=>setState(()=>showDistribution=v.first)),
      if(showDistribution&&total>0)DistributionRing(rows,total),
      if(showDistribution&&total==0)const Empty(icon:Icons.donut_large,text:'本周期没有可展示的分类数据'),
      if(!showDistribution)TrendBars(trendFor(s,period,type)),
      Padding(padding:const EdgeInsets.fromLTRB(2,20,2,10),child:Row(children:[
        const Expanded(child:Text('分类统计',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold,color:ink))),
        Text('按金额排序',style:TextStyle(color:Colors.grey.shade600,fontSize:12)),
      ])),
      if(rows.isEmpty) const Empty(icon:Icons.bar_chart_rounded,text:'本周期还没有记录。可在备份页导入 Excel 或直接记一笔。'),
      for(final row in rows) InkWell(onTap:()=>setState((){
        recordCategory=row.key;recordType=type;recordPeriod=period;recordScope++;page=1;
      }),borderRadius:BorderRadius.circular(16),child:CategoryRow(name:row.key,cents:row.value,percent:row.value/total*100,max:rows.first.value)),
    ]);
  }

  Widget settings()=>ListView(padding:const EdgeInsets.fromLTRB(18,10,18,30),children:[
    Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:ink,borderRadius:BorderRadius.circular(20)),
      child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Icon(Icons.offline_bolt_outlined,color:Colors.white,size:32),SizedBox(height:10),
        Text('账本保存在本机',style:TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w700)),
        SizedBox(height:4),Text('不用联网也能正常使用。仅在你操作时备份。',style:TextStyle(color:Color(0xFFD1E3DC)))])),
    const SizedBox(height:24),
    const Text('Excel 迁移',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold,color:ink)),
    item(Icons.file_upload_outlined,'导出 / 分享 Excel','保存到手机文件或手动选择云盘',exportWorkbook),
    item(Icons.file_download_outlined,'导入 Excel','验证后确认替换本机账本',importWorkbook),
    const SizedBox(height:18),
    if(!kIsWeb) const Text('私有云备份（可选）',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold,color:ink)),
    if(!kIsWeb) item(Icons.settings_outlined,'配置 R2 连接','需要部署附带的 Cloudflare Worker',configureCloud),
    if(!kIsWeb) item(Icons.cloud_upload_outlined,'手动上传备份','上传完整 Excel 快照',() async {
      if(await confirm('上传备份？','会更新云端最新备份，旧版本仍保留在云端。文件含私人账单，请使用私有存储。')){
        await action(()async{await CloudBackup.upload(LedgerWorkbook.encode(data!));notice('云端备份成功');});
      }
    }),
    if(!kIsWeb) item(Icons.cloud_download_outlined,'从云端恢复','下载后预览数量并确认替换',()=>action(()async{await restore(await CloudBackup.download());})),
    if(!kIsWeb) const SizedBox(height:18),
    if(!kIsWeb) FutureBuilder<String>(future:AppUpdater.installedVersion(),builder:(c,s)=>Text('应用版本 ${s.data??''}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold,color:ink))),
    if(!kIsWeb) item(Icons.system_update_alt,'检查应用更新','从私有 GitHub Release 下载已签名的 APK',checkUpdate),
    if(kIsWeb) const Padding(padding:EdgeInsets.all(12),child:Text('浏览器预览使用模拟数据；刷新页面会重置。云备份和 Android 安装器只在手机端可用。')),
    if(busy) LinearProgressIndicator(value:updateProgress),
  ]);
  Widget item(IconData icon,String title,String sub,VoidCallback f)=>Card(elevation:0,color:Colors.white,child:ListTile(
    leading:Icon(icon,color:accent),title:Text(title),subtitle:Text(sub),trailing:const Icon(Icons.chevron_right),onTap:busy?null:f));
}

class Empty extends StatelessWidget {
  final IconData icon;final String text;const Empty({super.key,required this.icon,required this.text});
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:35,horizontal:10),
    child:Column(children:[Icon(icon,color:muted,size:38),const SizedBox(height:12),Text(text,textAlign:TextAlign.center,style:const TextStyle(color:muted))]));
}

IconData iconFor(String name)=> <String,IconData>{
  '旅行':Icons.flight,'餐饮':Icons.restaurant,'娱乐':Icons.music_note,'交通':Icons.directions_bus,
  '购物':Icons.shopping_bag_outlined,'健身':Icons.fitness_center,'医疗':Icons.medical_services_outlined,
  '对象':Icons.favorite_outline,'零食':Icons.icecream_outlined,'AI':Icons.smart_toy_outlined,
  '居家':Icons.chair_outlined,'服饰':Icons.checkroom,'日用':Icons.cleaning_services_outlined,
  '基金':Icons.show_chart,'礼':Icons.card_giftcard,'数码':Icons.devices_other,'厨房':Icons.soup_kitchen_outlined,
  '生理':Icons.health_and_safety_outlined,'社交':Icons.forum_outlined,'服务':Icons.support_agent,
  '学习':Icons.school_outlined,'宠物':Icons.pets,'发型':Icons.content_cut,'住房':Icons.home_outlined,
  '摄影':Icons.photo_camera_outlined,'学业':Icons.menu_book,'美容':Icons.face_retouching_natural,
  '快递':Icons.local_shipping_outlined,'工作':Icons.work_outline,'亲友':Icons.people_outline,
  '税':Icons.account_balance_outlined,'利息':Icons.percent,'工资':Icons.payments_outlined,
}[name]??Icons.category_outlined;

class CategoryRow extends StatelessWidget{
  final String name;final int cents,max;final double percent;
  const CategoryRow({super.key,required this.name,required this.cents,required this.max,required this.percent});
  @override Widget build(BuildContext context)=>Container(margin:const EdgeInsets.only(bottom:7),
    padding:const EdgeInsets.fromLTRB(12,13,12,13),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16)),
    child:Row(children:[
      Container(width:43,height:43,decoration:BoxDecoration(color:const Color(0xFFE3EFE9),borderRadius:BorderRadius.circular(13)),
        child:Icon(iconFor(name),color:ink,size:23)),
      const SizedBox(width:12),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(name,style:const TextStyle(fontWeight:FontWeight.w600,fontSize:15))),
          Text('¥${money(cents)}',style:const TextStyle(fontSize:15,fontWeight:FontWeight.w600,color:ink))]),
        const SizedBox(height:8),Row(children:[Expanded(child:ClipRRect(borderRadius:BorderRadius.circular(4),
          child:LinearProgressIndicator(minHeight:6,value:cents/max,backgroundColor:const Color(0xFFEEF2EE),color:accent))),
          const SizedBox(width:10),SizedBox(width:46,child:Text('${percent.toStringAsFixed(1)}%',textAlign:TextAlign.right,
            style:const TextStyle(fontSize:12,color:muted)))]),
      ])),
    ]));
}

class Editor extends StatefulWidget{
  final Map<String,List<String>> cats;final LedgerEntry? initial;
  final DateTime? initialDate;
  final List<LedgerEntry> entries;
  const Editor(this.cats,{super.key,this.initial,this.initialDate,this.entries=const []});
  @override State<Editor> createState()=>_EditorState();
}
class _EditorState extends State<Editor>{
  late String type,category;late DateTime date;late TextEditingController amount,note;
  String? error;final random=Random.secure();
  @override void initState(){super.initState();final e=widget.initial;type=e?.type??'expense';
    category=e?.category??((widget.cats[type]?.isNotEmpty??false)?widget.cats[type]!.first:'其他');
    date=e==null?(widget.initialDate??DateTime.now()):DateTime.parse(e.date);
    amount=TextEditingController(text:e==null?'':money(e.cents));note=TextEditingController(text:e?.note??'');}
  @override void dispose(){amount.dispose();note.dispose();super.dispose();}
  Future<void> custom() async {
    final c=TextEditingController();
    final result=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('自定义分类'),
      content:TextField(controller:c,autofocus:true,maxLength:30,decoration:const InputDecoration(hintText:'分类名称')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text.trim()),child:const Text('确认'))]));
    c.dispose();if(result!=null&&result.isNotEmpty&&mounted)setState(()=>category=result);
  }
  void save(){
    final cents=parseMoney(amount.text);
    if(cents==null){setState(()=>error='请输入大于0的金额，最多两位小数');return;}
    final id=widget.initial?.id??List.generate(16,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
    Navigator.pop(context,LedgerEntry(id:id,type:type,category:category,note:note.text.trim(),date:dateKey(date),cents:cents));
  }
  @override Widget build(BuildContext context){
    final cats=<String>{...?widget.cats[type],category};
    final notes=recentNotes(widget.entries,type,category);
    return Padding(padding:EdgeInsets.only(bottom:MediaQuery.of(context).viewInsets.bottom),
      child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(22,18,22,24),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(widget.initial==null?'记一笔':'编辑账单',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:23,color:ink)),
        const SizedBox(height:16),
        SegmentedButton<String>(segments:const [ButtonSegment(value:'expense',label:Text('支出')),ButtonSegment(value:'income',label:Text('收入'))],
          selected:{type},onSelectionChanged:(v)=>setState((){type=v.first;category=(widget.cats[type]?.isNotEmpty??false)?widget.cats[type]!.first:'其他';})),
        const SizedBox(height:14),
        TextField(controller:amount,autofocus:true,keyboardType:const TextInputType.numberWithOptions(decimal:true),style:const TextStyle(fontSize:26,fontWeight:FontWeight.w600),decoration:InputDecoration(labelText:'金额',prefixText:'¥ ',errorText:error)),
        const SizedBox(height:14),
        Row(children:[
          Expanded(child:Text('分类 · $category',style:const TextStyle(fontWeight:FontWeight.w700,color:ink))),
          TextButton.icon(onPressed:custom,icon:const Icon(Icons.add_circle_outline),label:const Text('自定义')),
        ]),
        ConstrainedBox(constraints:const BoxConstraints(maxHeight:230),child:SingleChildScrollView(
          child:Wrap(spacing:7,runSpacing:4,children:[
            for(final c in cats)ChoiceChip(label:Text(c),avatar:Icon(iconFor(c),size:17,color:ink),selected:c==category,
              showCheckmark:false,onSelected:(_)=>setState(()=>category=c)),
          ]),
        )),
        const SizedBox(height:10),
        ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_month_outlined),title:Text(dateKey(date)),trailing:const Icon(Icons.chevron_right),
          onTap:()async{final d=await showDatePicker(context:context,initialDate:date,firstDate:DateTime(1900),lastDate:DateTime(2200));if(d!=null&&mounted)setState(()=>date=d);}),
        TextField(controller:note,maxLength:200,decoration:const InputDecoration(labelText:'备注（选填）')),
        if(notes.isNotEmpty)Wrap(spacing:6,children:[
          for(final n in notes)ActionChip(label:Text(n,maxLines:1,overflow:TextOverflow.ellipsis),
            onPressed:()=>setState(()=>note.text=n)),
        ]),
        const SizedBox(height:12),FilledButton(onPressed:save,style:FilledButton.styleFrom(padding:const EdgeInsets.all(15),backgroundColor:ink),child:const Text('保存到账本')),
      ])));
  }
}
