package com.jobs.im

import android.os.SystemClock
import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import kotlinx.coroutines.delay
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import java.text.Normalizer
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject

internal object ContactRules {
    fun canRecover(kind: String, features: Map<String, Boolean>) = when (kind) {
        "email" -> features["email_otp"] == true
        "phone" -> features["sms_otp"] == true && features["sms_recovery"] == true
        else -> false
    }
    fun offer(features: Map<String, Boolean>) = features["email_otp"] == true || features["sms_otp"] == true
    fun canRecover(features: Map<String, Boolean>) = canRecover("email", features) || canRecover("phone", features)
    fun remaining(deadline: Long, now: Long) = ((deadline - now).coerceAtLeast(0) + 999) / 1000
    fun accepted(code: String, trial: Boolean) = if (trial) code.isNotBlank() && code.length <= 128 else code.matches(Regex("[0-9]{6}"))
    fun captchaReady(id: String, code: String) = id.isNotBlank() && code.matches(Regex("[0-9]{5}"))

    // Recovery issues no login intent and cannot replace an unresolved authentication.
    fun canSwitch(target: String, pending: Boolean, linked: Boolean, busy: Boolean) =
        !busy && (target == "recover" || (!pending && !linked))

    fun returnMode(purpose: String?) = if (purpose == "register") "register" else "login"

    fun problem(password: String, minimum: Int): String {
        val normalized = Normalizer.normalize(password, Normalizer.Form.NFC)
        return when {
            normalized.codePointCount(0, normalized.length) !in minimum..128 -> "passwordRule"
            normalized.lowercase() in setOf("passwordpassword", "123456789012345", "1234567890123456",
                "qwertyuiopasdfgh", "letmeinletmeinletmein") -> "weakPassword"
            else -> ""
        }
    }
    fun same(first: String, second: String) = Normalizer.normalize(first, Normalizer.Form.NFC) ==
        Normalizer.normalize(second, Normalizer.Form.NFC)
    fun confirmationProblem(first: String, second: String, minimum: Int) =
        if (!same(first, second)) "differentPassword" else problem(second, minimum)
    fun valid(kind: String, value: String) = if (kind == "phone")
        Regex("""\+[1-9]\d{6,14}""").matches(value) else value.length <= 254 &&
        Regex("""[^\s@]+@[^\s@.]+(\.[^\s@.]+)+""").matches(value)
    fun canonical(kind: String, value: String) = if (kind == "phone")
        value.replace(Regex("""[ ().-]"""), "") else value.trim().lowercase()
    fun matches(kind: String, value: String, hint: String): Boolean {
        if (!valid(kind, value)) return false
        val masked = if (kind == "phone") value.take(2) + "*".repeat(value.length - 4) + value.takeLast(2)
        else {
            val local = value.substringBefore('@')
            (if (local.length == 1) "*" else local.take(1) + "*".repeat(local.length - 1)) +
                "@" + value.substringAfter('@')
        }
        return hint.equals(masked, ignoreCase = true)
    }
}

