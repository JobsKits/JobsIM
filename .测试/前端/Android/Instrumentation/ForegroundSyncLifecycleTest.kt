package com.jobs.im

import android.app.Application
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.viewModelScope
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.util.UUID
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.delay
import kotlinx.coroutines.job
import kotlinx.coroutines.joinAll
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class ForegroundSyncLifecycleTest {
    @Test
    fun resumesAfterCancelledPollReleasesWithoutWaitingAnotherInterval() = runBlocking {
        val app = InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as Application
        val settings = app.getSharedPreferences("JobsIM.settings", 0)
        val originalSettings = listOf("deployment", "restoreEpoch", "profile").associateWith {
            settings.getString(it, null)
        }
        settings.edit()
            .putString("deployment", "")
            .putString("restoreEpoch", "1")
            .putString("profile", UUID.randomUUID().toString())
            .commit()
        val deployment = UUID.randomUUID().toString()
        val entered = CompletableDeferred<Unit>()
        val release = CompletableDeferred<Unit>()
        val resumed = CompletableDeferred<Unit>()
        val requests = AtomicInteger()
        val viewModels = ViewModelStore()
        try {
            val model = withContext(Dispatchers.Main) {
                ChatModel(app) { address, token, trust ->
                    object : Api(address, token, trust) {
                        override suspend fun request(path: String, method: String, data: JSONObject?): JSONObject {
                            if (path != "/bootstrap") return JSONObject().put("items", JSONArray())
                            when (requests.incrementAndGet()) {
                                1 -> {
                                    entered.complete(Unit)
                                    // Let the previous read finish unwinding after it is cancelled.
                                    withContext(NonCancellable) { release.await() }
                                }
                                2 -> resumed.complete(Unit)
                            }
                            return JSONObject().put("deploymentId", deployment).put("restoreEpoch", "1")
                        }
                    }
                }.also {
                    viewModels.put("foreground-sync-fixture", it)
                    it.onForeground(false)
                }
            }
            withTimeout(4000) { model.viewModelScope.coroutineContext.job.children.toList().joinAll() }
            withContext(Dispatchers.Main) {
                model.deployment = deployment
                model.token = "local-instrumentation-fixture"
                model.onForeground(true)
            }
            withTimeout(4000) { entered.await() }
            withContext(Dispatchers.Main) {
                model.onForeground(false)
                model.onForeground(true)
                model.onForeground(false)
                model.onForeground(true)
            }
            assertEquals(1, requests.get())
            release.complete(Unit)
            withTimeout(2500) { resumed.await() }
            withContext(Dispatchers.Main) { model.onForeground(false) }
            delay(5200)
            assertEquals(2, requests.get())
        } finally {
            release.complete(Unit)
            withContext(NonCancellable + Dispatchers.Main) { viewModels.clear() }
            settings.edit().apply {
                for ((key, value) in originalSettings) {
                    putString(key, value)
                }
            }.commit()
        }
    }
}
