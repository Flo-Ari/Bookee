import 'dart:ui';
import 'package:bookee/infrastructure/update_manifest.dart';
class AppUpdater {
  static bool get isIOS=>false;
  static Future<int> installedCode() async=>1;
  static Future<String> installedVersion() async=>'0.1.0 (浏览器预览)';
  static Future<UpdateManifest?> check() async=>throw UnsupportedError('浏览器预览不执行 Android 更新');
  static Future<String> downloadAndInstall(UpdateManifest manifest,{void Function(double)? onProgress,Rect? shareOrigin}) async=>throw UnsupportedError('浏览器预览不下载 APK');
}