@Composable
internal fun ContactPasswordPair(
    model: ChatModel, minimum: Int, password: String, change: (String) -> Unit,
    confirmation: String, confirm: (String) -> Unit, attempts: Int, reset: Boolean = false,
) {
    fun t(key: String) = ContactSecurityText.text(model.language, key)
    var inspect by remember { mutableStateOf(false) }
    var compare by remember { mutableStateOf(false) }
    val first = ContactRules.problem(password, minimum)
    LaunchedEffect(attempts) { if (attempts > 0) { inspect = true; compare = true } }
    for (second in listOf(false, true)) {
        val value = if (second) confirmation else password
        val focus = remember { FocusRequester() }
        var focused by remember { mutableStateOf(false) }
        val warning = when {
            !second && inspect -> first
            second && compare -> ContactRules.confirmationProblem(password, confirmation, minimum)
            else -> ""
        }
        val label = t(if (second) "confirmPassword" else if (reset) "newPassword" else "password")
        fun update(text: String) {
            if (second) confirm(text) else { change(text); inspect = false }
            compare = false
        }
        if (warning.isNotEmpty()) Text(t(warning).replace("{min}", minimum.toString()),
            color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodyMedium)
        OutlinedTextField(value, { update(it) }, label = { Text(label) }, singleLine = true,
            leadingIcon = placeholderIcon(value, if (second) "confirm" else "password"),
            visualTransformation = PasswordVisualTransformation(), isError = warning.isNotEmpty(),
            keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, keyboardType = KeyboardType.Password),
            trailingIcon = {
                if (value.isNotEmpty()) IconButton(onClick = { focus.requestFocus(); update("") }) {
                    Icon(Icons.Default.Close, t("clear") + " " + label)
                }
            }, modifier = Modifier.fillMaxWidth().focusRequester(focus).onFocusChanged {
                if (second && it.isFocused) inspect = true
                if (focused && !it.isFocused && value.isNotEmpty()) {
                    if (second) compare = true else inspect = true
                }
                focused = it.isFocused
            })
    }
}

@Composable
private fun ContactInput(model: ChatModel, kind: String, value: String, onRegionChange: () -> Unit, update: (String) -> Unit) {
    fun t(key: String) = ContactSecurityText.text(model.language, key)
    if (kind == "phone") {
        PhoneContactField(model, value, onRegionChange, update)
        return
    }
    val local = value.substringBefore('@')
    val domain = value.substringAfter('@', "")
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        for (second in listOf(false, true)) {
            if (second) Text("@")
            OutlinedTextField(if (second) domain else local, { raw ->
                val part = raw.trim().replace("@", "")
                update(when {
                    ContactRules.valid(kind, raw.trim()) -> raw.trim()
                    second -> local + "@" + part.take(253)
                    else -> part.take(64) + "@" + domain
                })
            }, label = { Text(t(if (second) "emailDomain" else "emailLocal")) }, singleLine = true,
                keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, keyboardType = KeyboardType.Email),
                modifier = Modifier.weight(if (second) 1.2f else 1f))
        }
    }
}

