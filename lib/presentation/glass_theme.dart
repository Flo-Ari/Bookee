part of 'ledger_app.dart';

// Bookee's own quiet, teal-tinted glass design. Keep text contrast independent
// of the decorative backdrop, and avoid blur on repeating list/grid cells.
ThemeData bookeeTheme(Brightness brightness) {
  final dark=brightness==Brightness.dark;
  final scheme=ColorScheme.fromSeed(seedColor:accent,brightness:brightness).copyWith(
    primary:dark?const Color(0xFF9AD6C7):const Color(0xFF246E63),
    onPrimary:dark?const Color(0xFF08392F):Colors.white,
    primaryContainer:dark?const Color(0xFF203E37):const Color(0xFFD9EEE8),
    onPrimaryContainer:dark?const Color(0xFFB8E8DC):const Color(0xFF164D43),
    surface:dark?Colors.black:Colors.white,
    surfaceContainerLowest:dark?Colors.black:Colors.white,
    surfaceContainerLow:dark?const Color(0xFF151C1B):const Color(0xFFF1F7F5),
    surfaceContainer:dark?const Color(0xFF1B2421):const Color(0xFFEDF4F1),
    surfaceContainerHigh:dark?const Color(0xFF222F2B):const Color(0xFFE7F0ED),
    surfaceContainerHighest:dark?const Color(0xFF293632):const Color(0xFFDEEAE6),
    onSurface:dark?const Color(0xFFF2F6F5):const Color(0xFF172522),
    onSurfaceVariant:dark?const Color(0xFFBECBC6):const Color(0xFF4C6059),
    outlineVariant:dark?const Color(0xFF354440):const Color(0xFFD9E5E0),
  );
  final edge=BorderSide(color:scheme.outlineVariant);
  final rounded=RoundedRectangleBorder(borderRadius:BorderRadius.circular(22),side:edge);
  return ThemeData(useMaterial3:true,colorScheme:scheme,scaffoldBackgroundColor:scheme.surface,
    navigationBarTheme:NavigationBarThemeData(backgroundColor:Colors.transparent,indicatorColor:scheme.primaryContainer,elevation:0,height:64),
    appBarTheme:AppBarTheme(backgroundColor:Colors.transparent,foregroundColor:scheme.onSurface,elevation:0,scrolledUnderElevation:0,centerTitle:true),
    inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:scheme.surfaceContainerLow,
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:edge),
      enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:edge),
      focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide(color:scheme.primary))),
    cardTheme:CardThemeData(color:scheme.surfaceContainerLow,elevation:0,shape:rounded),
    dialogTheme:DialogThemeData(backgroundColor:scheme.surfaceContainerLow,surfaceTintColor:Colors.transparent,shape:rounded),
    bottomSheetTheme:BottomSheetThemeData(backgroundColor:scheme.surfaceContainerLow,surfaceTintColor:Colors.transparent,
      shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(26)))),
    popupMenuTheme:PopupMenuThemeData(color:scheme.surfaceContainerLow,surfaceTintColor:Colors.transparent,shape:rounded),
    outlinedButtonTheme:OutlinedButtonThemeData(style:OutlinedButton.styleFrom(
      backgroundColor:scheme.surfaceContainerLow,shape:const StadiumBorder(),side:edge)),
    filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(shape:const StadiumBorder())),
    segmentedButtonTheme:SegmentedButtonThemeData(style:ButtonStyle(
      side:WidgetStatePropertyAll(edge),shape:const WidgetStatePropertyAll(StadiumBorder()))),
    floatingActionButtonTheme:FloatingActionButtonThemeData(backgroundColor:scheme.primary,
      foregroundColor:scheme.onPrimary,shape:const StadiumBorder(),elevation:2),
  );
}

Color glassTileColor(BuildContext context,{bool selected=false}) {
  final scheme=Theme.of(context).colorScheme;
  return selected?scheme.primaryContainer:scheme.surfaceContainerLow.withValues(alpha:.88);
}

BoxDecoration glassDecoration(BuildContext context,{double radius=20,bool selected=false}) {
  final scheme=Theme.of(context).colorScheme;
  final dark=scheme.brightness==Brightness.dark;
  return BoxDecoration(
    borderRadius:BorderRadius.circular(radius),
    gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[
      (selected?scheme.primaryContainer:dark?scheme.surfaceContainerHigh:Colors.white).withValues(alpha:.92),
      (selected?scheme.primaryContainer:scheme.surfaceContainerLow).withValues(alpha:.78),
    ]),
    border:Border.all(color:selected?scheme.primary:scheme.outlineVariant.withValues(alpha:.9)),
  );
}

class GlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding,margin;
  final double radius;
  final bool blur;
  const GlassPanel({super.key,required this.child,this.padding=EdgeInsets.zero,this.margin=EdgeInsets.zero,this.radius=22,this.blur=true});
  @override Widget build(BuildContext context) {
    final content=DecoratedBox(decoration:glassDecoration(context,radius:radius),
      child:Material(type:MaterialType.transparency,child:Padding(padding:padding,child:child)));
    return Padding(padding:margin,child:ClipRRect(borderRadius:BorderRadius.circular(radius),
      child:blur?BackdropFilter(filter:ImageFilter.blur(sigmaX:10,sigmaY:10),child:content):content));
  }
}

class GlassBackdrop extends StatelessWidget {
  final Widget child;
  const GlassBackdrop({super.key,required this.child});
  @override Widget build(BuildContext context)=>Stack(fit:StackFit.expand,children:[
    Positioned.fill(child:IgnorePointer(child:RepaintBoundary(child:CustomPaint(
      painter:_WaterLightPainter(Theme.of(context).brightness==Brightness.dark))))),
    child,
  ]);
}

class _WaterLightPainter extends CustomPainter {
  final bool dark;
  const _WaterLightPainter(this.dark);
  @override void paint(Canvas canvas,Size size) {
    final rect=Offset.zero&size;
    final base=dark?Colors.black:Colors.white;
    final tint=dark?const Color(0xFF12231F):const Color(0xFFE8F4F0);
    canvas.drawRect(rect,Paint()..shader=LinearGradient(begin:Alignment.topRight,end:Alignment.bottomLeft,
      colors:[tint,base,base,tint],stops:const [0,.37,.76,1]).createShader(rect));
    for(var i=0;i<3;i++){
      final y=size.height*(.10+i*.065);
      final path=Path()..moveTo(-20,y)..cubicTo(size.width*.34,y-90,size.width*.60,y+72,size.width+20,y-24);
      canvas.drawPath(path,Paint()..style=PaintingStyle.stroke..strokeWidth=1.5
        ..color=(dark?const Color(0xFF79B8A6):const Color(0xFF95C6B7)).withValues(alpha:dark ? .08 : .15));
    }
  }
  @override bool shouldRepaint(covariant _WaterLightPainter oldDelegate)=>oldDelegate.dark!=dark;
}
