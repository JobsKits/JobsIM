package com.jobs.im.kits.kotlin

import java.util.concurrent.CompletionStage

/** A conversation and authenticated transport supplied by the host. */
data class ChatTarget(
    val kind: Kind,
    val conversationId: String,
    val currentUserId: String,
    val title: String?,
    val transport: Transport,
) {
    init {
        require(conversationId.isNotBlank() && currentUserId.isNotBlank())
    }

    enum class Kind { DIRECT, GROUP }

    data class Message(
        val id: String,
        val conversationId: String,
        val senderId: String,
        val senderName: String?,
        val clientMsgId: String?,
        val text: String,
    ) {
        init {
            require(id.isNotBlank() && conversationId.isNotBlank() && senderId.isNotBlank())
        }
    }

    interface Transport {
        fun listMessages(conversationId: String): CompletionStage<List<Message>>
        fun sendText(conversationId: String, text: String, clientMsgId: String): CompletionStage<Message>
    }
}
