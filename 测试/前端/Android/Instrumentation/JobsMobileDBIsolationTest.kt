package com.jobs.im

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.jobs.mobiledb.JobsMobileDB
import com.jobs.mobiledb.execute
import java.io.File
import java.util.UUID
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class JobsMobileDBIsolationTest {
    @Test
    fun pendingMessageSurvivesReopenAndRepeatedConfirmation() = runBlocking {
        // Keep even a failing test separate from the signed-in account and Room.
        val cache = InstrumentationRegistry.getInstrumentation().targetContext.cacheDir
        val scratch = File(cache, "jmdb-test-${UUID.randomUUID()}")
        check(scratch.mkdir())
        val file = File(scratch, "outbox.db")
        val config = JSONObject(
            """{
                "scope":"test-outbox",
                "migrations":[["CREATE TABLE queue(id INTEGER PRIMARY KEY, state TEXT NOT NULL)"]],
                "statements":{
                    "send":{"sql":"INSERT INTO queue VALUES(1,'pending')","args":"","cols":""},
                    "ack":{"sql":"UPDATE queue SET state='sent' WHERE id=1 AND state='pending'","args":"","cols":""},
                    "read":{"sql":"SELECT state FROM queue ORDER BY id","args":"","cols":"t"}
                }
            }"""
        )
        suspend fun withConnection(block: suspend (JobsMobileDB) -> Unit) {
            val db = JobsMobileDB(file, config)
            try {
                assertTrue(db.ready().get(10, TimeUnit.SECONDS).getBoolean("ok"))
                withTimeout(10_000) { block(db) }
            } finally {
                assertTrue(db.closeAsync().get(10, TimeUnit.SECONDS).getBoolean("ok"))
            }
        }
        suspend fun state(db: JobsMobileDB): String {
            val response = db.execute(JSONObject("""{"op":"read","stmt":"read","values":[]}"""))
            val rows = response.getJSONArray("rows")
            assertEquals(1, rows.length())
            return rows.getJSONArray(0).getString(0)
        }
        fun write(action: String) = JSONObject(
            """{"op":"write","id":"$action-1","steps":[{"stmt":"$action","changes":1,"values":[]}]}"""
        )

        try {
            withConnection { db ->
                assertTrue(db.execute(write("send")).getBoolean("ok"))
            }
            withConnection { db ->
                assertEquals("pending", state(db))
                assertFalse(db.execute(write("ack")).getBoolean("replay"))
                assertTrue(db.execute(write("ack")).getBoolean("replay"))
                assertEquals("sent", state(db))
            }
        } finally {
            check(scratch.deleteRecursively())
        }
    }
}
