package com.jobs.im

import android.app.Application
import androidx.lifecycle.viewModelScope
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import java.util.UUID
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.first
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class MobileInboxRegressionTest {
    private val app get() = InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as Application

    private suspend fun useDatabase(action: suspend (ChatDatabase) -> Unit) {
        val database = ChatDatabase.open(app, false)
        try {
            action(database)
        } finally {
            database.close()
        }
    }

    @Test
    fun tabDismissalSurvivesReopenAndSameTimestampWithoutChangingConversationUnread() = runBlocking {
        val ns = "test-tab-" + UUID.randomUUID()
        val first = MessageRow("$ns|one", ns, "room", "one", senderId = "peer", text = "hello", createdAt = 20)
        useDatabase { database ->
            val store = database.messages()
            store.put(first)
            store.putState(ConversationState(ns + "|room", ns, "room", "1:1", unread = 1))
            store.dismissMessageTabUnread(ns, mapOf("room" to 1), "me", mapOf("room" to "7"))
            val dismissed = store.tabUnreadAfterDismissal(ns, "me").first().single()
            assertEquals(0, dismissed.remaining(1))
            assertEquals("7", dismissed.manualGeneration)
            assertEquals(1, dismissed.remaining(2))
            assertEquals(1, store.state(ns, "room")!!.unread)
        }
        useDatabase { database ->
            val store = database.messages()
            try {
                store.put(first.copy(text = "edited", sequence = "20"))
                store.put(first.copy(key = "$ns|mine", id = "mine", senderId = "me", createdAt = 21))
                store.put(first.copy(key = "$ns|two", id = "two"))
                store.put(first.copy(key = "$ns|retracted", id = "retracted", createdAt = 22, retracted = true))
                assertEquals(1, store.tabUnreadAfterDismissal(ns, "me").first().single().incoming)
                assertEquals("7", store.tabUnreadAfterDismissal(ns, "me").first().single().manualGeneration)
                assertTrue(store.tabUnreadAfterDismissal(ns + "-other", "me").first().isEmpty())
                store.dismissMessageTabUnread(ns, mapOf("room" to 1), "me")
                assertEquals(0, store.tabUnreadAfterDismissal(ns, "me").first().single().incoming)
                assertNull(store.tabUnreadAfterDismissal(ns, "me").first().single().manualGeneration)
                assertEquals(1, store.state(ns, "room")!!.unread)
            } finally {
                store.eraseAccountMessages(ns)
                store.eraseAccountStates(ns)
                store.eraseAccountSync(ns)
            }
        }
    }

    @Test
    fun composerPreservesEmojiAndMultilineText() {
        listOf("😊", "👩🏽‍💻", "🇨🇳", "你好🙂", "1️⃣\n收到").forEach { assertTrue(canSendChatText(it)) }
        assertFalse(canSendChatText(" \n\t"))
    }

    @Test
    fun emojiOnlyAndMixedDraftReachMessageListWithVerifiedGrant() = runBlocking {
        val user = UUID.randomUUID().toString()
        val room = UUID.randomUUID().toString()
        val sent = mutableListOf<String>()
        val stub = object : Api("https://localhost:9443") {
            override suspend fun request(path: String, method: String, data: JSONObject?): JSONObject {
                return when {
                    path == "/conversations/$room" -> JSONObject().put("id", room).put("kind", "self")
                        .put("sendAdmission", "verified-admission")
                    path == "/conversations/$room/messages" && method == "POST" -> {
                        requireNotNull(data)
                        assertEquals("verified-admission", data.getString("sendAdmission"))
                        sent += data.getString("text")
                        JSONObject(data.toString()).put("id", UUID.randomUUID().toString())
                            .put("conversationId", room).put("senderId", user).put("version", "1")
                            .put("sequence", sent.size.toString()).put("createdAt", java.time.Instant.now().toString())
                    }
                    path.contains("messages?after=") -> JSONObject().put("items", JSONArray()).put("cursor", "1:0")
                    else -> JSONObject().put("items", JSONArray())
                }
            }
        }
        val model = withContext(Dispatchers.Main) {
            ChatModel(app) { _, _, _ -> stub }.apply {
                profile = UUID.randomUUID().toString()
                userId = user
                features["send_admission"] = true
            }
        }
        try {
            withContext(Dispatchers.Main) { model.open(Conversation(room, "Self", "self")) }.join()
            assertTrue(model.error, model.draftReady)
            for (text in listOf("👩🏽‍💻", "你好😊")) {
                withContext(Dispatchers.Main) { model.updateDraft(text); model.send(model.draft) }.join()
                assertEquals("", model.error)
                assertTrue(model.messages.any { it.text == text && it.state == "received" })
            }
            assertEquals(listOf("👩🏽‍💻", "你好😊"), sent)
            withContext(Dispatchers.Main) {
                model.open(Conversation(room, "Self", "self", readOnly = true))
            }.join()
            withContext(Dispatchers.Main) { model.send("🚫") }.join()
            assertEquals(2, sent.size)
        } finally {
            withContext(Dispatchers.Main) { model.viewModelScope.cancel() }
            useDatabase {
                it.messages().eraseAccountMessages(model.storageNamespace)
                it.messages().eraseAccountStates(model.storageNamespace)
            }
        }
    }

    @Test
    fun lastAcceptedOrRejectedIncomingRequestReturnsOnlyAfterSuccessfulResolution() = runBlocking {
        val owner = UUID.randomUUID().toString()
        val ids = mutableListOf("first", "second")
        val stub = object : Api("https://localhost:9443") {
            override suspend fun request(path: String, method: String, data: JSONObject?): JSONObject {
                if (path.startsWith("/contacts/requests/")) {
                    val id = path.split('/')[3]
                    if (!ids.remove(id)) throw ApiFailure(409, "REQUEST_STALE")
                    return JSONObject()
                }
                val requests = JSONArray()
                ids.forEach { requests.put(JSONObject().put("id", it).put("requesterId", it)
                    .put("recipientId", owner).put("state", "pending")) }
                return JSONObject().put("requests", requests)
            }
        }
        val model = withContext(Dispatchers.Main) {
            ChatModel(app) { _, _, _ -> stub }.apply { userId = owner }
        }
        try {
            withContext(Dispatchers.Main) { model.incomingContactInbox() }
            val counts = mutableListOf<Int>()
            for ((id, accept) in listOf("first" to true, "missing" to true, "second" to false)) {
                withContext(Dispatchers.Main) {
                    model.resolveRequest(id, accept) { counts += model.requests.size }
                }.join()
            }
            assertEquals(listOf(1, 0), counts)
        } finally {
            withContext(Dispatchers.Main) { model.viewModelScope.cancel() }
        }
    }

    @Test
    fun avatarVideoBuildsDecodablePosterAndSilentMp4() = runBlocking {
        val resolver = app.contentResolver
        val video = android.provider.MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        val values = android.content.ContentValues().apply {
            put(android.provider.MediaStore.Video.Media.DISPLAY_NAME, "avatar-test.mp4")
            put(android.provider.MediaStore.Video.Media.MIME_TYPE, "video/mp4")
        }
        val uri = requireNotNull(resolver.insert(video, values))
        val staged = File.createTempFile("avatar-test-", ".jimv", app.cacheDir)
        val silent = File.createTempFile("avatar-test-", ".mp4", app.cacheDir)
        try {
            InstrumentationRegistry.getInstrumentation().context.assets.open("avatar-with-audio.mp4").use { input ->
                requireNotNull(resolver.openOutputStream(uri)).use { input.copyTo(it) }
            }
            assertEquals("video/mp4", stageAvatarSource(app, uri, staged))
            java.io.DataInputStream(staged.inputStream()).use { input ->
                val magic = ByteArray(5).also(input::readFully)
                assertEquals("JIMV1", String(magic, Charsets.US_ASCII))
                val poster = ByteArray(input.readInt()).also(input::readFully)
                val image = requireNotNull(android.graphics.BitmapFactory.decodeByteArray(poster, 0, poster.size))
                image.recycle()
                silent.outputStream().use { input.copyTo(it) }
            }
            val extractor = android.media.MediaExtractor()
            try {
                extractor.setDataSource(silent.absolutePath)
                assertEquals(1, extractor.trackCount)
                assertEquals("video/avc", extractor.getTrackFormat(0).getString(android.media.MediaFormat.KEY_MIME))
            } finally {
                extractor.release()
            }
        } finally {
            resolver.delete(uri, null, null)
            staged.delete()
            silent.delete()
        }
    }

    @Test
    fun cancellingActiveAvatarStopsTransportAndDeletesOnlyItsQueuedSource() = runBlocking {
        val started = CompletableDeferred<Unit>()
        val stopped = CompletableDeferred<Unit>()
        val id = UUID.randomUUID().toString()
        var deletes = 0
        val stub = object : Api("https://localhost:9443") {
            override suspend fun request(path: String, method: String, data: JSONObject?): JSONObject {
                assertEquals("/me/avatar/operations/$id", path)
                assertEquals("DELETE", method)
                if (++deletes == 1) throw java.net.SocketTimeoutException()
                return JSONObject().put("operationId", id).put("status", "cancelled")
            }
            override suspend fun upload(name: String, mime: String, bytes: ByteArray,
                path: String, fields: Map<String, String>): JSONObject {
                assertEquals("/me/avatar", path)
                started.complete(Unit)
                try {
                    awaitCancellation()
                } finally {
                    stopped.complete(Unit)
                }
            }
        }
        val model = withContext(Dispatchers.Main) {
            ChatModel(app) { _, _, _ -> stub }.apply {
                profile = UUID.randomUUID().toString()
                features["avatars"] = true
            }
        }
        val ns = model.storageNamespace
        val source = File.createTempFile("avatar-test-", ".jpg", app.cacheDir).apply { writeBytes(byteArrayOf(1)) }
        useDatabase { database ->
            val store = database.messages()
            try {
                store.putOperation(LocalOperation("$ns|avatar", ns, "avatar", id,
                    JSONObject().put("name", "avatar.jpg").put("mime", "image/jpeg").put("expectedVersion", "1").toString(),
                    source.absolutePath, model.restoreEpoch))
                val task = withContext(Dispatchers.Main) { model.publishAvatar(app) }
                withTimeout(15_000) { started.await() }
                withContext(Dispatchers.Main) {
                    assertSame(task, model.avatarUpload)
                    model.cancelAvatarUpload(Job().apply { complete() })
                    assertTrue(task.isActive)
                    model.cancelAvatarUpload(task)
                }
                withTimeout(5_000) { stopped.await(); task.join() }
                assertNull(model.avatarUpload)
                assertTrue(JSONObject(store.operation(ns, "avatar")!!.payload).getBoolean("cancelRequested"))
                assertFalse(source.exists())
                assertTrue(model.avatarPending)
                withContext(Dispatchers.Main) { model.publishAvatar(app) }.join()
                assertEquals(2, deletes)
                assertNull(store.operation(ns, "avatar"))
                assertFalse(model.avatarPending)
            } finally {
                withContext(Dispatchers.Main) { model.viewModelScope.cancel() }
                store.clearOperation(ns, "avatar", id)
                source.delete()
            }
        }
    }
}
