import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'cloud.dart';
import 'update_manifest.dart';

class AppUpdater {
  static const channel=MethodChannel('pocket_ledger/installer');
  static Future<int> installedCode() async=>int.tryParse((await PackageInfo.fromPlatform()).buildNumber)??0;
  static Future<String> installedVersion() async=>(await PackageInfo.fromPlatform()).version;
  static Future<(Uri,String)> endpoint(String suffix) async {
    final (url,token)=await CloudBackup.config();
    if(url.isEmpty||token.isEmpty)throw StateError('请先配置私有 Worker 连接');
    return (Uri.parse('$url$suffix'),token);
  }
  static Future<UpdateManifest> check() async {
    if(!Platform.isAndroid)throw UnsupportedError('当前仅支持安卓更新');
    final (uri,token)=await endpoint('/update');
    final res=await http.get(uri,headers:{'Authorization':'Bearer $token','Accept':'application/json'}).timeout(const Duration(seconds:25));
    if(res.statusCode!=200)throw StateError('检查更新失败（HTTP ${res.statusCode}）');
    return UpdateManifest.fromJson(jsonDecode(res.body) as Map<String,dynamic>);
  }
  static Future<String> downloadAndInstall(UpdateManifest manifest,{void Function(double)? onProgress}) async {
    if(!manifest.newerThan(await installedCode()))throw StateError('版本号未增加，拒绝安装');
    final (uri,token)=await endpoint('/update/apk?tag=${Uri.encodeQueryComponent(manifest.tag)}&asset=${Uri.encodeQueryComponent(manifest.asset)}');
    final folder=Directory(p.join((await getTemporaryDirectory()).path,'updates'));
    await folder.create(recursive:true);
    final file=File(p.join(folder.path,'pocket-ledger-update.apk'));
    final client=http.Client();
    IOSink? sink;
    try{
      final req=http.Request('GET',uri)..headers['Authorization']='Bearer $token'..followRedirects=false;
      final response=await client.send(req).timeout(const Duration(seconds:30));
      if(response.statusCode!=200)throw StateError('下载失败（HTTP ${response.statusCode}）');
      if(response.contentLength!=null&&response.contentLength!=manifest.size)throw StateError('APK 长度不匹配');
      sink=file.openWrite();var length=0;
      await for(final chunk in response.stream.timeout(const Duration(seconds:60))){
        length+=chunk.length;
        if(length>manifest.size)throw StateError('APK 长度超出清单');
        sink.add(chunk);onProgress?.call(length/manifest.size);
      }
      await sink.close();sink=null;
      if(length!=manifest.size)throw StateError('APK 下载不完整');
      final actualSha256=(await crypto.sha256.bind(file.openRead()).first).toString();
      final actualSha1=(await crypto.sha1.bind(file.openRead()).first).toString();
      if(actualSha256!=manifest.sha256||actualSha1!=manifest.sha1)throw StateError('APK 校验失败，拒绝安装');
      final status=await channel.invokeMethod<String>('installApk',{'path':file.path});
      return status??'unknown';
    }catch(_){if(sink!=null){await sink.close();sink=null;}if(await file.exists())await file.delete();rethrow;}
    finally{client.close();}
  }
}
