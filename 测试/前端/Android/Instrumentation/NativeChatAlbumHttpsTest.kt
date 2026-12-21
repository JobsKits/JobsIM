// NativeChatAlbumHttpsTest.kt
// JobsIM
// Created by Jobs on 2026年12月12日，星期六.

package com.jobs.im

import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Base64
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import java.util.UUID
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class NativeChatAlbumHttpsTest {
    @Test
    fun authorizedVoiceReportsDurationBeforePlaybackAndCachesTheResult(): Unit = runBlocking {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val args = InstrumentationRegistry.getArguments()
        assumeTrue("Explicit isolated Android audio fixture is required", args.getString("nativeChatAlbum") == "true")
        val origin = Isolation.endpoint(checkNotNull(args.getString("liveUrl")))
        val ca = Base64.decode(args.getString("caBase64"), Base64.DEFAULT)
        val fixture = Api(origin, ca = ca)
        val boot = fixture.request("/bootstrap")
        assertEquals(args.getString("deploymentId"), boot.getString("deploymentId"))
        suspend fun register(): JSONObject {
            val nonce = UUID.randomUUID().toString().replace("-", "")
            return fixture.request("/auth/register", "POST", JSONObject()
                .put("username", "qa_audio_" + nonce.take(20)).put("password", "QA-audio-" + nonce)
                .put("requestId", UUID.randomUUID().toString()).put("deviceName", "Android audio fixture"))
        }
        val author = register()
        val recipient = register()
        val outsider = register()
        val sender = Api(origin, author.getString("token"), ca)
        val reads = java.util.concurrent.atomic.AtomicInteger()
        val peer = object : Api(origin, recipient.getString("token"), ca) {
            internal override suspend fun downloadChatMedia(path: String, file: File, kind: ChatMediaKind): String {
                reads.incrementAndGet()
                return super.downloadChatMedia(path, file, kind)
            }
        }
        val stranger = Api(origin, outsider.getString("token"), ca)
        val scratch = File(context.cacheDir, "voice-metadata-" + UUID.randomUUID()).apply { mkdirs() }
        try {
            val peerId = recipient.getJSONObject("user").getString("id")
            val friend = sender.request("/contacts/requests", "POST",
                JSONObject().put("userId", peerId).put("requestId", UUID.randomUUID().toString()))
            peer.request("/contacts/requests/${friend.getString("id")}/accept", "POST", JSONObject())
            val conversation = sender.request("/conversations", "POST", JSONObject()
                .put("kind", "direct").put("memberIds", JSONArray(listOf(peerId)))).getString("id")
            val admission = sender.request("/conversations/$conversation").getString("sendAdmission")
            val source = File(context.filesDir, "chat-voice-fixture.m4a")
            val attachment = sender.upload(source.name, "audio/mp4", source.readBytes()).getString("id")
            val clientId = UUID.randomUUID().toString()
            val sent = sender.request("/conversations/$conversation/messages", "POST", JSONObject()
                .put("clientMsgId", clientId).put("type", "audio").put("text", source.name)
                .put("attachmentId", attachment).put("restoreEpoch", boot.getString("restoreEpoch"))
                .put("sendAdmission", admission))
            val row = MessageRow("fixture|${sent.getString("id")}", "fixture", conversation,
                sent.getString("id"), clientId, author.getJSONObject("user").getString("id"),
                "audio", source.name, attachment)
            val metadata = ChatVoiceDurations()
            val guarded = SyncGuardApi(origin, peer, { true }, { LocalProjectionGuard("active", true) })
            val duration = checkNotNull(metadata.fromAttachment(guarded, row, scratch))
            assertTrue(duration in 2_900L..3_200L)
            assertEquals("00:03", durationClock(duration))
            metadata.remember(row, duration)
            assertEquals(duration, metadata.fromAttachment(guarded, row, scratch))
            assertEquals(1, reads.get())
            assertTrue(runCatching { ChatVoiceDurations().fromAttachment(stranger, row, scratch) }
                .exceptionOrNull() is ApiFailure)
            val restricted = SyncGuardApi(origin, peer, { true }, { LocalProjectionGuard("restricted", false) })
            assertTrue(runCatching { ChatVoiceDurations().fromAttachment(restricted, row, scratch) }
                .exceptionOrNull() is SyncFailure)
            assertTrue(scratch.listFiles().orEmpty().isEmpty())
        } finally {
            scratch.deleteRecursively()
            for (session in listOf(sender, peer, stranger)) {
                runCatching { session.request("/auth/logout", "POST", JSONObject()) }
            }
        }
    }

    @Test
    fun pausedLargeVideoResumesSameMessageAndInterruptedVideoRestoresOnlyItsPoster(): Unit =
        runBlocking {
            val instrumentation = InstrumentationRegistry.getInstrumentation()
            val context = instrumentation.targetContext
            val args = InstrumentationRegistry.getArguments()
            assumeTrue("Explicit isolated Android album fixture is required", args.getString("nativeChatAlbum") == "true")
            val origin = Isolation.endpoint(checkNotNull(args.getString("liveUrl")))
            val ca = Base64.decode(args.getString("caBase64"), Base64.DEFAULT)
            val source = File(context.filesDir, "chat-album-fixture.mp4")
            assertEquals(66L * 1024 * 1024, source.length())
            val fixture = Api(origin, ca = ca)
            val boot = fixture.request("/bootstrap")
            assertEquals(args.getString("deploymentId"), boot.getString("deploymentId"))
            suspend fun register(): JSONObject {
                val nonce = UUID.randomUUID().toString().replace("-", "")
                return fixture.request("/auth/register", "POST", JSONObject()
                    .put("username", "qa_album_" + nonce.take(20)).put("password", "QA-video-" + nonce)
                    .put("requestId", UUID.randomUUID().toString()).put("deviceName", "Android video fixture"))
            }
            val sender = register()
            val recipient = register()
            val senderToken = sender.getString("token")
            val senderId = sender.getJSONObject("user").getString("id")
            val peerId = recipient.getJSONObject("user").getString("id")
            val peer = Api(origin, recipient.getString("token"), ca)
            val binding = SessionBinding(UUID.randomUUID().toString(), origin,
                boot.getString("deploymentId"), boot.getString("restoreEpoch"))
            val native = NativeSession.delivery(sender, binding)
            val databaseName = "JobsIM-test-album-" + UUID.randomUUID() + ".db"
            val database = ChatDatabase.open(context, false, databaseName)
            val vault = TokenVault(context)
            val markers = NonSecretSessionState(context)
            val sessions = SessionCoordinator(vault, markers, { database.messages() },
                { _, token -> Api(origin, token, ca) }, { "native-album-fixture" })
            val pauseAfterFirst = AtomicBoolean(true)
            val interruptAfterFirst = AtomicBoolean(false)
            val firstPause = CompletableDeferred<Unit>()
            val firstInterruption = CompletableDeferred<Unit>()
            val worker = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
            val reopened = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
            val delivered = CompletableDeferred<JSONObject>()
            var directory: File? = null
            val signed = Api(origin, senderToken, ca)
            try {
                val intent = InitialAuthIntent(UUID.randomUUID().toString(), "login", native.username)
                sessions.prepareInitial(binding, intent, "native-album-fixture")
                sessions.commitInitial(native, intent.requestId, "native-album-fixture")
                val api = SessionApi(binding, sessions, { token ->
                    object : Api(origin, token, ca) {
                        internal override suspend fun videoUpload(
                            target: ChatVideoUploadTarget,
                            family: String,
                            body: ByteArray?,
                        ): JSONObject {
                            if (target.path.endsWith("?offset=2097152")) {
                                if (pauseAfterFirst.compareAndSet(true, false)) {
                                    firstPause.complete(Unit)
                                    awaitCancellation()
                                }
                                if (interruptAfterFirst.compareAndSet(true, false)) {
                                    firstInterruption.complete(Unit)
                                    awaitCancellation()
                                }
                            }
                            return super.videoUpload(target, family, body)
                        }
                    }
                }, { error("Unexpected session rejection") }, ca)
                val guarded = SyncGuardApi(origin, api, { true }, { LocalProjectionGuard("verified", true) })
                val friend = api.request("/contacts/requests", "POST",
                    JSONObject().put("userId", peerId).put("requestId", UUID.randomUUID().toString()))
                peer.request("/contacts/requests/${friend.getString("id")}/accept", "POST", JSONObject())
                val response = api.request("/conversations", "POST",
                    JSONObject().put("kind", "direct").put("memberIds", JSONArray(listOf(peerId))))
                val conversationId = response.getString("id")
                val original = api.request("/conversations/$conversationId")
                val chat = Conversation(conversationId, "Android native album", "direct",
                    membershipGeneration = original.getString("membershipGeneration"),
                    sendAdmission = original.getString("sendAdmission"))
                val ns = Isolation.namespace(binding.profile, binding.deployment, senderId, false,
                    binding.epoch, "personal", native.deviceId)
                val owner = ChatAlbumOwner(VoiceUploadOwner(ns, binding.profile, origin,
                    binding.deployment, senderId, native.deviceId, native.familyId, binding.epoch), chat)
                val senderQueue = ChatAlbumUploadQueue(context, worker, { it == owner }, { guarded },
                    { video, _, attachment ->
                        val row = MessageRow("$ns|${video.id}", ns, conversationId, video.id, video.id,
                            senderId, "video", video.name, attachment, "", "pending",
                            restoreEpoch = binding.epoch, membershipGeneration = chat.membershipGeneration,
                            sendAdmission = chat.sendAdmission)
                        database.messages().enqueue(row)
                        val result = guarded.request("/conversations/$conversationId/messages", "POST",
                            originalMessageBody(row))
                        delivered.complete(result)
                    }, { _, id -> database.messages().one(ns, id) }, { error("Poster generation failed") })
                withContext(Dispatchers.Main.immediate) { senderQueue.add(owner, Uri.fromFile(source)) }
                withTimeout(60_000) { firstPause.await() }
                val initial = withContext(Dispatchers.Main.immediate) { senderQueue.videos.single() }
                directory = initial.poster.parentFile?.parentFile
                withContext(Dispatchers.Main.immediate) {
                    assertEquals(ChatAlbumPhase.Uploading, initial.phase)
                    assertTrue(initial.fraction > 0)
                    assertNotNull(BitmapFactory.decodeFile(initial.poster.path))
                    senderQueue.toggle(initial)
                    assertEquals(ChatAlbumPhase.Paused, senderQueue.videos.single().phase)
                }
                val paused = api.videoUpload(ChatVideoUploadTarget.status(initial.id), native.familyId)
                assertEquals((2 * 1024 * 1024).toString(), paused.getString("received"))
                withContext(Dispatchers.Main.immediate) { senderQueue.toggle(initial) }
                val sent = withTimeout(180_000) { delivered.await() }
                assertEquals(initial.id, sent.getString("clientMsgId"))
                val remotePoster = peer.download("/media/${sent.getString("attachmentId")}/poster", 512 * 1024)
                assertTrue(remotePoster.second.startsWith("image/jpeg"))
                assertNotNull(BitmapFactory.decodeByteArray(remotePoster.first, 0, remotePoster.first.size))
                val exact = api.videoUpload(ChatVideoUploadTarget.status(initial.id), native.familyId)
                assertEquals("committed", exact.getString("state"))
                assertEquals(source.length().toString(), exact.getString("received"))

                interruptAfterFirst.set(true)
                withContext(Dispatchers.Main.immediate) { senderQueue.add(owner, Uri.fromFile(source)) }
                withTimeout(60_000) { firstInterruption.await() }
                val interrupted = withContext(Dispatchers.Main.immediate) { senderQueue.videos.single() }
                worker.cancel()
                val restored = ChatAlbumUploadQueue(context, reopened, { it == owner }, { guarded },
                    { _, _, _ -> error("Interrupted videos must not be sent") },
                    { _, id -> database.messages().one(ns, id) }, {})
                withContext(Dispatchers.Main.immediate) {
                    restored.display(owner)
                    withTimeout(20_000) {
                        while (restored.videos.none { it.id == interrupted.id }) delay(50)
                    }
                    val bubble = restored.videos.single()
                    assertEquals(interrupted.id, bubble.id)
                    assertEquals(ChatAlbumPhase.Interrupted, bubble.phase)
                    assertNotNull(BitmapFactory.decodeFile(bubble.poster.path))
                    assertFalse(File(bubble.poster.parentFile, "original").exists())
                }
            } finally {
                worker.cancel()
                reopened.cancel()
                directory?.deleteRecursively()
                runCatching { signed.request("/auth/logout", "POST", JSONObject()) }
                runCatching { peer.request("/auth/logout", "POST", JSONObject()) }
                sessions.forgetMemory()
                vault.clear(binding.profile)
                markers.clearAfterSecureCommit(binding.profile)
                database.close()
                context.deleteDatabase(databaseName)
            }
        }
}
