package com.jobs.im

import org.junit.Assert.*
import org.junit.Test

class IsolationTest {
    @Test
    fun certificateInputIsBoundedBeforeWholeFileAllocation() {
        assertEquals(65536, readLimited(java.io.ByteArrayInputStream(ByteArray(65536)), 65536).size)
        assertThrows(IllegalArgumentException::class.java) {
            readLimited(java.io.ByteArrayInputStream(ByteArray(65537)), 65536)
        }
    }

    @Test
    fun sameServerNameCannotMergeProfiles() {
        assertNotEquals(
            Isolation.namespace("a", "same", "u", false),
            Isolation.namespace("b", "same", "u", false),
        )
    }

    @Test
    fun demoCanNeverEnterLiveTransport() {
        val row =
            MessageRow(
                "k",
                "live|p|d|u",
                "c",
                "m",
                senderId = "u",
                text = "pending",
                state = "pending",
            )
        assertTrue(Isolation.mayTransmit(row, row.namespace, false))
        assertFalse(Isolation.mayTransmit(row, row.namespace, true))
        assertFalse(Isolation.mayTransmit(row, "another-profile", false))
        assertFalse(Isolation.mayTransmit(row.copy(state = "sent"), row.namespace, false))
    }

    @Test
    fun restoreEpochChangeCannotResendOldOutbox() {
        val row =
            MessageRow(
                "k",
                "scope",
                "c",
                "original-id",
                senderId = "u",
                text = "old",
                state = "pending",
                restoreEpoch = "1",
            )
        assertTrue(Isolation.mayTransmit(row, "scope", false, "1"))
        assertFalse(Isolation.mayTransmit(row, "scope", false, "2"))
        assertFalse(Isolation.mayTransmit(row.copy(state = "frozen"), "scope", false, "1"))
        assertNotEquals(
            Isolation.namespace("p", "d", "u", false, "1"),
            Isolation.namespace("p", "d", "u", false, "2"),
        )
        assertEquals("original-id", row.clientMsgId.ifBlank { row.id })
    }

    @Test
    fun endpointsRejectSecretsAndInsecureSchemes() {
        assertEquals("https://chat.example.test", Isolation.endpoint("https://chat.example.test/"))
        listOf(
                "http://chat.example.test",
                "https://u:secret@chat.example.test",
                "https://chat.example.test/?token=secret",
                "https://chat.example.test/#secret",
            )
            .forEach {
                assertThrows(IllegalArgumentException::class.java) { Isolation.endpoint(it) }
            }
    }

    @Test
    fun importedDeploymentAddressMustBeAnHttpsOrigin() {
        assertEquals("https://192.168.1.24:9443", DeploymentAddressImport.origin("https://192.168.1.24:9443/"))
        assertEquals("https://[2001:db8::1]:9443", DeploymentAddressImport.origin("HTTPS://[2001:db8::1]:9443/"))
        assertEquals("https://chat.example.test", DeploymentAddressImport.origin("https://chat.example.test"))
        listOf(
            "http://chat.example.test",
            "https://chat.example.test:0",
            "https://chat.example.test:65536",
            "https://chat.example.test:",
            "https://user@chat.example.test",
            "https://chat.example.test/chat",
            "https://chat.example.test//",
            "https://chat.example.test/?",
            "https://chat.example.test/#",
        ).forEach { address ->
            assertThrows(IllegalArgumentException::class.java) { DeploymentAddressImport.origin(address) }
        }
    }

    @Test
    fun allTenLanguagesHaveEveryControlLabel() {
        assertEquals(10, Strings.languages.size)
        assertTrue(Strings.complete())
        for (language in Strings.languages.keys) {
            assertEquals(language, MobileSettings.language(language))
            for (key in listOf("login", "register", "recover", "authFailed", "verified", "settings",
                "contactAddMedia", "contactDragDelete", "videoCallTitle", "videoCallUnavailable") + MobileSettings.themes) {
                val text = Strings.text(language, key)
                assertNotEquals("$language/$key", key, text)
                assertTrue("$language/$key", text.isNotBlank())
            }
            if (language != "en") {
                for (key in listOf("contactAddMedia", "videoCallTitle", "videoCallUnavailable")) {
                    assertNotEquals(language, Strings.text("en", key), Strings.text(language, key))
                }
            }
        }
        assertEquals("zh-Hans", MobileSettings.language("unsupported"))
    }

    @Test
    fun fixedThemesIgnoreSystemUpdatesAndSystemTracksThem() {
        assertEquals(listOf("system", "light", "dark"), MobileSettings.themes)
        for (systemDark in listOf(false, true, false)) {
            assertFalse(MobileSettings.isDark(MobileSettings.theme("light"), systemDark))
            assertTrue(MobileSettings.isDark(MobileSettings.theme("dark"), systemDark))
            for (value in listOf(null, "system", "glass")) {
                assertEquals("system", MobileSettings.theme(value))
                assertEquals(systemDark, MobileSettings.isDark(MobileSettings.theme(value), systemDark))
            }
        }
    }
}
