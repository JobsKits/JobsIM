package com.jobs.im

import org.junit.Assert.*
import org.junit.Test

class ContactSecurityTest {
    @Test fun countryCodeSelectionPreservesInternationalNumbers() {
        val regions = PhoneDirectory.regions
        assertEquals(245, regions.size)
        assertEquals(245, regions.map { it.iso }.distinct().size)
        val cn = PhoneDirectory.initial("")
        assertEquals("CN", cn.iso)
        assertEquals("🇨🇳", cn.flag)
        assertEquals("+86", cn.dial)
        assertTrue(cn.matches("中国", cn.english))
        assertTrue(cn.matches("China", cn.chinese))
        assertTrue(cn.matches("+86", cn.english))
        assertTrue(cn.matches("cn", cn.chinese))
        assertTrue(cn.matches("Chine", cn.name("fr")))
        assertFalse(cn.matches("USA", cn.english))
        for (region in regions) {
            assertTrue(region.callingDigits.matches(Regex("[1-9][0-9]{0,2}")))
            val draft = PhoneDirectory.parse(region.dial + "123456789", region)
            assertEquals(region, draft.region)
            assertEquals("123456789", draft.local)
            assertEquals(region.dial + "123456789", draft.full)
        }
        assertEquals("+8613800000000", PhoneDirectory.parse("138-0000-0000", cn).full)
        val us = PhoneDirectory.parse("+1 (202) 555-0123", cn)
        assertEquals("US", us.region.iso)
        assertEquals("+12025550123", us.full)
        assertEquals("CA", PhoneDirectory.parse(us.full, PhoneDirectory.initial("ca")).region.iso)
        assertEquals("+447700900123", PhoneDirectory.parse("0044 7700 900123", cn).full)
        assertEquals("", PhoneDirectory.parse("00999000000", cn).full)
        assertEquals("", PhoneDirectory.parse("", cn).full)
    }

    @Test fun postRegistrationOfferCooldownAndCaptcha() {
        assertFalse(ContactRules.offer(emptyMap()))
        assertFalse(ContactRules.offer(mapOf("registration_captcha" to true)))
        val emailAndStub = mapOf("email_otp" to true, "sms_otp" to true, "sms_recovery" to false)
        assertTrue(ContactRules.offer(emailAndStub))
        assertTrue(ContactRules.canRecover("email", emailAndStub))
        assertFalse(ContactRules.canRecover("phone", emailAndStub))
        assertTrue(ContactRules.offer(mapOf("sms_otp" to true)))
        assertTrue(ContactRules.offer(mapOf("email_otp" to true)))
        assertFalse(ContactRules.canRecover(emptyMap()))
        assertFalse(ContactRules.canRecover(mapOf("sms_otp" to true)))
        assertFalse(ContactRules.canRecover(mapOf("sms_otp" to true, "sms_recovery" to false)))
        assertFalse(ContactRules.canRecover(mapOf("sms_recovery" to true)))
        assertTrue(ContactRules.canRecover(mapOf("sms_otp" to true, "sms_recovery" to true)))
        assertTrue(ContactRules.canRecover(mapOf("email_otp" to true)))
        assertEquals(60L, ContactRules.remaining(60100,100))
        assertEquals(1L, ContactRules.remaining(60100,60099))
        assertEquals(0L, ContactRules.remaining(60100,60100))
        assertTrue(ContactRules.captchaReady("image", "00001"))
        assertFalse(ContactRules.captchaReady("", "00001"))
        assertFalse(ContactRules.captchaReady("image", "0123a"))
        assertTrue(ContactRules.accepted("文本 x", true))
        assertFalse(ContactRules.accepted("文本 x", false))
        assertTrue(ContactRules.accepted("000001", false))
    }
    @Test fun recoveryRemainsAvailableWithoutReplacingAnUnresolvedLogin() {
        for (pending in listOf(false, true)) for (linked in listOf(false, true)) {
            assertTrue(ContactRules.canSwitch("recover", pending, linked, false))
            for (mode in listOf("login", "register")) {
                assertEquals(!pending && !linked, ContactRules.canSwitch(mode, pending, linked, false))
            }
            for (mode in listOf("login", "register", "recover")) {
                assertFalse(ContactRules.canSwitch(mode, pending, linked, true))
            }
        }
        assertEquals("register", ContactRules.returnMode("register"))
        assertEquals("login", ContactRules.returnMode("reauthenticate"))
        assertEquals("login", ContactRules.returnMode(null))
    }

    @Test fun confirmationShowsItsOwnWarningEvenWhenBothInputsMatch() {
        assertEquals("passwordRule", ContactRules.confirmationProblem("short", "short", 15))
        assertEquals("weakPassword", ContactRules.confirmationProblem("passwordpassword", "passwordpassword", 15))
        assertEquals("differentPassword", ContactRules.confirmationProblem("short", "wrong", 15))
        assertEquals("", ContactRules.confirmationProblem("A strong test password", "A strong test password", 15))
    }

    @Test fun validatePasswordPairAndMinimum() {
        assertEquals("passwordRule", ContactRules.problem("short", 15))
        for (common in listOf("passwordpassword", "123456789012345", "1234567890123456",
            "qwertyuiopasdfgh", "letmeinletmeinletmein")) {
            assertEquals("weakPassword", ContactRules.problem(common, 15))
            assertEquals("weakPassword", ContactRules.problem(common.uppercase(), 15))
        }
        assertEquals("", ContactRules.problem("test", 4))
        assertTrue(ContactRules.same("é", "e\u0301"))
        assertFalse(ContactRules.same("one", "two"))
        assertEquals("", OwnPasswordRules.normalized("", "Test replacement 1", "Test replacement 1").first)
        assertTrue(ContactSecurityText.complete())
    }
    @Test fun maskedContactMatchPreservesLength() {
        assertTrue(ContactRules.matches("email", "jobs@example.com", "j***@example.com"))
        assertTrue(ContactRules.matches("email", "j@example.com", "*@example.com"))
        assertFalse(ContactRules.matches("email", "jobs@example.com", "j**@example.com"))
        assertFalse(ContactRules.matches("email", "jobs@other.com", "j***@example.com"))
        assertTrue(ContactRules.matches("phone", "+12025550123", "+1********23"))
    }
}
