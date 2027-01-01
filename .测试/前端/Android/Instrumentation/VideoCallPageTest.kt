package com.jobs.im

import android.net.Uri
import android.util.Base64
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.webkit.WebViewCompat
import java.util.UUID
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class VideoCallPageTest {
    @Test
    fun enrolledPrivateCAProvidesSecureWebViewPageThroughBoundRoutes(): Unit = runBlocking {
        val test = InstrumentationRegistry.getInstrumentation()
        val args = InstrumentationRegistry.getArguments()
        val base = args.getString("liveUrl").orEmpty()
        val ca64 = args.getString("caBase64").orEmpty()
        assumeTrue("An isolated private-CA HTTPS instance serving Web Dist is required", base.isNotEmpty() && ca64.isNotEmpty())
        val conversation = UUID.randomUUID().toString()
        val page = VideoCallPage(base, Base64.decode(ca64, Base64.DEFAULT), conversation, "en", false)
        val untrusted = VideoCallPage(base, null, conversation, "en", false)
        var view: WebView? = null
        try {
            assertEquals(502, untrusted.resource(untrusted.entry, "GET", true).statusCode)
            assertEquals(403, page.resource(page.entry, "POST", true).statusCode)
            assertEquals(403, page.resource(Uri.parse(page.origin + "/api/bootstrap"), "GET", false).statusCode)
            assertEquals(403, page.resource(Uri.parse("https://example.invalid/assets/index.js"), "GET", false).statusCode)
            assertEquals(403, page.resource(Uri.parse(page.origin + "/assets/index.js?other=1"), "GET", false).statusCode)
            val pageLoaded = CompletableDeferred<Unit>()
            val bridgeRequested = CompletableDeferred<String>()
            withContext(Dispatchers.Main) {
                view = WebView(test.targetContext).also { web ->
                    web.settings.javaScriptEnabled = true
                    WebViewCompat.addWebMessageListener(web, "JobsIMCallPort", setOf(page.origin)) { _, message, source, mainFrame, reply ->
                        if (!mainFrame || !page.ownsOrigin(source)) return@addWebMessageListener
                        val data = JSONObject(message.data.orEmpty())
                        bridgeRequested.complete(data.getString("path"))
                        reply.postMessage(JSONObject().put("id", data.getString("id")).put("ok", true)
                            .put("value", JSONObject().put("call", JSONObject.NULL)).toString())
                    }
                    WebViewCompat.addDocumentStartJavaScript(web, callBridge, setOf(page.origin))
                    web.webViewClient = object : WebViewClient() {
                        override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse =
                            page.resource(request)

                        override fun onPageFinished(view: WebView, url: String) {
                            pageLoaded.complete(Unit)
                        }
                    }
                    web.loadUrl(page.entry.toString())
                }
            }
            withTimeout(12000) {
                pageLoaded.await()
                while (true) {
                    val js = CompletableDeferred<String>()
                    withContext(Dispatchers.Main) {
                        view?.evaluateJavascript(
                            "isSecureContext && typeof RTCPeerConnection === 'function' && " +
                                "typeof navigator.mediaDevices?.getUserMedia === 'function' && " +
                                "document.querySelector('main.native-video-call button.video-call-primary')?.textContent === 'Video call'",
                        ) { js.complete(it) }
                    }
                    if (js.await() == "true") break
                    delay(50)
                }
                assertEquals("/calls/active", bridgeRequested.await())
            }
        } finally {
            withContext(Dispatchers.Main) { view?.destroy() }
            untrusted.close()
            page.close()
        }
    }
}
