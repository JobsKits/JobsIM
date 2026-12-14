// ChatVoiceDurations.kt
// JobsIM
// Created by Jobs on 2026年12月12日，星期六.

package com.jobs.im

import android.media.MediaMetadataRetriever
import android.util.LruCache
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext

internal enum class ChatMediaKind(val mimePrefix: String, val maxBytes: Long) {
    Audio("audio/", 64L * 1024 * 1024),
    Video("video/", Long.MAX_VALUE),
}

internal class ChatVoiceDurations {
    private data class VoiceKey(
        val namespace: String,
        val conversationId: String,
        val attachmentId: String,
    )

    private val durations = LruCache<VoiceKey, Long>(192)
    private val readers = Semaphore(2)

    private fun key(row: MessageRow) = VoiceKey(row.namespace, row.conversationId, row.attachmentId)

    fun cached(row: MessageRow): Long? = durations.get(key(row))

    fun remember(row: MessageRow, duration: Long) {
        if (duration > 0) durations.put(key(row), duration)
    }

    fun clear() = durations.evictAll()

    suspend fun fromAttachment(
        api: Api,
        row: MessageRow,
        directory: File,
        current: suspend () -> Boolean = { true },
    ): Long? =
        readers.withPermit {
            if (!current()) return@withPermit null
            cached(row)?.let { return@withPermit it }
            withContext(Dispatchers.IO) {
                val path = "/media/" + SyncWire.id(row.attachmentId)
                val file = File.createTempFile("chat-voice-duration-", ".audio", directory)
                try {
                    api.downloadChatMedia(path, file, ChatMediaKind.Audio)
                    val retriever = MediaMetadataRetriever()
                    try {
                        retriever.setDataSource(file.path)
                        retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                            ?.toLongOrNull()?.takeIf { it > 0 }
                    } finally {
                        retriever.release()
                    }
                } finally {
                    file.delete()
                }
            }
        }
}
