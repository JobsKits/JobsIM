package com.jobs.im

import android.net.Uri
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import androidx.webkit.WebViewAssetLoader
import java.io.ByteArrayInputStream
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import okhttp3.HttpUrl.Companion.toHttpUrl
import okhttp3.OkHttpClient
import okhttp3.Request

internal class VideoCallPage(base: String, ca: ByteArray?, conversationId: String, language: String, incoming: Boolean) {
    private val upstream = base.toHttpUrl().also { require(it.scheme == "https" && it.username.isEmpty() &&
        it.password.isEmpty() && it.encodedPath == "/" && it.query == null && it.fragment == null) }
    private val active = AtomicBoolean(true)
    private val client = OkHttpClient.Builder()
        .followRedirects(false)
        .followSslRedirects(false)
        .retryOnConnectionFailure(false)
        .callTimeout(8000, TimeUnit.MILLISECONDS)
        .apply { ca?.let { InstanceTrust(it) }?.let { sslSocketFactory(it.factory, it.manager) } }
        .build()

    val origin: String = "https://" + WebViewAssetLoader.DEFAULT_DOMAIN
    val entry: Uri = Uri.parse(origin).buildUpon().path("/rtc-call/")
        .appendQueryParameter("conversationId", conversationId)
        .appendQueryParameter("locale", language)
        .apply { if (incoming) appendQueryParameter("incoming", "1") }
        .build()

    fun ownsOrigin(url: Uri): Boolean =
        url.scheme == "https" && url.host == WebViewAssetLoader.DEFAULT_DOMAIN &&
            (url.port == -1 || url.port == 443) && url.userInfo == null

    fun ownsEntry(url: Uri): Boolean = ownsOrigin(url) && url.encodedPath == entry.encodedPath &&
        url.encodedQuery == entry.encodedQuery && url.fragment == null

    fun resource(request: WebResourceRequest): WebResourceResponse = resource(request.url, request.method, request.isForMainFrame)

    internal fun resource(url: Uri, method: String, mainFrame: Boolean): WebResourceResponse {
        val path = url.encodedPath.orEmpty()
        if (!active.get() || !ownsOrigin(url) || method != "GET" || url.fragment != null) return failure(403)
        val expected = if (mainFrame && ownsEntry(url)) html else if (!mainFrame && url.encodedQuery == null) asset(path) else null
        if (expected == null) return failure(403)
        val address = upstream.newBuilder().encodedPath(path).encodedQuery(url.encodedQuery).build()
        return try {
            client.newCall(Request.Builder().url(address).header("Cache-Control", "no-store").build())
                .execute().use { response ->
                    val body = response.body
                    val actual = body?.contentType()?.let { "${it.type}/${it.subtype}" }
                    if (response.code != 200 || body == null || actual !in expected.names ||
                        body.contentLength() > expected.limit) return failure(502)
                    val bytes = body.byteStream().use { readLimited(it, expected.limit) }
                    if (!active.get()) return failure(403)
                    WebResourceResponse(expected.names.first(), expected.encoding, 200, "OK", headers, ByteArrayInputStream(bytes))
                }
        } catch (_: Exception) {
            failure(502)
        }
    }

    fun close() {
        active.set(false)
        client.dispatcher.cancelAll()
        client.connectionPool.evictAll()
        client.dispatcher.executorService.shutdown()
    }

    private data class Media(val names: List<String>, val encoding: String?, val limit: Int)

    private companion object {
        val html = Media(listOf("text/html"), "UTF-8", 128 * 1024)
        val script = Media(listOf("text/javascript", "application/javascript"), "UTF-8", 5 * 1024 * 1024)
        val style = Media(listOf("text/css"), "UTF-8", 2 * 1024 * 1024)
        val logo = Media(listOf("image/svg+xml"), "UTF-8", 512 * 1024)
        val font = Media(listOf("font/ttf", "application/x-font-ttf", "application/octet-stream"), null, 4 * 1024 * 1024)
        val builtAsset = Regex("/assets/[A-Za-z0-9][A-Za-z0-9._-]{0,127}\\.(js|css)")
        val headers = mapOf(
            "Cache-Control" to "no-store",
            "Referrer-Policy" to "no-referrer",
            "X-Content-Type-Options" to "nosniff",
            "Content-Security-Policy" to ("default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; " +
                "font-src 'self'; img-src 'self' data: blob:; media-src 'self' blob:; connect-src 'none'; " +
                "base-uri 'none'; form-action 'none'; frame-ancestors 'none'"),
        )

        fun asset(path: String): Media? = when {
            path == "/Logo.svg" -> logo
            path == "/Fonts/SourceSans3.ttf" -> font
            !builtAsset.matches(path) -> null
            path.endsWith(".js") -> script
            else -> style
        }

        fun failure(status: Int) = WebResourceResponse(
            "text/plain", "UTF-8", status, if (status == 403) "Forbidden" else "Bad Gateway",
            headers, ByteArrayInputStream(ByteArray(0)),
        )
    }
}
