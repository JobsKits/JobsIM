package com.jobs.im

import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import org.json.JSONArray
import org.json.JSONObject

internal data class SyncCheckpoint(val position: String, val guard: String)

internal class SyncCursorHistory {
    private val seen = mutableSetOf<String>()

    fun accepts(cursor: String, position: String, nextCursor: String, nextPosition: String, more: Boolean): Boolean {
        seen.add(cursor)
        if (position == nextPosition) return !more && (nextCursor == cursor || nextCursor !in seen)
        return seen.add(nextCursor)
    }
}

// A single namespace owner survives the yield. WSS and periodic wakes cannot race the next page.
internal suspend fun drainSyncPages(
    current: () -> Boolean,
    committed: suspend (SyncInstall) -> Unit,
    now: () -> Long = { System.nanoTime() / 1_000_000L },
    reschedule: suspend () -> Unit = { delay(50L) },
    install: suspend (SyncCheckpoint?) -> SyncInstall,
): SyncInstall {
    var previous: SyncCheckpoint? = null
    var count = 0
    var started = now()
    while (true) {
        currentCoroutineContext().ensureActive()
        if (!current()) throw CancellationException("SYNC_CONTEXT_CHANGED")
        val page = install(previous)
        currentCoroutineContext().ensureActive()
        if (!current()) throw CancellationException("SYNC_CONTEXT_CHANGED")
        if (!page.more) return page
        committed(page)
        previous = SyncCheckpoint(page.position, page.guard)
        if (++count >= 8 || now() - started >= 2000L) {
            reschedule()
            count = 0
            started = now()
        }
    }
}

class NativeSyncEngine(private val database: ChatDatabase) {
    companion object {
        private val locks = ConcurrentHashMap<String, Mutex>()
        private val obsolete = setOf("SNAPSHOT_EXPIRED", "SNAPSHOT_INVALIDATED", "SYNC_SNAPSHOT_EXPIRED", "SYNC_SNAPSHOT_INVALIDATED", "SYNC_PAGE_NOT_INSTALLABLE", "SYNC_PERMISSION_CHANGED")
    }

    private val store = SyncStore(database)
    private val retryAt = ConcurrentHashMap<SyncIdentity, Long>()
    @Volatile private var proofAfter: Pair<SyncIdentity, String>? = null
    suspend fun responsibility(identity: SyncIdentity) = store.responsibility(identity)

    private suspend fun active(current: () -> Boolean) {
        currentCoroutineContext().ensureActive()
        if (!current()) throw CancellationException("SYNC_CONTEXT_CHANGED")
    }

    private suspend fun reconcile(identity: SyncIdentity, api: Api, current: () -> Boolean): List<SyncOutboxProof> {
        val proofs = mutableListOf<SyncOutboxProof>()
        val after = proofAfter?.takeIf { it.first == identity }?.second.orEmpty()
        val candidates = database.messages().proofCandidates(identity.namespace, after)
        for (row in candidates) {
            active(current)
            proofAfter = identity to row.id
            if (row.senderId != identity.user || row.sendAdmission.isBlank() || row.type != "text" ||
                !row.text.startsWith("JIM1.") || row.attachmentId.isNotBlank()) continue
            val body = runCatching { originalMessageBody(row) }.getOrNull() ?: continue
            try {
                val result = api.request("/conversations/${row.conversationId}/message-results", "POST", body)
                active(current)
                val message = result.optJSONObject("message") ?: result
                SyncProtocol.requireCommittedMessage(message, row.clientMsgId, row.conversationId, identity.user)
                if (!message.optBoolean("deleted") && !message.optBoolean("contentUnavailable") &&
                    message.opt("text") != row.text) continue
                proofs.add(SyncOutboxProof(row.clientMsgId, row.conversationId, body.toString()))
            } catch (error: Exception) {
                active(current)
                if (error is CancellationException || error is SessionVerificationRequired) throw error
                if (error is ApiFailure && error.status == 429) {
                    retryAt[identity] = android.os.SystemClock.elapsedRealtime() + error.retryAfterMs
                    break
                }
                if (error is ApiFailure && error.code in setOf("NOT_A_MEMBER", "HISTORY_NOT_ALLOWED")) {
                    database.messages().freeze(identity.namespace, row.id)
                    throw SyncFailure("SYNC_PERMISSION_CHANGED")
                }
                if (error is ApiFailure && (error.status == 401 || error.code in setOf("RESTORE_EPOCH_CHANGED", "STORE_GENERATION_CHANGED", "DEPLOYMENT_CHANGED", "CONTEXT_CHANGED"))) throw error
                if (error is SyncFailure && error.reason in setOf("SYNC_CONTEXT_CHANGED", "SYNC_PERMISSION_CHANGED", "SYNC_LOCAL_RESTRICTION_CHANGED")) throw error
                // An auxiliary unknown result leaves the original queue intact, but cannot block a verified global deletion.
            }
        }
        return proofs
    }

