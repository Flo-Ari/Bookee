import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:share_plus/share_plus.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:bookee/infrastructure/github_update.dart';
import 'package:bookee/infrastructure/update_manifest.dart';

class AppUpdater {
  static bool get isIOS=>Platform.isIOS;
  static const channel=MethodChannel('pocket_ledger/installer');
  static Future<int> installedCode() async=>int.tryParse((await PackageInfo.fromPlatform()).buildNumber)??0;
  static Future<String> installedVersion() async=>(await PackageInfo.fromPlatform()).version;
  static Future<UpdateManifest?> check() async {
    if(!Platform.isAndroid&&!Platform.isIOS)throw UnsupportedError('当前平台不支持更新');
    final client=http.Client();
    try{
      final result=await GithubUpdate(client).latest(ios:isIOS);
      return result?.$1;
    }on TimeoutException{throw StateError('连接更新源超时，请重试');}
    on http.ClientException{throw StateError('无法连接更新源，请检查网络');}
    on SocketException{throw StateError('无法连接更新源，请检查网络');}
    finally{client.close();}
  }
  static Future<bool> validFile(File f,UpdateManifest manifest)async{
    if(!await f.exists()||await f.length()!=manifest.size)return false;
    final actualSha256=(await crypto.sha256.bind(f.openRead()).first).toString();
    return actualSha256==manifest.sha256;
  }
  static Future<String> downloadAndInstall(UpdateManifest manifest,{void Function(double)? onProgress,Rect? shareOrigin}) async {
    if(!manifest.newerThan(await installedCode()))throw StateError('版本号未增加，拒绝安装');
    if(!Platform.isAndroid&&!isIOS)throw UnsupportedError('当前平台不支持安装');
    if(!manifest.asset.endsWith(isIOS?'.ipa':'.apk'))throw const FormatException('安装包平台不匹配');
    final folder=Directory(p.join((await getTemporaryDirectory()).path,'updates'));
    await folder.create(recursive:true);
    final file=File(p.join(folder.path,isIOS?'bookee-${manifest.versionCode}.ipa':'pocket-ledger-update.apk'));
    final client=http.Client();
    IOSink? sink;
    try{
      // If Android just asked for permission, reuse the previously verified download.
      if(!await validFile(file,manifest)){
        final response=await GithubUpdate(client).asset(manifest.tag,manifest.asset);
        if(response.statusCode!=200)throw StateError('下载失败（HTTP ${response.statusCode}）');
        if(response.contentLength!=null&&response.contentLength!=manifest.size)throw StateError('安装包长度不匹配');
        sink=file.openWrite();var length=0;
        await for(final chunk in response.stream.timeout(const Duration(seconds:60))){
          length+=chunk.length;
          if(length>manifest.size)throw StateError('安装包长度超出清单');
          sink.add(chunk);onProgress?.call(length/manifest.size);
        }
        await sink.close();sink=null;
        if(!await validFile(file,manifest))throw StateError('安装包下载不完整或校验失败，拒绝安装');
      }
      onProgress?.call(1);
      if(isIOS){
        final result=await Share.shareXFiles([XFile(file.path,mimeType:'application/octet-stream')],
          sharePositionOrigin:shareOrigin);
        return result.status==ShareResultStatus.dismissed?'cancelled':'ios_shared';
      }
      final status=await channel.invokeMethod<String>('installApk',{'path':file.path});
      return status??'unknown';
    }catch(_){if(sink!=null){await sink.close();sink=null;}if(await file.exists())await file.delete();rethrow;}
    finally{client.close();}
  }
}
