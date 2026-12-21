package com.jobs.im

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.FileProvider
import com.jobs.mediagrid.JobsMediaGrid
import com.jobs.mediagrid.JobsMediaItem
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID

internal data class ContactVerification(val text: String, val attachments: List<ContactAttachment>)

internal data class ContactInboxEntry(val request: ContactRequest, val verification: ContactVerification)

internal data class ContactAttachment(val id: String, val name: String, val contentType: String) {
    val video: Boolean get() = contentType.startsWith("video/")
}

internal fun contactVerification(record: JSONObject): ContactVerification {
    val attachments = record.optJSONArray("verificationAttachments")
        ?: JSONArray().apply {
            if (record.optString("verificationAttachmentId").isNotBlank()) {
                put(JSONObject()
                    .put("id", record.optString("verificationAttachmentId"))
                    .put("name", record.optString("verificationAttachmentName"))
                    .put("contentType", record.optString("verificationAttachmentType")))
            }
        }
    val validated = (0 until attachments.length()).mapNotNull { index ->
        val item = attachments.optJSONObject(index) ?: return@mapNotNull null
        val id = item.optString("id")
        if (runCatching { UUID.fromString(id).toString() }.getOrNull() != id) return@mapNotNull null
        val contentType = item.optString("contentType")
        if (!contentType.startsWith("video/") && !contentType.startsWith("image/")) return@mapNotNull null
        ContactAttachment(id, item.optString("name"), contentType)
    }.distinctBy { it.id }.take(JobsMediaGrid.LIMIT)
    return ContactVerification(record.optString("verificationText"), validated)
}

private tailrec fun Context.activity(): Activity? =
    when (this) {
        is Activity -> this
        is ContextWrapper -> baseContext.activity()
        else -> null
    }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun ContactRequestComposer(person: Person, model: ChatModel, onDismiss: () -> Unit) {
    val context = LocalContext.current
    fun t(key: String) = Strings.text(model.language, key)
    var text by remember(person.id) { mutableStateOf("") }
    var media by remember(person.id) { mutableStateOf(emptyList<JobsMediaItem>()) }
    var sourceSheet by remember { mutableStateOf(false) }
    var cameraFile by remember { mutableStateOf<File?>(null) }
    var queued by remember(person.id, model.storageNamespace) { mutableStateOf<Boolean?>(null) }
    LaunchedEffect(person.id, model.storageNamespace, model.busy) {
        if (!model.busy) queued = model.hasQueuedContactRequest(person.id)
    }
    val cameraFiles = remember { linkedMapOf<String, File>() }
    fun add(source: Uri, name: String, video: Boolean, file: File? = null) {
        if (media.size >= JobsMediaGrid.LIMIT || media.any { it.source == source }) {
            file?.delete()
            return
        }
        val id = UUID.randomUUID().toString()
        if (file != null) cameraFiles[id] = file
        media = media + JobsMediaItem(id, name, null, source, video)
    }
    val album = rememberLauncherForActivityResult(ActivityResultContracts.OpenMultipleDocuments()) { uris ->
        uris.forEach { uri ->
            val mime = context.contentResolver.getType(uri).orEmpty()
            when {
                mime.startsWith("image/") -> add(uri, t("contactPhoto"), false)
                mime.startsWith("video/") -> add(uri, t("contactVideo"), true)
            }
        }
    }
    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { accepted ->
        val file = cameraFile
        cameraFile = null
        if (file != null && accepted) {
            add(FileProvider.getUriForFile(context, context.packageName + ".files", file), t("contactPhoto"), false, file)
        } else file?.delete()
    }
    fun startCamera() {
        val directory = File(context.cacheDir, "Attachments").apply { mkdirs() }
        val file = runCatching { File.createTempFile("contact-draft-", ".jpg", directory) }.getOrNull() ?: return
        cameraFile = file
        runCatching { camera.launch(FileProvider.getUriForFile(context, context.packageName + ".files", file)) }
            .onFailure {
                file.delete()
                cameraFile = null
            }
    }
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        if (it) startCamera()
    }
    DisposableEffect(person.id) {
        onDispose {
            cameraFiles.values.forEach(File::delete)
            cameraFile?.delete()
        }
    }
    AlertDialog(
        onDismissRequest = { if (!model.busy) onDismiss() },
        title = { Text(t("add") + " · " + person.name) },
        text = {
            Column(
                Modifier.heightIn(max = 480.dp).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                if (queued == true) {
                    Text(t("contactQueuedDraft"))
                } else {
                    val canEdit = queued == false && !model.busy
                    OutlinedTextField(
                        value = text,
                        onValueChange = { if (it.codePointCount(0, it.length) <= 500) text = it },
                        label = { Text(t("contactVerificationText")) },
                        enabled = canEdit,
                        modifier = Modifier.fillMaxWidth(),
                        minLines = 2,
                        maxLines = 4,
                    )
                    ContactGrid(media, canEdit, model, onAdd = { sourceSheet = true }, onChange = { updated ->
                        val keep = updated.mapTo(hashSetOf()) { it.id }
                        (cameraFiles.keys - keep).forEach { cameraFiles.remove(it)?.delete() }
                        media = updated
                    })
                }
                if (model.error.isNotBlank() && model.errorCode != "CONTACT_DRAFT_PENDING") {
                    Text(model.error, color = MaterialTheme.colorScheme.error)
                }
            }
        },
        confirmButton = {
            TextButton(enabled = queued != null && !model.busy, onClick = {
                if (queued == true) {
                    model.addContact(person.id, retryQueued = true, onSent = onDismiss)
                } else {
                    model.addContact(person.id, verificationText = text, media = media, onSent = onDismiss)
                }
            }) { Text(t(if (queued == true) "contactRetryQueued" else "send")) }
        },
        dismissButton = { TextButton(enabled = !model.busy, onClick = onDismiss) { Text(t("cancel")) } },
    )
    if (sourceSheet) {
        ModalBottomSheet(onDismissRequest = { sourceSheet = false }) {
            Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp)) {
                TextButton(
                    modifier = Modifier.fillMaxWidth(),
                    onClick = {
                        sourceSheet = false
                        album.launch(arrayOf("image/*", "video/*"))
                    },
                ) { Text(t("contactAlbum")) }
                TextButton(
                    modifier = Modifier.fillMaxWidth(),
                    onClick = {
                        sourceSheet = false
                        if (context.checkSelfPermission(android.Manifest.permission.CAMERA) ==
                            android.content.pm.PackageManager.PERMISSION_GRANTED
                        ) {
                            startCamera()
                        } else permission.launch(android.Manifest.permission.CAMERA)
                    },
                ) { Text(t("contactCamera")) }
                TextButton(modifier = Modifier.fillMaxWidth(), onClick = { sourceSheet = false }) {
                    Text(t("cancel"))
                }
            }
        }
    }
}

