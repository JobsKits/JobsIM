package com.jobs.im

import androidx.test.ext.junit.runners.AndroidJUnit4
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class ContactVerificationTest {
    @Test
    fun readsOrderedAttachmentsAndRejectsDuplicatesAndInvalidPaths() {
        val photo = "b799a782-b8fe-49cc-8b56-f3d91e712021"
        val video = "b799a782-b8fe-49cc-8b56-f3d91e712022"
        val items = JSONArray()
            .put(attachment(photo, "image/gif"))
            .put(attachment("../other", "image/jpeg"))
            .put(attachment(video, "video/mp4"))
            .put(attachment(photo, "image/jpeg"))
        val result = contactVerification(JSONObject()
            .put("verificationText", "你好")
            .put("verificationAttachments", items))
        assertEquals("你好", result.text)
        assertEquals(listOf(photo, video), result.attachments.map { it.id })
        assertEquals(listOf(false, true), result.attachments.map { it.video })
    }

    @Test
    fun readsLegacySingleAttachment() {
        val id = "b799a782-b8fe-49cc-8b56-f3d91e712021"
        val result = contactVerification(JSONObject()
            .put("verificationAttachmentId", id)
            .put("verificationAttachmentName", "photo.jpg")
            .put("verificationAttachmentType", "image/jpeg"))
        assertEquals(listOf(ContactAttachment(id, "photo.jpg", "image/jpeg")), result.attachments)
    }

    private fun attachment(id: String, mime: String) = JSONObject()
        .put("id", id)
        .put("name", "sample")
        .put("contentType", mime)
}
