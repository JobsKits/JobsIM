// ChatLocation.kt
// JobsIM
// Created by Jobs on 2026年12月12日，星期六.

package com.jobs.im

import android.Manifest
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import java.util.Locale

@Composable
internal fun ChatLocationDialog(model: ChatModel, conversation: Conversation, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val namespace = model.storageNamespace
    var loading by remember { mutableStateOf(false) }
    var notice by remember { mutableStateOf("") }
    var link by remember { mutableStateOf("") }
    fun current(): Boolean = model.storageNamespace == namespace && model.selected?.id == conversation.id
    fun locate() {
        if (loading || !current()) return
        loading = true
        scope.launch {
            try {
                val result = withTimeoutOrNull(20_000) { currentAuthorizedLocation(context) }
                if (!current()) return@launch
                if (result == null) {
                    notice = "locationUnavailable"
                } else {
                    val coordinates = String.format(Locale.ROOT, "%.5f,%.5f", result.latitude, result.longitude)
                    link = "https://maps.apple.com/place?coordinate=$coordinates"
                }
            } catch (_: SecurityException) {
                notice = "locationPermissionRequired"
            } finally {
                loading = false
            }
        }
    }
    val permissions = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { granted ->
        if (granted.values.any { it }) locate() else notice = "locationPermissionRequired"
    }
    LaunchedEffect(conversation.id) {
        if (context.hasLocationPermission()) {
            locate()
        } else {
            permissions.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
        }
    }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(MobileChatText.text(model.language, "shareLocation")) },
        text = {
            when {
                loading -> CircularProgressIndicator()
                link.isNotEmpty() -> Text(link)
                notice.isNotEmpty() -> Text(MobileProfileText.text(model.language, notice))
            }
        },
        confirmButton = {
            Button(enabled = link.isNotBlank() && !model.busy && current(), onClick = {
                if (current() && !model.busy && model.selected?.readOnly == false) {
                    model.send(link, usesDraft = false, expectedConversationId = conversation.id)
                    onDismiss()
                }
            }) { Text(Strings.text(model.language, "send")) }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text(Strings.text(model.language, "cancel")) } },
    )
}
