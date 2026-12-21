// NativeChatToolsPanelTest.kt
// JobsIM
// Created by Jobs on 2026年12月12日，星期六.

package com.jobs.im

import android.app.Activity
import android.app.Application
import android.app.Instrumentation
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.SharedPreferences
import android.graphics.Rect
import android.os.SystemClock
import android.view.accessibility.AccessibilityNodeInfo
import androidx.activity.compose.setContent
import androidx.lifecycle.viewModelScope
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.util.UUID
import kotlinx.coroutines.cancel
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class NativeChatToolsPanelTest {
    @Test
    fun groupComposerMovesWithToolsAndKeepsFilePickerIndependentOfCalls() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val context = instrumentation.targetContext
        val preferences = "JobsIM.test-tools-" + UUID.randomUUID()
        val app = object : Application() {
            init {
                attachBaseContext(context)
            }

            override fun getSharedPreferences(name: String, mode: Int): SharedPreferences =
                context.getSharedPreferences(preferences, mode)
        }
        val activity = instrumentation.startActivitySync(Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) as MainActivity
        val openDocument = instrumentation.addMonitor(IntentFilter(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            addDataType("*/*")
        }, Instrumentation.ActivityResult(Activity.RESULT_CANCELED, null), true)
        var fixtureModel: ChatModel? = null
        val attachment = Strings.text("en", "attachment")
        val location = MobileChatText.text("en", "shareLocation")

        fun visit(node: AccessibilityNodeInfo?, match: (AccessibilityNodeInfo) -> Boolean): AccessibilityNodeInfo? {
            if (node == null) return null
            if (node.isVisibleToUser && match(node)) return node
            for (index in 0 until node.childCount) {
                visit(node.getChild(index), match)?.let { return it }
            }
            return null
        }

        fun find(match: (AccessibilityNodeInfo) -> Boolean) =
            visit(instrumentation.uiAutomation.rootInActiveWindow, match)

        fun awaitNode(match: (AccessibilityNodeInfo) -> Boolean): AccessibilityNodeInfo {
            repeat(100) {
                find(match)?.let { return it }
                SystemClock.sleep(40)
            }
            error("Expected tool control was not visible")
        }

        fun isPlus(node: AccessibilityNodeInfo) = node.contentDescription?.toString() == attachment
        fun top(node: AccessibilityNodeInfo): Int = Rect().also(node::getBoundsInScreen).top
        fun click(node: AccessibilityNodeInfo) {
            var target: AccessibilityNodeInfo? = node
            while (target != null) {
                if (target.performAction(AccessibilityNodeInfo.ACTION_CLICK)) return
                target = target.parent
            }
            error("Expected tool control was not actionable")
        }

        try {
            instrumentation.runOnMainSync {
                val model = ChatModel(app) { origin, _, _ ->
                    object : Api(origin) {
                        override suspend fun request(path: String, method: String, data: JSONObject?) = JSONObject()
                    }
                }
                fixtureModel = model
                model.language = "en"
                model.userId = UUID.randomUUID().toString()
                model.features["media"] = true
                model.features["video_calls"] = false
                model.selected = Conversation(
                    id = UUID.randomUUID().toString(),
                    title = "Chat tools fixture",
                    kind = "group",
                    sendAdmission = "fixture-admission",
                )
                activity.setContent { JobsIM(model) }
            }
            val closedTop = top(awaitNode(::isPlus))
            assertNull(find { it.text?.toString() == location })
            click(awaitNode(::isPlus))
            awaitNode { it.text?.toString() == location }
            val openTop = top(awaitNode { isPlus(it) && top(it) < closedTop })
            assertTrue(openTop < closedTop)
            click(awaitNode { it.text?.toString() == attachment })
            assertEquals("Group file action must launch the original file chooser", 1, openDocument.hits)
            awaitNode { isPlus(it) && top(it) == closedTop }
            assertNull(find { it.text?.toString() == location })
        } finally {
            instrumentation.removeMonitor(openDocument)
            instrumentation.runOnMainSync {
                fixtureModel?.viewModelScope?.cancel()
                activity.finish()
            }
            context.deleteSharedPreferences(preferences)
        }
    }
}
