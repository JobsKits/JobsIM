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

    // 已发布的窗口只追加回执。视图固定长度，下一份历史在独立窗口校验。
    private class Timeline {
        val rows = mutableListOf<ChatTarget.Message>()
        val positions = hashMapOf<String, Int>()
        var historySize = 0
        var snapshot: List<ChatTarget.Message> = emptyList()

        fun publish() {
            snapshot = object : AbstractList<ChatTarget.Message>() {
                override val size = rows.size
                override fun get(index: Int): ChatTarget.Message {
                    if (index >= size) throw IndexOutOfBoundsException()
                    return rows[index]
                }
            }
        }

        fun compatible(item: ChatTarget.Message): Boolean {
            val found = rows[positions[item.id] ?: return true]
            return found.senderId == item.senderId &&
                (found.clientMsgId.isNullOrEmpty() || item.clientMsgId.isNullOrEmpty() ||
                    found.clientMsgId == item.clientMsgId)
        }

        fun put(item: ChatTarget.Message) {
            val index = positions.putIfAbsent(item.id, rows.size)
            if (index == null) rows.add(item) else rows[index] = item
        }
    }

    private var timeline = Timeline()
    private val outgoing = linkedMapOf<String, Pending>()
    private var epoch = 0L

    var target: ChatTarget? = null
        private set
    var loading = false
        private set
    var loadFailed = false
        private set

    val messages: List<ChatTarget.Message> get() = timeline.snapshot
    fun positionOf(id: String): Int = timeline.positions[id] ?: -1
    val pending: List<Pending> get() = outgoing.values.toList()
    val empty: Boolean get() = timeline.rows.isEmpty() && outgoing.isEmpty()

    fun bind(next: ChatTarget) {
        close()
        require(next.kind == expectedKind) { "Unexpected conversation kind" }
        target = next
        refresh()
    }

    fun close() {
        epoch++
        target = null
        timeline = Timeline()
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
            loadFailed = failure != null || rows == null || !applyHistory(active, rows)
            render()
        }
    }

    private fun applyHistory(active: ChatTarget, rows: List<ChatTarget.Message?>): Boolean {
        val next = Timeline()
        for (row in rows) {
            if (row == null || row.conversationId != active.conversationId ||
                !timeline.compatible(row) || !next.compatible(row)
            ) return false
            next.put(row)
        }
        next.historySize = next.rows.size
        for (index in timeline.historySize until timeline.rows.size) {
            val receipt = timeline.rows[index]
            if (receipt.id !in next.positions) next.put(receipt)
        }
        // 只有整页通过校验，权威历史中的本人消息才能清除待发。
        if (outgoing.isNotEmpty()) {
            for (index in 0 until next.historySize) {
                val row = next.rows[index]
                if (row.senderId == active.currentUserId) row.clientMsgId?.let(outgoing::remove)
            }
        }
        next.publish()
        timeline = next
        return true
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
                result.senderId == active.currentUserId && result.conversationId == active.conversationId &&
                timeline.compatible(result)
            ) {
                outgoing.remove(original.id)
                if (result.id !in timeline.positions) {
                    timeline.put(result)
                    timeline.publish()
                }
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
