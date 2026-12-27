package com.jobs.im

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import java.net.URL
import java.util.UUID
import javax.net.ssl.HttpsURLConnection
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject

internal data class GuestMessage(val text: String, val own: Boolean, val clientId: String)

// The anonymous consultation has a separate, in-memory cookie. Never attach a user credential.
internal class VisitorConversation(origin: String, ca: ByteArray?) {
    private val base = origin.trimEnd('/')
    private val factory = ca?.let { InstanceTrust(it).factory }
    private var cookie = ""

    private suspend fun call(path: String, body: JSONObject? = null) = withContext(Dispatchers.IO) {
        val request = URL(base + "/api/website-contact" + path).openConnection() as HttpsURLConnection
        try {
            factory?.let { request.sslSocketFactory = it }
            request.instanceFollowRedirects = false
            request.connectTimeout = 3500
            request.readTimeout = 7000
            request.useCaches = false
            request.setRequestProperty("X-JobsIM-Website", "contact")
            request.setRequestProperty("Origin", base)
            if (cookie.isNotEmpty()) request.setRequestProperty("Cookie",cookie)
            if (body != null) {
                request.requestMethod = "POST"
                request.setRequestProperty("Content-Type", "application/json")
                request.doOutput = true
                request.outputStream.use { it.write(body.toString().toByteArray()) }
            }
            check(request.responseCode in 200..299)
            if (path.isEmpty()) {
                val value = request.getHeaderField("Set-Cookie").orEmpty().substringBefore(';')
                check(value.matches(Regex("__Secure-jobsim_consultation_[A-Za-z0-9_-]{16}=[A-Za-z0-9_-]{43}")))
                cookie = value
            }
            JSONObject(request.inputStream.bufferedReader().use { it.readText() })
        } finally { request.disconnect() }
    }

    suspend fun history(): List<GuestMessage> {
        if (cookie.isEmpty()) call("", JSONObject())
        val items = call("/history").getJSONArray("items")
        return List(items.length()) {
            val row = items.getJSONObject(it)
            GuestMessage(row.getString("text"),row.getBoolean("own"),row.optString("clientId"))
        }
    }

    suspend fun send(text: String, clientId: String) {
        call("/messages",JSONObject().put("clientId",clientId).put("text",text))
    }
}

@Composable
internal fun GuestSupport(model: ChatModel, close: () -> Unit) {
    fun t(key: String) = ContactSecurityText.text(model.language, key)
    Dialog(onDismissRequest = close, properties = DialogProperties(usePlatformDefaultWidth = false, dismissOnClickOutside = false)) {
        val chat = remember(model.deployment, model.profile) { model.visitorChat() }
        val scope = rememberCoroutineScope()
        var text by remember { mutableStateOf("") }
        var messages by remember { mutableStateOf<List<GuestMessage>>(emptyList()) }
        var pending by remember { mutableStateOf<Pair<String,String>?>(null) }
        var ready by remember { mutableStateOf(false) }
        var sending by remember { mutableStateOf(false) }
        var failed by remember { mutableStateOf(false) }
        var revision by remember { mutableIntStateOf(0) }
        val state = rememberLazyListState()
        LaunchedEffect(chat, revision, model.foreground) {
            if (!model.foreground) return@LaunchedEffect
            try {
                while (true) {
                    val history = chat.history()
                    val last = pending
                    if (last != null && history.any { it.clientId == last.first }) {
                        if (last.second == text.trim()) text = ""
                        pending = null
                    }
                    messages = history
                    ready = true
                    failed = false
                    delay(3500L)
                }
            } catch (cancel: CancellationException) { throw cancel }
            catch (_: Exception) { failed = true }
        }
        LaunchedEffect(messages.lastOrNull()) {
            if (messages.isNotEmpty()) state.scrollToItem(messages.lastIndex)
        }
        Surface(Modifier.fillMaxSize()) {
            Column(Modifier.safeDrawingPadding().imePadding().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(t("guestChat"), Modifier.weight(1f), style = MaterialTheme.typography.titleLarge)
                    TextButton(onClick = close) { Text(t("back")) }
                }
                Text(t("guestWarn"), style = MaterialTheme.typography.bodySmall)
                if (failed) TextButton(onClick = { revision++ }) { Text(t("retryAfter") + " · " + t("refresh")) }
                else if (!ready) LinearProgressIndicator(Modifier.fillMaxWidth())
                LazyColumn(Modifier.fillMaxWidth().weight(1f), state = state, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    items(messages) { item ->
                        Box(Modifier.fillMaxWidth(), contentAlignment = if (item.own) Alignment.CenterEnd else Alignment.CenterStart) {
                            Surface(shape = MaterialTheme.shapes.medium, color = if (item.own) MaterialTheme.colorScheme.primaryContainer
                                else MaterialTheme.colorScheme.secondaryContainer) {
                                Text(item.text, Modifier.widthIn(max = 284.dp).padding(12.dp))
                            }
                        }
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp),verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(text, { text = it.take(2000) }, enabled = !sending, modifier = Modifier.weight(1f), maxLines = 4)
                    Button(enabled = ready && !sending && text.isNotBlank(), onClick = {
                        val value = text.trim()
                        val id = pending?.takeIf { it.second == value }?.first ?: UUID.randomUUID().toString()
                        pending = id to value
                        sending = true
                        scope.launch {
                            try {
                                chat.send(value,id)
                                text = ""
                                pending = null
                                revision++
                            } catch (cancel: CancellationException) { throw cancel }
                            catch (_: Exception) { failed = true }
                            finally { sending = false }
                        }
                    }) { Text(t("send")) }
                }
            }
        }
    }
}
