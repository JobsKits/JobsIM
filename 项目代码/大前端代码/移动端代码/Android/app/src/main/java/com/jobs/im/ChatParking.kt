// ChatParking.kt
// JobsIM
// Created by Jobs on 2026年12月24日，星期四.

package com.jobs.im

import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.HapticFeedbackConstants
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.systemGestureExclusion
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Email
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.IntOffset
import kotlin.math.abs
import kotlin.math.roundToInt

@Stable
internal class ChatDock {
    var left by mutableStateOf(false)
    var heightFraction by mutableFloatStateOf(.5f)
}

@Composable
internal fun chatParkingGesture(model: ChatModel, dock: ChatDock, enabled: Boolean): Modifier {
    val id = model.selected?.id ?: return Modifier
    if (!enabled || !model.foreground || !model.canParkConversation(id)) return Modifier
    val owner = model.storageNamespace
    val view = LocalView.current
    val label = MobileChatText.text(model.language, "parkChat")
    var dragging by remember(owner, id) { mutableStateOf(false) }
    var position by remember(owner, id) { mutableFloatStateOf(0f) }
    val motion by animateFloatAsState(position, if (dragging) snap() else tween(180), label = "park") {
        if (it == 1f && owner == model.storageNamespace && model.selected?.id == id) {
            model.parkConversation(id)
        }
    }
    val park = {
        view.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
        dragging = false
        position = 1f
    }
    val exclusionHeight = with(LocalDensity.current) { 180.dp.toPx() }
    val edge = with(LocalDensity.current) { 40.dp.toPx() }
    // Reserve only the middle part of the left edge. System back still owns the rest.
    return Modifier
        .semantics {
            customActions = listOf(CustomAccessibilityAction(label) { park(); true })
        }
        .systemGestureExclusion { layout ->
            val middle = layout.size.height / 2f
            Rect(0f, middle - exclusionHeight / 2, edge, middle + exclusionHeight / 2)
        }
        .pointerInput(owner, id, edge) {
            awaitEachGesture {
                val down = awaitFirstDown(requireUnconsumed = false)
                if (down.position.x > edge || position == 1f) return@awaitEachGesture
                try {
                    while (true) {
                        val change = awaitPointerEvent().changes.singleOrNull() ?: break
                        if (change.id != down.id || change.isConsumed) break
                        val delta = change.position - down.position
                        if (!change.pressed) {
                            if (dragging && position >= 0.25f && model.selected?.id == id) {
                                model.closeConversation()
                            }
                            break
                        }
                        if (!dragging) {
                            if (delta.getDistance() < viewConfiguration.touchSlop) continue
                            if (delta.x <= abs(delta.y)) break
                            dragging = true
                        }
                        change.consume()
                        position = (change.position.x / size.width).coerceIn(0f, 1f)
                        if (position >= ChatParkingRules.threshold) {
                            park()
                            break
                        }
                    }
                } finally {
                    if (dragging) {
                        dragging = false
                        position = 0f
                    }
                }
            }
        }
        .graphicsLayer {
            val progress = motion
            val shrink = ((progress - 0.42f) / 0.58f).coerceIn(0f, 1f)
            val targetX = (size.width / 2f - 40.dp.toPx()) * if (dock.left) -1f else 1f
            translationX = size.width * progress * (1f - shrink) + targetX * shrink
            translationY = (size.height - 184.dp.toPx()).coerceAtLeast(0f) * (dock.heightFraction - .5f) * shrink
            scaleX = 1f - shrink * (1f - 56.dp.toPx() / size.width)
            scaleY = 1f - shrink * (1f - 56.dp.toPx() / size.height)
            alpha = 1f - shrink * shrink
        }
}

