package com.patzer2gm.app

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Tahlilning borishi. Bildirishnomada faqat ilova ko'rinmay turganda chiqadi. */
class BackgroundChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "patzer2gm/background")
    private var work: Work? = null
    private var visible = true

    init {
        channel.setMethodCallHandler(::handle)
        AnalysisService.onStop = { channel.invokeMethod("stop", null) }
    }

    fun onVisible(value: Boolean) {
        visible = value
        if (visible) {
            AnalysisService.hide(activity)
            AnalysisService.clearNote(activity)
        } else {
            work?.let { AnalysisService.show(activity, it) }
        }
    }

    /** Ilova yopilsa, dvijok ham to'xtaydi. */
    fun close() {
        channel.setMethodCallHandler(null)
        AnalysisService.onStop = null
        AnalysisService.hide(activity)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "load" -> return result.success(true)
            "ask" -> askPermission()
            "show" -> {
                val shown = Work(
                    title = call.argument("title") ?: "",
                    text = call.argument("text") ?: "",
                    progress = call.argument("progress") ?: 0,
                    stop = call.argument("stop") ?: "",
                    channel = call.argument("channel") ?: "",
                )
                work = shown
                if (!visible) AnalysisService.show(activity, shown)
            }
            "end" -> {
                val last = work
                work = null
                AnalysisService.hide(activity)
                val title = call.argument<String>("title")
                if (!visible && last != null && title != null) {
                    AnalysisService.note(activity, last.channel, title, call.argument("text") ?: "")
                }
            }
            else -> return result.notImplemented()
        }
        result.success(null)
    }

    /** Rad etilsa ham tahlil davom etadi, faqat bildirishnoma ko'rinmaydi. */
    private fun askPermission() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        val permission = Manifest.permission.POST_NOTIFICATIONS
        if (activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) return
        activity.requestPermissions(arrayOf(permission), PERMISSION_REQUEST)
    }

    private companion object {
        const val PERMISSION_REQUEST = 41
    }
}

class Work(
    val title: String,
    val text: String,
    /** 0..1000 */
    val progress: Int,
    val stop: String,
    val channel: String,
)
