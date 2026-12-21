package com.jobs.im.kits.java;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotEquals;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertSame;
import static org.junit.Assert.assertThrows;
import static org.junit.Assert.assertTrue;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CompletableFuture;
import org.junit.Test;

public final class ChatSessionTest {
    private record Call(String conversationId, String text, String clientMsgId, CompletableFuture<ChatTarget.Message> result) {}

    private static final class Transport implements ChatTarget.Transport {
        final List<Call> sends = new ArrayList<>();
        CompletableFuture<List<ChatTarget.Message>> history = new CompletableFuture<>();

        @Override public CompletableFuture<List<ChatTarget.Message>> listMessages(String conversationId) {
            return history;
        }

        @Override public CompletableFuture<ChatTarget.Message> sendText(String conversationId, String text, String clientMsgId) {
            var call = new Call(conversationId, text, clientMsgId, new CompletableFuture<>());
            sends.add(call);
            return call.result();
        }
    }

    private static ChatTarget target(ChatTarget.Kind kind, String id, Transport transport) {
        return new ChatTarget(kind, id, "host-user", null, transport);
    }

    @Test public void retriesOriginalOnceAndMergesOnlyAnAttributedResult() {
        Transport transport = new Transport();
        var session = new ChatSession(ChatTarget.Kind.DIRECT, Runnable::run, () -> {});
        session.bind(target(ChatTarget.Kind.DIRECT, "direct", transport));
        assertTrue(session.send("same text"));
        Call original = transport.sends.get(0);
        original.result().completeExceptionally(new IllegalStateException("Transport unavailable"));
        assertTrue(session.pending().get(0).failed());
        session.retry(original.clientMsgId());
        session.retry(original.clientMsgId());
        assertEquals(2, transport.sends.size());
        Call retry = transport.sends.get(1);
        assertEquals(original.clientMsgId(), retry.clientMsgId());
        assertEquals(original.text(), retry.text());
        retry.result().complete(new ChatTarget.Message("unrelated", "other", "host-user", null, retry.clientMsgId(), "same text"));
        assertTrue(session.pending().get(0).failed());
        assertTrue(session.messages().isEmpty());
        session.retry(original.clientMsgId());
        ChatTarget.Message accepted = new ChatTarget.Message("server", "direct", "host-user", null, original.clientMsgId(), original.text());
        transport.sends.get(2).result().complete(accepted);
        transport.history.complete(List.of(accepted));
        assertEquals(List.of(accepted), session.messages());
        assertTrue(session.pending().isEmpty());
        assertTrue(session.send("same text"));
        assertNotEquals(original.clientMsgId(), transport.sends.get(3).clientMsgId());
    }

    @Test public void ignoresOldResultsAfterSwitchAndClose() {
        var old = new Transport();
        var next = new Transport();
        var session = new ChatSession(ChatTarget.Kind.GROUP, Runnable::run, () -> {});
        session.bind(target(ChatTarget.Kind.GROUP, "old-room", old));
        assertTrue(session.send("old pending"));
        Call oldCall = old.sends.get(0);
        session.bind(target(ChatTarget.Kind.GROUP, "new-room", next));
        old.history.complete(List.of(new ChatTarget.Message("old-history", "old-room", "member", "Old name", null, "old text")));
        oldCall.result().complete(new ChatTarget.Message("old-send", "old-room", "host-user", null, oldCall.clientMsgId(), oldCall.text()));
        assertTrue(session.messages().isEmpty());
        assertTrue(session.pending().isEmpty());
        session.close();
        next.history.complete(List.of(new ChatTarget.Message("new-history", "new-room", "member", "New name", null, "new text")));
        assertNull(session.target());
        assertTrue(session.empty());
    }

    @Test public void ownHistoryConfirmsOriginalAndLateFailureCannotRestorePending() {
        var transport = new Transport();
        var session = new ChatSession(ChatTarget.Kind.DIRECT, Runnable::run, () -> {});
        session.bind(target(ChatTarget.Kind.DIRECT, "direct", transport));
        assertTrue(session.send("accepted before timeout"));
        Call original = transport.sends.get(0);
        var peer = new ChatTarget.Message("peer-message", "direct", "peer", null, original.clientMsgId(), "peer text");
        var accepted = new ChatTarget.Message("accepted", "direct", "host-user", null, original.clientMsgId(), original.text());
        transport.history.complete(List.of(peer, accepted));
        assertTrue(session.pending().isEmpty());
        original.result().completeExceptionally(new IllegalStateException("Reply lost"));
        assertTrue(session.pending().isEmpty());
        session.retry(original.clientMsgId());
        assertEquals(1, transport.sends.size());
        assertEquals(List.of(peer, accepted), session.messages());
    }

    @Test public void lateHistorySortsBeforeAcceptedResponseAndDoesNotDuplicateItsServerId() {
        var transport = new Transport();
        var session = new ChatSession(ChatTarget.Kind.GROUP, Runnable::run, () -> {});
        session.bind(target(ChatTarget.Kind.GROUP, "group", transport));
        assertTrue(session.send("new text"));
        Call original = transport.sends.get(0);
        var earlier = new ChatTarget.Message("early", "group", "peer", "Peer", null, "old text");
        var accepted = new ChatTarget.Message("server-id", "group", "host-user", null, original.clientMsgId(), original.text());
        original.result().complete(accepted);
        transport.history.complete(List.of(earlier));
        assertEquals(List.of(earlier, accepted), session.messages());
        transport.history = CompletableFuture.completedFuture(List.of(earlier, accepted));
        session.refresh();
        assertEquals(List.of(earlier, accepted), session.messages());
    }

