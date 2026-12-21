// NativeContactStarsTest.kt
// JobsIM
// Created by Jobs on 2026年12月12日，星期六.

package com.jobs.im

import android.app.Application
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Rect
import android.view.accessibility.AccessibilityNodeInfo
import androidx.activity.compose.setContent
import androidx.compose.material3.MaterialTheme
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
class NativeContactStarsTest {
    @Test
    fun longPressStarsInPlaceAndFoldPreservesAccountIsolation() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val context = instrumentation.targetContext
        val preferences = "JobsIM.test-stars-" + UUID.randomUUID()
        val app = object : Application() {
            init {
                attachBaseContext(context)
            }

            override fun getSharedPreferences(name: String, mode: Int): SharedPreferences =
                context.getSharedPreferences(preferences, mode)
        }
        val first = Person(UUID.randomUUID().toString(), "Aaron Target", "aaron")
        val second = Person(UUID.randomUUID().toString(), "Alice Current", "alice")
        val other = Person(UUID.randomUUID().toString(), "Carl Current", "carl")
        val ordinary = Person(UUID.randomUUID().toString(), "Bob Other", "bob")
        val priorProfile = UUID.randomUUID().toString()
        val activity = instrumentation.startActivitySync(Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        lateinit var model: ChatModel
        fun nodes(label: String): List<AccessibilityNodeInfo> {
            val results = mutableListOf<AccessibilityNodeInfo>()
            fun find(node: AccessibilityNodeInfo?) {
                if (node == null) return
                val fields = listOf(node.text, node.contentDescription).flatMap {
                    it?.toString()?.lineSequence()?.toList().orEmpty()
                }
                if (node.isVisibleToUser && label in fields) {
                    results += node
                }
                for (index in 0 until node.childCount) find(node.getChild(index))
            }
            find(instrumentation.uiAutomation.rootInActiveWindow)
            return results
        }
        fun waitFor(label: String): AccessibilityNodeInfo {
            repeat(100) {
                nodes(label).firstOrNull()?.let { return it }
                Thread.sleep(40)
            }
            val visible = mutableListOf<String>()
            fun describe(node: AccessibilityNodeInfo?) {
                if (node == null) return
                node.text?.let { visible.add(it.toString()) }
                node.contentDescription?.let { visible.add(it.toString()) }
                for (index in 0 until node.childCount) describe(node.getChild(index))
            }
            describe(instrumentation.uiAutomation.rootInActiveWindow)
            error("Contact UI element missing: $label. Visible: $visible")
        }
        fun activate(label: String, action: Int = AccessibilityNodeInfo.ACTION_CLICK) {
            var node: AccessibilityNodeInfo? = waitFor(label)
            while (node != null) {
                if (node.performAction(action)) return
                node = node.parent
            }
            error("Contact UI action unavailable: $label")
        }
        fun top(node: AccessibilityNodeInfo) = Rect().also(node::getBoundsInScreen).top
        fun expectAbove(upper: String, lower: String) {
            repeat(100) {
                val firstNode = nodes(upper).firstOrNull()
                val secondNode = nodes(lower).firstOrNull()
                if (firstNode != null && secondNode != null && top(firstNode) < top(secondNode)) return
                Thread.sleep(40)
            }
            assertTrue("Expected $upper above $lower", top(waitFor(upper)) < top(waitFor(lower)))
        }
        fun contactRows(label: String) = nodes(label).mapNotNull { element ->
            generateSequence(element) { it.parent }.firstOrNull { it.isLongClickable }
        }.distinct()
        fun waitForFolded(label: String) {
            repeat(50) {
                if (nodes(label).isEmpty()) return
                Thread.sleep(40)
            }
            assertNull(nodes(label).firstOrNull())
        }
        try {
            instrumentation.runOnMainSync {
                model = ChatModel(app) { origin, _, _ ->
                    object : Api(origin) {
                        override suspend fun request(path: String, method: String, data: JSONObject?) =
                            JSONObject()
                    }
                }
                model.language = "en"
                model.profile = priorProfile
                model.userId = second.id
                model.me = second
                model.contacts.addAll(listOf(first, ordinary))
                (activity as MainActivity).setContent {
                    MaterialTheme {
                        ContactsPanel(model, false, {}, false, {}, {})
                    }
                }
            }
            activate(first.name, AccessibilityNodeInfo.ACTION_LONG_CLICK)
            activate("Star contact")
            expectAbove(first.name, second.name)
            assertEquals(1, contactRows(first.name).size)
            activate("Starred friends")
            waitForFolded(first.name)
            activate("Starred friends")
            expectAbove(first.name, second.name)
            instrumentation.runOnMainSync {
                model.profile = UUID.randomUUID().toString()
                model.userId = other.id
                model.me = other
            }
            expectAbove(other.name, first.name)
            instrumentation.runOnMainSync {
                model.profile = priorProfile
                model.userId = second.id
                model.me = second
            }
            expectAbove(first.name, second.name)
            activate(first.name, AccessibilityNodeInfo.ACTION_LONG_CLICK)
            activate("Remove star")
            expectAbove(second.name, first.name)
            assertEquals(1, contactRows(first.name).size)
        } finally {
            instrumentation.runOnMainSync {
                model.viewModelScope.cancel()
                activity.finish()
            }
            context.deleteSharedPreferences(preferences)
        }
    }
}
