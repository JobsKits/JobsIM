// Created by Jobs on 2026年12月31日，星期四.
package com.jobs.im

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONObject

internal data class ChatRoster(val devices: List<ChatDevice>, val missing: Boolean) {
    val pins get() = devices.groupBy { it.user }.mapValues { (_, values) -> values.map { it.pin }.sorted().joinToString("|") }
}

internal data class ChatInspection(val local: ChatDevice, val own: List<ChatDevice>, val roster: ChatRoster?)

internal fun chatVaultName(deployment: String, user: String) = "JobsIM.E2EE.v1|$deployment|$user"

internal class EncryptedChat(
    private val vault: TokenVault,
    deployment: String,
    private val user: String,
) {
    private val profile = chatVaultName(deployment, user)
    private val mutex = Mutex()
    private var keys: ChatKeys? = null
    private var directory: JSONObject? = null
    private val resolved = mutableMapOf<String, ChatDevice>()

    private suspend fun local(): ChatKeys = mutex.withLock {
        keys ?: withContext(Dispatchers.IO) {
            val record = vault.chatRecord(profile)
            val key = if (record == null) ChatKeys.create(user).also { vault.save(profile, it.store()) }
                else ChatKeys.restore(record)
            require(key.device.user == user)
            directory = vault.chatRecord("$profile|trust")?.let { JSONObject(it) } ?: JSONObject()
            key.also { keys = it }
        }
    }

    suspend fun enroll(api: Api): ChatDevice {
        val key = local()
        val result = api.request("/e2ee/devices", "POST", key.registration())
        return withContext(Dispatchers.Default) {
            ChatDevice(result).also { require(it.user == user && it.pin == key.device.pin) }
        }
    }

    private suspend fun devices(result: JSONObject) = withContext(Dispatchers.Default) {
        val a = result.getJSONArray("items")
        List(a.length()) { ChatDevice(a.getJSONObject(it)) }.also {
            require(it.distinctBy { d -> d.kid }.size == it.size)
        }
    }

    private suspend fun roster(api: Api, conversation: Conversation): ChatRoster {
        val result = api.request("/conversations/" + conversation.id + "/e2ee")
        val list = devices(result)
        val missing = result.getJSONArray("missing")
        val absent = List(missing.length()) { missing.getString(it) }
        require(list.all { it.status == "active" } &&
            (list.map { it.user } + absent).toSet() == conversation.memberIds.toSet() + user) { "E2EE_CHANGED" }
        val key = local()
        require(list.any { it.user == user && it.pin == key.device.pin }) { "E2EE_PENDING" }
        return ChatRoster(list, absent.isNotEmpty())
    }

    suspend fun inspect(api: Api, conversation: Conversation?): ChatInspection {
        val current = enroll(api)
        val own = devices(api.request("/e2ee/devices"))
        require(own.all { it.user == user } && own.any { it.pin == current.pin && it.status == current.status })
        val roster = if (conversation != null && current.status == "active") roster(api, conversation) else null
        return ChatInspection(current, own, roster)
    }

    suspend fun authorize(api: Api, target: ChatDevice, action: String) {
        val key = local()
        val body = withContext(Dispatchers.Default) { key.authorize(target, action) }
        require(api.request("/e2ee/authorize", "POST", body).opt("ok") == true)
    }

    suspend fun confirm(api: Api, conversation: Conversation, preview: ChatRoster) {
        val fresh = roster(api, conversation)
        require(!fresh.missing && !preview.missing && fresh.pins == preview.pins) { "E2EE_CHANGED" }
        pin(fresh, confirmed = true)
    }

    // Keep previously verified signers for old ciphertext, separately from active recipients.
    private suspend fun pin(roster: ChatRoster, confirmed: Boolean) = mutex.withLock {
        withContext(Dispatchers.IO) {
            val prior = checkNotNull(directory)
            val pins = roster.pins
            if (pins.all { (id, value) -> prior.opt("peer:$id") == value }) return@withContext
            val next = JSONObject(prior.toString())
            for ((id, value) in pins) {
                val old = prior.opt("peer:$id")
                if (!confirmed) {
                    require(if (old != null) old == value else id != user || value == keys?.device?.pin) { "E2EE_CHANGED" }
                }
                next.put("peer:$id", value)
            }
            for (d in roster.devices) next.put("key:" + d.kid, d.value)
            val json = next.toString()
            require(json.toByteArray().size <= 8 * 1024 * 1024 - 32) { "E2EE_STORAGE" }
            vault.save("$profile|trust", json)
            directory = next
            for (d in roster.devices) resolved[d.kid] = d
        }
    }

    suspend fun seal(api: Api, conversation: Conversation, mid: String, text: String, file: ChatFile? = null): String {
        val current = enroll(api)
        require(current.status == "active") { if (current.status == "pending") "E2EE_PENDING" else "E2EE_REVOKED" }
        val targets = roster(api, conversation)
        require(!targets.missing) { "E2EE_MISSING" }
        pin(targets, confirmed = false)
        val key = local()
        return withContext(Dispatchers.Default) { key.seal(conversation.id, mid, targets.devices, text, file) }
    }

    suspend fun open(api: Api, row: MessageRow): OpenedChat {
        require(row.type == "text" && !row.forwarded && row.attachmentId.isEmpty() && !row.retracted &&
            !row.contentUnavailable && !row.forwardUnavailable)
        val key = local()
        var unseen: ChatDevice? = null
        val opened = withContext(Dispatchers.Default) {
            key.open(row.conversationId, row.clientMsgId, row.senderId, row.text) { kid ->
                val known = mutex.withLock {
                    if (kid == key.device.kid) key.device else resolved[kid] ?:
                        directory?.optJSONObject("key:$kid")?.let { ChatDevice(it).also { d -> resolved[kid] = d } }
                }
                known ?: run {
                    val result = withContext(Dispatchers.Main) { api.request("/e2ee/keys/$kid") }
                    ChatDevice(result).also {
                        require(it.user != user && it.status == "active")
                        unseen = it
                    }
                }
            }
        }
        unseen?.let { pin(ChatRoster(listOf(it), false), confirmed = false) }
        return opened
    }
}

// Final transport guard also covers the pre-upgrade durable queues and old servers.
internal fun checkChatWrite(path: String, method: String, body: JSONObject?) {
    val route = path.substringBefore('?').removePrefix("/api")
    require(route != "/search") { "E2EE_REQUIRED" }
    if (method == "GET") return
    require(!route.matches(Regex("/conversations/[^/]+/draft(-results)?")) &&
        !(method == "PATCH" && route.startsWith("/messages/")) &&
        !(route.startsWith("/media") && !route.startsWith("/media/contact-verification")) &&
        route != "/sync/migrations") { "E2EE_REQUIRED" }
    if (route.matches(Regex("/conversations/[^/]+/(messages|message-results)"))) {
        val wire = body?.optString("text").orEmpty()
        val allowed = setOf("clientMsgId", "restoreEpoch", "type", "text", "sendAdmission", "mentionedUserIds", "mentionAll", "replyToId")
        require(body != null && body.keys().asSequence().all { it in allowed } &&
            body.opt("type") == "text" && wire.length <= chatWireLimit &&
            wire.matches(Regex("JIM1\\.[A-Za-z0-9_-]{1,2048}\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]{342}"))) { "E2EE_REQUIRED" }
    }
}
