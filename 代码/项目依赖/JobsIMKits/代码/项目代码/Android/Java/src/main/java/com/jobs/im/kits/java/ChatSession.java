package com.jobs.im.kits.java;

import com.jobs.im.kits.java.ChatTarget.Kind;
import com.jobs.im.kits.java.ChatTarget.Message;

import java.nio.charset.StandardCharsets;
import java.util.AbstractList;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CompletionStage;
import java.util.concurrent.Executor;
import java.util.function.BiConsumer;
import java.util.function.Supplier;

/** All public operations and dispatched completions run on the panel's UI thread. */
final class ChatSession {
    private final Kind expectedKind;
    private final Executor dispatch;
    private final Runnable render;
    private Timeline timeline = new Timeline();
    private final Map<String, Pending> pending = new LinkedHashMap<>();
    private ChatTarget target;
    private long epoch;
    private boolean loading;
    private boolean loadFailed;

    record Pending(String id, String text, boolean failed) {}

    // 已发布的窗口只追加回执。视图固定长度，下一份历史在独立窗口校验。
    private static final class Timeline {
        final List<Message> rows = new ArrayList<>();
        final Map<String, Integer> positions = new HashMap<>();
        int historySize;
        List<Message> snapshot = Collections.emptyList();

        void publish() {
            final int count = rows.size();
            snapshot = new AbstractList<>() {
                @Override public int size() { return count; }
                @Override public Message get(int index) {
                    if (index >= count) throw new IndexOutOfBoundsException();
                    return rows.get(index);
                }
            };
        }

        boolean compatible(Message item) {
            Integer index = positions.get(item.id());
            if (index == null) return true;
            Message found = rows.get(index);
            String client = found.clientMsgId();
            return found.senderId().equals(item.senderId()) &&
                    (client == null || client.isEmpty() || item.clientMsgId() == null ||
                            item.clientMsgId().isEmpty() || client.equals(item.clientMsgId()));
        }

        void put(Message item) {
            Integer index = positions.putIfAbsent(item.id(), rows.size());
            if (index == null) rows.add(item);
            else rows.set(index, item);
        }
    }

    ChatSession(Kind expectedKind, Executor dispatch, Runnable render) {
        this.expectedKind = expectedKind;
        this.dispatch = dispatch;
        this.render = render;
    }

    ChatTarget target() { return target; }
    boolean loading() { return loading; }
    boolean loadFailed() { return loadFailed; }
    boolean empty() { return timeline.rows.isEmpty() && pending.isEmpty(); }
    List<Message> messages() { return timeline.snapshot; }
    int positionOf(String id) { return timeline.positions.getOrDefault(id, -1); }
    List<Pending> pending() { return new ArrayList<>(pending.values()); }

    void bind(ChatTarget next) {
        close();
        if (next.kind() != expectedKind) throw new IllegalArgumentException("Unexpected conversation kind");
        target = next;
        refresh();
    }

    void close() {
        ++epoch;
        target = null;
        timeline = new Timeline();
        pending.clear();
        loading = false;
        loadFailed = false;
        render.run();
    }

    void refresh() {
        ChatTarget active = target;
        if (active == null || loading) return;
        long requestEpoch = epoch;
        loading = true;
        loadFailed = false;
        render.run();
        observe(() -> active.transport().listMessages(active.conversationId()), (rows, failure) -> {
            if (epoch != requestEpoch) return;
            loading = false;
            loadFailed = failure != null || rows == null || !applyHistory(active, rows);
            render.run();
        });
    }

    private boolean applyHistory(ChatTarget active, List<Message> rows) {
        var next = new Timeline();
        for (Message row : rows) {
            if (row == null || !active.conversationId().equals(row.conversationId()) ||
                    !timeline.compatible(row) || !next.compatible(row)) return false;
            next.put(row);
        }
        next.historySize = next.rows.size();
        for (int i = timeline.historySize; i < timeline.rows.size(); i++) {
            Message receipt = timeline.rows.get(i);
            if (!next.positions.containsKey(receipt.id())) next.put(receipt);
        }
        // 只有整页通过校验，权威历史中的本人消息才能清除待发。
        if (!pending.isEmpty()) {
            for (int i = 0; i < next.historySize; i++) {
                Message row = next.rows.get(i);
                if (active.currentUserId().equals(row.senderId())) pending.remove(row.clientMsgId());
            }
        }
        next.publish();
        timeline = next;
        return true;
    }

    boolean canSend(String text) {
        return target != null && !text.codePoints().allMatch(Character::isWhitespace)
                && text.getBytes(StandardCharsets.UTF_8).length <= 16384;
    }

    boolean send(String text) {
        if (!canSend(text)) return false;
        transmit(new Pending(UUID.randomUUID().toString(), text, false));
        return true;
    }

    void retry(String clientMsgId) {
        Pending original = pending.get(clientMsgId);
        if (target != null && original != null && original.failed()) transmit(original);
    }

    private void transmit(Pending original) {
        ChatTarget active = target;
        long requestEpoch = epoch;
        String id = original.id();
        pending.put(id, new Pending(id, original.text(), false));
        render.run();
        observe(() -> active.transport().sendText(active.conversationId(), original.text(), id), (result, failure) -> {
            if (epoch != requestEpoch || !pending.containsKey(id)) return;
            if (failure == null && result != null && id.equals(result.clientMsgId())
                    && active.currentUserId().equals(result.senderId())
                    && active.conversationId().equals(result.conversationId()) && timeline.compatible(result)) {
                pending.remove(id);
                if (!timeline.positions.containsKey(result.id())) {
                    timeline.put(result);
                    timeline.publish();
                }
            } else {
                pending.put(id, new Pending(id, original.text(), true));
            }
            render.run();
        });
    }

    private <T> void observe(Supplier<CompletionStage<T>> call, BiConsumer<T, Throwable> completion) {
        CompletionStage<T> stage;
        try {
            stage = call.get();
        } catch (RuntimeException failure) {
            completion.accept(null, failure);
            return;
        }
        if (stage == null) {
            completion.accept(null, new IllegalStateException("Missing transport completion"));
            return;
        }
        stage.whenComplete((value, failure) -> dispatch.execute(() -> completion.accept(value, failure)));
    }
}