@Composable
internal fun IncomingContactGrid(requestId: String, details: ContactVerification, model: ChatModel) {
    val scope = rememberCoroutineScope()
    val files = remember(requestId, details) { mutableListOf<File>() }
    var media by remember(requestId, details) {
        mutableStateOf(details.attachments.map { attachment ->
            JobsMediaItem(attachment.id, attachment.name, null, null, attachment.video)
        })
    }
    LaunchedEffect(requestId, details) {
        details.attachments.forEach { attachment ->
            val file = try {
                model.contactVerificationFile(requestId, attachment, thumbnail = true)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                null
            } ?: return@forEach
            files.add(file)
            media = media.map { item ->
                if (item.id != attachment.id) item
                else JobsMediaItem(item.id, item.label, Uri.fromFile(file), null, item.video)
            }
        }
    }
    DisposableEffect(requestId, details) {
        onDispose {
            files.forEach(File::delete)
            files.clear()
        }
    }
    val resolver = remember(requestId, details, model, scope) {
        JobsMediaGrid.PreviewResolver { item, done ->
            var owned: File? = null
            val job = scope.launch {
                val attachment = details.attachments.firstOrNull { it.id == item.id }
                try {
                    val file = attachment?.let { model.contactVerificationFile(requestId, it, thumbnail = false) }
                    owned = file
                    done.accept(file?.let(Uri::fromFile))
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (_: Exception) {
                    done.accept(null)
                }
            }
            Runnable { job.cancel(); owned?.delete() }
        }
    }
    ContactGrid(media, false, model, resolve = resolver)
}

@Composable
private fun ContactGrid(
    media: List<JobsMediaItem>,
    editing: Boolean,
    model: ChatModel,
    onAdd: (() -> Unit)? = null,
    onChange: ((List<JobsMediaItem>) -> Unit)? = null,
    resolve: JobsMediaGrid.PreviewResolver? = null,
) {
    val colors = MaterialTheme.colorScheme
    AndroidView(
        factory = { context -> JobsMediaGrid(context.activity() ?: context) },
        update = { grid ->
            grid.style(
                colors.surfaceVariant.toArgb(), colors.onSurface.toArgb(), colors.outline.toArgb(),
                Strings.text(model.language, "contactAddMedia"), Strings.text(model.language, "contactDragDelete"),
            )
            grid.bind(media, editing, onAdd?.let { Runnable(it) }, onChange?.let { callback ->
                java.util.function.Consumer { callback(it) }
            }, resolve)
        },
        modifier = Modifier.fillMaxWidth(),
    )
}
