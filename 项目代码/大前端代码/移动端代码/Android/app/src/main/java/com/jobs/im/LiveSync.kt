package com.jobs.im

import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.withTimeoutOrNull
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import okio.ByteString

internal class LiveSync(base: String, ca: ByteArray?) {
    private val endpoint = Isolation.endpoint(base) + "/api/sync/live"
    private val client = OkHttpClient.Builder()
        .followRedirects(false)
        .followSslRedirects(false)
        .retryOnConnectionFailure(false)
        .connectTimeout(3500, TimeUnit.MILLISECONDS)
        .readTimeout(10, TimeUnit.SECONDS)
        .pingInterval(30, TimeUnit.SECONDS)
        .apply { ca?.let { InstanceTrust(it) }?.let { sslSocketFactory(it.factory, it.manager) } }
        .build()
    private val wakes = Channel<Unit>(Channel.CONFLATED)
    private var socket: WebSocket? = null
    private val available = AtomicBoolean(false)
    private val stopped = AtomicBoolean(false)
    val connected: Boolean get() = !stopped.get() && available.get()

    fun open(token: String) {
        val request = Request.Builder()
            .url(endpoint)
            .header("Authorization", "Bearer $token")
            .header("Sec-WebSocket-Protocol", protocol)
            .build()
        socket = client.newWebSocket(request, object : WebSocketListener() {
            override fun onOpen(webSocket: WebSocket, response: Response) {
                if (stopped.get() || response.header("Sec-WebSocket-Protocol") != protocol) {
                    end()
                    webSocket.cancel()
                    return
                }
                available.set(true)
                wakes.trySend(Unit)
            }

            override fun onMessage(webSocket: WebSocket, text: String) {
                if (connected && text == notice) {
                    wakes.trySend(Unit)
                } else {
                    end()
                    webSocket.cancel()
                }
            }

            override fun onMessage(webSocket: WebSocket, bytes: ByteString) {
                end()
                webSocket.cancel()
            }

            override fun onClosing(webSocket: WebSocket, code: Int, reason: String) {
                end()
                webSocket.close(1000, null)
            }

            override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                response?.close()
                end()
            }
        })
    }

    suspend fun awaitWake(wait: Long): Boolean =
        withTimeoutOrNull(wait) { wakes.receiveCatching().isSuccess } == true

    val ended: Boolean get() = stopped.get()

    private fun end() {
        stopped.set(true)
        available.set(false)
        wakes.close()
    }

    fun close() {
        end()
        socket?.cancel()
        client.connectionPool.evictAll()
        client.dispatcher.executorService.shutdown()
    }

    private companion object {
        const val protocol = "jobsim-sync-v1"
        const val notice = """{"type":"sync_available","version":1}"""
    }
}
