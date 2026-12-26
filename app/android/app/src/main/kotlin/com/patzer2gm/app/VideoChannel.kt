package com.patzer2gm.app

import android.app.Activity
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/** Video yasash, ulashish va galereyaga saqlash. */
class VideoChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val worker = Executors.newSingleThreadExecutor()
    private var encoder: VideoEncoder? = null

    init {
        MethodChannel(messenger, "patzer2gm/video").setMethodCallHandler { call, result ->
            if (call.method == "share") {
                try {
                    share(File(call.arguments as String))
                    result.success(null)
                } catch (e: Exception) {
                    result.error("video", e.message, null)
                }
                return@setMethodCallHandler
            }
            // Kodlash ekranni to'xtatmasin.
            worker.execute {
                val answer = runCatching { handle(call) }
                activity.runOnUiThread {
                    answer.fold(
                        { if (it === unknown) result.notImplemented() else result.success(it) },
                        { result.error("video", it.message, null) },
                    )
                }
            }
        }
    }

    private fun handle(call: MethodCall): Any? {
        when (call.method) {
            "start" -> {
                encoder?.cancel()
                encoder = null
                encoder = VideoEncoder(
                    call.argument<String>("path")!!,
                    call.argument<Int>("width")!!,
                    call.argument<Int>("height")!!,
                    call.argument<Int>("fps")!!,
                    call.argument<ByteArray>("sound")
                        ?.let { SoundTrack(it, call.argument<Int>("soundRate")!!) },
                )
            }
            "frame" -> encoder!!.add(call.argument<ByteArray>("rgba")!!, call.argument<Int>("repeat")!!)
            "finish" -> encoder!!.let {
                encoder = null
                it.finish()
            }
            "cancel" -> {
                encoder?.cancel()
                encoder = null
            }
            "save" -> return save(File(call.arguments as String))
            else -> return unknown
        }
        return null
    }

    private fun share(file: File) {
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.video", file)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "video/mp4"
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newRawUri(null, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        activity.startActivity(Intent.createChooser(send, null))
    }

    private fun save(file: File): Boolean {
        // Eskiroq tizimda buning uchun xotira ruxsati kerak bo'lardi.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val resolver = activity.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Video.Media.DISPLAY_NAME, file.name)
            put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
            put(MediaStore.Video.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MOVIES}/Patzer2GM")
            put(MediaStore.Video.Media.IS_PENDING, 1)
        }
        val uri = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)
            ?: error("Galereya ochilmadi")
        try {
            resolver.openOutputStream(uri)!!.use { output ->
                file.inputStream().use { it.copyTo(output) }
            }
            values.clear()
            values.put(MediaStore.Video.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
        return true
    }

    private companion object {
        val unknown = Any()
    }
}
