package com.jobs.mobiledb

import kotlinx.coroutines.runBlocking
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.CancellationException
import java.util.concurrent.TimeUnit

private fun options(scope: String) = JSONObject(
    """{
        "scope": "$scope",
        "migrations": [["CREATE TABLE items(id INTEGER PRIMARY KEY,body TEXT)"]],
        "statements": {
            "put": {"sql":"INSERT INTO items VALUES(?,?)","args":"it","cols":""},
            "long": {"sql":"WITH RECURSIVE n(i) AS (VALUES(0) UNION ALL SELECT i+1 FROM n WHERE i<999999999) SELECT sum(i) FROM n","args":"","cols":"i"},
            "page": {"sql":"SELECT id,body FROM items WHERE id<? ORDER BY id DESC","args":"i","cols":"it"}
        }
    }""".trimIndent()
)

private const val base = 9007199254740992L
private fun integer(value: Long) = JSONObject().put("i", value.toString())
private fun text(index: Int) = "测试\u0000📨 #$index"
private fun put(index: Int) = JSONObject()
    .put("stmt", "put")
    .put("changes", 1)
    .put("values", JSONArray().put(integer(base + index)).put(text(index)))

private fun batch(id: String, steps: JSONArray) = JSONObject()
    .put("op", "write").put("id", id).put("steps", steps)

private fun checked(response: JSONObject): JSONObject {
    check(response.getBoolean("ok")) { response.optString("error") }
    return response
}

private fun JobsMobileDB.release() {
    checked(closeAsync().get(6, TimeUnit.SECONDS))
}

fun main(args: Array<String>) {
    val file = File(args.single())
    check(!file.exists()) { "Use an unused, isolated .db path" }
    runBlocking {
        val first = JobsMobileDB(file, options("A"))
        val info = checked(first.ready().get(6, TimeUnit.SECONDS))
        check(info.getInt("abi") == 1 && info.getString("synchronous") == "FULL")
        val read = first.call(JSONObject("""{"op":"read","stmt":"long","values":[],"request":"busy"}"""))
        var requested = false
        for (attempt in 1..30) {
            if (checked(first.cancel("busy").get(2, TimeUnit.SECONDS)).getBoolean("requested")) {
                requested = true
                break
            }
            Thread.sleep(5)
        }
        check(requested && read.get(6, TimeUnit.SECONDS).getString("error") == "cancelled")
        val steps = JSONArray()
        for (i in 1..101) steps.put(put(i))
        val save = batch("save", steps)
        val duplicate = batch("bad", JSONArray().put(put(1)).put(put(1)))
        check(!first.execute(duplicate).getBoolean("ok"))
        val sent = checked(first.call(save).get(6, TimeUnit.SECONDS))
        check(!sent.getBoolean("replay"))
        first.release()
        check(runCatching { first.call(save) }.exceptionOrNull() is CancellationException)

        val wrong = JobsMobileDB(file, options("B"))
        check(!wrong.ready().get(6, TimeUnit.SECONDS).getBoolean("ok"))
        wrong.close()
        JobsMobileDB(file, options("A")).release()
        val second = JobsMobileDB(file, options("A"))
        checked(second.ready().get(6, TimeUnit.SECONDS))
        check(checked(second.execute(save)).getBoolean("replay"))
        val found = checked(second.execute(JSONObject("""{"op":"resolve","id":"save"}""")))
        check(found.getBoolean("found") && found.getString("hash") == sent.getString("hash"))
        val missing = checked(second.execute(JSONObject("""{"op":"resolve","id":"bad"}""")))
        check(!missing.getBoolean("found"))
        var next = 102
        for (expected in listOf(50, 50, 1)) {
            val page = JSONObject("""{"op":"read","stmt":"page","limit":50}""")
                .put("values", JSONArray().put(integer(base + next)))
            val rows = checked(second.execute(page)).getJSONArray("rows")
            check(rows.length() == expected)
            for (i in 0 until expected) {
                val row = rows.getJSONArray(i)
                next--
                check(row.getJSONObject(0).getString("i") == (base + next).toString())
                check(row.getString(1) == text(next))
            }
        }
        check(next == 1)
        second.release()
        println("JNI_OK version=${info.getString("version")} engine=${info.getString("engine")}" +
            " cancel=ok rollback=0 committed=101 replay=1 scope=isolated page=50+50+1 data=int64,emoji,nul")
    }
}
