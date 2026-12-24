// NativeChatParkingTest.kt
// JobsIM
// Created by Jobs on 2026年12月24日，星期四.

package com.jobs.im

import android.accessibilityservice.AccessibilityServiceInfo
import android.app.Application
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Rect
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.activity.compose.setContent
import androidx.lifecycle.viewModelScope
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.util.UUID
import kotlinx.coroutines.cancel
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class NativeChatParkingTest {
    @Test fun edgeDragCreatesOneButtonThenMenuAndSwipeRemovesOnlyTheShortcut() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val automation = instrumentation.uiAutomation
        val originalFlags = automation.serviceInfo.flags
        automation.serviceInfo = automation.serviceInfo.apply {
            flags = originalFlags or AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
        }
        val context = instrumentation.targetContext
        val prefs = "JobsIM.test-park-" + UUID.randomUUID()
        val app = object : Application() {
            init { attachBaseContext(context) }
            override fun getSharedPreferences(name: String, mode: Int): SharedPreferences =
                context.getSharedPreferences(prefs, mode)
        }
        val activity = instrumentation.startActivitySync(Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) as MainActivity
        val peer = Person(UUID.randomUUID().toString(), "My contact", "friend")
        val first = Conversation(UUID.randomUUID().toString(), "One", memberIds = listOf(peer.id))
        val second = Conversation(UUID.randomUUID().toString(), "Two", kind = "group")
        lateinit var model: ChatModel

        fun node(root: AccessibilityNodeInfo?, title: String): AccessibilityNodeInfo? {
            if (root == null) return null
            val description = root.contentDescription?.toString().orEmpty()
            if (root.isVisibleToUser && (root.text?.toString()?.lines()?.contains(title) == true || description == title ||
                    (title.startsWith("Parked chats, ") && description.startsWith(title)))) return root
            for (i in 0 until root.childCount) node(root.getChild(i), title)?.let { return it }
            return null
        }
        fun waitFor(title: String, menu: Boolean = false): Rect {
            repeat(300) {
                val root = if (menu) automation.windows.firstNotNullOfOrNull { window ->
                    window.root?.takeIf { node(it, "Parked chats") != null }
                } else automation.rootInActiveWindow
                node(root, title)?.let { match ->
                    var target = match
                    while (menu && !target.isClickable) target = target.parent ?: break
                    return Rect().apply { target.getBoundsInScreen(this) }
                }
                SystemClock.sleep(50)
            }
            error("Missing $title, parked=${model.parkedChats.map { it.title }}, active=${model.selected?.title}")
        }
        fun move(startX: Int, endX: Int, y: Int) {
            val start = SystemClock.uptimeMillis()
            val steps = if (startX == endX) 1 else 10
            for (i in 0..steps) {
                val action = when (i) {
                    0 -> MotionEvent.ACTION_DOWN
                    steps -> MotionEvent.ACTION_UP
                    else -> MotionEvent.ACTION_MOVE
                }
                val event = MotionEvent.obtain(start, SystemClock.uptimeMillis(), action,
                    startX + (endX - startX) * i.toFloat() / steps, y.toFloat(), 0)
                event.source = InputDevice.SOURCE_TOUCHSCREEN
                try { assertTrue(automation.injectInputEvent(event, true)) } finally { event.recycle() }
                SystemClock.sleep(20)
            }
        }
        fun tap(title: String) {
            val rect = waitFor(title)
            move(rect.centerX(), rect.centerX(), rect.centerY())
        }
        try {
            instrumentation.runOnMainSync {
                model = ChatModel(app) { origin, _, _ ->
                    object : Api(origin) {
                        override suspend fun request(path: String, method: String, data: JSONObject?) =
                            if (path.endsWith("messages?after=1%3A0&limit=200")) JSONObject().put("cursor", "1:0")
                            else JSONObject()
                    }
                }
                model.language = "en"
                model.userId = UUID.randomUUID().toString()
                model.conversations.addAll(listOf(first, second))
                model.contacts.add(peer)
                assertEquals(peer, model.parkedPeer(first))
                assertNull(model.parkedPeer(second))
                assertEquals(listOf(second), model.contactGroups)
                model.selfState.views[second.id] = JSONObject().put("hidden", true)
                assertTrue(model.contactGroups.isEmpty())
                assertFalse(model.listedConversations().contains(second))
                model.selfState.views.clear()
                model.selected = first
                activity.setContent { JobsIM(model) }
            }
            waitFor(Strings.text("en", "back"))
            val width = activity.window.decorView.width
            val middle = activity.window.decorView.height / 2
            move(width / 16, width / 8, middle)
            assertEquals(first.id, model.selected?.id)
            assertTrue(model.parkedChats.isEmpty())
            move(width / 16, width * 9 / 10, middle)
            val docked = waitFor("Parked chats, One")
            move(docked.centerX(), width / 5, docked.centerY())
            SystemClock.sleep(400)
            val moved = waitFor("Parked chats, One")
            assertTrue("Float should snap to the left edge: $moved", moved.centerX() < width / 4)
            assertNull(model.selected)
            tap(Strings.text("en", "contacts"))
            tap(Strings.text("en", "group"))
            tap("Two")
            waitFor(Strings.text("en", "back"))
            val edgeY = middle - (70 * context.resources.displayMetrics.density).toInt()
            SystemClock.sleep(280)
            move(width / 16, width * 9 / 10, edgeY)
            repeat(150) { if (model.busy || model.selected != null) SystemClock.sleep(30) }
            assertEquals(listOf(second.id, first.id), model.parkedChats.map { it.id })
            tap("Parked chats, 2")
            waitFor("Two", menu = true)
            SystemClock.sleep(300)
            val row = waitFor("Two", menu = true)
            move(row.right - row.width() / 6, row.left + row.width() / 6, row.centerY())
            repeat(150) { if (model.parkedChats.size == 2) SystemClock.sleep(30) }
            assertEquals("row=$row", listOf(first.id), model.parkedChats.map { it.id })
            assertEquals(2, model.conversations.size)
            val remaining = waitFor("One", menu = true)
            move(remaining.centerX(), remaining.centerX(), remaining.centerY())
            waitFor(Strings.text("en", "back"))
            assertEquals(first.id, model.selected?.id)
            assertTrue(model.parkedChats.isEmpty())
            move(width / 16, width / 2, middle)
            waitFor("Two")
            assertTrue(model.parkedChats.isEmpty())
            assertNull(model.selected)
            tap("Two")
            waitFor(Strings.text("en", "back"))
            move(width / 16, width * 9 / 10, middle)
            repeat(150) { if (model.busy || model.selected != null) SystemClock.sleep(30) }
            assertEquals(listOf(second.id), model.parkedChats.map { it.id })
            tap("Parked chats, Two")
            waitFor(Strings.text("en", "back"))
            assertEquals(second.id, model.selected?.id)
            assertTrue(model.parkedChats.isEmpty())
        } finally {
            automation.serviceInfo = automation.serviceInfo.apply { flags = originalFlags }
            instrumentation.runOnMainSync {
                model.viewModelScope.cancel()
                activity.finish()
            }
            context.deleteSharedPreferences(prefs)
        }
    }
}
