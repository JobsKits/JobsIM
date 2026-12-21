package com.jobs.im.kits.kotlin

import java.util.concurrent.CompletableFuture
import java.util.concurrent.Executor
import org.junit.Assert.*
import org.junit.Test

class ChatSessionTest {
    private data class Call(
        val conversationId: String,
        val text: String,
        val clientMsgId: String,
        val result: CompletableFuture<ChatTarget.Message> = CompletableFuture(),
    )

    private class Transport : ChatTarget.Transport {
        val sends = mutableListOf<Call>()
        var history = CompletableFuture<List<ChatTarget.Message>>()

        override fun listMessages(conversationId: String) = history

        override fun sendText(conversationId: String, text: String, clientMsgId: String): CompletableFuture<ChatTarget.Message> =
            Call(conversationId, text, clientMsgId).also { sends += it }.result
    }

    private fun target(kind: ChatTarget.Kind, id: String, transport: Transport) =
        ChatTarget(kind, id, "host-user", null, transport)

    private fun session(kind: ChatTarget.Kind) = ChatSession(kind, Executor(Runnable::run)) {}

    @Test fun retriesOriginalOnceAndMergesOnlyAnAttributedResult() {
        val transport = Transport()
        val session = session(ChatTarget.Kind.DIRECT)
        session.bind(target(ChatTarget.Kind.DIRECT, "direct", transport))
        assertTrue(session.send("same text"))
        val original = transport.sends.single()
        original.result.completeExceptionally(IllegalStateException("Transport unavailable"))
        assertTrue(session.pending.single().failed)
        session.retry(original.clientMsgId)
        session.retry(original.clientMsgId)
        assertEquals(2, transport.sends.size)
        val retry = transport.sends.last()
        assertEquals(original.clientMsgId, retry.clientMsgId)
        assertEquals(original.text, retry.text)
        retry.result.complete(ChatTarget.Message("unrelated", "other", "host-user", null, retry.clientMsgId, "same text"))
        assertTrue(session.pending.single().failed)
        assertTrue(session.messages.isEmpty())
        session.retry(original.clientMsgId)
        val accepted = ChatTarget.Message("server", "direct", "host-user", null, original.clientMsgId, original.text)
        transport.sends.last().result.complete(accepted)
        transport.history.complete(listOf(accepted))
        assertEquals(listOf(accepted), session.messages)
        assertTrue(session.pending.isEmpty())
        assertTrue(session.send("same text"))
        assertNotEquals(original.clientMsgId, transport.sends.last().clientMsgId)
    }

    @Test fun ignoresOldResultsAfterSwitchAndClose() {
        val old = Transport()
        val next = Transport()
        val session = session(ChatTarget.Kind.GROUP)
        session.bind(target(ChatTarget.Kind.GROUP, "old-room", old))
        assertTrue(session.send("old pending"))
        val oldCall = old.sends.single()
        session.bind(target(ChatTarget.Kind.GROUP, "new-room", next))
        old.history.complete(listOf(ChatTarget.Message("old-history", "old-room", "member", "Old name", null, "old text")))
        oldCall.result.complete(ChatTarget.Message("old-send", "old-room", "host-user", null, oldCall.clientMsgId, oldCall.text))
        assertTrue(session.messages.isEmpty())
        assertTrue(session.pending.isEmpty())
        session.close()
        next.history.complete(listOf(ChatTarget.Message("new-history", "new-room", "member", "New name", null, "new text")))
        assertNull(session.target)
        assertTrue(session.empty)
    }

    @Test fun ownHistoryConfirmsOriginalAndLateFailureCannotRestorePending() {
        val transport = Transport()
        val session = session(ChatTarget.Kind.DIRECT)
        session.bind(target(ChatTarget.Kind.DIRECT, "direct", transport))
        assertTrue(session.send("accepted before timeout"))
        val original = transport.sends.single()
        val peer = ChatTarget.Message("peer-message", "direct", "peer", null, original.clientMsgId, "peer text")
        val accepted = ChatTarget.Message("accepted", "direct", "host-user", null, original.clientMsgId, original.text)
        transport.history.complete(listOf(peer, accepted))
        assertTrue(session.pending.isEmpty())
        original.result.completeExceptionally(IllegalStateException("Reply lost"))
        assertTrue(session.pending.isEmpty())
        session.retry(original.clientMsgId)
        assertEquals(1, transport.sends.size)
        assertEquals(listOf(peer, accepted), session.messages)
    }

    @Test fun lateHistorySortsBeforeAcceptedResponseAndDoesNotDuplicateItsServerId() {
        val transport = Transport()
        val session = session(ChatTarget.Kind.GROUP)
        session.bind(target(ChatTarget.Kind.GROUP, "group", transport))
        assertTrue(session.send("new text"))
        val original = transport.sends.single()
        val earlier = ChatTarget.Message("early", "group", "peer", "Peer", null, "old text")
        val accepted = ChatTarget.Message("server-id", "group", "host-user", null, original.clientMsgId, original.text)
        original.result.complete(accepted)
        transport.history.complete(listOf(earlier))
        assertEquals(listOf(earlier, accepted), session.messages)
        transport.history = CompletableFuture.completedFuture(listOf(earlier, accepted))
        session.refresh()
        assertEquals(listOf(earlier, accepted), session.messages)
    }

