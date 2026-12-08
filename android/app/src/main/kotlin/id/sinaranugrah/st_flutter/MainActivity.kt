package id.sinaranugrah.st_flutter

import android.content.pm.ApplicationInfo
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val securityChannel = "id.sinaranugrah.st_flutter/device_security"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Prevent screenshots and hide sensitive PII/orders in Android Recents switcher.
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, securityChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDeviceSecuritySignals" -> {
                        result.success(
                            mapOf(
                                "isRooted" to hasRootIndicators(),
                                "isDebuggable" to isAppDebuggable(),
                                "hasTestKeys" to hasTestKeys()
                            )
                        )
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasRootIndicators(): Boolean {
        val suPaths = listOf(
            "/system/bin/su",
            "/system/xbin/su",
            "/sbin/su",
            "/system/app/Superuser.apk",
            "/system/app/Magisk.apk",
            "/data/local/su",
            "/data/local/bin/su",
            "/data/local/xbin/su"
        )
        return suPaths.any { File(it).exists() }
    }

    private fun isAppDebuggable(): Boolean {
        return (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
    }

    private fun hasTestKeys(): Boolean {
        val tags = Build.TAGS
        return tags != null && tags.contains("test-keys")
    }
}
