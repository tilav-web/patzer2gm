package com.patzer2gm.app

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.nio.ByteBuffer

/** RGBA kadrlardan H.264 MP4 yasaydi. Barcha chaqiruvlar bitta oqimda. */
class VideoEncoder(
    private val path: String,
    private val width: Int,
    private val height: Int,
    private val fps: Int,
    private val sound: SoundTrack?,
) {
    private val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
    private var muxer: MediaMuxer? = null
    private val info = MediaCodec.BufferInfo()
    private var track = -1
    private var soundTrack = -1
    private var frames = 0L
    private val luma = ByteArray(width * height)
    private val blue = ByteArray(width * height / 4)
    private val red = ByteArray(width * height / 4)

    init {
        try {
            val format = MediaFormat.createVideoFormat(
                MediaFormat.MIMETYPE_VIDEO_AVC, width, height,
            ).apply {
                setInteger(
                    MediaFormat.KEY_COLOR_FORMAT,
                    MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible,
                )
                setInteger(MediaFormat.KEY_BIT_RATE, width * height * 4)
                setInteger(MediaFormat.KEY_FRAME_RATE, fps)
                setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
                setInteger(MediaFormat.KEY_COLOR_STANDARD, MediaFormat.COLOR_STANDARD_BT709)
                setInteger(MediaFormat.KEY_COLOR_RANGE, MediaFormat.COLOR_RANGE_LIMITED)
                setInteger(MediaFormat.KEY_COLOR_TRANSFER, MediaFormat.COLOR_TRANSFER_SDR_VIDEO)
            }
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
            muxer = MediaMuxer(path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        } catch (e: Exception) {
            release()
            throw e
        }
    }

    fun add(rgba: ByteArray, times: Int) {
        require(rgba.size == width * height * 4)
        convert(rgba)
        repeat(times) {
            val index = nextInput()
            val image = codec.getInputImage(index) ?: error("Kadr xotirasi yo'q")
            val planes = image.planes
            copy(luma, width, height, planes[0].buffer, planes[0].rowStride, planes[0].pixelStride)
            copy(blue, width / 2, height / 2, planes[1].buffer, planes[1].rowStride, planes[1].pixelStride)
            copy(red, width / 2, height / 2, planes[2].buffer, planes[2].rowStride, planes[2].pixelStride)
            codec.queueInputBuffer(index, 0, width * height * 3 / 2, time(), 0)
            frames++
            drain(false)
        }
    }

    fun finish() {
        try {
            codec.queueInputBuffer(
                nextInput(), 0, 0, time(), MediaCodec.BUFFER_FLAG_END_OF_STREAM,
            )
            drain(true)
            sound?.writeUntil(Long.MAX_VALUE, muxer!!, soundTrack)
            muxer?.stop()
        } finally {
            release()
        }
    }

    fun cancel() {
        release()
        File(path).delete()
    }

    private fun time() = frames * 1_000_000L / fps

    private fun nextInput(): Int {
        // Kodlovchi band bo'lsa, tayyor natijalarni olib, joy bo'shatamiz.
        repeat(500) {
            val index = codec.dequeueInputBuffer(10_000)
            if (index >= 0) return index
            drain(false)
        }
        error("Kodlovchi javob bermadi")
    }

    private fun drain(toEnd: Boolean) {
        var idle = 0
        while (true) {
            val index = codec.dequeueOutputBuffer(info, if (toEnd) 10_000 else 0)
            when {
                index == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                    if (!toEnd) return
                    check(++idle < 500) { "Kodlovchi tugamadi" }
                }
                index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    val output = muxer!!
                    track = output.addTrack(codec.outputFormat)
                    if (sound != null) soundTrack = output.addTrack(sound.format)
                    output.start()
                }
                index >= 0 -> {
                    val isConfig = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                    if (!isConfig && info.size > 0) {
                        sound?.writeUntil(info.presentationTimeUs, muxer!!, soundTrack)
                        muxer!!.writeSampleData(track, codec.getOutputBuffer(index)!!, info)
                    }
                    codec.releaseOutputBuffer(index, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
                }
            }
        }
    }

    private fun release() {
        runCatching { codec.stop() }
        runCatching { codec.release() }
        runCatching { muxer?.release() }
    }

    /** BT.709, 16..235. Rang har 2x2 kvadratning chap yuqori pikselidan. */
    private fun convert(rgba: ByteArray) {
        var source = 0
        var chroma = 0
        for (y in 0 until height) {
            val row = y * width
            for (x in 0 until width) {
                val r = rgba[source].toInt() and 0xFF
                val g = rgba[source + 1].toInt() and 0xFF
                val b = rgba[source + 2].toInt() and 0xFF
                source += 4
                luma[row + x] = (16 + ((47 * r + 157 * g + 16 * b + 128) shr 8)).toByte()
                if ((x or y) and 1 == 0) {
                    blue[chroma] = (128 + ((-26 * r - 86 * g + 112 * b + 128) shr 8)).toByte()
                    red[chroma] = (128 + ((112 * r - 102 * g - 10 * b + 128) shr 8)).toByte()
                    chroma++
                }
            }
        }
    }

    private fun copy(
        source: ByteArray, columns: Int, rows: Int,
        target: ByteBuffer, rowStride: Int, pixelStride: Int,
    ) {
        for (y in 0 until rows) {
            if (pixelStride == 1) {
                target.position(y * rowStride)
                target.put(source, y * columns, columns)
            } else {
                var at = y * rowStride
                for (x in y * columns until (y + 1) * columns) {
                    target.put(at, source[x])
                    at += pixelStride
                }
            }
        }
    }
}
