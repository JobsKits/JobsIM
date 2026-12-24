// ChatParkingRules.kt
// JobsIM
// Created by Jobs on 2026年12月24日，星期四.

package com.jobs.im

internal object ChatParkingRules {
    const val threshold = 0.80f

    fun park(ids: List<String>, id: String): List<String> = listOf(id) + (ids - id)

    fun canPark(chat: Conversation) = !chat.readOnly && (chat.kind == "direct" || chat.kind == "group")

    fun available(ids: List<String>, conversations: List<Conversation>): List<Conversation> {
        val byId = conversations.filter(::canPark).associateBy { it.id }
        return ids.mapNotNull { byId[it] }
    }
}

// Require two reversals, so a single jolt or putting the phone down does not dismiss chats.
internal class ChatShakeDetector {
    private var last = 0L
    private var peaks = 0
    private var x = 0f
    private var y = 0f
    private var z = 0f

    fun sample(millis: Long, gx: Float, gy: Float, gz: Float): Boolean {
        val magnitude = gx * gx + gy * gy + gz * gz
        if (magnitude < 2.7f * 2.7f) return false
        if (millis - last > 420) peaks = 0
        if (peaks > 0 && (millis - last < 70 || gx * x + gy * y + gz * z >= 0f)) return false
        last = millis
        x = gx
        y = gy
        z = gz
        peaks++
        if (peaks < 3) return false
        peaks = 0
        return true
    }
}