@Composable
internal fun ContactChallenge(
    model: ChatModel, kind: String, value: String, purpose: String, username: String = "",
    hint: String = "", trialSaved: () -> Unit = {}, complete: (String) -> Unit,
) {
    fun t(key: String) = ContactSecurityText.text(model.language, key)
    val scope = rememberCoroutineScope()
    val profile = purpose == "profile"
    var simulated by remember { mutableStateOf(false) }
    val bucket = model.deployment + ":" + kind
    val deadline = model.codeCooldown[bucket] ?: 0L
    fun remaining() = ContactRules.remaining(deadline, SystemClock.elapsedRealtime())
    var seconds by remember(deadline) { mutableLongStateOf(remaining()) }
    LaunchedEffect(deadline) {
        while (seconds > 0) { delay(300); seconds = remaining() }
    }
    var challenge by remember { mutableStateOf("") }
    var code by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    val format = ContactRules.valid(kind, value)
    val matches = hint.isEmpty() || ContactRules.matches(kind, value, hint)
    val ready = format && matches && (profile || Regex("[A-Za-z0-9_]{3,32}").matches(username))
    fun submit(verify: Boolean) {
        if (busy || !ready || (!verify && remaining() > 0)) return
        busy = true
        error = ""
        scope.launch {
            try {
                val payload = if (verify) JSONObject().put("challengeId", challenge).put("code", code)
                else JSONObject().put("kind", kind).put("value", value).also {
                    if (!profile) it.put("username", username).put("purpose", purpose)
                }
                val path = if (profile) "/me/contact-bindings/" + if (verify) "verify" else "challenges"
                    else "/auth/contact/" + if (verify) "verify" else "send"
                val result = model.contactRequest(path, payload)
                val preview = profile && kind == "phone" && result.optBoolean("simulated")
                if (verify && (simulated || preview)) {
                    error = "trialDone"
                    challenge = ""
                    code = ""
                    trialSaved()
                } else if (verify) complete(if (profile) "" else result.getString("proof"))
                else {
                    simulated = preview
                    model.codeCooldown[bucket] = SystemClock.elapsedRealtime() + 60000L
                    challenge = result.getString("challengeId")
                    code = ""
                }
            } catch (cancel: CancellationException) { throw cancel }
            catch (failure: Exception) {
                if (!verify && failure is ApiFailure && failure.status == 429)
                    model.codeCooldown[bucket] = SystemClock.elapsedRealtime() + failure.retryAfterMs
                error = if ((failure as? ApiFailure)?.status == 429) "retryAfter" else if (verify) "badCode" else "badContact"
            } finally { busy = false }
        }
    }
    if (format && !matches) Text(t("badMatch"), color = MaterialTheme.colorScheme.error)
    Column(Modifier.fillMaxWidth().animateContentSize(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            if (challenge.isNotEmpty()) {
                OutlinedTextField(code, { input ->
                    code = if (simulated) input.take(128) else input.filter { it in '0'..'9' }.take(6)
                }, placeholder = { Text(t(if (simulated) "trialCode" else "enterCode")) },
                    leadingIcon = placeholderIcon(code, "otp"), singleLine = true, modifier = Modifier.weight(1f),
                    keyboardOptions = KeyboardOptions(keyboardType = if (simulated) KeyboardType.Text else KeyboardType.Number))
            }
            OutlinedButton(onClick = { submit(false) }, enabled = ready && !busy && seconds == 0L,
                contentPadding = PaddingValues(10.dp), modifier = if (challenge.isEmpty()) Modifier.fillMaxWidth() else Modifier.widthIn(max = 130.dp)) {
                Text(if (seconds > 0) "${seconds}s" else t("sendCode"))
            }
        }
        if (challenge.isNotEmpty()) {
            Button(onClick = { submit(true) }, modifier = Modifier.fillMaxWidth(),
                enabled = !busy && ContactRules.accepted(code, simulated)) { Text(t("verifyCode")) }
        }
    }
    if (busy) LinearProgressIndicator(Modifier.fillMaxWidth())
    if (error.isNotEmpty()) Text(t(error), color = if (error == "trialDone")
        MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.error)
}

