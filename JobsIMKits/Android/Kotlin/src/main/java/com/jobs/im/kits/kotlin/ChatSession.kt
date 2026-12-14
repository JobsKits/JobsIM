package com.jobs.im.kits.kotlin

import java.util.UUID
import java.util.concurrent.CompletionStage
import java.util.concurrent.Executor

/** All public operations and dispatched completions run on the panel's UI thread. */
internal class ChatSession(
    private val expectedKind: ChatTarget.Kind,
    private val dispatch: Executor,
    private val render: () -> Unit,
) {
    internal data class Pending(val id: String, val text: String, val failed: Boolean)

    private val history = linkedMapOf<String, ChatTarget.Message>()
    private val accepted = linkedMapOf<String, ChatTarget.Message>()
    private val outgoing = linkedMapOf<String, Pending>()
    private var epoch = 0L

    var target: ChatTarget? = null
        private set
    var loading = false
        private set
    var loadFailed = false
        private set

    val messages: List<ChatTarget.Message> get() = history.values + accepted.values
    val pending: List<Pending> get() = outgoing.values.toList()
    val empty: Boolean get() = history.isEmpty() && accepted.isEmpty() && outgoing.isEmpty()

    fun bind(next: ChatTarget) {
        close()
        require(next.kind == expectedKind) { "Unexpected conversation kind" }
        target = next
        refresh()
    }

    fun close() {
        epoch++
        target = null
        history.clear()
        accepted.clear()
        outgoing.clear()
        loading = false
        loadFailed = false
        render()
    }

    fun refresh() {
        val active = target ?: return
        if (loading) return
        val requestEpoch = epoch
        loading = true
        loadFailed = false
        render()
        observe({ active.transport.listMessages(active.conversationId) }) { rows, failure ->
            if (epoch != requestEpoch) return@observe
            loading = false
            val validRows = rows?.takeIf { page ->
                page.all { item: ChatTarget.Message? -> item?.conversationId == active.conversationId }
            }
            loadFailed = failure != null || validRows == null
            if (!loadFailed && validRows != null) {
                history.clear()
                for (row in validRows) {
                    if (row.senderId == active.currentUserId) row.clientMsgId?.let(outgoing::remove)
                    history[row.id] = row
                    accepted.remove(row.id)
                }
            }
            render()
        }
    }

    fun canSend(text: String): Boolean =
        target != null && text.isNotBlank() && text.toByteArray(Charsets.UTF_8).size <= 16384

    fun send(text: String): Boolean {
        if (!canSend(text)) return false
        transmit(Pending(UUID.randomUUID().toString(), text, false))
        return true
    }

    fun retry(clientMsgId: String) {
        val original = outgoing[clientMsgId] ?: return
        if (target != null && original.failed) transmit(original)
    }

    private fun transmit(original: Pending) {
        val active = target ?: return
        val requestEpoch = epoch
        outgoing[original.id] = original.copy(failed = false)
        render()
        observe({ active.transport.sendText(active.conversationId, original.text, original.id) }) { result, failure ->
            if (epoch != requestEpoch || original.id !in outgoing) return@observe
            if (failure == null && result != null && result.clientMsgId == original.id &&
                result.senderId == active.currentUserId && result.conversationId == active.conversationId
            ) {
                outgoing.remove(original.id)
                if (result.id !in history) accepted[result.id] = result
            } else {
                outgoing[original.id] = original.copy(failed = true)
            }
            render()
        }
    }

    private fun <T> observe(
        call: () -> CompletionStage<T>?,
        completion: (T?, Throwable?) -> Unit,
    ) {
        val stage = try {
            call() ?: throw IllegalStateException("Missing transport completion")
        } catch (failure: RuntimeException) {
            completion(null, failure)
            return
        }
        stage.whenComplete { value, failure ->
            dispatch.execute { completion(value, failure) }
        }
    }
}