    @Test fun largeSnapshotRetainsAllRowsAndReplacesOnlyAfterValidation() {
        val transport = Transport()
        val session = session(ChatTarget.Kind.DIRECT)
        session.bind(target(ChatTarget.Kind.DIRECT, "direct", transport))
        val history = List(10000) { ChatTarget.Message("id-$it", "direct", "peer", null, null, "row $it") }
        transport.history.complete(history)
        assertEquals(history, session.messages)
        transport.history = CompletableFuture.completedFuture(listOf(
            history.first(), ChatTarget.Message("other", "wrong", "peer", null, null, "wrong"),
        ))
        session.refresh()
        assertTrue(session.loadFailed)
        assertEquals(history, session.messages)
        transport.history = CompletableFuture.completedFuture(history.takeLast(1000))
        session.refresh()
        assertEquals(history.takeLast(1000), session.messages)
        transport.history = CompletableFuture.completedFuture(emptyList())
        session.refresh()
        assertTrue(session.empty)
    }

    @Test fun conflictingIdentityCannotAcknowledgeOrReplaceAnyRow() {
        val transport = Transport()
        val session = session(ChatTarget.Kind.DIRECT)
        session.bind(target(ChatTarget.Kind.DIRECT, "direct", transport))
        val peer = ChatTarget.Message("peer", "direct", "peer", null, null, "existing")
        transport.history.complete(listOf(peer))
        assertTrue(session.send("original"))
        val original = transport.sends.single()
        val own = ChatTarget.Message("saved", "direct", "host-user", null, original.clientMsgId, original.text)
        transport.history = CompletableFuture.completedFuture(listOf(own, own.copy(senderId = "peer")))
        session.refresh()
        assertTrue(session.loadFailed)
        assertEquals(listOf(peer), session.messages)
        assertEquals(original.clientMsgId, session.pending.single().id)
        original.result.complete(own.copy(id = peer.id))
        assertTrue(session.pending.single().failed)
        session.retry(original.clientMsgId)
        val retry = transport.sends.last()
        assertEquals(original.clientMsgId, retry.clientMsgId)
        retry.result.complete(own)
        transport.history = CompletableFuture.completedFuture(listOf(own.copy(clientMsgId = "other")))
        session.refresh()
        assertTrue(session.loadFailed)
        assertEquals(listOf(peer, own), session.messages)
        transport.history = CompletableFuture.completedFuture(listOf(peer, own))
        session.refresh()
        assertFalse(session.loadFailed)
        assertTrue(session.pending.isEmpty())
        assertEquals(listOf(peer, own), session.messages)
    }

    @Test fun longHistorySnapshotStaysStableAcrossContinuousReceiptsAndReopen() {
        val transport = Transport()
        val session = session(ChatTarget.Kind.GROUP)
        session.bind(target(ChatTarget.Kind.GROUP, "group", transport))
        val history = List(10000) { ChatTarget.Message("h$it", "group", "peer", null, null, "row") }
        transport.history.complete(history)
        val first = session.messages
        repeat(1000) { index ->
            val before = session.messages
            assertTrue(session.send("text"))
            assertSame(before, session.messages)
            val call = transport.sends.last()
            call.result.complete(ChatTarget.Message("s$index", "group", "host-user", null, call.clientMsgId, call.text))
            assertEquals(10000 + index, before.size)
            assertEquals(before.size, session.positionOf("s$index"))
        }
        assertEquals(history, first)
        assertThrows(IndexOutOfBoundsException::class.java) { first[10000] }
        assertEquals(11000, session.messages.size)
        assertEquals(9999, session.positionOf("h9999"))
        session.close()
        assertEquals(-1, session.positionOf("h9999"))
        assertTrue(session.empty)
        session.bind(target(ChatTarget.Kind.GROUP, "group", transport))
        assertEquals(history, session.messages)
    }

    @Test fun enforcesKindAndScopeAndTextLimit() {
        val transport = Transport()
        val session = session(ChatTarget.Kind.GROUP)
        assertThrows(IllegalArgumentException::class.java) {
            session.bind(target(ChatTarget.Kind.DIRECT, "direct", transport))
        }
        assertNull(session.target)
        session.bind(target(ChatTarget.Kind.GROUP, "group", transport))
        assertFalse(session.send("  "))
        assertFalse(session.send("字".repeat(5462)))
        assertTrue(transport.sends.isEmpty())
        transport.history.complete(listOf(ChatTarget.Message("wrong", "different-group", "member", "Member name", null, "hidden")))
        assertTrue(session.loadFailed)
        assertTrue(session.messages.isEmpty())
    }
}
