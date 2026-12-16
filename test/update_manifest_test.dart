import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/update_manifest.dart';
void main(){
  final payload=<String,dynamic>{'tag':'v0.1.1','version':'0.1.1','versionCode':2,'asset':'pocket-ledger.apk','size':1000,'sha1':List.filled(40,'a').join(),'sha256':List.filled(64,'b').join()};
  test('accept only higher version code',(){
    final m=UpdateManifest.fromJson(payload);expect(m.newerThan(1),true);expect(m.newerThan(2),false);
  });
  test('reject wrong hash, unsafe filename, and excessive downloads',(){
    expect(()=>UpdateManifest.fromJson({...payload,'sha256':'bad'}),throwsFormatException);
    expect(()=>UpdateManifest.fromJson({...payload,'asset':'../foo.apk'}),throwsFormatException);
    expect(()=>UpdateManifest.fromJson({...payload,'size':300*1024*1024}),throwsFormatException);
  });
}
