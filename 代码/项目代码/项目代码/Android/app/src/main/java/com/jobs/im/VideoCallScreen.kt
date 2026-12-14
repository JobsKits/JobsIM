package com.jobs.im

import android.Manifest
import android.content.pm.PackageManager
import android.net.Uri
import android.net.http.SslError
import android.webkit.PermissionRequest
import android.webkit.SslErrorHandler
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.core.content.ContextCompat
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import org.json.JSONObject

internal class VideoCallTransport(
    val base: String,
    val ca: ByteArray?,
    val conversationId: String,
    val language: String,
    val current: () -> Boolean,
    val request: suspend (String, String, JSONObject?) -> JSONObject,
    val end: (String, String) -> Unit,
)

internal data class VideoCallTarget(val conversation: Conversation, val incomingId: String? = null)

private val callId = Regex("[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}")
private val callPath = Regex("/calls/([0-9a-f-]+)(?:/(accept|answer|reject|hangup|heartbeat))?")
private val openCallStates = setOf("ringing", "accepted", "connected")

internal const val callBridge = """
    (() => {
      if (!window.JobsIMCallPort) return;
      const pending = new Map();
      let id = 0;
      JobsIMCallPort.onmessage = event => {
        const reply = JSON.parse(event.data);
        const waiting = pending.get(reply.id);
        if (!waiting) return;
        pending.delete(reply.id);
        clearTimeout(waiting.timeout);
        if (reply.ok) waiting.resolve(reply.value);
        else waiting.reject(new Error(reply.error));
      };
      Object.defineProperty(window, "JobsIMCallBridge", { value: Object.freeze({
        request(path, method, body) {
          return new Promise((resolve, reject) => {
            const request = String(++id);
            const timeout = setTimeout(() => {
              pending.delete(request);
              reject(new Error("VIDEO_CALL_RESULT_UNKNOWN"));
            }, 10000);
            pending.set(request, { resolve, reject, timeout });
            JobsIMCallPort.postMessage(JSON.stringify({ id: request, path, method, body }));
          });
        },
        close() { JobsIMCallPort.postMessage(JSON.stringify({ method: "close" })); },
      }) });
    })();
"""

internal fun videoWebViewSupported(): Boolean =
    WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER) &&
        WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)

internal fun videoCallTitle(language: String): String = when (language) {
    "zh-Hans" -> "视频通话"
    "zh-Hant" -> "視訊通話"
    "ja" -> "ビデオ通話"
    "ko" -> "영상 통화"
    "fr" -> "Appel vidéo"
    "de" -> "Videoanruf"
    "es" -> "Videollamada"
    "ru" -> "Видеозвонок"
    "ar" -> "مكالمة فيديو"
    "pt" -> "Chamada de vídeo"
    "it" -> "Videochiamata"
    else -> "Video call"
}

private class VideoCallBridge(private val transport: VideoCallTransport, incoming: String?) {
    private val known = mutableMapOf<String, String>()
    private var closed = false
    var mediaAuthorized = false
        private set
    val active get() = !closed && transport.current()

    init {
        if (incoming != null && callId.matches(incoming)) known[incoming] = "incoming"
    }

    suspend fun request(path: String, method: String, body: JSONObject?): JSONObject {
        check(active)
        val conversation = transport.conversationId
        val ice = "/calls/ice?conversationId=$conversation"
        val wireBody = if (method == "POST") body ?: JSONObject() else null
        when (path) {
            "/calls/active", ice -> require(method == "GET")
            "/calls" -> {
                require(method == "POST" && body?.optString("conversationId") == conversation)
                val id = body.optString("id")
                require(callId.matches(id) && known.size < 32 && known[id] != "incoming")
                known[id] = "outgoing"
            }
            else -> {
                val match = callPath.matchEntire(path) ?: error("VIDEO_CALL_ROUTE_INVALID")
                val id = match.groupValues[1]
                val action = match.groupValues[2]
                require(callId.matches(id) && id in known && method == if (action.isEmpty()) "GET" else "POST")
            }
        }
        val result = transport.request(path, method, wireBody)
        if (!active) {
            if (path == "/calls" && !closed) stop()
            throw CancellationException("VIDEO_CALL_SCOPE_CHANGED")
        }
        return when (path) {
            ice -> {
                mediaAuthorized = true
                result
            }
            "/calls/active" -> {
                val call = result.optJSONObject("call")
                if (call != null && register(call)) result else JSONObject().put("call", JSONObject.NULL)
            }
            else -> result.also { require(register(it)) { "VIDEO_CALL_SCOPE_CHANGED" } }
        }
    }

    private fun register(call: JSONObject): Boolean {
        if (call.optString("conversationId") != transport.conversationId) return false
        val id = call.optString("id")
        val direction = call.optString("direction")
        if (!callId.matches(id) || direction !in setOf("incoming", "outgoing")) return false
        val state = call.optString("state")
        if (state in openCallStates) {
            if (known.size >= 32 && id !in known) return false
            known[id] = if (state == "ringing") direction else "outgoing"
        } else {
            known.remove(id)
        }
        return true
    }

    fun stop() {
        if (closed) return
        closed = true
        mediaAuthorized = false
        known.forEach { (id, direction) -> transport.end(id, if (direction == "incoming") "reject" else "hangup") }
        known.clear()
    }
}

