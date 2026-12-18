import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:pocket_ledger/infrastructure/update_manifest.dart';

/// Public APK-only distribution; no device credentials or Worker.
class GithubUpdate {
  static const repo='Flo-Ari/Bookee-Releases';
  static const releasesPage='https://github.com/Flo-Ari/Pocket-Ledger/releases';
  final http.Client client;
  const GithubUpdate(this.client);

  static bool trustedRedirect(Uri uri)=>uri.scheme=='https'&&uri.userInfo.isEmpty&&
    (uri.host=='github.com'||uri.host.endsWith('.github.com')||
     uri.host=='githubusercontent.com'||uri.host.endsWith('.githubusercontent.com'));

  Future<http.StreamedResponse> _get(Uri url,String accept,{bool auth=true}) async{
    final req=http.Request('GET',url)..followRedirects=false;
    req.headers['Accept']=accept;
    if(auth){
      if(url.host!='api.github.com'||url.scheme!='https')throw StateError('不安全的 GitHub API 地址');
      req.headers['X-GitHub-Api-Version']='2022-11-28';
    }
    return client.send(req).timeout(const Duration(seconds:30));
  }

  Future<http.StreamedResponse> asset(String tag,String name) async{
    if(!RegExp(r'^v[0-9]+\.[0-9]+\.[0-9]+([-.][a-zA-Z0-9.-]+)?$').hasMatch(tag)||!RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(name))throw const FormatException('无效的发布资产');
    var uri=Uri.https('github.com','/$repo/releases/download/$tag/$name');
    var response=await _get(uri,'application/octet-stream',auth:false);
    for(var hops=0;hops<4;hops++){
      if(![301,302,303,307,308].contains(response.statusCode)){
        if(response.statusCode!=200){
          await response.stream.drain<void>().timeout(const Duration(seconds:15));
          throw StateError('GitHub 下载失败（HTTP ${response.statusCode}），请检查网络');
        }
        return response;
      }
      final location=response.headers['location'];
      await response.stream.drain<void>().timeout(const Duration(seconds:15));
      if(location==null)throw StateError('GitHub 下载链接缺失');
      uri=uri.resolve(location);
      if(!trustedRedirect(uri))throw StateError('拒绝不可信的 APK 下载地址');
      response=await _get(uri,'application/octet-stream',auth:false);
    }
    await response.stream.drain<void>().timeout(const Duration(seconds:15));
    throw StateError('GitHub 下载重定向次数过多');
  }

  Future<Map<String,dynamic>> _json(http.StreamedResponse response,int limit)async{
    if(response.statusCode!=200){
      await response.stream.drain<void>().timeout(const Duration(seconds:15));
      if(response.statusCode==404)throw StateError('尚无公开正式签名版本，请在发布页登录 GitHub 查看测试版');
      if(response.statusCode==401||response.statusCode==403)throw StateError('GitHub 暂时限制访问，请稍后重试');
      throw StateError('检查 GitHub 更新失败（HTTP ${response.statusCode}）');
    }
    if((response.contentLength??0)>limit)throw const FormatException('更新元数据太大');
    final result=BytesBuilder(copy:false);
    await for(final chunk in response.stream.timeout(const Duration(seconds:25))){
      if(result.length+chunk.length>limit)throw const FormatException('更新元数据太大');
      result.add(chunk);
    }
    final json=jsonDecode(utf8.decode(result.takeBytes()));
    if(json is! Map<String,dynamic>)throw const FormatException('无效的 GitHub 更新数据');
    return json;
  }

  Future<(UpdateManifest,int)> latest() async{
    final release=await _json(await _get(Uri.https('api.github.com','/repos/$repo/releases/latest'),
      'application/vnd.github+json'),1024*1024);
    if(release['draft']!=false||release['prerelease']!=false)throw StateError('没有可用的正式签名版本');
    final assets=release['assets'];
    if(assets is! List)throw const FormatException('更新资产列表无效');
    Map<String,dynamic> find(String name){
      final matches=assets.whereType<Map<String,dynamic>>().where((a)=>a['name']==name).toList();
      if(matches.length!=1)throw StateError('正式版本缺少 $name');
      final a=matches.single;
      if(a['id'] is! int||(a['id'] as int)<=0||a['size'] is! int||(a['size'] as int)<=0)throw const FormatException('更新资产信息无效');
      return a;
    }
    final meta=find('update.json');
    if((meta['size'] as int)>32768)throw const FormatException('更新清单太大');
    final m=UpdateManifest.fromJson(await _json(await asset(release['tag_name'] as String,'update.json'),32768));
    if(m.tag!=release['tag_name'])throw const FormatException('版本标记不一致');
    final apk=find(m.asset);
    if(apk['size']!=m.size)throw const FormatException('安装包长度与清单不一致');
    return (m,apk['id'] as int);
  }
}
