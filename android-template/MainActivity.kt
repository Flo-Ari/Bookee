package cn.personal.ledger.pocket_ledger

import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.PackageInfo
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pocket_ledger/installer")
            .setMethodCallHandler { call, result ->
                if (call.method != "installApk") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val file = File(call.argument<String>("path") ?: error("Missing path")).canonicalFile
                    val allowed = File(cacheDir, "updates").canonicalFile
                    require(file.parentFile == allowed && file.name == "pocket-ledger-update.apk" && file.isFile) {
                        "APK must come from the private update cache"
                    }
                    verifyUpdate(file)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
                        startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
                        result.success("permission_required")
                        return@setMethodCallHandler
                    }
                    val uri = FileProvider.getUriForFile(this, "$packageName.updatefiles", file)
                    val intent = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(uri, "application/vnd.android.package-archive")
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(intent)
                    result.success("installer_opened")
                } catch (e: Exception) {
                    result.error("INSTALL_REJECTED", e.message, null)
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun flags(): Int = if (Build.VERSION.SDK_INT >= 28)
        PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES

    @Suppress("DEPRECATION")
    private fun signers(info: PackageInfo): Set<String> {
        val sigs = if (Build.VERSION.SDK_INT >= 28)
            info.signingInfo?.apkContentsSigners else info.signatures
        return (sigs ?: emptyArray()).map { sig ->
            MessageDigest.getInstance("SHA-256").digest(sig.toByteArray())
                .joinToString("") { "%02x".format(it.toInt() and 0xff) }
        }.toSet()
    }

    @Suppress("DEPRECATION")
    private fun code(info: PackageInfo): Long = if (Build.VERSION.SDK_INT >= 28)
        info.longVersionCode else info.versionCode.toLong()

    @Suppress("DEPRECATION")
    private fun verifyUpdate(file: File) {
        val candidate = packageManager.getPackageArchiveInfo(file.absolutePath, flags()) ?: error("Invalid APK")
        val installed = packageManager.getPackageInfo(packageName, flags())
        require(candidate.packageName == packageName) { "Application ID mismatch" }
        require(code(candidate) > code(installed)) { "Version code must increase" }
        val expected = signers(installed)
        require(expected.isNotEmpty() && expected == signers(candidate)) { "Signing certificate mismatch" }
        // Android PackageInstaller independently verifies the signed APK before installation.
    }
}
