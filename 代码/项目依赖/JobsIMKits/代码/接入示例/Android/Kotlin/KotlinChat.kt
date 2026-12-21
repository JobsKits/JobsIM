package com.jobs.im.example

import android.app.Activity
import android.os.Bundle
import android.widget.LinearLayout
import com.jobs.im.kits.kotlin.ChatTarget
import com.jobs.im.kits.kotlin.JobsIMDirectChatView
import com.jobs.im.kits.kotlin.JobsIMChatRoomView
import java.util.concurrent.CompletableFuture

class KotlinChat : Activity() {
    private val direct = History("direct")
    private val group = History("group")

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        menu()
    }

    private fun menu() {
        val host = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        JavaChat.add(host, "Kotlin · 单聊") {
            val panel = JobsIMDirectChatView(this)
            setContentView(JavaChat.inset(panel))
            panel.setOnClose { menu() }
            panel.bind(ChatTarget(ChatTarget.Kind.DIRECT, "direct", "me", "顾问", direct))
        }
        JavaChat.add(host, "Kotlin · 聊天室") {
            val panel = JobsIMChatRoomView(this)
            setContentView(JavaChat.inset(panel))
            panel.setOnClose { menu() }
            panel.bind(ChatTarget(ChatTarget.Kind.GROUP, "group", "me", "项目组", group))
        }
        JavaChat.add(host, "Java") { finish() }
        setContentView(JavaChat.inset(host))
    }

    private class History(id: String) : ChatTarget.Transport {
        private val rows = linkedMapOf(
            "welcome" to ChatTarget.Message("0", id, "peer", "小林", null, "你好，来自 Kotlin")
        )

        override fun listMessages(conversationId: String) =
            CompletableFuture.completedFuture(rows.values.toList())

        override fun sendText(conversationId: String, text: String, clientMsgId: String) =
            CompletableFuture.completedFuture(rows.getOrPut(clientMsgId) {
                ChatTarget.Message("sent-$clientMsgId", conversationId, "me", "我", clientMsgId, text)
            })
    }
}
