package com.jobs.im

import java.util.Base64
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test

class SyncWireTest {
    @Test
    fun advancingCountersCannotReuseACursorOrCycleBackToTheSnapshot() {
        val history = SyncCursorHistory()
        assertTrue(history.accepts("a", "0", "b", "500", true))
        assertFalse(history.accepts("b", "500", "a", "1000", false))
        assertFalse(history.accepts("b", "500", "b", "1000", true))
        assertFalse(history.accepts("b", "500", "c", "500", true))
        assertTrue(history.accepts("b", "500", "b", "500", false))
    }

    private fun installed(position: Int, more: Boolean) = SyncInstall(
        emptyList(), emptyList(), emptySet(), position.toString(), emptyList(), more, "guard-$position",
    )

    @Test
    fun oneWakeDrainsAllCommittedPagesAndReschedulesWithoutAnotherHint() = runBlocking {
        for (head in listOf(501, 1001, 10000)) {
            var stored = 0
            var calls = 0
            var yields = 0
            val last = drainSyncPages({ true }, { assertEquals(stored.toString(), it.position) },
                now = { 0L }, reschedule = { yields++ }) { previous ->
                assertEquals(stored, previous?.position?.toInt() ?: 0)
                calls++
                stored = minOf(head, stored + 500)
                installed(stored, stored < head)
            }
            assertEquals(head.toString(), last.position)
            assertFalse(last.more)
            assertEquals((head + 499) / 500, calls)
            assertEquals((calls - 1) / 8, yields)
        }
    }

    @Test
    fun timeBudgetRechecksSessionBeforeResuming() = runBlocking {
        var active = true
        var clock = 0L
        var requests = 0
        try {
            drainSyncPages({ active }, {}, now = { clock }, reschedule = { active = false }) {
                requests++
                check(requests == 1)
                clock = 2000L
                installed(500, true)
            }
            fail("Expected cancellation")
        } catch (_: CancellationException) {
            assertEquals(1, requests)
        }
    }

    @Test
    fun failureStopsBeforeAnotherRequestAndHonorsRetryAfter() {
        for (failure in listOf(ApiFailure(429, "SLOW_DOWN", "15"), SyncFailure("SYNC_NO_PROGRESS"),
            IllegalStateException("rollback"), CancellationException("cancelled"))) {
            var requests = 0
            var committed = 0
            val outcome = runCatching {
                runBlocking {
                    drainSyncPages({ true }, { committed = it.position.toInt() }) {
                        if (++requests > 1) throw failure
                        installed(500, true)
                    }
                }
            }
            assertSame(failure, outcome.exceptionOrNull())
            assertEquals(500, committed)
            assertEquals(2, requests)
        }
        assertEquals(15000L, ApiFailure(429, "SLOW_DOWN", "15").retryAfterMs)
        assertEquals(30000L, ApiFailure(429, "SLOW_DOWN").retryAfterMs)
    }

    @Test
    fun creationOrderSeparatesLegacyAndLocalRowsWithoutLosingPrecision() {
        fun row(id: String, epoch: String = "", position: String = "", time: Long = 100, state: String = "received") =
            MessageRow(id, "namespace", "chat", id, senderId = "user", text = "", createdAt = time,
                state = state, sequence = "999", creationEpoch = epoch, creationSequence = position)
        val rows = listOf(
            row("b", "2", "1", 5), row("a", "1", "10"), row("f", "1", "9"),
            row("z", "1", "9007199254740992"), row("c", "1", "9007199254740993"),
            row("old"), row("out", "1", "1", 2, "pending"), row("e", "1", "9", 999),
            row("frozen", time = 1, state = "frozen"),
        )
        assertEquals(listOf("old", "e", "f", "a", "z", "c", "b", "frozen", "out"),
            rows.sortedWith(messageOrder).map { it.id })
    }

    @Test
    fun rfc3339OffsetsAndVariableFractionsKeepTheSameInstant() {
        val expected = java.time.Instant.parse("2026-11-16T00:30:11.123456Z")
        listOf("2026-11-16T08:30:11.123456+08:00", "2026-11-16T00:30:11.123456+00:00", "2026-11-16T00:30:11.123456Z").forEach {
            assertEquals(expected, SelfStateWire.utc(it))
        }
        listOf<Any>("2026-11-16", "2026-11-16T00:30:11", "2026-02-30T00:30:11Z", "2026-11-16T00:30:11+99:00", "2026-11-16T00:30:11.1234567890Z", 1).forEach {
            assertThrows(SyncFailure::class.java) { SelfStateWire.utc(it) }
        }
    }
    @Test
    fun countersRemainExactAndRejectNonCanonicalOrOverflowValues() {
        assertEquals("9007199254740993000", SyncWire.counter("9007199254740993000"))
        listOf<Any?>(1, "01", "-1", "9223372036854775808", null).forEach {
            assertThrows(SyncFailure::class.java) { SyncWire.counter(it) }
        }
    }

    @Test
    fun clientMessageIdIsOpaqueAndBoundedByUtf8Bytes() {
        val cli = "0123456789abcdef0123456789abcdef"
        assertEquals(cli, SyncWire.clientMessageId(cli))
        assertThrows(SyncFailure::class.java) { SyncWire.id(cli) }
        assertEquals("你".repeat(42), SyncWire.clientMessageId("你".repeat(42)))
        listOf("short", "你".repeat(43)).forEach {
            assertThrows(SyncFailure::class.java) { SyncWire.clientMessageId(it) }
        }
    }

    @Test
    fun originalEnvelopeHashUsesOriginalBytesRatherThanReserializedJson() {
        val raw = "{\"text\":\"\\u4f60\\u597d\", \"position\":\"9007199254740993000\"}"
        val bytes = raw.toByteArray()
        val encoded = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes)
        assertEquals(raw, SyncWire.originalBytes(encoded, SyncWire.hash(bytes)))
        assertThrows(SyncFailure::class.java) { SyncWire.originalBytes(encoded, "0".repeat(64)) }
        assertThrows(SyncFailure::class.java) { SyncWire.originalBytes(encoded + "=", SyncWire.hash(bytes)) }
    }

    @Test
    fun invalidUtf8CannotPassEvenWhenItsByteDigestMatches() {
        val bytes = byteArrayOf(0xc3.toByte(), 0x28)
        val encoded = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes)
        assertThrows(SyncFailure::class.java) { SyncWire.originalBytes(encoded, SyncWire.hash(bytes)) }
    }
}