    suspend fun run(
        identity: SyncIdentity, api: Api, reading: String?, current: () -> Boolean,
        intermediate: suspend (SyncInstall) -> Unit = {}, restricted: (String) -> Unit = {},
    ): SyncInstall =
        locks.getOrPut(identity.namespace) { Mutex() }.withLock {
            active(current)
            if ((retryAt[identity] ?: 0L) > android.os.SystemClock.elapsedRealtime()) throw ApiFailure(429, "SYNC_RATE_LIMITED")
            retryAt.remove(identity)
            var writingPage = false
            try {
                val bootstrap = api.request("/bootstrap")
                active(current)
                if (bootstrap.opt("deploymentId") != identity.deployment || bootstrap.opt("restoreEpoch") != identity.epoch) SyncWire.fail("SYNC_CONTEXT_CHANGED")
                if (bootstrap.optJSONObject("features")?.opt("authoritative_sync") != true) SyncWire.fail("SYNC_CAPABILITY_REQUIRED")
                var control = store.ensure(identity, current)
                control = store.selectSchema(identity, bootstrap.optJSONObject("features")?.opt("sync_self_state") == true, current)
                val schema = control.optString("schemaVersion", "1")
                val suffix = if (schema == "2") "?schemaVersion=2" else ""
                val generation = SyncWire.id(control.opt("storeGeneration"))
                val registered = api.request("/sync/device", "PUT", JSONObject()
                    .put("requestId", control.getString("registrationRequestId")).put("storeGeneration", generation).also {
                        if (schema == "2") it.put("schemaVersion", "2")
                    })
                active(current)
                val stream = SyncWire.id(registered.opt("streamId"))
                identity.checkBinding(registered, generation, stream)
                if (schema == "2" && registered.opt("schemaVersion") != "2") SyncWire.fail("SYNC_SCHEMA_CHANGED")
                if (registered.opt("qualification") != "transport_only" || registered.opt("qualifiedAck") != false) SyncWire.fail()
                control = store.bind(identity, control, stream, current)
                val context = api.request("/sync/context" + suffix)
                active(current)
                store.assertGuard(identity, control, current)
                identity.checkBinding(context, generation, stream)
                if (schema == "2") SelfStateWire.coverage(context.optJSONObject("coverage") ?: SyncWire.fail())
                if (context.opt("qualification") != "transport_only" || context.opt("qualifiedAck") != false || context.opt("afterReceiptEnabled") != false) SyncWire.fail()
                val head = SyncWire.counter(context.opt("head"))
                val permission = SyncWire.digest(context.opt("permissionGeneration"))
                if (control.optString("permissionGeneration").let { it.isNotEmpty() && it != permission }) {
                    store.restrict(identity, "SYNC_PERMISSION_CHANGED", true, current)
                    restricted("SYNC_PERMISSION_CHANGED")
                    control = store.ensure(identity, current)
                }
                val cursors = SyncCursorHistory()
                suspend fun pull(
                    snapshot: SyncManifest? = null, staged: MutableList<SyncPage> = mutableListOf(),
                    values: MutableList<SyncProjection> = mutableListOf(), classification: String = control.getString("classificationWatermark"),
                ): SyncInstall = drainSyncPages(current, intermediate) { previous ->
                    if (previous != null) {
                        control = store.ensure(identity, current)
                        if (control.opt("guardGeneration") != previous.guard || control.opt("position") != previous.position ||
                            control.has("restriction") || control.opt("permissionGeneration") != permission) {
                            SyncWire.fail("SYNC_LOCAL_RESTRICTION_CHANGED")
                        }
                    }
                    val manifest = snapshot.takeIf { previous == null }
                    val cursor = manifest?.token ?: control.getString("cursor")
                    val position = manifest?.boundary ?: control.getString("position")
                    active(current)
                    val wire = api.request("/sync/changes?cursor=" + java.net.URLEncoder.encode(cursor, "UTF-8") +
                        "&limit=500" + if (schema == "2") "&schemaVersion=2" else "")
                    active(current)
                    val delta = SyncProtocol.changes(wire, position, identity.epoch, permission)
                    if (!cursors.accepts(cursor, position, delta.cursor, delta.position, delta.more)) {
                        if (manifest == null) store.markBacklog(identity, control, current)
                        SyncWire.fail("SYNC_NO_PROGRESS")
                    }
                    val proofs = if (delta.more) emptyList() else reconcile(identity, api, current)
                    active(current)
                    writingPage = true
                    val installed = store.commit(identity, control, manifest, if (manifest == null) emptyList() else staged, delta,
                        if (manifest == null) delta.items else values + delta.items, classification, proofs, reading, current)
                    writingPage = false
                    staged.clear()
                    values.clear()
                    installed
                }
                if (control.has("cursor") && !control.has("restriction") && control.opt("permissionGeneration") == permission) {
                    if (head.toLong() > control.getString("position").toLong()) {
                        control = store.markBacklog(identity, control, current)
                    }
                    return@withLock pull()
                }
                control = store.begin(identity, control, current)
                val request = control.getJSONObject("snapshotRequest")
                val raw = api.request("/sync/snapshots", "POST", JSONObject(request.toString()))
                active(current)
                val manifest = SyncManifest(raw).also { it.check(identity, generation, stream, schema) }
                if (manifest.permission != permission) SyncWire.fail("SYNC_PERMISSION_CHANGED")
                control = store.manifest(identity, manifest, request.getString("requestId"), control, current)
                val pages = mutableListOf<SyncPage>(); val values = mutableListOf<SyncProjection>(); val seen = mutableSetOf<String>()
                for (index in 0 until manifest.pages.length()) {
                    val page = api.request("/sync/snapshots/${manifest.id}/pages/$index")
                    active(current)
                    val parsed = SyncProtocol.page(page, manifest, index)
                    if (parsed.refs.any { !seen.add(it.key) }) SyncWire.fail("SYNC_DUPLICATE_REFERENCE")
                    store.page(identity, manifest, parsed, control, current)
                    pages.add(parsed); values.addAll(parsed.items)
                }
                val validationResult = api.request("/sync/snapshots/${manifest.id}/validate", "POST", JSONObject().put("pageDigests", JSONArray().also { a -> pages.forEach { a.put(it.digest) } }))
                active(current)
                val classification = SyncProtocol.validation(validationResult, manifest)
                // A validated cut is not shown until a current-permission delta confirms it.
                pull(manifest, pages, values, classification)
            } catch (error: Exception) {
                if (error is CancellationException || !current()) throw error
                // Room has already rolled back. Do not archive a valid cursor for a storage failure.
                if (writingPage && error !is SyncFailure) throw error
                if (error is ApiFailure && error.status == 429) {
                    retryAt[identity] = android.os.SystemClock.elapsedRealtime() + error.retryAfterMs
                    throw error
                }
                if (error is ApiFailure && (error.status >= 500 || error.code in setOf("SYNC_EVENT_TOO_LARGE", "SYNC_METADATA_TOO_LARGE"))) throw error
                if (error is SyncFailure && error.reason in setOf("SYNC_NO_PROGRESS", "SYNC_LOCAL_RESTRICTION_CHANGED")) throw error
                if (error is java.net.SocketException || error is java.net.SocketTimeoutException ||
                    error is java.net.UnknownHostException) throw error
                val reason = when (error) { is SyncFailure -> error.reason; is ApiFailure -> error.code; else -> "SYNC_UNAVAILABLE" }
                runCatching { store.restrict(identity, reason, reason in obsolete, current) }
                restricted(reason)
                throw error
            }
        }
}
