// MobileChatUi.kt
// JobsIM
// Created by Jobs on 2026年11月29日，星期日.

package com.jobs.im

import android.content.SharedPreferences
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import org.json.JSONArray
import java.text.DateFormat
import java.util.Date
import java.util.Locale

@Composable
internal fun Modifier.chatWallpaper(dismiss: () -> Unit): Modifier {
    val color = MaterialTheme.colorScheme.primary.copy(alpha = 0.11f)
    val onDismiss by rememberUpdatedState(dismiss)
    return drawWithCache {
        val step = 53.dp.toPx()
        val stroke = 1.2.dp.toPx()
        val countX = (size.width / step).toInt() + 1
        val countY = (size.height / step).toInt() + 1
        onDrawBehind {
            for (row in 0 until countY) {
                for (column in 0 until countX) {
                    val x = column * step + step * if (row % 2 == 0) 0.2f else 0.7f
                    val y = row * step + step * 0.25f
                    if ((row + column) % 3 == 0) {
                        drawRoundRect(color, Offset(x, y), Size(step * 0.27f, step * 0.19f),
                            cornerRadius = CornerRadius(stroke * 2), style = Stroke(stroke))
                        drawLine(color, Offset(x + step * 0.08f, y + step * 0.19f),
                            Offset(x + step * 0.045f, y + step * 0.24f), stroke, StrokeCap.Round)
                    } else {
                        drawCircle(color, stroke, Offset(x + step * 0.12f, y + step * 0.1f))
                        drawLine(color, Offset(x, y), Offset(x + step * 0.045f, y - step * 0.045f),
                            stroke, StrokeCap.Round)
                    }
                }
            }
        }
    }.pointerInput(Unit) { detectTapGestures { onDismiss() } }
}

private val allEmoji = listOf("😀", "😃", "😄", "😁", "😆", "😅", "😂", "🤣", "🙂", "🙃",
    "😉", "😊", "😇", "🥰", "😍", "🤩", "😘", "😎", "🥳", "🤔", "😐", "🙄", "😴",
    "😋", "😛", "😜", "🤪", "😕", "😢", "😭", "😡", "😱", "🤯", "😮", "💪", "👍",
    "👎", "👏", "🙌", "🙏", "👋", "🤝", "🫶", "❤️", "💕", "💔", "✨", "⭐", "🔥",
    "🎉", "🎂", "🎁", "🌈", "☀️", "🌙", "⚡", "🌻", "🌹", "🍀", "🐶", "🐱", "🐼",
    "🐻", "🦊", "🐸", "🦋", "🍎", "🍓", "🍕", "🍔", "☕", "🍵", "🎵", "🎯", "✅")

internal class RecentEmoji(private val preferences: SharedPreferences, private val key: String) {
    var values by mutableStateOf(runCatching {
        val stored = JSONArray(preferences.getString(key, "[]"))
        List(stored.length().coerceAtMost(24)) { stored.getString(it) }.filter { it in allEmoji }.distinct()
    }.getOrDefault(emptyList()))
        private set

    fun add(emoji: String) {
        values = (listOf(emoji) + values.filterNot { it == emoji }).take(24)
        preferences.edit().putString(key, JSONArray(values).toString()).apply()
    }
}

@Composable
internal fun rememberRecentEmoji(model: ChatModel): RecentEmoji {
    val key = "recentEmoji." + Isolation.digest(model.storageNamespace)
    return remember(key) { RecentEmoji(model.preferences, key) }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun EmojiPanel(language: String, recent: List<String>, onEmoji: (String) -> Unit) {
    val hasRecent = remember { recent.isNotEmpty() }
    var selected by remember { mutableIntStateOf(if (hasRecent) 1 else 0) }
    Column(Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surfaceContainerLow)) {
        PrimaryTabRow(selectedTabIndex = selected) {
            listOf("allEmoji", "recentEmoji").forEachIndexed { index, key ->
                Tab(selected == index, onClick = { selected = index },
                    text = { Text(MobileChatText.text(language, key)) })
            }
        }
        key(selected) {
            LazyVerticalGrid(GridCells.Adaptive(46.dp), Modifier.height(145.dp),
                state = rememberLazyGridState()) {
                items(if (selected == 0) allEmoji else recent, key = { it }) { emoji ->
                    TextButton(onClick = { onEmoji(emoji) }, contentPadding = PaddingValues(0.dp)) {
                        Text(emoji, fontSize = 25.sp)
                    }
                }
            }
        }
    }
}

@Composable
internal fun MessageFooter(row: MessageRow, language: String, showReceipt: Boolean, peerRead: Boolean, modifier: Modifier) {
    val time = remember(row.createdAt, language) {
        DateFormat.getTimeInstance(DateFormat.SHORT, Locale.forLanguageTag(language)).format(Date(row.createdAt))
    }
    Row(modifier, horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(time, style = MaterialTheme.typography.labelSmall.copy(fontFeatureSettings = "tnum"),
            color = MaterialTheme.colorScheme.onSurfaceVariant)
        if (showReceipt) {
            val color = if (peerRead) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.65f)
            val description = MobileChatText.text(language, if (peerRead) "read" else "unread")
            Canvas(Modifier.size(15.dp, 13.dp).semantics { contentDescription = description }) {
                val stroke = 1.5.dp.toPx()
                drawLine(color, Offset(size.width * 0.1f, size.height * 0.52f), Offset(size.width * 0.32f, size.height * 0.77f), stroke, StrokeCap.Round)
                drawLine(color, Offset(size.width * 0.32f, size.height * 0.77f), Offset(size.width * 0.8f, size.height * 0.25f), stroke, StrokeCap.Round)
                if (peerRead) {
                    drawLine(color, Offset(size.width * 0.51f, size.height * 0.67f), Offset(size.width * 0.61f, size.height * 0.77f), stroke, StrokeCap.Round)
                    drawLine(color, Offset(size.width * 0.61f, size.height * 0.77f), Offset(size.width * 0.98f, size.height * 0.37f), stroke, StrokeCap.Round)
                }
            }
        }
    }
}

private const val recallWindowMillis = 300_000L

internal fun durationClock(milliseconds: Long): String {
    val seconds = milliseconds / 1000
    return (seconds / 60).toString().padStart(2, '0') + ":" + (seconds % 60).toString().padStart(2, '0')
}

@Composable
internal fun RecallDialog(row: MessageRow, language: String, busy: Boolean, onDismiss: () -> Unit, onRecall: () -> Unit) {
    val deadline = row.createdAt + recallWindowMillis
    var now by remember(row.id) { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(deadline) {
        while (now < deadline) {
            delay(200)
            now = System.currentTimeMillis()
        }
    }
    val remaining = (deadline - now).coerceAtLeast(0)
    val voice = row.type == "voice" || row.type == "audio"
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(MobileChatText.text(language, if (voice) "recallVoice" else "recallMessage")) },
        text = { Text(MobileChatText.text(language, "remaining") + " " +
            durationClock(if (remaining == 0L) 0L else remaining + 999L)) },
        confirmButton = {
            Button(
                enabled = remaining > 0 && !busy,
                colors = ButtonDefaults.buttonColors(containerColor = Color(0xFFB32632), contentColor = Color.White),
                onClick = { if (System.currentTimeMillis() < deadline) onRecall() },
            ) { Text(Strings.text(language, "retract")) }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text(Strings.text(language, "cancel")) } },
    )
}
