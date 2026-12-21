package com.jobs.im

import android.view.HapticFeedbackConstants
import android.view.SoundEffectConstants
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccountBox
import androidx.compose.material.icons.filled.Email
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.*
import androidx.compose.ui.window.Popup
import androidx.compose.ui.window.PopupPositionProvider
import androidx.compose.ui.window.PopupProperties

private object AboveTab : PopupPositionProvider {
    override fun calculatePosition(anchorBounds: IntRect, windowSize: IntSize,
        layoutDirection: LayoutDirection, popupContentSize: IntSize): IntOffset =
        IntOffset((anchorBounds.center.x - popupContentSize.width / 2)
            .coerceIn(0, (windowSize.width - popupContentSize.width).coerceAtLeast(0)),
            (anchorBounds.top - popupContentSize.height).coerceAtLeast(0))
}

@Composable
internal fun RowScope.MobileNavigationItems(model: ChatModel, tab: Int, select: (Int) -> Unit) {
    val view = LocalView.current
    val ns = model.storageNamespace
    val dismissed by key(ns) {
        remember(ns) { model.tabUnreadAfterDismissal() }.collectAsState(initial = null)
    }
    val after = dismissed?.associateBy { it.conversationId }
    val count = if (after == null) 0L else model.messageTabCounts().entries.sumOf { (id, unread) ->
        (after[id]?.remaining(unread) ?: unread).toLong()
    }
    var menu by remember(ns) { mutableStateOf(false) }
    val allRead = MobileChatText.text(model.language, "allRead")
    listOf(1 to "contacts", 0 to "chats", 2 to "settings").forEach { (index, key) ->
        val title = Strings.text(model.language, key)
        val badge = when (index) {
            1 -> model.pendingRequesterCount.toLong()
            0 -> count
            else -> 0L
        }
        Box(Modifier.weight(1f)) {
            Row {
                NavigationBarItem(
                    selected = tab == index, onClick = { select(index) },
                    modifier = if (index == 0) Modifier.clearAndSetSemantics {} else Modifier,
                    icon = {
                        BadgedBox(badge = { if (badge > 0) Badge { Text(badge.toString()) } }) {
                            Icon(when (index) {
                                0 -> Icons.Default.Email
                                1 -> Icons.Default.AccountBox
                                else -> Icons.Default.Settings
                            }, null)
                        }
                    },
                    label = { Text(title, maxLines = 2, style = MaterialTheme.typography.labelMedium) }
                )
            }
            if (index == 0) {
                Box(Modifier.matchParentSize().semantics {
                    contentDescription = if (badge > 0) "$title, $badge" else title
                    selected = tab == index
                }.combinedClickable(role = Role.Tab, onClick = { select(index) }, onLongClickLabel = allRead,
                    hapticFeedbackEnabled = false, onLongClick = {
                        if (model.userId.isNotBlank()) {
                            view.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
                            view.playSoundEffect(SoundEffectConstants.CLICK)
                            menu = true
                        }
                    }))
                if (menu) Popup(AboveTab, onDismissRequest = { menu = false },
                    properties = PopupProperties(focusable = true)) {
                    val fill = MaterialTheme.colorScheme.inverseSurface
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Surface(onClick = { model.dismissMessageTabUnread(); menu = false },
                            color = fill, contentColor = MaterialTheme.colorScheme.inverseOnSurface,
                            shape = MaterialTheme.shapes.medium) {
                            Text(allRead, Modifier.padding(horizontal = 20.dp, vertical = 12.dp))
                        }
                        Canvas(Modifier.size(16.dp, 8.dp)) {
                            drawPath(Path().apply {
                                moveTo(0f, 0f); lineTo(size.width, 0f); lineTo(size.width / 2, size.height); close()
                            }, fill)
                        }
                    }
                }
            }
        }
    }
}