@Composable
internal fun RecoveryContacts(model: ChatModel, initialName: String, login: () -> Unit) {
    var name by remember { mutableStateOf(initialName) }
    var chat by remember { mutableStateOf(false) }
    var checkingInitialRoute by remember { mutableStateOf(true) }
    val scope = rememberCoroutineScope()
    fun t(key: String) = ContactSecurityText.text(model.language, key)
    var options by remember { mutableStateOf<List<Pair<String, String>>>(emptyList()) }
    var selected by remember { mutableIntStateOf(0) }
    var value by remember { mutableStateOf("") }
    var proof by remember { mutableStateOf("") }
    var error by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var attempts by remember { mutableIntStateOf(0) }
    var password by remember { mutableStateOf("") }
    var confirmation by remember { mutableStateOf("") }
    fun support() { chat = true }
    fun lookup() {
        busy = true
        error = ""
        scope.launch {
            try {
                model.contactFeatures()
                if (!ContactRules.canRecover(model.features)) { support(); return@launch }
                if (!name.matches(Regex("[A-Za-z0-9_]{3,32}"))) return@launch
                val result = model.contactRequest("/auth/contact/options", JSONObject().put("username", name))
                options = listOf("email", "phone").filter { ContactRules.canRecover(it, model.features) }.flatMap { kind ->
                    val masks = result.getJSONArray(kind)
                    (0 until masks.length()).mapNotNull { idx ->
                        val mask = masks.getString(idx)
                        if (mask.contains('*')) kind to mask else null
                    }
                }
                if (options.isEmpty()) support()
            } catch (cancel: CancellationException) { throw cancel }
            catch (_: Exception) { error = "retryAfter" }
            finally {
                busy = false
                checkingInitialRoute = false
            }
        }
    }
    if (model.deployment.isEmpty()) {
        Text(t("connectionHelp"))
        return
    }
    // Look up an already entered username once. Never enumerate partial input while typing.
    LaunchedEffect(Unit) { lookup() }
    if (chat) { GuestSupport(model, login); return }
    if (checkingInitialRoute) {
        LinearProgressIndicator(Modifier.fillMaxWidth())
        return
    }
    OutlinedTextField(name, { name = it }, leadingIcon = placeholderIcon(name, "username"), label = { Text(t("username")) }, singleLine = true,
        readOnly = busy || options.isNotEmpty() || proof.isNotEmpty(), modifier = Modifier.fillMaxWidth())
    if (proof.isNotEmpty()) {
        ContactPasswordPair(model, model.registrationPasswordMinimum, password, { password = it }, confirmation, { confirmation = it }, attempts, true)
        Button(enabled = !busy, onClick = {
            attempts++
            if (ContactRules.problem(password, model.registrationPasswordMinimum).isEmpty() && ContactRules.same(password, confirmation)) {
                busy = true
                scope.launch {
                    try {
                        model.contactRequest("/auth/contact/reset", JSONObject().put("proof", proof).put("newPassword", password))
                        login()
                    } catch (cancel: CancellationException) { throw cancel }
                    catch (_: Exception) { error = "retryAfter" }
                    finally { busy = false }
                }
            }
        }) { Text(t("continue")) }
    } else if (options.isEmpty()) {
        Button(onClick = { lookup() }, enabled = !busy && name.matches(Regex("[A-Za-z0-9_]{3,32}"))) { Text(t("nextStep")) }
    } else {
        Text(t("selectAddress"))
        options.forEachIndexed { idx, (_, hint) ->
            FilterChip(selected == idx, onClick = { selected = idx; value = "" }, label = { Text(hint) })
        }
        val (kind, hint) = options[selected]
        key(kind, hint) {
            var countryRevision by remember { mutableIntStateOf(0) }
            ContactInput(model, kind, value, { countryRevision++ }) { value = it }
            key(value, countryRevision) { ContactChallenge(model, kind, value, "recover", name, hint) { proof = it } }
        }
    }
    if (busy) LinearProgressIndicator(Modifier.fillMaxWidth())
    if (error.isNotEmpty()) Text(t(error), color = MaterialTheme.colorScheme.error)
    TextButton(onClick = { support() }, enabled = !busy && !model.contactBusy) { Text(t("askSupport")) }
}


private data class ContactRow(val kind: String, val value: String, val verified: Boolean)
private fun readContacts(details: JSONObject, bindings: JSONObject): List<ContactRow> {
    return listOf("email", "phone").flatMap { kind ->
        val values = linkedMapOf<String, ContactRow>()
        val verified = bindings.getJSONArray(kind)
        val raw = details.getJSONArray(kind + "s")
        for (i in 0 until verified.length()) {
            val value = verified.getJSONObject(i).getString("value")
            values[ContactRules.canonical(kind, value)] = ContactRow(kind, value, true)
        }
        for (i in 0 until raw.length()) {
            val value = raw.getString(i)
            values.getOrPut(ContactRules.canonical(kind, value)) { ContactRow(kind, value, false) }
        }
        values.values.toList()
    }
}

