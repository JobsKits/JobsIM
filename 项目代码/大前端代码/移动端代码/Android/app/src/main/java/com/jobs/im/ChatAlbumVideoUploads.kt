// ChatAlbumVideoUploads.kt
// JobsIM
// Created by Jobs on 2026年12月12日，星期六.

package com.jobs.im

import android.content.Context
import android.database.Cursor
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.provider.OpenableColumns
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.util.UUID
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject

private const val VIDEO_CHUNK_BYTES = 2 * 1024 * 1024
private const val VIDEO_POSTER_BYTES = 512 * 1024
private const val VIDEO_POSTER_SIDE = 480
private const val PAUSED_UPLOAD = "CHAT_ALBUM_USER_PAUSED"

internal class ChatVideoUploadTarget private constructor(
    val path: String,
    val method: String,
    val contentType: String,
    val bodySize: IntRange,
) {
    companion object {
        private const val ROOT = "/media/video-uploads"

        fun begin() = ChatVideoUploadTarget(ROOT, "POST", "application/json", 1..(8 * 1024))

        fun status(id: String) = ChatVideoUploadTarget(path(id), "GET", "", 0..0)

        fun append(id: String, offset: Long): ChatVideoUploadTarget {
            require(offset >= 0)
            return ChatVideoUploadTarget(
                "${path(id)}?offset=$offset", "PUT", "application/octet-stream", 1..VIDEO_CHUNK_BYTES,
            )
        }

        fun poster(id: String) =
            ChatVideoUploadTarget("${path(id)}/poster", "POST", "image/jpeg", 1..VIDEO_POSTER_BYTES)

        fun finish(id: String) = ChatVideoUploadTarget("${path(id)}/finish", "POST", "", 0..0)

        private fun path(id: String) = "$ROOT/${SyncWire.id(id)}"
    }
}

internal class ChatVideoTransfer(private val api: Api, private val family: String) {
    private data class Receipt(val received: Long, val attachment: String)

    suspend fun upload(
        id: String,
        conversation: String,
        name: String,
        video: File,
        poster: File,
        progress: suspend (Long, Long) -> Unit,
    ): String = withContext(Dispatchers.IO) {
        val size = video.length()
        require(size > 0)
        val metadata = JSONObject().put("requestId", id).put("conversationId", conversation)
            .put("name", name).put("size", size.toString()).toString().encodeToByteArray()
        suspend fun call(target: ChatVideoUploadTarget, body: ByteArray? = null): Receipt {
            val response = api.videoUpload(target, family, body)
            check(response.getString("requestId") == id && response.getString("size") == size.toString())
            val received = response.getString("received").toLong()
            check(received in 0..size)
            val attachment = when (response.getString("state")) {
                "prepared" -> ""
                "committed" -> {
                    check(received == size && response.getString("contentType").startsWith("video/"))
                    SyncWire.id(response.getString("id"))
                }
                else -> error("VIDEO_UPLOAD_RECEIPT_INVALID")
            }
            return Receipt(received, attachment)
        }

        var receipt = retry { call(ChatVideoUploadTarget.begin(), metadata) }
        progress(receipt.received, size)
        if (receipt.attachment.isNotBlank()) return@withContext receipt.attachment
        val jpeg = poster.inputStream().use { readLimited(it, VIDEO_POSTER_BYTES) }
        retry { call(ChatVideoUploadTarget.poster(id), jpeg) }
        RandomAccessFile(video, "r").use { source ->
            while (receipt.received < size) {
                ensureActive()
                val offset = receipt.received
                source.seek(offset)
                val chunk = ByteArray(minOf(VIDEO_CHUNK_BYTES.toLong(), size - offset).toInt())
                source.readFully(chunk)
                receipt = retry { call(ChatVideoUploadTarget.append(id, offset), chunk) }
                check(receipt.received == offset + chunk.size)
                progress(receipt.received, size)
            }
        }
        receipt = retry { call(ChatVideoUploadTarget.finish(id)) }
        check(receipt.attachment.isNotBlank())
        receipt.attachment
    }