    @Test public void largeSnapshotRetainsAllRowsAndReplacesOnlyAfterValidation() {
        var transport = new Transport();
        var session = new ChatSession(ChatTarget.Kind.DIRECT, Runnable::run, () -> {});
        session.bind(target(ChatTarget.Kind.DIRECT, "direct", transport));
        var history = new ArrayList<ChatTarget.Message>();
        for (int i = 0; i < 10000; i++) {
            history.add(new ChatTarget.Message("id-" + i, "direct", "peer", null, null, "row " + i));
        }
        transport.history.complete(history);
        assertEquals(history, session.messages());
        transport.history = CompletableFuture.completedFuture(List.of(
                history.get(0), new ChatTarget.Message("other", "wrong", "peer", null, null, "wrong")));
        session.refresh();
        assertTrue(session.loadFailed());
        assertEquals(history, session.messages());
        transport.history = CompletableFuture.completedFuture(history.subList(9000, 10000));
        session.refresh();
        assertEquals(history.subList(9000, 10000), session.messages());
        transport.history = CompletableFuture.completedFuture(List.of());
        session.refresh();
        assertTrue(session.empty());
    }

    @Test public void conflictingIdentityCannotAcknowledgeOrReplaceAnyRow() {
        var transport = new Transport();
        var session = new ChatSession(ChatTarget.Kind.DIRECT, Runnable::run, () -> {});
        session.bind(target(ChatTarget.Kind.DIRECT, "direct", transport));
        var peer = new ChatTarget.Message("peer", "direct", "peer", null, null, "existing");
        transport.history.complete(List.of(peer));
        assertTrue(session.send("original"));
        Call original = transport.sends.get(0);
        var own = new ChatTarget.Message("saved", "direct", "host-user", null, original.clientMsgId(), original.text());
        var conflict = new ChatTarget.Message(own.id(), "direct", "peer", null, original.clientMsgId(), original.text());
        transport.history = CompletableFuture.completedFuture(List.of(own, conflict));
        session.refresh();
        assertTrue(session.loadFailed());
        assertEquals(List.of(peer), session.messages());
        assertEquals(original.clientMsgId(), session.pending().get(0).id());
        original.result().complete(new ChatTarget.Message(peer.id(), "direct", "host-user", null,
                original.clientMsgId(), original.text()));
        assertTrue(session.pending().get(0).failed());
        session.retry(original.clientMsgId());
        Call retry = transport.sends.get(1);
        assertEquals(original.clientMsgId(), retry.clientMsgId());
        retry.result().complete(own);
        transport.history = CompletableFuture.completedFuture(List.of(
                new ChatTarget.Message(own.id(), "direct", "host-user", null, "other", original.text())));
        session.refresh();
        assertTrue(session.loadFailed());
        assertEquals(List.of(peer, own), session.messages());
        transport.history = CompletableFuture.completedFuture(List.of(peer, own));
        session.refresh();
        assertFalse(session.loadFailed());
        assertTrue(session.pending().isEmpty());
        assertEquals(List.of(peer, own), session.messages());
    }

    @Test public void longHistorySnapshotStaysStableAcrossContinuousReceiptsAndReopen() {
        var transport = new Transport();
        var session = new ChatSession(ChatTarget.Kind.GROUP, Runnable::run, () -> {});
        session.bind(target(ChatTarget.Kind.GROUP, "group", transport));
        var history = new ArrayList<ChatTarget.Message>();
        for (int i = 0; i < 10000; i++) {
            history.add(new ChatTarget.Message("h" + i, "group", "peer", null, null, "row"));
        }
        transport.history.complete(history);
        var first = session.messages();
        for (int i = 0; i < 1000; i++) {
            var before = session.messages();
            assertTrue(session.send("text"));
            assertSame(before, session.messages());
            Call call = transport.sends.get(i);
            call.result().complete(new ChatTarget.Message("s" + i, "group", "host-user", null, call.clientMsgId(), call.text()));
            assertEquals(10000 + i, before.size());
            assertEquals(before.size(), session.positionOf("s" + i));
        }
        assertEquals(history, first);
        assertThrows(IndexOutOfBoundsException.class, () -> first.get(10000));
        assertEquals(11000, session.messages().size());
        assertEquals(9999, session.positionOf("h9999"));
        session.close();
        assertEquals(-1, session.positionOf("h9999"));
        assertTrue(session.empty());
        session.bind(target(ChatTarget.Kind.GROUP, "group", transport));
        assertEquals(history, session.messages());
    }

    @Test public void enforcesKindAndScopeAndTextLimit() {
        var transport = new Transport();
        var session = new ChatSession(ChatTarget.Kind.GROUP, Runnable::run, () -> {});
        assertThrows(IllegalArgumentException.class, () -> session.bind(target(ChatTarget.Kind.DIRECT, "direct", transport)));
        assertNull(session.target());
        session.bind(target(ChatTarget.Kind.GROUP, "group", transport));
        assertFalse(session.send("  "));
        assertFalse(session.send("字".repeat(5462)));
        assertTrue(transport.sends.isEmpty());
        transport.history.complete(List.of(new ChatTarget.Message("wrong", "different-group", "member", "Member name", null, "hidden")));
        assertTrue(session.loadFailed());
        assertTrue(session.messages().isEmpty());
    }
}
