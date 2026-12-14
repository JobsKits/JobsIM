package com.jobs.im.kits.java;

import com.jobs.im.kits.java.ChatTarget.Kind;
import com.jobs.im.kits.java.ChatTarget.Message;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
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
    private final Map<String, Message> history = new LinkedHashMap<>();
    private final Map<String, Message> accepted = new LinkedHashMap<>();
    private final Map<String, Pending> pending = new LinkedHashMap<>();
    private ChatTarget target;
    private long epoch;
    private boolean loading;
    private boolean loadFailed;

    record Pending(String id, String text, boolean failed) {}

    ChatSession(Kind expectedKind, Executor dispatch, Runnable render) {
        this.expectedKind = expectedKind;
        this.dispatch = dispatch;
        this.render = render;
    }

    ChatTarget target() { return target; }
    boolean loading() { return loading; }
    boolean loadFailed() { return loadFailed; }
    boolean empty() { return history.isEmpty() && accepted.isEmpty() && pending.isEmpty(); }
    List<Message> messages() {
        var rows = new ArrayList<>(history.values());
        rows.addAll(accepted.values());
        return rows;
    }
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
        history.clear();
        accepted.clear();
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
            loadFailed = failure != null || rows == null || rows.stream().anyMatch(
                    row -> row == null || !active.conversationId().equals(row.conversationId()));
            if (!loadFailed) {
                history.clear();
                for (Message row : rows) {
                    if (active.currentUserId().equals(row.senderId())) pending.remove(row.clientMsgId());
                    history.put(row.id(), row);
                    accepted.remove(row.id());
                }
            }
            render.run();
        });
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
                    && active.conversationId().equals(result.conversationId())) {
                pending.remove(id);
                if (!history.containsKey(result.id())) accepted.put(result.id(), result);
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
