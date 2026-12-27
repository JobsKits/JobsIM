// AccountDetailsEditors.kt
// JobsIM
// Created by Jobs on 2026年11月29日，星期日.

package com.jobs.im

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.LocationManager
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import androidx.core.os.CancellationSignal
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import java.util.Locale
import kotlin.coroutines.resume

@Composable
internal fun AccountDetailsEditors(account: Person, model: ChatModel) {
    var editor by remember(model.storageNamespace) { mutableStateOf<String?>(null) }
    ProfileContactDetails(model)
    val fields = listOf("profileSignature" to account.signature, "profileAddress" to account.address)
    fields.forEach { (key, value) ->
        TextButton(onClick = { editor = key }) {
            Text(MobileProfileText.text(model.language, key) + if (value.isBlank()) "" else " · $value",
                maxLines = 2)
        }
    }
    editor?.let { field ->
        val value = fields.first { it.first == field }.second
        ProfileFieldDialog(field, value, model, onDismiss = { editor = null })
    }
}

@Composable
private fun ProfileFieldDialog(field: String, original: String, model: ChatModel, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val address = field == "profileAddress"
    var draft by remember { mutableStateOf(original) }
    var loading by remember { mutableStateOf(false) }
    var notice by remember { mutableStateOf("") }
    val title = MobileProfileText.text(model.language, field)
    fun locate() {
        if (loading) return
        loading = true
        notice = ""
        scope.launch {
            try {
                val resolved = withTimeout(25_000) { localizedAddress(context, model.language) }
                if (!resolved.isNullOrBlank()) {
                    draft = if (resolved.codePointCount(0, resolved.length) <= 200) resolved
                    else resolved.substring(0, resolved.offsetByCodePoints(0, 200))
                } else notice = "locationUnavailable"
            } catch (_: TimeoutCancellationException) {
                notice = "locationUnavailable"
            } catch (failure: CancellationException) {
                throw failure
            } catch (_: Exception) {
                notice = "locationUnavailable"
            } finally {
                loading = false
            }
        }
    }
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
        if (result.values.any { it }) locate() else notice = "locationPermissionRequired"
    }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                if (address) {
                    OutlinedTextField(draft, { draft = it }, modifier = Modifier.fillMaxWidth(),
                        enabled = !loading,
                        trailingIcon = { if (loading) CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp) })
                    TextButton(onClick = {
                        if (context.hasLocationPermission()) locate()
                        else permission.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
                    }, enabled = !loading) { Text(MobileProfileText.text(model.language, "profileLocateAddress")) }
                } else {
                    BasicTextField(
                        draft, { draft = it },
                        modifier = Modifier.fillMaxWidth().heightIn(min = 70.dp),
                        textStyle = MaterialTheme.typography.bodyLarge.copy(color = MaterialTheme.colorScheme.onSurface),
                        cursorBrush = SolidColor(MaterialTheme.colorScheme.primary),
                        decorationBox = { input ->
                            Box {
                                if (draft.isEmpty()) Text(MobileProfileText.text(model.language, "profileSignaturePlaceholder"),
                                    color = MaterialTheme.colorScheme.onSurfaceVariant)
                                input()
                            }
                        },
                    )
                    HorizontalDivider()
                }
                Text("${draft.codePointCount(0, draft.length)}/200", style = MaterialTheme.typography.labelSmall)
                if (notice.isNotEmpty()) Text(MobileProfileText.text(model.language, notice),
                    color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
            }
        },
        confirmButton = {
            Button(enabled = !model.busy && !loading && draft != original && draft.codePointCount(0, draft.length) <= 200,
                onClick = {
                    if (address) model.updateProfile(address = draft) else model.updateProfile(signature = draft)
                    onDismiss()
                }) { Text(Strings.text(model.language, "save")) }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text(Strings.text(model.language, "cancel")) } },
    )
}

internal fun Context.hasLocationPermission(): Boolean =
    ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
        ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED

@Suppress("DEPRECATION", "MissingPermission")
internal suspend fun currentAuthorizedLocation(context: Context): android.location.Location? {
    if (!context.hasLocationPermission()) return null
    val manager = context.getSystemService(LocationManager::class.java)
    val fine = ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
    val provider = listOf(LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER).firstOrNull {
        (it != LocationManager.GPS_PROVIDER || fine) && manager.isProviderEnabled(it)
    } ?: return null
    return suspendCancellableCoroutine { continuation ->
        val cancel = CancellationSignal()
        continuation.invokeOnCancellation { cancel.cancel() }
        LocationManagerCompat.getCurrentLocation(manager, provider, cancel, ContextCompat.getMainExecutor(context)) {
            if (continuation.isActive) continuation.resume(it)
        }
    }
}

@Suppress("DEPRECATION")
private suspend fun localizedAddress(context: Context, language: String): String? {
    if (!Geocoder.isPresent()) return null
    val location = currentAuthorizedLocation(context) ?: return null
    val geocoder = Geocoder(context, Locale.forLanguageTag(language))
    return if (Build.VERSION.SDK_INT >= 33) {
        suspendCancellableCoroutine { continuation ->
            geocoder.getFromLocation(location.latitude, location.longitude, 1, object : Geocoder.GeocodeListener {
                override fun onGeocode(addresses: MutableList<android.location.Address>) {
                    if (continuation.isActive) continuation.resume(addresses.firstOrNull()?.getAddressLine(0))
                }
                override fun onError(errorMessage: String?) {
                    if (continuation.isActive) continuation.resume(null)
                }
            })
        }
    } else {
        withContext(Dispatchers.IO) {
            geocoder.getFromLocation(location.latitude, location.longitude, 1)?.firstOrNull()?.getAddressLine(0)
        }
    }
}
