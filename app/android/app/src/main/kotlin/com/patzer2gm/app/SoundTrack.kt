package com.patzer2gm.app

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import java.nio.ByteBuffer

/**
 * Bir kanalli 16 bitli PCM'ni oldindan AAC qilib qo'yadi: fayl boshlanishi
 * uchun ovoz formati ham ma'lum bo'lishi kerak.
 */
class SoundTrack(pcm: ByteArray, private val rate: Int) {
    private class Packet(val data: ByteArray, val time: Long, val flags: Int)

    private val packets = ArrayDeque<Packet>()
    lateinit var format: MediaFormat
        private set

    init {
        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        try {
            encode(codec, pcm)
        } finally {
            runCatching { codec.stop() }
            codec.release()
        }
    }

    /** [time] gacha bo'lgan ovozni yozadi: video bilan yonma-yon tursin. */
    fun writeUntil(time: Long, muxer: MediaMuxer, track: Int) {
        val info = MediaCodec.BufferInfo()
        while (packets.isNotEmpty() && packets.first().time <= time) {
            val packet = packets.removeFirst()
            info.set(0, packet.data.size, packet.time, packet.flags)
            muxer.writeSampleData(track, ByteBuffer.wrap(packet.data), info)
        }
    }

    private fun encode(codec: MediaCodec, pcm: ByteArray) {
        val input = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, rate, 1).apply {
            setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
            setInteger(MediaFormat.KEY_BIT_RATE, 128_000)
        }
        codec.configure(input, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()
        val info = MediaCodec.BufferInfo()
        var offset = 0
        var sentAll = false
        var idle = 0
        while (true) {
            val before = offset
            if (!sentAll) {
                val index = codec.dequeueInputBuffer(0)
                if (index >= 0) {
                    val buffer = codec.getInputBuffer(index)!!
                    val size = minOf(buffer.remaining(), pcm.size - offset) and 1.inv()
                    buffer.put(pcm, offset, size)
                    sentAll = offset + size >= pcm.size
                    codec.queueInputBuffer(
                        index, 0, size, offset / 2 * 1_000_000L / rate,
                        if (sentAll) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0,
                    )
                    offset += size
                }
            }
            val index = codec.dequeueOutputBuffer(info, 10_000)
            if (index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) format = codec.outputFormat
            if (index >= 0) {
                val isConfig = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                val isEnd = info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
                if (!isConfig && info.size > 0) {
                    val data = ByteArray(info.size)
                    codec.getOutputBuffer(index)!!.apply {
                        position(info.offset)
                        get(data)
                    }
                    packets += Packet(
                        data,
                        info.presentationTimeUs,
                        info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM.inv(),
                    )
                }
                codec.releaseOutputBuffer(index, false)
                if (isEnd) return
            }
            idle = if (index >= 0 || offset > before) 0 else idle + 1
            check(idle < 500) { "Ovoz kodlovchisi javob bermadi" }
        }
    }
}