@Composable
internal fun ProfileContactDetails(model: ChatModel) {
    var opened by remember(model.storageNamespace) { mutableStateOf(false) }
    fun t(key: String) = ContactSecurityText.text(model.language, key)
    TextButton(onClick = { opened = true }) { Text(t("myFile")) }
    if (!opened) return
    Dialog(onDismissRequest = { opened = false }, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        val scope = rememberCoroutineScope()
        var rows by remember { mutableStateOf(emptyList<ContactRow>()) }
        var delivery by remember { mutableStateOf(JSONObject()) }
        var editor by remember { mutableStateOf<ContactRow?>(null) }
        var draft by remember(editor) { mutableStateOf(editor?.value.orEmpty()) }
        var error by remember { mutableStateOf("") }
        var loading by remember { mutableStateOf(false) }
        fun refresh(change: JSONObject? = null) {
            if (loading) return
            loading = true
            error = ""
            scope.launch {
                try {
                    model.contactFeatures()
                    val details = model.contactRequest("/me/profile-contact-details", change)
                    rows = emptyList()
                    val bindings = model.contactRequest("/me/contact-bindings")
                    rows = readContacts(details, bindings)
                    delivery = bindings.getJSONObject("delivery")
                    editor = null
                } catch (cancel: CancellationException) { throw cancel }
                catch (_: Exception) { error = if (change == null) "retryAfter" else "badContact" }
                finally { loading = false }
            }
        }
        LaunchedEffect(Unit) { refresh() }
        Surface(Modifier.fillMaxSize()) {
            Column(Modifier.safeDrawingPadding().imePadding().verticalScroll(rememberScrollState()).padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)) {
                TextButton(onClick = { opened = false }) { Text(t("back")) }
                Text(t("myFile"), style = MaterialTheme.typography.headlineSmall)
                Text(t("contactInfo"), style = MaterialTheme.typography.titleMedium)
                if (loading) LinearProgressIndicator(Modifier.fillMaxWidth())
                if (error.isNotEmpty()) {
                    Text(t(error), color = MaterialTheme.colorScheme.error)
                    TextButton(onClick = { refresh() }) { Text(t("refresh")) }
                }
                val selection = editor
                if (selection == null) {
                    for (kind in listOf("email", "phone")) {
                        HorizontalDivider()
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(t(if (kind == "email") "contactEmail" else "contactPhone"), Modifier.weight(1f))
                            TextButton(onClick = { editor = ContactRow(kind, "", false) }, enabled = !loading) {
                                Text(t("add"))
                            }
                        }
                        rows.filter { it.kind == kind }.forEach { item ->
                            OutlinedButton(onClick = { editor = item }, enabled = !loading, modifier = Modifier.fillMaxWidth()) {
                                Text(item.value, Modifier.weight(1f))
                                Text(t(if (item.verified) "verified" else "notVerified"))
                            }
                        }
                    }
                } else {
                    val kind = selection.kind
                    val previous = selection.value
                    val supported = if (kind == "phone") model.features["sms_otp"] == true
                        else model.features["email_otp"] == true && delivery.optBoolean(kind)
                    if (supported && kind == "phone" && !delivery.optBoolean(kind)) Text(t("trial"))
                    if (selection.verified) Text(t("changeWarning"), color = MaterialTheme.colorScheme.error)
                    var countryRevision by remember(selection) { mutableIntStateOf(0) }
                    key(selection) {
                        ContactInput(model, kind, draft, { countryRevision++ }) { draft = it; error = "" }
                    }
                    if (supported && !selection.verified && (previous.isEmpty() || previous == draft)) {
                        key(draft, countryRevision) {
                            ContactChallenge(model, kind, ContactRules.canonical(kind, draft), "profile",
                                trialSaved = { refresh() }) { refresh() }
                        }
                    } else if (!supported && kind == "email") Text(t("offline"))
                    Row {
                        TextButton(onClick = { editor = null; error = "" }, enabled = !loading) { Text(t("cancel")) }
                        if (previous.isNotEmpty()) {
                            var ask by remember { mutableStateOf(false) }
                            TextButton(onClick = { ask = true }, enabled = !loading) { Text(t("clear")) }
                            if (ask) AlertDialog(onDismissRequest = { ask = false },
                                title = { Text(t("clear") + " " + previous + "?") },
                                confirmButton = { TextButton(onClick = {
                                    ask = false
                                    refresh(JSONObject().put("kind", kind).put("value", previous).put("operation", "remove"))
                                }) { Text(t("clear")) } },
                                dismissButton = { TextButton(onClick = { ask = false }) { Text(t("cancel")) } })
                        }
                        Button(onClick = {
                            val command = JSONObject().put("kind", kind).put("value", draft.trim())
                            if (previous.isEmpty()) command.put("operation", "add")
                            else command.put("operation", "replace").put("previousValue", previous)
                            refresh(command)
                        }, enabled = !loading && draft.isNotBlank() && draft != previous &&
                            (kind != "phone" || ContactRules.valid(kind, draft))) { Text(t("save")) }
                    }
                }
            }
        }
    }
}

