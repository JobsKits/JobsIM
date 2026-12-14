package com.jobs.im

import android.app.Application
import androidx.lifecycle.ViewModelStore
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.io.IOException
import java.util.UUID
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class MobileAccountTest {
    @Test
    fun returningAndRemovingAccountsKeepTheCorrectDeviceSession() = runBlocking {
        val app = InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as Application
        val settings = app.getSharedPreferences("JobsIM.settings", 0)
        val origin = "https://localhost:36443"
        val source = SessionBinding(UUID.randomUUID().toString(), origin, "fixture-${UUID.randomUUID()}", "1")
        val settingKeys = listOf("profile", "url", "deployment", "restoreEpoch", "savedAccounts")
        val original = settingKeys.associateWith { settings.getString(it, null) }
        settings.edit().putString("profile", source.profile).putString("url", origin)
            .putString("deployment", source.deployment).putString("restoreEpoch", source.epoch)
            .remove("savedAccounts").commit()
        val vault = TokenVault(app)
        val markers = NonSecretSessionState(app)
        val viewModels = ViewModelStore()
        val createdProfiles = mutableSetOf(source.profile)
        val signedOut = mutableListOf<String>()
        var failSwitch = false
        fun account(name: String) = JSONObject().put("id", name).put("username", name)
        fun session(name: String) = JSONObject().put("restoreEpoch", source.epoch)
            .put("user", account(name)).put("deviceId", "device-$name").put("token", "fixture-$name")
            .put("refreshToken", "refresh-$name").put("familyId", "family-$name").put("refreshGeneration", "0")
            .put("sourceContextId", "personal").put("accessExpiresAt", "2026-12-12T12:00:00Z")
            .put("idleExpiresAt", "2027-01-12T12:00:00Z").put("absoluteExpiresAt", "2027-03-12T12:00:00Z")
        try {
            vault.saveSession(NativeSession.delivery(session("alice"), source), UUID.randomUUID().toString())
            val model = withContext(Dispatchers.Main) {
                ChatModel(app) { base, credential, ca ->
                    object : Api(base, credential, ca) {
                        override suspend fun request(path: String, method: String, data: JSONObject?): JSONObject {
                            val name = credential.removePrefix("fixture-")
                            return when (path) {
                                "/bootstrap" -> JSONObject().put("deploymentId", source.deployment)
                                    .put("restoreEpoch", source.epoch).put("features", JSONObject().put("auth_refresh", true))
                                "/auth/register" -> session(requireNotNull(data).getString("username"))
                                "/auth/login" -> throw ApiFailure(401, "INVALID_CREDENTIALS")
                                "/auth/context" -> if (failSwitch) throw IOException("fixture connection failure") else session(name)
                                "/auth/logout" -> JSONObject().also { signedOut.add(name) }
                                "/me" -> account(name)
                                else -> JSONObject().put("items", JSONArray())
                            }
                        }
                    }
                }.also {
                    viewModels.put("mobile-accounts", it)
                    it.onForeground(false)
                }
            }
            suspend fun perform(action: () -> Job) = withContext(Dispatchers.Main) { action() }.join()
            withContext(Dispatchers.Main) { withTimeout(10_000L) { while (model.me?.id != "alice") delay(10L) } }
            assertFalse(model.addingAccount)
            withContext(Dispatchers.Main) {
                model.error = "Owner committed pointer range has a gap; source progress was retained"
                model.beginAddAccount()
                assertTrue(model.addingAccount)
                assertTrue(model.authenticationMessage.isEmpty())
                model.returnToAccount()
                assertEquals("alice", model.userId)
                assertEquals("fixture-alice", model.token)
                model.beginAddAccount()
            }
            perform { model.authenticate("register", "bob", "fixture only") }
            assertEquals("bob", model.userId)
            assertFalse(model.addingAccount)
            val alice = model.savedAccounts.single { it.userId == "alice" }
            val bob = model.savedAccounts.single { it.userId == "bob" }
            createdProfiles.add(bob.binding.profile)
            assertNotNull(vault.loadSession(alice.binding))
            failSwitch = true
            perform { model.switchSavedAccount(alice) }
            assertEquals("bob", model.userId)
            assertFalse(model.addingAccount)
            failSwitch = false
            perform { model.switchSavedAccount(alice) }
            assertEquals("alice", model.userId)
            withContext(Dispatchers.Main) {
                model.removeSavedAccount(bob)
                model.beginAddAccount()
            }
            perform { model.authenticate("login", "unknown", "fixture only") }
            assertEquals(Strings.text(model.language, "authFailed"), model.authenticationMessage)
            assertEquals("alice", model.userId)
            withContext(Dispatchers.Main) { model.returnToAccount() }
            assertTrue(model.authenticationMessage.isEmpty())
            assertTrue(signedOut.isEmpty())
            assertEquals(listOf("alice"), model.savedAccounts.map { it.userId })
            assertNotNull(vault.loadSession(bob.binding))
            perform { model.logout(removeSavedEntry = true) }
            assertEquals(listOf("alice"), signedOut)
            assertTrue(model.userId.isBlank())
            assertTrue(model.savedAccounts.isEmpty())
            assertFalse(model.addingAccount)
            assertNotNull(vault.loadSession(bob.binding))
        } finally {
            withContext(Dispatchers.Main) { viewModels.clear() }
            val editor = settings.edit()
            val attemptKey = "addAccountProfile.${source.profile}"
            settings.getString(attemptKey, null)?.let(createdProfiles::add)
            editor.remove(attemptKey)
            original.forEach { (key, value) -> editor.putString(key, value) }
            editor.commit()
            createdProfiles.forEach { profile ->
                vault.clear(profile)
                markers.clearAfterSecureCommit(profile)
            }
        }
    }
}
