import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:pocket_ledger/infrastructure/update_manifest.dart';

/// The public distribution repo contains APKs and update metadata only.
/// A private repo is never accessed with an embedded token. Its authenticated
/// browser release page is the fallback when anonymous distribution is absent.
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
    return client.send(req).timeout(const Duration(seconds:15));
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

  Future<Object?> _json(http.StreamedResponse response,int limit)async{
    if(response.statusCode!=200){
      await response.stream.drain<void>().timeout(const Duration(seconds:15));
      throw StateError('GitHub 更新请求失败（HTTP ${response.statusCode}）');
    }
    if((response.contentLength??0)>limit)throw const FormatException('更新元数据太大');
    final result=BytesBuilder(copy:false);
    await for(final chunk in response.stream.timeout(const Duration(seconds:15))){
      if(result.length+chunk.length>limit)throw const FormatException('更新元数据太大');
      result.add(chunk);
    }
    return jsonDecode(utf8.decode(result.takeBytes()));
  }

  /// Includes every published release (including alpha/beta/RC). Drafts are
  /// not releases. VersionCode, rather than GitHub's stable-only /latest or
  /// release creation date, determines the newest installable package.
  /// A null result means the authenticated browser route is needed.
  Future<(UpdateManifest,int)?> latest() async{
    http.StreamedResponse response;
    try{
      response=await _get(Uri.https('api.github.com','/repos/$repo/releases',{'per_page':'20'}),
        'application/vnd.github+json');
    }on TimeoutException{return null;}
    on http.ClientException{return null;}
    if([401,403,404,429].contains(response.statusCode)||response.statusCode>=500){
      await response.stream.drain<void>().timeout(const Duration(seconds:15));
      return null;
    }
    final list=await _json(response,2*1024*1024);
    if(list is! List)throw const FormatException('无效的 GitHub 版本列表');
    (UpdateManifest,int)? best;
    for(final release in list.whereType<Map<String,dynamic>>()){
      if(release['draft']!=false)continue;
      final assets=release['assets'], tag=release['tag_name'];
      if(assets is! List||tag is! String)continue;
      Map<String,dynamic>? find(String name){
        final matches=assets.whereType<Map<String,dynamic>>().where((a)=>a['name']==name).toList();
        if(matches.length!=1)return null;
        final a=matches.single;
        if(a['id'] is! int||(a['id'] as int)<=0||a['size'] is! int||(a['size'] as int)<=0)return null;
        return a;
      }
      final meta=find('update.json');
      if(meta==null)continue; // legacy/manual packages remain visible in the browser
      if((meta['size'] as int)>32768)throw const FormatException('更新清单太大');
      final json=await _json(await asset(tag,'update.json'),32768);
      if(json is! Map<String,dynamic>)throw const FormatException('无效的更新清单');
      final m=UpdateManifest.fromJson(json);
      if(m.tag!=tag)throw const FormatException('版本标记不一致');
      final apk=find(m.asset);
      if(apk==null||apk['size']!=m.size)throw const FormatException('安装包与清单不一致');
      if(best==null||m.versionCode>best.$1.versionCode)best=(m,apk['id'] as int);
    }
    return best;
  }
}
