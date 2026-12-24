// ChatParkingRulesTest.kt
// JobsIM
// Created by Jobs on 2026年12月24日，星期四.

package com.jobs.im

import org.junit.Assert.*
import org.junit.Test

class ChatParkingRulesTest {
    @Test fun mostRecentFirstAndOnlyCurrentConversationTitlesSurvive() {
        val first = Conversation("1", "First")
        val second = Conversation("2", "Second")
        val parked = listOf("1", "2", "1").fold(emptyList<String>(), ChatParkingRules::park)
        assertEquals(listOf("1", "2"), parked)
        assertEquals(listOf(first, second), ChatParkingRules.available(parked, listOf(second, first)))
        val renamed = second.copy(title = "Renamed")
        assertEquals(listOf(renamed), ChatParkingRules.available(parked, listOf(renamed)))
        assertTrue(ChatParkingRules.available(parked, emptyList()).isEmpty())
        assertTrue(ChatParkingRules.available(parked, listOf(first.copy(readOnly = true), second.copy(kind = "self"))).isEmpty())
    }

    @Test fun shakeRequiresThreeStrongOpposingPeaksWithRealisticTiming() {
        val detector = ChatShakeDetector()
        for (t in 1L..800L step 30) assertFalse(detector.sample(t, 0f, 0f, 1f))
        assertFalse(detector.sample(900, 4f, 0f, 1f))
        assertFalse(detector.sample(930, -4f, 0f, 1f))
        assertFalse(detector.sample(990, 4f, 0f, 1f))
        assertFalse(detector.sample(1600, -4f, 0f, 1f))
        assertFalse(detector.sample(1720, 4f, 0f, 1f))
        assertTrue(detector.sample(1860, -4f, 0f, 1f))
        assertFalse(detector.sample(2000, 4f, 0f, 1f))
    }

    @Test fun onlyVisibleCommittedRowsOfThisAccountAndChatAreObserved() {
        val message = MessageRow("visible", "owner", "chat", "id", senderId = "peer", text = "hi")
        val rows = listOf(
            message, message.copy(key = "outside"), message.copy(id = "other", namespace = "other"),
            message.copy(id = "group", conversationId = "group"), message.copy(id = "pending", state = "pending"),
            message.copy(id = "hidden", contentUnavailable = true), message.copy(id = "deleted", retracted = true),
            message.copy(id = "unavailable", forwardUnavailable = true), message,
        )
        assertEquals(listOf("id"), visibleReadIds(rows, "owner", "chat", setOf("visible")))
        assertTrue(visibleReadIds(rows, "owner", "chat", emptySet()).isEmpty())
    }

    @Test fun labelsAvailableForEverySupportedLanguage() {
        for (language in listOf("zh-Hans", "zh-Hant", "en", "fr", "es", "de", "ru", "ja", "ko", "bo")) {
            for (key in listOf("parkChat", "parkedChats", "removeParked")) {
                assertTrue(MobileChatText.text(language, key).isNotBlank())
            }
        }
    }
}