    private suspend fun <T> retry(action: suspend () -> T): T {
        for (attempt in 0..2) {
            try {
                return action()
            } catch (failure: Exception) {
                val recoverable = failure is IOException || failure is ApiFailure && failure.status in 500..599
                if (!recoverable || attempt == 2) throw failure
                delay((attempt + 1) * 500L)
            }
        }
        error("VIDEO_UPLOAD_UNCONFIRMED")
    }
}

internal fun videoFirstFrame(file: File): Bitmap? =
    videoFirstFrame { setDataSource(file.path) }

private fun videoFirstFrame(source: MediaMetadataRetriever.() -> Unit): Bitmap? {
    val retriever = MediaMetadataRetriever()
    try {
        retriever.source()
        val width = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
            ?.toIntOrNull()?.takeIf { it > 0 } ?: return null
        val height = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
            ?.toIntOrNull()?.takeIf { it > 0 } ?: return null
        val scale = minOf(1.0, VIDEO_POSTER_SIDE.toDouble() / maxOf(width, height))
        val frame = if (android.os.Build.VERSION.SDK_INT >= 27) {
            retriever.getScaledFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                (width * scale).toInt().coerceAtLeast(1), (height * scale).toInt().coerceAtLeast(1))
        } else {
            retriever.getFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
        } ?: return null
        if (maxOf(frame.width, frame.height) <= VIDEO_POSTER_SIDE) return frame
        val fitted = VIDEO_POSTER_SIDE.toDouble() / maxOf(frame.width, frame.height)
        return Bitmap.createScaledBitmap(frame, (frame.width * fitted).toInt().coerceAtLeast(1),
            (frame.height * fitted).toInt().coerceAtLeast(1), true).also { frame.recycle() }
    } finally {
        retriever.release()
    }
}

internal enum class ChatAlbumPhase { Preparing, Uploading, Paused, Interrupted }

internal data class ChatAlbumVideo(
    val id: String,
    val name: String,
    val poster: File,
    val created: Long,
    val phase: ChatAlbumPhase,
    val fraction: Float = 0f,
)

internal data class ChatAlbumOwner(val owner: VoiceUploadOwner, val conversation: Conversation) {
    val key: String get() =
        Isolation.digest(listOf(owner.namespace, owner.device, owner.family, conversation.id)
            .joinToString("|"))
}