@Composable
internal fun ParkedChatButton(model: ChatModel, dock: ChatDock, onOpen: (Conversation) -> Unit) {
    val chats = model.parkedChats
    if (chats.isEmpty() || model.addingAccount || !model.foreground) return
    val owner = model.storageNamespace
    val view = LocalView.current
    val label = MobileChatText.text(model.language, "parkedChats")
    val remove = MobileChatText.text(model.language, "removeParked")
    var expanded by remember(owner) { mutableStateOf(false) }
    ShakeToClear(owner) {
        if (owner == model.storageNamespace && model.foreground) {
            model.clearParkedChats()
            view.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
        }
    }
    BoxWithConstraints(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)
        .padding(horizontal = 12.dp, vertical = 64.dp)) {
        val bounds = with(LocalDensity.current) {
            Offset((maxWidth - 56.dp).toPx().coerceAtLeast(0f), (maxHeight - 56.dp).toPx().coerceAtLeast(0f))
        }
        val anchor = Offset(if (dock.left) 0f else bounds.x, dock.heightFraction * bounds.y)
        var drag by remember(owner, bounds) { mutableStateOf<Offset?>(null) }
        val x by animateFloatAsState(drag?.x ?: anchor.x, if (drag == null) tween(180) else snap(), label = "dock")
        Box(Modifier.absoluteOffset { IntOffset(x.roundToInt(), (drag?.y ?: anchor.y).roundToInt()) }
            .pointerInput(owner, bounds) {
                detectDragGestures(
                    onDragStart = { expanded = false; drag = Offset(x, dock.heightFraction * bounds.y) },
                    onDragCancel = { drag = null },
                    onDragEnd = {
                        drag?.let { position ->
                            dock.left = position.x < bounds.x / 2f
                            if (bounds.y > 0) dock.heightFraction = position.y / bounds.y
                        }
                        drag = null
                    },
                ) { change, delta ->
                    // Consume only after touch slop so releasing a drag cannot open a chat.
                    change.consume()
                    val next = (drag ?: Offset.Zero) + delta
                    drag = Offset(next.x.coerceIn(0f, bounds.x), next.y.coerceIn(0f, bounds.y))
                }
            }) {
            val title = chats.singleOrNull()?.title ?: chats.size.toString()
            Surface(
                shape = CircleShape,
                color = MaterialTheme.colorScheme.primary,
                shadowElevation = 6.dp,
            ) {
                Box(
                    Modifier.size(56.dp).combinedClickable(
                        role = Role.Button,
                        enabled = !model.busy,
                        onClick = {
                            if (chats.size == 1) onOpen(chats.first()) else expanded = true
                        },
                        onLongClickLabel = label,
                        onLongClick = { expanded = true },
                    ).semantics { contentDescription = "$label, $title" },
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(Icons.Default.Email, null)
                }
            }
            if (chats.size > 1) {
                Box(Modifier.align(Alignment.TopEnd).offset(x = 4.dp, y = (-4).dp)
                    .size(if (chats.size < 10) 22.dp else 28.dp)
                    .background(Color(0xFFD7192C), CircleShape)
                    .clearAndSetSemantics {}, contentAlignment = Alignment.Center) {
                    Text(if (chats.size > 99) "99+" else chats.size.toString(),
                        color = Color.White, style = MaterialTheme.typography.labelSmall, maxLines = 1)
                }
            }
            DropdownMenu(
                expanded = expanded,
                onDismissRequest = { expanded = false },
                modifier = Modifier.width(268.dp).heightIn(max = 340.dp),
                shape = MaterialTheme.shapes.large,
            ) {
                Text(
                    label,
                    style = MaterialTheme.typography.labelLarge,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp),
                )
                chats.forEach { chat ->
                    key(chat.id) {
                        val removeChat = { model.removeParkedChat(chat.id) }
                        var offset by remember { mutableFloatStateOf(0f) }
                        Box(
                            Modifier.pointerInput(chat.id) {
                                detectHorizontalDragGestures(
                                    onDragEnd = {
                                        if (offset <= -size.width * 0.35f) removeChat()
                                        offset = 0f
                                    },
                                    onDragCancel = { offset = 0f },
                                ) { change, delta ->
                                    change.consume()
                                    offset = (offset + delta).coerceIn(-size.width.toFloat(), 0f)
                                }
                            }
                        ) {
                            if (offset < 0f) {
                                Box(
                                    Modifier.matchParentSize().background(MaterialTheme.colorScheme.errorContainer)
                                        .padding(end = 16.dp),
                                    contentAlignment = Alignment.CenterEnd,
                                ) {
                                    Icon(Icons.Default.Close, null, tint = MaterialTheme.colorScheme.onErrorContainer)
                                }
                            }
                            DropdownMenuItem(
                                text = { Text(chat.title, maxLines = 1, overflow = TextOverflow.Ellipsis) },
                                leadingIcon = {
                                    val peer = model.parkedPeer(chat)
                                    if (peer != null) ProfileAvatar(peer, model, presence = model.contactPresence[peer.id])
                                    else Avatar(chat.title)
                                },
                                enabled = !model.busy,
                                onClick = {
                                    expanded = false
                                    onOpen(chat)
                                },
                                modifier = Modifier.offset { IntOffset(offset.roundToInt(), 0) }
                                    .background(MaterialTheme.colorScheme.surfaceContainer)
                                    .semantics {
                                        customActions = listOf(CustomAccessibilityAction(remove) { removeChat(); true })
                                    },
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ShakeToClear(owner: String, onShake: () -> Unit) {
    val context = LocalContext.current
    val clear by rememberUpdatedState(onShake)
    DisposableEffect(context, owner) {
        val manager = context.getSystemService(SensorManager::class.java)
        val sensor = manager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        val detector = ChatShakeDetector()
        val listener = object : SensorEventListener {
            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

            override fun onSensorChanged(event: SensorEvent) {
                val unit = SensorManager.GRAVITY_EARTH
                val values = event.values
                if (detector.sample(event.timestamp / 1_000_000, values[0] / unit, values[1] / unit, values[2] / unit)) {
                    clear()
                }
            }
        }
        if (sensor != null) manager.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_GAME)
        onDispose { manager?.unregisterListener(listener) }
    }
}
