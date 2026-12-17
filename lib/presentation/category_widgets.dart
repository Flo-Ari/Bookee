part of 'ledger_app.dart';

const categoryIcons=<String,IconData>{
  'category':Icons.category_outlined,'food':Icons.restaurant,'travel':Icons.flight,'music':Icons.music_note,
  'bus':Icons.directions_bus,'bag':Icons.shopping_bag_outlined,'fitness':Icons.fitness_center,'medical':Icons.medical_services_outlined,
  'heart':Icons.favorite_outline,'snack':Icons.icecream_outlined,'ai':Icons.smart_toy_outlined,'chair':Icons.chair_outlined,
  'clothes':Icons.checkroom,'clean':Icons.cleaning_services_outlined,'invest':Icons.show_chart,'gift':Icons.card_giftcard,
  'devices':Icons.devices_other,'kitchen':Icons.soup_kitchen_outlined,'health':Icons.health_and_safety_outlined,'chat':Icons.forum_outlined,
  'service':Icons.support_agent,'school':Icons.school_outlined,'pet':Icons.pets,'hair':Icons.content_cut,'home':Icons.home_outlined,
  'camera':Icons.photo_camera_outlined,'book':Icons.menu_book,'beauty':Icons.face_retouching_natural,'delivery':Icons.local_shipping_outlined,
  'work':Icons.work_outline,'people':Icons.people_outline,'bank':Icons.account_balance_outlined,'percent':Icons.percent,
  'salary':Icons.payments_outlined,'coffee':Icons.coffee,'car':Icons.directions_car,'bicycle':Icons.pedal_bike,
  'game':Icons.sports_esports,'movie':Icons.movie_outlined,'phone':Icons.phone_android,'internet':Icons.wifi,
  'electric':Icons.bolt,'water':Icons.water_drop_outlined,'ticket':Icons.confirmation_number_outlined,'wallet':Icons.account_balance_wallet_outlined,
  'star':Icons.star_outline,'refund':Icons.replay,'bonus':Icons.emoji_events_outlined,'savings':Icons.savings_outlined,'plant':Icons.spa_outlined,
};
const defaultIcons={'旅行':'travel','餐饮':'food','娱乐':'music','交通':'bus','购物':'bag','健身':'fitness','医疗':'medical','对象':'heart',
  '零食':'snack','AI':'ai','居家':'chair','服饰':'clothes','日用':'clean','基金':'invest','礼':'gift','数码':'devices','厨房':'kitchen',
  '生理':'health','社交':'chat','服务':'service','学习':'school','宠物':'pet','发型':'hair','住房':'home','摄影':'camera','学业':'book',
  '美容':'beauty','快递':'delivery','工作':'work','亲友':'people','税':'bank','利息':'percent','工资':'salary','奖金':'bonus','退款':'refund','兼职':'work'};
String defaultIcon(String name)=>defaultIcons[name]??'category';
IconData iconFor(String name,[String? icon])=>categoryIcons[icon??defaultIcon(name)]??Icons.category_outlined;

class CategoryDialog extends StatefulWidget {
  final String? name;
  final String icon;
  final List<String> existing;
  const CategoryDialog({super.key,this.name,required this.icon,required this.existing});
  @override State<CategoryDialog> createState()=>_CategoryDialogState();
}
class _CategoryDialogState extends State<CategoryDialog>{
  late final TextEditingController controller=TextEditingController(text:widget.name??'');
  late String selected=categoryIcons.containsKey(widget.icon)?widget.icon:'category';
  String? error;
  @override void dispose(){controller.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(
    title:Text(widget.name==null?'自定义分类':'编辑分类'),
    content:SizedBox(width:320,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:controller,maxLength:30,decoration:InputDecoration(labelText:'分类名称',errorText:error)),
      SizedBox(height:220,child:GridView.count(crossAxisCount:5,mainAxisSpacing:5,crossAxisSpacing:5,children:[
        for(final e in categoryIcons.entries)Tooltip(message:e.key,child:InkWell(
          onTap:()=>setState(()=>selected=e.key),borderRadius:BorderRadius.circular(12),
          child:DecoratedBox(decoration:BoxDecoration(
            color:selected==e.key?Theme.of(context).colorScheme.primaryContainer:Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius:BorderRadius.circular(12)),child:Icon(e.value,size:25))))
      ])),
    ]))),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('取消')),
      FilledButton(onPressed:(){
        final name=controller.text.trim();
        if(name.isEmpty||name.length>30){setState(()=>error='请输入 1–30 个字符');return;}
        if(name!=widget.name&&widget.existing.contains(name)){setState(()=>error='名称已存在');return;}
        Navigator.pop(context,(name,selected));
      },child:const Text('保存'))],
  );
}

/// Popover opens beneath its trigger rather than expanding to a full-width dropdown.
class CompactChoice<T> extends StatelessWidget {
  final T value;
  final List<T> values;
  final String Function(T) label;
  final IconData? Function(T)? icon;
  final ValueChanged<T> onChange;
  const CompactChoice({super.key,required this.value,required this.values,required this.label,required this.onChange,this.icon});
  @override Widget build(BuildContext context)=>Builder(builder:(anchor)=>OutlinedButton(
    onPressed:()async{
      final box=anchor.findRenderObject() as RenderBox;
      final overlay=Overlay.of(anchor).context.findRenderObject() as RenderBox;
      final p=box.localToGlobal(Offset(0,box.size.height+6),ancestor:overlay);
      final width=min(184.0,overlay.size.width-24);
      final left=(p.dx+(box.size.width-width)/2).clamp(12.0,max(12.0,overlay.size.width-width-12)).toDouble();
      final picked=await showMenu<T>(context:anchor,position:RelativeRect.fromLTRB(left,p.dy,overlay.size.width-left-width,0),
        constraints:BoxConstraints.tightFor(width:width),items:[
          for(final v in values)PopupMenuItem<T>(value:v,child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
            if(icon?.call(v)!=null)...[Icon(icon!(v),size:18),const SizedBox(width:8)],
            Flexible(child:Text(label(v),textAlign:TextAlign.center,maxLines:1,overflow:TextOverflow.ellipsis)),
          ]))
        ]);
      if(picked!=null&&anchor.mounted)onChange(picked);
    },child:Row(mainAxisSize:MainAxisSize.min,mainAxisAlignment:MainAxisAlignment.center,children:[
      if(icon?.call(value)!=null)...[Icon(icon!(value),size:18),const SizedBox(width:6)],
      Flexible(child:Text(label(value),maxLines:1,overflow:TextOverflow.ellipsis)),const Icon(Icons.arrow_drop_down),
    ])));
}

class CloudConfigDialog extends StatefulWidget{
  final String url,token;
  const CloudConfigDialog(this.url,this.token,{super.key});
  @override State<CloudConfigDialog> createState()=>_CloudConfigDialogState();
}
class _CloudConfigDialogState extends State<CloudConfigDialog>{
  late final a=TextEditingController(text:widget.url),b=TextEditingController(text:widget.token);
  @override void dispose(){a.dispose();b.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(title:const Text('Cloudflare'),
    content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:a,decoration:const InputDecoration(labelText:'Worker 地址'),keyboardType:TextInputType.url),
      const SizedBox(height:12),TextField(controller:b,obscureText:true,decoration:const InputDecoration(labelText:'私有访问令牌')),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('取消')),
      FilledButton(onPressed:()=>Navigator.pop(context,(a.text,b.text)),child:const Text('保存'))]);
}
