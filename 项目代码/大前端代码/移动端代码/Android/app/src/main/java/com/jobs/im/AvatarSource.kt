// AvatarSource.kt
// JobsIM
// Created by Jobs on 2026年12月12日，星期六.

package com.jobs.im

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.net.Uri
import android.os.Build
import java.io.ByteArrayOutputStream
import java.io.DataOutputStream
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext

internal val avatarMimeTypes = arrayOf("image/jpeg", "image/png", "image/gif", "video/mp4")

internal suspend fun stageAvatarSource(context: Context, uri: Uri, destination: File): String =
    withContext(Dispatchers.IO) {
        destination.parentFile?.mkdirs()
        if (context.contentResolver.getType(uri) == "video/mp4") {
            val silent = File.createTempFile("avatar-video-", ".mp4", destination.parentFile)
            try {
                val poster = avatarVideoPoster(context, uri)
                writeSilentAvatar(context, uri, silent)
                ensureActive()
                require(silent.length() + poster.size + 9 <= 64L * 1024 * 1024) { "ATTACHMENT_LIMIT" }
                FileOutputStream(destination).use { file ->
                    val output = DataOutputStream(file)
                    output.writeBytes("JIMV1")
                    output.writeInt(poster.size)
                    output.write(poster)
                    silent.inputStream().use { input ->
                        val buffer = ByteArray(32 * 1024)
                        while (true) {
                            ensureActive()
                            val count = input.read(buffer)
                            if (count < 0) break
                            output.write(buffer, 0, count)
                        }
                    }
                    file.fd.sync()
                }
                "video/mp4"
            } finally {
                silent.delete()
            }
        } else {
            val (_, mime, bytes) = readAsset(context, uri, 2 * 1024 * 1024)
            require(mime in avatarMimeTypes && mime.startsWith("image/")) { "AVATAR_FORMAT" }
            FileOutputStream(destination).use { output ->
                output.write(bytes)
                output.fd.sync()
            }
            mime
        }
    }

private fun avatarVideoPoster(context: Context, uri: Uri): ByteArray {
    val metadata = MediaMetadataRetriever()
    try {
        metadata.setDataSource(context, uri)
        val width = metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull() ?: 0
        val height = metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull() ?: 0
        val duration = metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0
        require(width in 1..720 && height in 1..720 && duration in 1..60_000) { "AVATAR_VIDEO_LIMIT" }
        val ratio = minOf(1f, 256f / maxOf(width, height))
        val frame = if (Build.VERSION.SDK_INT >= 27) {
            metadata.getScaledFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                (width * ratio).toInt().coerceAtLeast(1), (height * ratio).toInt().coerceAtLeast(1))
        } else metadata.getFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
        requireNotNull(frame) { "AVATAR_FORMAT" }
        try {
            val output = ByteArrayOutputStream()
            require(frame.compress(Bitmap.CompressFormat.JPEG, 72, output) && output.size() in 1..256*1024) { "AVATAR_FORMAT" }
            return output.toByteArray()
        } finally {
            frame.recycle()
        }
    } finally {
        metadata.release()
    }
}

private suspend fun writeSilentAvatar(context: Context, uri: Uri, destination: File) {
    val extractor = MediaExtractor()
    try {
        extractor.setDataSource(context, uri, null)
        val track = (0 until extractor.trackCount).firstOrNull {
            extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("video/") == true
        } ?: error("AVATAR_FORMAT")
        extractor.selectTrack(track)
        val format = extractor.getTrackFormat(track)
        val bufferSize = if (format.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE))
            format.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE) else 2 * 1024 * 1024
        require(bufferSize in 1..16*1024*1024) { "AVATAR_FORMAT" }
        val buffer = ByteBuffer.allocateDirect(bufferSize)
        val muxer = MediaMuxer(destination.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        try {
            if (format.containsKey(MediaFormat.KEY_ROTATION)) muxer.setOrientationHint(format.getInteger(MediaFormat.KEY_ROTATION))
            val outTrack = muxer.addTrack(format)
            muxer.start()
            val info = MediaCodec.BufferInfo()
            var size = 0L
            while (true) {
                currentCoroutineContext().ensureActive()
                buffer.clear()
                val count = extractor.readSampleData(buffer, 0)
                if (count < 0) break
                size += count
                require(size <= 64 * 1024 * 1024) { "ATTACHMENT_LIMIT" }
                val keyFrame = (extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0
                info.set(0, count, extractor.sampleTime, if (keyFrame) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0)
                muxer.writeSampleData(outTrack, buffer, info)
                extractor.advance()
            }
            muxer.stop()
        } finally {
            muxer.release()
        }
    } finally {
        extractor.release()
    }
}
