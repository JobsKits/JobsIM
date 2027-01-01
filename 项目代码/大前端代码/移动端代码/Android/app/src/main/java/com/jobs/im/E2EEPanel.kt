// Created by Jobs on 2026年12月31日，星期四.
package com.jobs.im

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextDirection

@Composable
internal fun E2EEPanel(model: ChatModel, close: () -> Unit) {
    fun label(name: String) = chatLabel(model.language, name)
    val selected = model.selected
    var confirm by remember { mutableStateOf("") }
    val preview = model.chatInspection
    LaunchedEffect(model.storageNamespace, selected?.id) { model.inspectChat() }
    AlertDialog(
        onDismissRequest = close,
        title = { Text(label("title")) },
        text = {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(label("hint"))
                if (model.error.isNotBlank()) Text(model.error, color = MaterialTheme.colorScheme.error)
                if (model.busy) LinearProgressIndicator(Modifier.fillMaxWidth())
                if (preview != null) {
                    Text(label("yourDevices"), style = MaterialTheme.typography.titleMedium)
                    for (device in preview.own) {
                        val local = device.kid == preview.local.kid
                        Text((if (local) label("local") + " · " else "") + label(device.status))
                        Fingerprint(device)
                        if (local || preview.local.status != "active" || device.status == "revoked") continue
                        val actions = if (device.status == "pending") listOf("approve", "revoke") else listOf("revoke")
                        for (action in actions) {
                            val id = device.pin + action
                            OutlinedButton(enabled = !model.busy, onClick = {
                                if (confirm != id) confirm = id else {
                                    confirm = ""
                                    model.inspectChat(device, action)
                                }
                            }) {
                                Text((if (confirm == id) Strings.text(model.language, "save") + " · " else "") + label(action))
                            }
                        }
                    }
                    preview.roster?.let { roster ->
                        HorizontalDivider()
                        Text(label("members"), style = MaterialTheme.typography.titleMedium)
                        for (device in roster.devices) {
                            Text(model.profiles[device.user]?.name ?: device.user)
                            Fingerprint(device)
                        }
                        if (roster.missing) Text(label("missing"), color = MaterialTheme.colorScheme.error)
                        else OutlinedButton(enabled = !model.busy, onClick = {
                            confirm = ""
                            model.inspectChat(verified = roster)
                        }) { Text(label("verify")) }
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = close) { Text(Strings.text(model.language, "close")) } },
        dismissButton = {
            TextButton(onClick = { confirm = ""; model.inspectChat() }, enabled = !model.busy) {
                Text(Strings.text(model.language, "refresh"))
            }
        },
    )
}

@Composable
private fun Fingerprint(device: ChatDevice) {
    SelectionContainer {
        Text(device.kid, style = MaterialTheme.typography.bodySmall.merge(TextStyle(textDirection = TextDirection.Ltr)))
    }
}
