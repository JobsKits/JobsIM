// Created by Jobs on 2026年11月17日，星期二.
package com.jobs.im

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.Surface
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.window.Popup
import androidx.compose.ui.window.PopupProperties
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay

@Composable
fun VoiceRecordingComposer(model: ChatModel, onInteraction: () -> Unit = {}) {
    val context = LocalContext.current
    val lifecycle = (context as ComponentActivity).lifecycle
    val owner = model.voiceRecordingOwner()
    var visible by remember { mutableStateOf(false) }
    var holding by remember { mutableStateOf(false) }
    var waveform by remember { mutableStateOf(List(24) { 0f }) }
    var boundOwner by remember { mutableStateOf<VoiceRecordingOwner?>(null) }
    var state by remember { mutableStateOf(VoiceRecordingState()) }
    var elapsed by remember { mutableStateOf(0L) }
    var notice by remember { mutableStateOf("") }
    var permissionPending by remember { mutableStateOf(false) }
    var uploadJob by remember { mutableStateOf<Job?>(null) }
    val engine = remember(context.applicationContext) { VoiceRecordingEngine(context) { state = it } }
    fun t(key: String) = VoiceRecordingText.text(model.language, key)
    fun current(): Boolean = boundOwner != null && boundOwner == model.voiceRecordingOwner() &&
        lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)
    fun close() {
        uploadJob?.cancel()
        uploadJob = null
        engine.discard()
        boundOwner = null
        permissionPending = false
        visible = false
        holding = false
    }
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        permissionPending = false
        // Returning from a permission sheet never starts capture, even if its original screen survived.
        if (visible && current()) notice = if (granted) "" else "permissionDenied"
    }
    DisposableEffect(lifecycle, engine) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_PAUSE || event == Lifecycle.Event.ON_STOP) close()
        }
        lifecycle.addObserver(observer)
        onDispose { lifecycle.removeObserver(observer); close() }
    }
    LaunchedEffect(owner) {
        if (visible && boundOwner != owner) close()
    }
    LaunchedEffect(state.phase) {
        waveform = List(24) { 0f }
        while (state.phase == VoiceRecordingPhase.RECORDING) {
            if (!current()) { close(); break }
            elapsed = engine.elapsedMillis()
            waveform = waveform.drop(1) + engine.amplitude()
            if (elapsed >= VoiceRecordingRules.MAX_MILLIS) engine.stop()
            delay(65)
        }
    }
    val enabled = owner != null && !model.busy
    val interact by rememberUpdatedState(onInteraction)
    fun openRecorder() {
        interact()
        boundOwner = model.voiceRecordingOwner()
        notice = ""
        engine.discard()
        visible = boundOwner != null
    }
    val granted = ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
    Box(
        Modifier.size(48.dp).semantics {
            role = Role.Button
            if (enabled) onClick { openRecorder(); true } else disabled()
        }.pointerInput(enabled, owner, granted) {
            if (!enabled) return@pointerInput
            detectTapGestures(
                onTap = { openRecorder() },
                onLongPress = {
                    openRecorder()
                    if (granted && current()) {
                        holding = true
                        engine.begin(checkNotNull(boundOwner))
                    }
                },
                onPress = {
                    val released = tryAwaitRelease()
                    if (holding) {
                        holding = false
                        if (released && current()) engine.stop() else close()
                    }
                },
            )
        },
        contentAlignment = Alignment.Center,
    ) {
        Icon(painterResource(android.R.drawable.ic_btn_speak_now), contentDescription = t("recordVoice"),
            tint = if (enabled) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurface.copy(alpha = 0.38f))
    }
    VoiceUploadRecoveryButton(model)
    if (!visible) return
    val phase = state.phase
    if (holding && phase == VoiceRecordingPhase.RECORDING) {
        Popup(alignment = Alignment.Center, properties = PopupProperties(focusable = false)) {
            Surface(shape = MaterialTheme.shapes.large, color = MaterialTheme.colorScheme.surfaceContainerHigh,
                shadowElevation = 6.dp) {
                Column(Modifier.padding(horizontal = 22.dp, vertical = 16.dp),
                    horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(t("recording") + " " + durationClock(elapsed), style = MaterialTheme.typography.titleMedium)
                    RecordingWaveform(waveform)
                }
            }
        }
    }
    if (holding) return
    val primary = when (phase) {
        VoiceRecordingPhase.RECORDING -> "stop"
        VoiceRecordingPhase.PREVIEW -> "send"
        VoiceRecordingPhase.SENDING -> "sending"
        VoiceRecordingPhase.READY, VoiceRecordingPhase.ERROR -> if (granted) "start" else "allow"
    }
    AlertDialog(
        onDismissRequest = { close() },
        title = { Text(t("title")) },
        text = {
            Column(Modifier.widthIn(max = 480.dp).heightIn(max = 400.dp).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(t("help"), style = MaterialTheme.typography.bodyMedium)
                Text(t("limit"), style = MaterialTheme.typography.bodySmall)
                if (phase == VoiceRecordingPhase.RECORDING || phase == VoiceRecordingPhase.PREVIEW) {
                    val duration = if (phase == VoiceRecordingPhase.RECORDING) elapsed else state.durationMillis
                    Text(t(if (phase == VoiceRecordingPhase.RECORDING) "recording" else "preview") + " " +
                        durationClock(duration), style = MaterialTheme.typography.titleMedium)
                }
                if (phase == VoiceRecordingPhase.RECORDING) RecordingWaveform(waveform)
                val failure = notice.ifBlank { state.error }
                if (failure.isNotBlank()) Text(t(failure), color = MaterialTheme.colorScheme.error)
                if (phase == VoiceRecordingPhase.PREVIEW) {
                    TextButton(onClick = { if (current()) engine.play() else close() }) {
                        Text(t(if (state.playing) "pause" else "play"))
                    }
                    TextButton(onClick = { engine.discard(); notice = "" }) { Text(t("retry")) }
                }
            }
        },
        confirmButton = {
            Button(enabled = !permissionPending && phase != VoiceRecordingPhase.SENDING &&
                (phase == VoiceRecordingPhase.RECORDING || !model.busy), onClick = {
                if (!current()) { close(); return@Button }
                notice = ""
                when (phase) {
                    VoiceRecordingPhase.RECORDING -> engine.stop()
                    VoiceRecordingPhase.PREVIEW -> {
                        val candidate = engine.prepareUpload(model.voiceRecordingOwner()) ?: return@Button
                        if (model.demo) uploadJob = model.uploadVoice(candidate, queued = {
                            engine.queued(candidate); visible = false; boundOwner = null; model.info = t("queued")
                        }, failed = { engine.uploadFailed(candidate) })
                        else uploadJob = model.saveVoiceRecording(candidate, state.durationMillis, saved = {
                            engine.queued(candidate); visible = false; boundOwner = null
                        }, failed = { engine.uploadFailed(candidate) })
                    }
                    VoiceRecordingPhase.READY, VoiceRecordingPhase.ERROR -> {
                        if (!granted) {
                            permissionPending = true
                            permission.launch(Manifest.permission.RECORD_AUDIO)
                        } else engine.begin(checkNotNull(boundOwner))
                    }
                    VoiceRecordingPhase.SENDING -> Unit
                }
            }) { Text(t(primary)) }
        },
        dismissButton = { TextButton(onClick = { close() }) { Text(t("cancel")) } },
    )
}


@Composable
private fun RecordingWaveform(samples: List<Float>) {
    val color = MaterialTheme.colorScheme.primary
    Canvas(Modifier.width(172.dp).height(35.dp)) {
        val step = size.width / samples.size
        samples.forEachIndexed { index, sample ->
            val x = step * (index + 0.5f)
            val span = size.height * (0.04f + 0.44f * kotlin.math.sqrt(sample))
            drawLine(color, Offset(x, center.y - span), Offset(x, center.y + span), strokeWidth = 2.dp.toPx(),
                cap = StrokeCap.Round)
        }
    }
}
