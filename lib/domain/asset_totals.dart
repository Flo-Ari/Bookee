import 'dart:convert';

/// Independently maintained balances in integer cents, not transaction totals.
class AssetTotals {
  static const preferenceKey='asset_totals_v1';
  static const maxCents=999999999999;
  final int assetCents,liabilityCents;
  const AssetTotals(this.assetCents,this.liabilityCents);
  static const zero=AssetTotals(0,0);
  int get netCents=>assetCents-liabilityCents;

  static int? parseAmount(String input){
    final m=RegExp(r'^(\d{1,10})(?:\.(\d{1,2}))?$').firstMatch(input.trim());
    if(m==null)return null;
    final cents=int.parse(m[1]!)*100+int.parse((m[2]??'').padRight(2,'0'));
    return cents<=maxCents?cents:null;
  }

  static bool valid(int value)=>value>=0&&value<=maxCents;
  String encode(){
    if(!valid(assetCents)||!valid(liabilityCents))throw ArgumentError('资产或负债金额无效');
    return jsonEncode({'assets':assetCents,'liabilities':liabilityCents});
  }
  static AssetTotals decode(String? value){
    if(value==null)return zero;
    final json=jsonDecode(value);
    if(json is! Map<String,dynamic>||json['assets'] is! int||json['liabilities'] is! int||
        !valid(json['assets'] as int)||!valid(json['liabilities'] as int)){
      throw const FormatException('资产数据格式无效');
    }
    return AssetTotals(json['assets'] as int,json['liabilities'] as int);
  }
}
