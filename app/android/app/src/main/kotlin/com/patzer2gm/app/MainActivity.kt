package com.patzer2gm.app

import android.app.ActivityManager
import android.content.Intent
import android.os.BatteryManager
import android.os.StatFs
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var background: BackgroundChannel? = null
    private var news: NewsChannel? = null

    override fun onStart() {
        super.onStart()
        background?.onVisible(true)
    }

    override fun onStop() {
        super.onStop()
        background?.onVisible(false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        news?.onNewIntent(intent)
    }

    override fun onDestroy() {
        background?.close()
        background = null
        news?.close()
        news = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        VideoChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        background = BackgroundChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        news = NewsChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "patzer2gm/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(deviceStatus())
                    "keepScreenOn" -> {
                        if (call.arguments == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun deviceStatus(): Map<String, Any?> {
        val battery = getSystemService(BatteryManager::class.java)
        val level = battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        val memory = ActivityManager.MemoryInfo()
        getSystemService(ActivityManager::class.java).getMemoryInfo(memory)
        return mapOf(
            "battery" to level.takeIf { it in 0..100 },
            "charging" to battery.isCharging,
            "freeBytes" to StatFs(filesDir.path).availableBytes,
            "memoryBytes" to memory.totalMem,
        )
    }
}
