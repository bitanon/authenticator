package dev.bitanon.authenticator

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.os.Build
import android.os.PersistableBundle
import android.os.Bundle
import android.os.SystemClock
import android.view.WindowManager
import java.time.DateTimeException

// FlutterFragmentActivity (instead of FlutterActivity) is required by
// local_auth so the biometric prompt can attach to a FragmentActivity.
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The network time the system already has, so codes stay right when
        // the device clock is off. Android 13 and later; null otherwise.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.bitanon.authenticator/time")
            .setMethodCallHandler { call, result ->
                if (call.method != "networkTime") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                    result.success(null)
                    return@setMethodCallHandler
                }
                try {
                    result.success(SystemClock.currentNetworkTimeClock().millis())
                } catch (_: DateTimeException) {
                    result.success(null)
                }
            }
        // The Android version, so biometric unlock stays off before Android 9,
        // where the secure storage saves the key without a biometric check.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.bitanon.authenticator/device")
            .setMethodCallHandler { call, result ->
                if (call.method == "sdkInt") result.success(Build.VERSION.SDK_INT) else result.notImplemented()
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.bitanon.authenticator/clipboard")
            .setMethodCallHandler { call, result ->
                if (call.method != "copySensitive") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val value = call.arguments as? String
                if (value == null) {
                    result.error("invalid_argument", "Expected text", null)
                    return@setMethodCallHandler
                }
                val clip = ClipData.newPlainText("", value)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    clip.description.extras = PersistableBundle().apply {
                        putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
                    }
                }
                try {
                    getSystemService(ClipboardManager::class.java).setPrimaryClip(clip)
                    result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU)
                } catch (_: RuntimeException) {
                    result.error("copy_failed", "Clipboard unavailable", null)
                }
            }
    }
}
