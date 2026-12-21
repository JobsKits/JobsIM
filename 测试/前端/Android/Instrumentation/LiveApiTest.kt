package com.jobs.im

import android.app.Application
import android.util.Base64
import androidx.lifecycle.ViewModelStore
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.util.UUID
import java.util.concurrent.ConcurrentLinkedQueue
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class LiveApiTest {
    @Test
    fun verifiedTlsTwoAccountMessageContract() = runBlocking {
        val arguments = InstrumentationRegistry.getArguments()
        val base = arguments.getString("liveUrl")
        val encodedCa = arguments.getString("caBase64")
        assumeTrue(
            "Live service and test CA are explicit inputs",
            !base.isNullOrEmpty() && !encodedCa.isNullOrEmpty(),
        )
        val ca = Base64.decode(encodedCa, Base64.DEFAULT)
        val anonymous = Api(Isolation.endpoint(base!!), ca = ca)
        val bootstrap = anonymous.request("/bootstrap")
        assertEquals(arguments.getString("deploymentId"), bootstrap.getString("deploymentId"))
        assertEquals(1, bootstrap.getInt("protocolVersion"))
        assertTrue(
            "Untrusted local test CA must fail closed",
            runCatching { Api(base).request("/bootstrap") }.isFailure,
        )
        val suffix = System.currentTimeMillis().toString()
        val password = "Native-test-" + UUID.randomUUID().toString()
        suspend fun account(name: String, requestId: String = UUID.randomUUID().toString()): JSONObject =
            anonymous.request(
                "/auth/register",
                "POST",
                JSONObject()
                    .put("username", name)
                    .put("password", password)
                    .put("deviceName", "JobsIM instrumentation")
                    .put("requestId", requestId),
            )
        val aRequest = UUID.randomUUID().toString()
        val a = account("android_a_$suffix", aRequest)
        val b = account("android_b_$suffix")
        val apiA = Api(base, a.getString("token"), ca)
        val apiB = Api(base, b.getString("token"), ca)
        val bId = b.getJSONObject("user").getString("id")
        val realtime = if (arguments.getString("verifyLiveWake") == "true") LiveSync(base, ca) else null
        try {
            val request =
                apiA.request(
                    "/contacts/requests",
                    "POST",
                    JSONObject().put("userId", bId).put("requestId", UUID.randomUUID().toString()),
                )
            apiB.request(
                "/contacts/requests/" + request.getString("id") + "/accept",
                "POST",
                JSONObject(),
            )
            val conversation =
                apiA.request(
                    "/conversations",
                    "POST",
                    JSONObject()
                        .put("kind", "direct")
                        .put("title", "Native integration")
                        .put("memberIds", org.json.JSONArray(listOf(bId))),
                )
            val snapshot = conversationSnapshot(apiA, conversation.getString("id"))
            val path = "/conversations/" + conversation.getString("id") + "/messages"
            if (realtime != null) {
                apiB.request(
                    "/sync/device",
                    "PUT",
                    JSONObject()
                        .put("requestId", UUID.randomUUID().toString())
                        .put("storeGeneration", UUID.randomUUID().toString()),
                )
                realtime.open(b.getString("token"))
                assertTrue("TLS WebSocket selected jobsim-sync-v1", realtime.awaitWake(10000))
                assertTrue(realtime.connected)
                realtime.awaitWake(500)
            }
            val payload =
                JSONObject()
                    .put("sendAdmission", snapshot.getString("sendAdmission"))
                    .put("clientMsgId", UUID.randomUUID().toString())
                    .put("type", "text")
                    .put("text", "Native HTTPS fixture")
            val sent = apiA.request(path, "POST", payload)
            if (realtime != null) {
                assertTrue("Authorized peer received a WSS synchronization hint", realtime.awaitWake(10000))
            }
            val duplicate = apiA.request(path, "POST", payload)
            assertEquals(sent.getString("id"), duplicate.getString("id"))
            val received = apiB.request(path + "?after=0&limit=100").getJSONArray("items")
            assertTrue(
                (0 until received.length()).any {
                    received.getJSONObject(it).getString("id") == sent.getString("id")
                }
            )
            val id = sent.getString("id")
            apiA.request(
                "/messages/$id",
                "PATCH",
                JSONObject()
                    .put("text", "Native edited fixture")
                    .put("expectedVersion", sent.getString("version")),
            )
            apiB.request("/messages/$id/reactions", "POST", JSONObject().put("emoji", "👍"))
            apiA.request("/messages/$id/pin", "PUT", JSONObject())
            apiB.request("/messages/$id/favorite", "PUT", JSONObject())
            val media =
                apiA.upload(
                    "native-fixture.txt",
                    "text/plain",
                    "Native attachment fixture".toByteArray(),
                )
            apiA.request(
                path,
                "POST",
                JSONObject()
                    .put("sendAdmission", snapshot.getString("sendAdmission"))
                    .put("clientMsgId", UUID.randomUUID().toString())
                    .put("type", "file")
                    .put("text", "native-fixture.txt")
                    .put("attachmentId", media.getString("id")),
            )
            apiA.request("/messages/$id", "DELETE")
            assertEquals(
                bId,
                apiB.request("/me").let { it.optJSONObject("user") ?: it }.getString("id"),
            )
            if (arguments.getString("verifyOfflineSend") == "true") {
                verifyOfflineSend(base, ca, bootstrap, a, aRequest, conversation.getString("id"))
            }
        } finally {
            realtime?.close()
            apiA.request("/auth/logout", "POST", JSONObject())
            apiB.request("/auth/logout", "POST", JSONObject())
        }
    }

    private suspend fun verifyOfflineSend(base: String, ca: ByteArray, bootstrap: JSONObject,
        account: JSONObject, registration: String, conversation: String) {
        val app = InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as Application
        val prefs = app.getSharedPreferences("JobsIM.settings", 0)
        val keys = listOf("profile", "url", "deployment", "restoreEpoch", "ca")
        val previous = keys.associateWith { prefs.getString(it, null) }
        val profile = UUID.randomUUID().toString()
        val binding = SessionBinding(profile, base, bootstrap.getString("deploymentId"), bootstrap.getString("restoreEpoch"))
        val session = NativeSession.delivery(account, binding)
        val database = ChatDatabase.open(app, false)
        val vault = TokenVault(app)
        val markers = NonSecretSessionState(app)
        val owner = "android-offline-send-fixture"
        val coordinator = SessionCoordinator(vault, markers, { database.messages() },
            { target, token -> Api(target.origin, token, ca) }, { owner })
        val offline = AtomicBoolean(false)
        val writes = ConcurrentLinkedQueue<Pair<String, String>>()
        val models = ViewModelStore()
        try {
            prefs.edit().putString("profile", profile).putString("url", binding.origin)
                .putString("deployment", binding.deployment).putString("restoreEpoch", binding.epoch)
                .putString("ca", Base64.encodeToString(ca, Base64.NO_WRAP)).commit()
            coordinator.prepareInitial(binding, InitialAuthIntent(registration, "register", session.username), owner)
            coordinator.commitInitial(session, registration, owner)
            val model = withContext(Dispatchers.Main) {
                ChatModel(app) { url, token, trust ->
                    object : Api(url, token, trust) {
                        override suspend fun request(path: String, method: String, data: JSONObject?): JSONObject {
                            if (offline.get()) throw java.net.SocketTimeoutException("Fixture offline")
                            if (method == "POST" && path.startsWith("/conversations/$conversation/") &&
                                (path.endsWith("/messages") || path.endsWith("/message-results"))
                            ) writes.add(path.substringAfterLast('/') to data?.getString("clientMsgId").orEmpty())
                            return super.request(path, method, data)
                        }
                    }
                }.also { models.put("mobile-offline", it) }
            }
            val selected = withContext(Dispatchers.Main) {
                withTimeout(20000) {
                    while (!model.selfState.enabled || model.conversations.none { it.id == conversation }) delay(50)
                }
                model.onForeground(false)
                model.conversations.single { it.id == conversation }
            }
            val text = "Offline native fixture"
            withContext(Dispatchers.Main) {
                model.open(selected).join()
                assertTrue(model.draftReady)
                model.updateDraft(text)
                offline.set(true)
                model.send(text).join()
                assertTrue(model.offline)
                assertEquals("", model.draft)
            }
            val pending = database.messages().pending(model.storageNamespace).single()
            assertEquals(text, pending.text)
            assertEquals(selected.sendAdmission, pending.sendAdmission)
            assertTrue(writes.isEmpty())
            offline.set(false)
            withContext(Dispatchers.Main) { model.reconcileMessage(pending).join() }
            assertEquals(listOf("message-results" to pending.clientMsgId), writes.toList())
            assertEquals(pending, database.messages().pending(model.storageNamespace).single())
            withContext(Dispatchers.Main) { model.retry(pending).join() }
            assertEquals(listOf("message-results", "message-results", "messages"),
                writes.toList().map { it.first })
            assertTrue(writes.all { it.second == pending.clientMsgId })
            assertTrue(database.messages().pending(model.storageNamespace).isEmpty())
        } finally {
            withContext(Dispatchers.Main) { models.clear() }
            vault.clear(profile)
            markers.clearAfterSecureCommit(profile)
            prefs.edit().also { edit -> previous.forEach { (key, value) -> edit.putString(key, value) } }.commit()
            database.close()
        }
    }
}
