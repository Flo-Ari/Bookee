import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class CloudBackup {
  static const _store=FlutterSecureStorage();
  static const _maxSize=20*1024*1024;
  static Future<(String,String)> config() async => (
    await _store.read(key:'backup_url')??'',
    await _store.read(key:'backup_token')??'',
  );
  static Future<void> configure(String url,String token) async {
    final uri=Uri.tryParse(url.trim());
    if(uri==null||uri.scheme!='https'||uri.host.isEmpty||uri.userInfo.isNotEmpty||uri.hasQuery||uri.hasFragment) {
      throw const FormatException('请输入不含查询参数的 HTTPS Worker 地址');
    }
    if(token.trim().length<32) throw const FormatException('令牌至少32字符');
    await _store.write(key:'backup_url',value:url.trim().replaceFirst(RegExp(r'/+$'),''));
    await _store.write(key:'backup_token',value:token.trim());
  }
  static Future<(Uri,String)> _request() async {
    final (url,token)=await config();
    if(url.isEmpty||token.isEmpty) throw StateError('请先配置云端备份');
    return (Uri.parse('$url/backup'),token);
  }
  static Future<void> upload(Uint8List bytes) async {
    if(bytes.length>_maxSize) throw StateError('备份超过20 MB');
    final (url,token)=await _request();
    final response=await http.put(url,headers:{
      'Authorization':'Bearer $token',
      'Content-Type':'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    },body:bytes).timeout(const Duration(seconds:45));
    if(response.statusCode!=201) throw StateError('上传失败（HTTP ${response.statusCode}）');
  }
  static Future<Uint8List> download() async {
    final (url,token)=await _request();
    final response=await http.get(url,headers:{'Authorization':'Bearer $token'}).timeout(const Duration(seconds:45));
    if(response.statusCode!=200) throw StateError('下载失败（HTTP ${response.statusCode}）');
    if(response.bodyBytes.length>_maxSize) throw StateError('备份超过20 MB');
    return response.bodyBytes;
  }
}