@Composable
internal fun VideoCallScreen(model: ChatModel, target: VideoCallTarget, dismiss: () -> Unit) {
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    val transport = remember(target) { model.videoCallTransport(target.conversation) }
    val bridge = remember(transport) { VideoCallBridge(transport, target.incomingId) }
    val page = remember(transport) {
        runCatching {
            VideoCallPage(transport.base, transport.ca, transport.conversationId, transport.language, target.incomingId != null)
        }.getOrNull()
    }
    var failed by remember { mutableStateOf(!videoWebViewSupported() || page == null) }
    var pendingPermission: PermissionRequest? by remember { mutableStateOf(null) }
    val osPermissions = arrayOf(Manifest.permission.CAMERA, Manifest.permission.RECORD_AUDIO)
    fun replyPermission(request: PermissionRequest) {
        if (bridge.active && bridge.mediaAuthorized && page?.ownsOrigin(request.origin) == true &&
            request.resources.isNotEmpty() &&
            request.resources.all { it == PermissionRequest.RESOURCE_AUDIO_CAPTURE || it == PermissionRequest.RESOURCE_VIDEO_CAPTURE } &&
            osPermissions.all { ContextCompat.checkSelfPermission(context, it) == PackageManager.PERMISSION_GRANTED }) {
            request.grant(request.resources)
        } else {
            request.deny()
        }
    }
    val permissionLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
        pendingPermission?.let(::replyPermission)
        pendingPermission = null
    }
    DisposableEffect(bridge) {
        onDispose {
            pendingPermission?.deny()
            pendingPermission = null
            bridge.stop()
            page?.close()
        }
    }
    Dialog(onDismissRequest = dismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.surface) {
            if (failed || page == null) {
                Column(Modifier.padding(24.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(videoCallTitle(model.language), style = MaterialTheme.typography.titleMedium)
                    Text(when (model.language) {
                        "zh-Hans" -> "请检查设备的 WebView 和实例的 HTTPS 证书。"
                        "zh-Hant" -> "請檢查裝置的 WebView 和執行個體的 HTTPS 憑證。"
                        else -> "Check the device WebView and the server HTTPS certificate."
                    })
                    TextButton(onClick = dismiss) { Text(Strings.text(model.language, "cancel")) }
                }
            } else {
                AndroidView(
                    modifier = Modifier.fillMaxSize(),
                    factory = { ctx ->
                        WebView(ctx).apply {
                            settings.javaScriptEnabled = true
                            settings.allowFileAccess = false
                            settings.allowContentAccess = false
                            settings.mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
                            settings.mediaPlaybackRequiresUserGesture = false
                            settings.cacheMode = WebSettings.LOAD_NO_CACHE
                            val rules = setOf(page.origin)
                            WebViewCompat.addWebMessageListener(this, "JobsIMCallPort", rules) { view, message, source, mainFrame, peer ->
                                if (!mainFrame || !page.ownsOrigin(source) ||
                                    view.url?.let { page.ownsEntry(Uri.parse(it)) } != true || !bridge.active
                                ) return@addWebMessageListener
                                val data = message.data ?: return@addWebMessageListener
                                if (data.length > 160_000) return@addWebMessageListener
                                val envelope = runCatching { JSONObject(data) }.getOrNull() ?: return@addWebMessageListener
                                val method = envelope.optString("method")
                                if (method == "close") { dismiss(); return@addWebMessageListener }
                                val id = envelope.optString("id")
                                if (!id.matches(Regex("[0-9]{1,12}"))) return@addWebMessageListener
                                scope.launch {
                                    val reply = JSONObject().put("id", id)
                                    try {
                                        val result = bridge.request(envelope.optString("path"), method, envelope.optJSONObject("body"))
                                        reply.put("ok", true).put("value", result)
                                    } catch (error: Exception) {
                                        if (error is CancellationException) throw error
                                        reply.put("ok", false).put("error", (error as? ApiFailure)?.code ?: "VIDEO_CALL_UNAVAILABLE")
                                    }
                                    if (bridge.active) peer.postMessage(reply.toString())
                                }
                            }
                            WebViewCompat.addDocumentStartJavaScript(this, callBridge, rules)
                            webViewClient = object : WebViewClient() {
                                override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
                                    !request.isForMainFrame || !page.ownsEntry(request.url)

                                override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse =
                                    page.resource(request)

                                override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
                                    if (request.isForMainFrame) { bridge.stop(); failed = true }
                                }

                                override fun onReceivedHttpError(view: WebView, request: WebResourceRequest, response: WebResourceResponse) {
                                    if (request.isForMainFrame) { bridge.stop(); failed = true }
                                }

                                override fun onReceivedSslError(view: WebView, handler: SslErrorHandler, error: SslError) {
                                    handler.cancel()
                                    if (page.ownsEntry(Uri.parse(error.url))) {
                                        bridge.stop()
                                        failed = true
                                    }
                                }
                            }
                            webChromeClient = object : WebChromeClient() {
                                override fun onPermissionRequest(request: PermissionRequest) {
                                    if (!bridge.active || !bridge.mediaAuthorized || !page.ownsOrigin(request.origin) ||
                                        request.resources.any { it != PermissionRequest.RESOURCE_AUDIO_CAPTURE && it != PermissionRequest.RESOURCE_VIDEO_CAPTURE } ||
                                        pendingPermission != null) {
                                        request.deny()
                                    } else if (osPermissions.all { ContextCompat.checkSelfPermission(context, it) == PackageManager.PERMISSION_GRANTED }) {
                                        replyPermission(request)
                                    } else {
                                        pendingPermission = request
                                        permissionLauncher.launch(osPermissions)
                                    }
                                }

                                override fun onPermissionRequestCanceled(request: PermissionRequest) {
                                    if (pendingPermission === request) pendingPermission = null
                                }
                            }
                            loadUrl(page.entry.toString())
                        }
                    },
                    onRelease = { view ->
                        bridge.stop()
                        view.stopLoading()
                        view.destroy()
                    },
                )
            }
        }
    }
}
