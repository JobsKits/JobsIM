// Created by Jobs on 2026年12月31日，星期四.
package com.jobs.im

import java.security.Signature
import java.util.Base64
import java.util.UUID
import kotlinx.coroutines.runBlocking
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test

class E2EEProtocolTest {
    private val cid = UUID.randomUUID().toString()
    private val mid = UUID.randomUUID().toString()
    private val alice = ChatKeys.create(UUID.randomUUID().toString())
    private val bob = ChatKeys.create(UUID.randomUUID().toString())
    private val devices = listOf(alice.device, bob.device)
    private val content = "端到端 🔐　おはよう！"

    @Test fun groupAndDirectAndReload() = runBlocking {
        val other = ChatKeys.create(UUID.randomUUID().toString())
        val all = devices + other.device
        val direct = alice.seal(cid, mid, devices, content)
        val group = alice.seal(cid, mid, all, content)
        assertTrue(direct.startsWith("JIM1."))
        assertFalse(direct.contains(content))
        assertNotEquals(direct, alice.seal(cid, mid, devices, content))
        for (recipient in listOf(bob, alice, other)) {
            val restored = ChatKeys.restore(recipient.store())
            val opened = restored.open(cid, mid, alice.device.user, group) { alice.device }
            assertEquals(content, opened.text)
            assertNull(opened.file)
        }
        assertEquals(content, bob.open(cid, mid, alice.device.user, direct) { alice.device }.text)
        assertTrue(runCatching { other.open(cid, mid, alice.device.user, direct) { alice.device } }.isFailure)
    }

    @Test fun signatureAndContextRequiredBeforeDecrypt() = runBlocking {
        val direct = alice.seal(cid, mid, devices, content)
        val user = alice.device.user
        val first = direct.lastIndexOf('.') + 1
        val bad = direct.replaceRange(first, first + 1, if (direct[first] == 'B') "A" else "B")
        assertTrue(runCatching { bob.open(cid, mid, user, bad) { alice.device } }.isFailure)
        assertTrue(runCatching { bob.open(cid, mid, user, direct) { bob.device } }.isFailure)
        assertTrue(runCatching { bob.open(cid, mid, bob.device.user, direct) { alice.device } }.isFailure)
        assertTrue(runCatching { bob.open("wrong", mid, user, direct) { alice.device } }.isFailure)
        assertTrue(runCatching { bob.open(cid, "wrong", user, direct) { alice.device } }.isFailure)
        assertTrue(runCatching { bob.open(cid, mid, user, content) { alice.device } }.isFailure)
        assertTrue(runCatching { alice.seal(cid, mid, devices + bob.device, content) }.isFailure)
        assertTrue(runCatching { alice.seal(cid, mid, listOf(bob.device), content) }.isFailure)
        assertTrue(runCatching { alice.seal(cid, mid, devices, "字".repeat(5462)) }.isFailure)
        assertTrue(runCatching { alice.seal(cid, mid, devices, "\u0000JIMFILE1.{}") }.isFailure)
    }

    @Test fun encryptedFilesAndLimits() = runBlocking {
        val bytes = ByteArray(chatFileLimit) { (it % 256).toByte() }
        val file = ChatFile("通讯录.csv", "text/csv", bytes, "memo")
        val wire = alice.seal(cid, mid, devices, "", file)
        assertFalse(wire.contains(file.name))
        val result = checkNotNull(bob.open(cid, mid, alice.device.user, wire) { alice.device }.file)
        assertEquals(file.name, result.name)
        assertEquals(file.caption, result.caption)
        assertArrayEquals(bytes, result.bytes)
        for (unsafe in listOf("a/b", "a\\b", "a\u0000b", "\u202Etxt", ""))
            assertTrue(runCatching { file.copy(name = unsafe) }.isFailure)
        assertTrue(runCatching { file.copy(bytes = ByteArray(0)) }.isFailure)
        assertTrue(runCatching { file.copy(bytes = bytes + 1) }.isFailure)
    }

    @Test fun deviceProofAndApprovalBindBothKeys() {
        val extra = ChatKeys.create(alice.device.user)
        assertTrue(runCatching { alice.authorize(bob.device, "approve") }.isFailure)
        val approval = alice.authorize(extra.device, "approve")
        val signature = Signature.getInstance("SHA256withRSA")
        signature.initVerify(alice.device.verify)
        signature.update(listOf("JobsIM-authorize-v1", alice.device.user, alice.device.kid, extra.device.kid, "approve", extra.device.encryption)
            .joinToString("\n").toByteArray())
        assertTrue(signature.verify(Base64.getUrlDecoder().decode(approval.getString("proof"))))
        val corrupt = JSONObject(alice.device.value.toString()).put("encryptionKey", bob.device.encryption)
        assertTrue(runCatching { ChatDevice(corrupt) }.isFailure)
        val inactive = ChatDevice(JSONObject(extra.device.value.toString()).put("status", "pending"))
        assertTrue(runCatching { alice.seal(cid, mid, devices + inactive, content) }.isFailure)
    }

    @Test fun oldTransportAndOutboxCannotSendContent() {
        val legacy = JSONObject().put("type", "text").put("text", content)
        for (route in listOf("/conversations/$cid/messages", "/conversations/$cid/message-results",
            "/conversations/$cid/draft", "/conversations/$cid/draft-results", "/media", "/media/upload-results",
            "/media/video-uploads", "/sync/migrations")) {
            assertTrue(runCatching { checkChatWrite(route, "POST", legacy) }.isFailure)
        }
        assertTrue(runCatching { checkChatWrite("/messages/$mid", "PATCH", legacy) }.isFailure)
        assertTrue(runCatching { checkChatWrite("/search?q=a", "GET", null) }.isFailure)
        val sealed = JSONObject().put("type", "text").put("text", alice.seal(cid, mid, devices, content))
        checkChatWrite("/conversations/$cid/messages", "POST", sealed)
        checkChatWrite("/conversations/$cid/message-results", "POST", sealed)
        sealed.put("attachmentId", cid)
        assertTrue(runCatching { checkChatWrite("/conversations/$cid/messages", "POST", sealed) }.isFailure)
        checkChatWrite("/me/avatar", "POST", null)
    }
}
