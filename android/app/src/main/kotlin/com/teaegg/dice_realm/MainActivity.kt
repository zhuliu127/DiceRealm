package com.teaegg.dice_realm

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * MainActivity —— 提供 Android 多播锁与应用内更新安装通道。
 *
 * 1. `dice_realm/multicast`：Android WiFi 省电模式会丢弃广播/多播包，需借由
 *    MulticastLock（不做引用计数，Dart 侧已管理层级）保证局域网搜房正常。
 * 2. `dice_realm/app_update`：为 `lib/net/apk_installer.dart` 提供系统安装器
 *    调起、未知来源安装权限检查与设置页/网页跳转能力。
 */
class MainActivity : FlutterActivity() {

    private var multicastLock: WifiManager.MulticastLock? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "acquire" -> result.success(acquireLock())
                    "release" -> {
                        releaseLock()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canRequestInstall" -> result.success(canRequestInstall())
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        result.success(if (path.isNullOrBlank()) false else installApk(path))
                    }
                    "openUnknownSourcesSettings" -> result.success(openUnknownSourcesSettings())
                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        result.success(if (url.isNullOrBlank()) false else openUrl(url))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        // Activity 销毁时一定要放：留一层锁会让系统持续不允许省电，白耗电。
        releaseLock()
        super.onDestroy()
    }

    private fun acquireLock(): Boolean {
        multicastLock?.let { return true } // 已经持有
        return try {
            val wifi = applicationContext
                .getSystemService(Context.WIFI_SERVICE) as? WifiManager
                ?: return false
            val lock = wifi.createMulticastLock(LOCK_TAG)
            // Dart 侧已有引用计数，这里不再叠加。
            lock.setReferenceCounted(false)
            lock.acquire()
            multicastLock = lock
            true
        } catch (e: Exception) {
            // 权限缺失或 WiFi 未开：静默降级。
            // 广播可能收不到，但建房/加入不能因此失败（手输地址始终可用）。
            false
        }
    }

    private fun releaseLock() {
        try {
            multicastLock?.release()
        } catch (_: Exception) {
            // 已释放过，忽略。
        }
        multicastLock = null
    }

    private fun canRequestInstall(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            packageManager.canRequestPackageInstalls()
        } else {
            true
        }
    }

    private fun installApk(filePath: String): Boolean {
        return try {
            val src = File(filePath)
            if (!src.exists() || !src.isFile) return false
            if (!canRequestInstall()) return false

            val authority = "$packageName.fileprovider"
            val uri = try {
                FileProvider.getUriForFile(this, authority, src)
            } catch (_: IllegalArgumentException) {
                // 若 Dart 临时目录落在 FileProvider 配置路径之外，复制到 cacheDir/updates 再暴露
                val updatesDir = File(cacheDir, "updates").apply { mkdirs() }
                val safeName = src.name.ifBlank { "update.apk" }
                val target = File(updatesDir, safeName)
                src.copyTo(target, overwrite = true)
                FileProvider.getUriForFile(this, authority, target)
            }

            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openUnknownSourcesSettings(): Boolean {
        return try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName")
                )
            } else {
                Intent(Settings.ACTION_SECURITY_SETTINGS)
            }.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openUrl(rawUrl: String): Boolean {
        return try {
            val uri = Uri.parse(rawUrl)
            val scheme = uri.scheme?.lowercase()
            if (scheme != "http" && scheme != "https") return false
            val intent = Intent(Intent.ACTION_VIEW, uri)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    companion object {
        private const val CHANNEL = "dice_realm/multicast"
        private const val UPDATE_CHANNEL = "dice_realm/app_update"
        private const val LOCK_TAG = "dice_realm_lan"
    }
}
