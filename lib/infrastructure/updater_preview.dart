import 'package:pocket_ledger/infrastructure/update_manifest.dart';
class AppUpdater {
  static Future<void> openReleases()async=>throw UnsupportedError('浏览器预览不打开发布页');
  static Future<int> installedCode() async=>1;
  static Future<String> installedVersion() async=>'0.1.0 (浏览器预览)';
  static Future<UpdateManifest?> check() async=>throw UnsupportedError('浏览器预览不执行 Android 更新');
  static Future<String> downloadAndInstall(UpdateManifest manifest,{void Function(double)? onProgress}) async=>throw UnsupportedError('浏览器预览不下载 APK');
}
