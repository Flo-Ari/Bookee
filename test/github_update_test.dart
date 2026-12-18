import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:bookee/infrastructure/github_update.dart';

Map<String,dynamic> release(String tag,{bool draft=false,bool pre=false,bool manifest=true})=>{
  'tag_name':tag,'draft':draft,'prerelease':pre,
  'assets':[
    if(manifest){'name':'update.json','id':1,'size':200},
    {'name':'bookee.apk','id':2,'size':100},
  ],
};
Map<String,dynamic> manifest(String tag,int code)=>{
  'tag':tag,'version':tag.substring(1),'versionCode':code,'asset':'bookee.apk',
  'size':100,'sha256':List.filled(64,'a').join(),'notes':'',
};

void main(){
  test('select prerelease by versionCode, not stable-only or release order',()async{
    final client=MockClient((request)async{
      expect(request.headers.containsKey('Authorization'),false);
      final path=request.url.path;
      if(path=='/repos/Flo-Ari/bookee/releases'){
        return http.Response(jsonEncode([
          release('v0.1.2'),
          release('v0.1.4-alpha.1',draft:true,pre:true),
          release('v0.1.3-alpha.1',pre:true),
          release('v0.1.0-alpha.3',pre:true,manifest:false),
        ]),200);
      }
      expect(path.endsWith('/update.json'),true);
      if(path.contains('v0.1.3-alpha.1'))return http.Response(jsonEncode(manifest('v0.1.3-alpha.1',6)),200);
      expect(path.contains('v0.1.2'),true);
      return http.Response(jsonEncode(manifest('v0.1.2',5)),200);
    });
    final result=await GithubUpdate(client).latest();
    expect(result?.$1.tag,'v0.1.3-alpha.1');
    expect(result?.$1.versionCode,6);
  });
  test('iOS uses its own manifest and ignores Android-only releases',()async{
    final client=MockClient((request)async{
      if(request.url.host=='api.github.com')return http.Response(jsonEncode([
        release('v0.1.9'),
        {'tag_name':'v0.1.10','draft':false,'assets':[
          {'name':'ios-update.json','id':3,'size':200},
          {'name':'bookee.ipa','id':4,'size':100},
        ]},
      ]),200);
      expect(request.url.path.endsWith('/ios-update.json'),true);
      return http.Response(jsonEncode({...manifest('v0.1.10',13),'asset':'bookee.ipa'}),200);
    });
    final result=await GithubUpdate(client).latest(ios:true);
    expect(result?.$1.asset,'bookee.ipa');expect(result?.$1.versionCode,13);
  });
  test('unavailable distribution reports an error, without opening a browser',()async{
    for(final status in [401,403,404,429,503]){
      await expectLater(GithubUpdate(MockClient((_)async=>http.Response('',status))).latest(),throwsStateError);
    }
    expect(await GithubUpdate(MockClient((_)async=>http.Response('[]',200))).latest(),isNull);
  });
  test('invalid manifest is rejected instead of allowing unsafe installation',()async{
    final client=MockClient((r)async=>r.url.host=='api.github.com'
      ?http.Response(jsonEncode([release('v0.1.3-alpha.1',pre:true)]),200)
      :http.Response(jsonEncode({...manifest('v0.1.3-alpha.1',6),'sha256':'invalid'}),200));
    await expectLater(GithubUpdate(client).latest(),throwsFormatException);
  });
}