internal fun placeholderIcon(value: String, role: String): (@Composable () -> Unit)? {
    if (value.isNotEmpty()) return null
    return {
        Icon(when (role) {
            "username" -> Icons.Default.Person
            "password" -> Icons.Default.Lock
            "captcha" -> Icons.Default.Refresh
            else -> Icons.Default.Check
        }, null)
    }
}

internal class RegistrationCaptcha {
    var id by mutableStateOf("")
    var answer by mutableStateOf("")
    fun ready() = ContactRules.captchaReady(id, answer)
}

@Composable
internal fun CaptchaField(model: ChatModel, captcha: RegistrationCaptcha) {
    var picture by remember(captcha) { mutableStateOf<android.graphics.Bitmap?>(null) }
    var busy by remember(captcha) { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    fun t(key: String) = ContactSecurityText.text(model.language, key)
    fun refresh() {
        if (busy) return
        val payload = JSONObject()
        if (captcha.id.isNotEmpty()) payload.put("previousId", captcha.id)
        busy = true
        captcha.answer = ""
        captcha.id = ""
        picture = null
        scope.launch {
            try {
                val response = model.contactRequest("/auth/captcha", payload)
                val raw = android.util.Base64.decode(response.getString("imageBase64"), android.util.Base64.DEFAULT)
                val options = android.graphics.BitmapFactory.Options().apply { inJustDecodeBounds = true }
                android.graphics.BitmapFactory.decodeByteArray(raw, 0, raw.size, options)
                require(options.outWidth in 1..512 && options.outHeight in 1..256)
                picture = requireNotNull(android.graphics.BitmapFactory.decodeByteArray(raw, 0, raw.size))
                captcha.id = response.getString("captchaId")
            } catch (cancel: CancellationException) { throw cancel }
            catch (_: Exception) { picture = null }
            finally { busy = false }
        }
    }
    LaunchedEffect(captcha) { refresh() }
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        OutlinedTextField(captcha.answer, { captcha.answer = it.filter { char -> char in '0'..'9' }.take(5) },
            placeholder = { Text(t("captcha")) }, singleLine = true, modifier = Modifier.weight(1f),
            leadingIcon = placeholderIcon(captcha.answer, "captcha"), enabled = picture != null && !model.busy,
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number))
        OutlinedButton(onClick = { refresh() }, enabled = !busy && !model.busy, contentPadding = PaddingValues(0.dp),
            shape = MaterialTheme.shapes.small, modifier = Modifier.widthIn(min = 86.dp, max = 130.dp).height(48.dp)) {
            val bitmap = picture
            if (bitmap != null) Image(bitmap.asImageBitmap(), t("refresh"), Modifier.fillMaxSize())
            else if (busy) CircularProgressIndicator(Modifier.size(22.dp))
            else Icon(Icons.Default.Refresh, t("refresh"))
        }
    }
}

