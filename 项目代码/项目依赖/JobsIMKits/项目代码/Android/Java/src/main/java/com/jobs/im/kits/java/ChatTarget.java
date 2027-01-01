package com.jobs.im.kits.java;

import java.util.List;
import java.util.Objects;
import java.util.concurrent.CompletionStage;

/** A conversation and authenticated transport supplied by the host. */
public record ChatTarget(
        Kind kind, String conversationId, String currentUserId, String title, Transport transport
) {
    public enum Kind { DIRECT, GROUP }

    public ChatTarget {
        Objects.requireNonNull(kind);
        Objects.requireNonNull(transport);
        if (conversationId == null || conversationId.trim().isEmpty()
                || currentUserId == null || currentUserId.trim().isEmpty()) {
            throw new IllegalArgumentException("Conversation and user IDs are required");
        }
    }

    public record Message(
            String id, String conversationId, String senderId, String senderName,
            String clientMsgId, String text
    ) {
        public Message {
            if (id == null || id.trim().isEmpty() || conversationId == null || conversationId.trim().isEmpty()
                    || senderId == null || senderId.trim().isEmpty()) {
                throw new IllegalArgumentException("Message, conversation and sender IDs are required");
            }
            Objects.requireNonNull(text);
        }
    }

    public interface Transport {
        CompletionStage<List<Message>> listMessages(String conversationId);

        CompletionStage<Message> sendText(String conversationId, String text, String clientMsgId);
    }
}