internal class ChatAlbumUploadQueue(
    private val context: Context,
    private val scope: CoroutineScope,
    private val current: (ChatAlbumOwner) -> Boolean,
    private val api: () -> Api,
    private val saved: suspend (ChatAlbumVideo, ChatAlbumOwner, String) -> Unit,
    private val existing: suspend (ChatAlbumOwner, String) -> MessageRow?,
    private val unavailable: () -> Unit,
) {
    private val root = File(context.noBackupFilesDir, "chat-album-videos")
    private val jobs = mutableMapOf<String, Job>()
    private val entries = mutableMapOf<String, ChatAlbumVideo>()
    private var displayed: ChatAlbumOwner? = null
    private var displayVersion = 0L
    var videos by mutableStateOf(emptyList<ChatAlbumVideo>())
        private set

    fun display(owner: ChatAlbumOwner?) {
        val previous = displayed
        val sameScope = previous?.key == owner?.key &&
            previous?.conversation?.sendAdmission == owner?.conversation?.sendAdmission &&
            previous?.conversation?.membershipGeneration == owner?.conversation?.membershipGeneration
        displayed = owner
        if (sameScope) return
        val version = ++displayVersion
        interrupt()
        entries.clear()
        publish()
        if (owner == null) return
        fun showingOwner() = displayVersion == version && current(owner)
        scope.launch {
            val files = withContext(Dispatchers.IO) {
                ownerDirectory(owner).listFiles().orEmpty().mapNotNull(::stored)
            }
            for (video in files) {
                if (!showingOwner()) return@launch
                if (video.id in entries || video.id in jobs) continue
                val message = existing(owner, video.id)
                if (!showingOwner()) return@launch
                when {
                    message == null -> {
                        removeOriginal(video)
                        if (!showingOwner()) return@launch
                        entries[video.id] = video
                    }
                    message.retracted || message.contentUnavailable -> removeFiles(video)
                    else -> removeOriginal(video)
                }
            }
            if (showingOwner()) publish()
        }
    }

    fun visible(owner: ChatAlbumOwner): List<ChatAlbumVideo> =
        if (displayed?.key == owner.key &&
            displayed?.conversation?.sendAdmission == owner.conversation.sendAdmission &&
            displayed?.conversation?.membershipGeneration == owner.conversation.membershipGeneration) {
            videos
        } else emptyList()

    fun localPoster(owner: ChatAlbumOwner, id: String): File =
        File(File(ownerDirectory(owner), SyncWire.id(id)), "poster.jpg")

    fun add(owner: ChatAlbumOwner, uri: Uri) {
        if (!current(owner)) return
        display(owner)
        val id = UUID.randomUUID().toString()
        val directory = File(ownerDirectory(owner), id)
        launchTransfer(id) {
            var video: ChatAlbumVideo? = null
            try {
                val prepared = withContext(Dispatchers.IO) {
                    val name = sourceName(uri)
                    val poster = File(directory, "poster.jpg")
                    check(directory.mkdirs())
                    val frame = videoFirstFrame { setDataSource(context, uri) }
                        ?: error("VIDEO_POSTER_UNAVAILABLE")
                    try {
                        poster.outputStream().use { check(frame.compress(Bitmap.CompressFormat.JPEG, 88, it)) }
                    } finally {
                        frame.recycle()
                    }
                    check(poster.length() in 1..VIDEO_POSTER_BYTES.toLong())
                    val now = System.currentTimeMillis()
                    val record = android.util.AtomicFile(File(directory, "record.json"))
                    val output = record.startWrite()
                    try {
                        output.write(JSONObject().put("name", name).put("created", now)
                            .toString().encodeToByteArray())
                        record.finishWrite(output)
                    } catch (failure: Exception) {
                        record.failWrite(output)
                        throw failure
                    }
                    ChatAlbumVideo(id, name, poster, now, ChatAlbumPhase.Preparing)
                }
                video = prepared
                if (!current(owner)) throw CancellationException("CHAT_ALBUM_OWNER_CHANGED")
                entries[id] = prepared
                publish()
                withContext(Dispatchers.IO) {
                    context.contentResolver.openInputStream(uri)?.use { input ->
                        original(prepared).outputStream().buffered().use { output ->
                            val buffer = ByteArray(64 * 1024)
                            while (true) {
                                ensureActive()
                                val count = input.read(buffer)
                                if (count < 0) break
                                output.write(buffer, 0, count)
                            }
                        }
                    } ?: error("ALBUM_VIDEO_UNAVAILABLE")
                }
                transmit(prepared, owner)
            } catch (cancelled: CancellationException) {
                if (cancelled.message != PAUSED_UPLOAD && id in entries) video?.let(::failed)
                throw cancelled
            } catch (_: Exception) {
                val candidate = video
                if (candidate == null) {
                    directory.deleteRecursively()
                    if (current(owner)) unavailable()
                } else {
                    failed(candidate)
                }
            }
        }
    }

    fun toggle(video: ChatAlbumVideo) {
        val owner = displayed ?: return
        val latest = entries[video.id] ?: return
        if (!current(owner)) return
        when (latest.phase) {
            ChatAlbumPhase.Uploading -> {
                entries[video.id] = latest.copy(phase = ChatAlbumPhase.Paused)
                jobs[video.id]?.cancel(CancellationException(PAUSED_UPLOAD))
                publish()
            }
            ChatAlbumPhase.Paused -> {
                val previous = jobs[video.id]
                entries[video.id] = latest.copy(phase = ChatAlbumPhase.Uploading)
                publish()
                launchTransfer(video.id) {
                    previous?.join()
                    try {
                        transmit(latest, owner)
                    } catch (cancelled: CancellationException) {
                        if (cancelled.message != PAUSED_UPLOAD && video.id in entries) failed(latest)
                        throw cancelled
                    } catch (_: Exception) {
                        failed(latest)
                    }
                }
            }
            else -> Unit
        }
    }

    private fun launchTransfer(id: String, task: suspend () -> Unit) {
        val job = scope.launch(start = kotlinx.coroutines.CoroutineStart.LAZY) {
            try {
                task()
            } finally {
                val active = coroutineContext[Job]
                if (jobs[id] == active) jobs.remove(id)
            }
        }
        jobs[id] = job
        job.start()
    }

    fun interrupt() {
        val active = jobs.toMap()
        active.values.forEach { it.cancel() }
        for ((id, item) in entries) {
            if (item.phase == ChatAlbumPhase.Interrupted) continue
            scope.launch(Dispatchers.IO) {
                active[id]?.join()
                original(item).delete()
            }
            entries[id] = item.copy(phase = ChatAlbumPhase.Interrupted)
        }
        jobs.clear()
        publish()
    }

    private suspend fun transmit(video: ChatAlbumVideo, owner: ChatAlbumOwner) {
        check(current(owner))
        entries[video.id] = video.copy(phase = ChatAlbumPhase.Uploading)
        publish()
        val attachment = ChatVideoTransfer(api(), owner.owner.family).upload(
            video.id, owner.conversation.id, video.name, original(video), video.poster,
        ) { received, size ->
            withContext(Dispatchers.Main.immediate) {
                if (!current(owner)) throw CancellationException("CHAT_ALBUM_OWNER_CHANGED")
                entries[video.id] = video.copy(
                    phase = ChatAlbumPhase.Uploading, fraction = (received.toDouble() / size).toFloat(),
                )
                publish()
            }
        }
        if (!current(owner)) throw CancellationException("CHAT_ALBUM_OWNER_CHANGED")
        saved(video, owner, attachment)
        entries.remove(video.id)
        publish()
        removeOriginal(video)
    }

    private fun failed(video: ChatAlbumVideo) {
        original(video).delete()
        if (video.id in entries) {
            entries[video.id] = video.copy(phase = ChatAlbumPhase.Interrupted)
            publish()
        }
    }

    private suspend fun removeOriginal(video: ChatAlbumVideo) = withContext(Dispatchers.IO) {
        original(video).delete()
    }

    private suspend fun removeFiles(video: ChatAlbumVideo) = withContext(Dispatchers.IO) {
        video.poster.parentFile?.deleteRecursively()
    }

    private fun ownerDirectory(owner: ChatAlbumOwner) = File(root, owner.key)

    private fun original(video: ChatAlbumVideo) = File(video.poster.parentFile, "original")

    private fun sourceName(uri: Uri): String {
        val raw = context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME),
            null, null, null)?.use { cursor: Cursor ->
            if (cursor.moveToFirst()) cursor.getString(0) else null
        }.orEmpty()
        return raw.filterNot { it.isISOControl() || it == '/' || it == '\\' }
            .take(63).trimEnd { it.isHighSurrogate() }.trim().takeIf { it.isNotBlank() && it != "." && it != ".." } ?: "video.mp4"
    }

    private fun stored(directory: File): ChatAlbumVideo? = runCatching {
        val id = SyncWire.id(directory.name)
        val poster = File(directory, "poster.jpg")
        require(poster.length() in 1..VIDEO_POSTER_BYTES.toLong())
        val body = File(directory, "record.json").inputStream().use { readLimited(it, 8 * 1024) }
        val record = JSONObject(body.decodeToString())
        ChatAlbumVideo(id, record.getString("name"), poster, record.getLong("created"),
            ChatAlbumPhase.Interrupted)
    }.getOrNull()

    private fun publish() {
        videos = entries.values.sortedBy { it.created }
    }
}