@Composable
internal fun RegistrationBinding(model: ChatModel) {
    val owner = model.bindingOffer
    if (owner.isEmpty() || owner != model.storageNamespace || model.userId.isBlank()) return
    fun t(key: String) = ContactSecurityText.text(model.language, key)
    var continued by remember(owner) { mutableStateOf(false) }
    fun closeBinding() { model.bindingOffer = "" }
    if (!continued) {
        AlertDialog(onDismissRequest = {}, title = { Text(t("bindAsk")) },
            confirmButton = { TextButton(onClick = { continued = true }) { Text(t("nextStep")) } },
            dismissButton = { TextButton(onClick = ::closeBinding) { Text(t("cancel")) } })
        return
    }
    var help by remember(owner) { mutableStateOf(false) }
    Dialog(onDismissRequest = { if (help) help = false else closeBinding() },
        properties = DialogProperties(usePlatformDefaultWidth = false, dismissOnClickOutside = false)) {
        Surface(Modifier.fillMaxSize()) {
            Column(Modifier.safeDrawingPadding().imePadding().padding(20.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(t("bindTitle"), style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f))
                    IconButton(onClick = { help = !help }) {
                        Box(Modifier.size(32.dp).background(Color(0xFFDCEAFF), CircleShape), contentAlignment = Alignment.Center) {
                            Text("?", color = Color(0xFF1551AB), style = MaterialTheme.typography.titleMedium)
                        }
                    }
                }
                Box(Modifier.fillMaxSize()) {
                    RegistrationContactForm(model, ::closeBinding)
                    if (help) {
                        val tip = MaterialTheme.colorScheme.primaryContainer
                        Column(Modifier.fillMaxSize().clickable { help = false }, horizontalAlignment = Alignment.End) {
                            androidx.compose.foundation.Canvas(Modifier.padding(end = 16.dp).size(16.dp, 10.dp)) {
                                drawPath(androidx.compose.ui.graphics.Path().apply {
                                    moveTo(0f, size.height)
                                    lineTo(size.width / 2, 0f)
                                    lineTo(size.width, size.height)
                                    this.close()
                                }, tip)
                            }
                            Surface(Modifier.widthIn(max = 270.dp), shape = MaterialTheme.shapes.medium,
                                color = tip, shadowElevation = 4.dp) {
                                Text(t("bindHelp"), Modifier.padding(16.dp), color = MaterialTheme.colorScheme.onPrimaryContainer)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun RegistrationContactForm(model: ChatModel, close: () -> Unit) {
    fun t(key: String) = ContactSecurityText.text(model.language, key)
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(vertical = 14.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        var channels by remember { mutableStateOf<JSONObject?>(null) }
        var failed by remember { mutableStateOf(false) }
        LaunchedEffect(Unit) {
            try {
                model.contactFeatures()
                channels = model.contactRequest("/me/contact-bindings").getJSONObject("delivery")
            } catch (cancel: CancellationException) { throw cancel }
            catch (_: Exception) { failed = true }
        }
        if (failed) Text(t("retryAfter"), color = MaterialTheme.colorScheme.error)
        else if (channels == null) LinearProgressIndicator(Modifier.fillMaxWidth())
        else for (kind in listOf("email","phone")) key(kind) {
            val mail = kind == "email"
            if (model.features[if (mail) "email_otp" else "sms_otp"] == true) {
                var value by remember { mutableStateOf("") }
                var verified by remember { mutableStateOf(false) }
                Text(t(if (mail) "bindMail" else "bindPhone"), style = MaterialTheme.typography.titleMedium)
                if (verified) Text("✓ " + t("verified"), color = MaterialTheme.colorScheme.primary)
                else {
                    var countryRevision by remember { mutableIntStateOf(0) }
                    ContactInput(model, kind, value, { countryRevision++ }) { value = it }
                    val live = channels?.optBoolean(kind) == true
                    if (!mail && !live) Text(t("trial"), style = MaterialTheme.typography.bodySmall)
                    if (mail && !live) Text(t("offline"), color = MaterialTheme.colorScheme.error)
                    else key(value, countryRevision) {
                        ContactChallenge(model, kind, ContactRules.canonical(kind, value), "profile") { verified = true }
                    }
                }
            }
        }
        OutlinedButton(onClick = close, modifier = Modifier.fillMaxWidth()) { Text(t("close")) }
    }
}
