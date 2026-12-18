import 'package:flutter_test/flutter_test.dart';
import 'package:bookee/update_manifest.dart';
void main(){
  final payload=<String,dynamic>{'tag':'v0.1.1','version':'0.1.1','versionCode':2,'asset':'pocket-ledger.apk','size':1000,'sha1':List.filled(40,'a').join(),'sha256':List.filled(64,'b').join()};
  test('accept only higher version code',(){
    final m=UpdateManifest.fromJson(payload);expect(m.newerThan(1),true);expect(m.newerThan(2),false);
  });
  test('iOS manifest cannot be installed as APK and vice versa',(){
    final ipa={...payload,'asset':'bookee.ipa'};
    expect(UpdateManifest.fromJson(ipa,ios:true).asset,'bookee.ipa');
    expect(()=>UpdateManifest.fromJson(ipa),throwsFormatException);
    expect(()=>UpdateManifest.fromJson(payload,ios:true),throwsFormatException);
  });
  test('reject wrong hash, unsafe filename, and excessive downloads',(){
    expect(()=>UpdateManifest.fromJson({...payload,'sha256':'bad'}),throwsFormatException);
    expect(()=>UpdateManifest.fromJson({...payload,'asset':'../foo.apk'}),throwsFormatException);
    expect(()=>UpdateManifest.fromJson({...payload,'size':300*1024*1024}),throwsFormatException);
  });
}
