package com.jobs.im

import org.junit.Assert.*
import org.junit.Test

class GroupRulesTest {
    @Test fun observedGenerationsNeverBecomeFloatingPointOrZero() {
        assertEquals("9007199254740993", GroupRules.counter("9007199254740993"))
        for (value in listOf("0", "-1", "01", "9223372036854775808")) assertThrows(Exception::class.java) { GroupRules.counter(value) }
    }
    @Test fun invitationDiagnosticNeverContainsTheBearer() {
        assertEquals("GroupInvitation(redacted)", GroupInvitation("d", "g", "i", "synthetic-secret-share-token").toString())
    }
    @Test fun allTenLanguagesHaveCompleteGroupControls() { assertTrue(GroupText.complete()) }

    @Test fun roleBadgesFollowTheCurrentRoleAndNeverMarkOrdinaryMembers() {
        val peer = Person("id", "Alice", "alice")
        val owner = peer.copy(role = "owner")
        val admin = peer.copy(role = "admin")
        assertEquals("群主", GroupText.roleBadge("zh-Hans", owner))
        assertEquals("群主", GroupText.roleBadge("zh-Hans", peer, "id"))
        assertEquals("管理员", GroupText.roleBadge("zh-Hans", admin))
        for (language in Strings.languages.keys) {
            val labels = listOf(owner, admin).map { GroupText.roleBadge(language, it) }
            assertTrue(labels.all { !it.isNullOrBlank() && it !in listOf("owner", "adminBadge") })
            assertNotEquals(labels.first(), labels.last())
            assertNull(GroupText.roleBadge(language, admin.copy(role = "member"), "id"))
            assertNull(GroupText.roleBadge(language, peer))
        }
    }
}
