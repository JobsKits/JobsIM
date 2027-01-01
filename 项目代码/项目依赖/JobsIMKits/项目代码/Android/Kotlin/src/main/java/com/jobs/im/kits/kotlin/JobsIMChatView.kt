package com.jobs.im.kits.kotlin

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.InputType
import android.text.TextWatcher
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.ViewTreeObserver
import android.view.inputmethod.EditorInfo
import android.widget.BaseAdapter
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ListView
import android.widget.TextView
import java.util.concurrent.Executor
import kotlin.math.roundToInt

abstract class JobsIMChatView protected constructor(
    context: Context,
    kind: ChatTarget.Kind,
) : LinearLayout(context), AutoCloseable {
    enum class Label(internal val resource: Int) {
        DIRECT(R.string.jobsimkit_direct), GROUP(R.string.jobsimkit_group),
        CLOSE(R.string.jobsimkit_close), REFRESH(R.string.jobsimkit_refresh),
        LOADING(R.string.jobsimkit_loading), HISTORY_FAILED(R.string.jobsimkit_history_failed),
        EMPTY(R.string.jobsimkit_empty), MESSAGE(R.string.jobsimkit_message),
        SEND(R.string.jobsimkit_send), SENDING(R.string.jobsimkit_sending),
        RETRY(R.string.jobsimkit_retry), SEND_FAILED(R.string.jobsimkit_send_failed),
        MEMBER(R.string.jobsimkit_member), TOO_LONG(R.string.jobsimkit_too_long),
    }

    private val main = Handler(Looper.getMainLooper())
    private val session = ChatSession(kind, Executor { main.post(it) }, ::render)
    private val titleView = textView(20).apply {
        setTypeface(null, Typeface.BOLD)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) isAccessibilityHeading = true
    }
    private val status = textView(14).apply {
        accessibilityLiveRegion = ACCESSIBILITY_LIVE_REGION_POLITE
    }
    private val refresh = button()
    private val close = button()
    private val send = button()
    private val rows = MessageAdapter()
    private val history = ListView(context).apply {
        divider = null
        itemsCanFocus = true
        isSaveEnabled = false
        adapter = rows
    }
    private val draft = EditText(context).apply {
        isSaveEnabled = false
        setFreezesText(false)
        minHeight = dp(48)
        maxLines = 4
        inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE
        imeOptions = EditorInfo.IME_ACTION_SEND
    }
    private val surface: Int
    private val tintedSurface: Int
    private var labels: ((Label) -> CharSequence?)? = null
    private var onClose: (() -> Unit)? = null

    init {
        orientation = VERTICAL
        setPadding(dp(12), dp(12), dp(12), dp(12))
        val colors = context.obtainStyledAttributes(intArrayOf(android.R.attr.colorBackground, android.R.attr.colorAccent))
        try {
            surface = colors.getColor(0, Color.WHITE)
            val accent = colors.getColor(1, Color.DKGRAY)
            tintedSurface = Color.rgb(
                (Color.red(surface) * 7 + Color.red(accent)) / 8,
                (Color.green(surface) * 7 + Color.green(accent)) / 8,
                (Color.blue(surface) * 7 + Color.blue(accent)) / 8,
            )
        } finally {
            colors.recycle()
        }
        setBackgroundColor(surface)
        addView(titleView, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT))
        addView(LinearLayout(context).apply {
            addView(refresh, LayoutParams(0, LayoutParams.WRAP_CONTENT, 1f))
            addView(close, LayoutParams(0, LayoutParams.WRAP_CONTENT, 1f))
        })
        addView(status, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT))
        addView(history, LayoutParams(LayoutParams.MATCH_PARENT, 0, 1f))
        addView(LinearLayout(context).apply {
            gravity = Gravity.BOTTOM
            addView(draft, LayoutParams(0, LayoutParams.WRAP_CONTENT, 2f))
            addView(send, LayoutParams(0, LayoutParams.WRAP_CONTENT, 1f))
        }, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT))

        refresh.setOnClickListener { session.refresh() }
        close.setOnClickListener {
            close()
            onClose?.invoke()
        }
        send.setOnClickListener { sendDraft() }
        draft.setOnEditorActionListener { _, action, _ -> action == EditorInfo.IME_ACTION_SEND && sendDraft() }
        draft.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(text: CharSequence?, start: Int, count: Int, after: Int) = Unit
            override fun onTextChanged(text: CharSequence?, start: Int, before: Int, count: Int) = renderStatus()
            override fun afterTextChanged(text: Editable?) = Unit
        })
        render()
    }

    /** Call on the main thread with a server-authorized target. */
    fun bind(target: ChatTarget) {
        checkMainThread()
        draft.setText("")
        session.bind(target)
    }

    /** Return null to use the platform resource for a label. */
    fun setLabels(provider: ((Label) -> CharSequence?)?) {
        checkMainThread()
        labels = provider
        rows.labelsChanged = true
        render()
    }

    fun setOnClose(callback: (() -> Unit)?) {
        checkMainThread()
        onClose = callback
    }

    final override fun close() {
        checkMainThread()
        draft.setText("")
        draft.clearFocus()
        session.close()
    }

    override fun onDetachedFromWindow() {
        close()
        super.onDetachedFromWindow()
    }

    private fun label(label: Label): CharSequence = labels?.invoke(label) ?: resources.getText(label.resource)

    private fun sendDraft(): Boolean {
        if (!session.send(draft.text.toString())) return false
        draft.setText("")
        return true
    }

    private fun renderStatus() {
        val value = draft.text.toString()
        send.isEnabled = session.canSend(value)
        val statusLabel = when {
            value.toByteArray(Charsets.UTF_8).size > 16384 -> Label.TOO_LONG
            session.loading -> Label.LOADING
            session.loadFailed -> Label.HISTORY_FAILED
            session.empty -> Label.EMPTY
            else -> null
        }
        status.text = statusLabel?.let(::label) ?: ""
        status.visibility = if (statusLabel == null) GONE else VISIBLE
    }

    private fun render() {
        val target = session.target
        visibility = if (target == null) GONE else VISIBLE
        if (target == null) {
            rows.clear()
            return
        }

        titleView.text = target.title?.takeIf { it.isNotBlank() }
            ?: label(if (target.kind == ChatTarget.Kind.GROUP) Label.GROUP else Label.DIRECT)
        refresh.text = label(Label.REFRESH)
        refresh.isEnabled = !session.loading
        close.text = label(Label.CLOSE)
        send.text = label(Label.SEND)
        draft.hint = label(Label.MESSAGE)

        rows.update(session.messages, session.pending)
        renderStatus()
    }

    // 仅绑定可见行，历史补洞时锚定阅读中的消息。跟随底部只在原本位于末尾时发生。
    private inner class MessageAdapter : BaseAdapter() {
        private var messages = emptyList<ChatTarget.Message>()
        private var pending = emptyList<ChatSession.Pending>()
        var labelsChanged = false
        private var restore: ViewTreeObserver.OnPreDrawListener? = null

        fun clear() {
            cancelRestore()
            messages = emptyList()
            pending = emptyList()
            history.adapter = this
        }

        private fun cancelRestore() {
            val listener = restore ?: return
            history.viewTreeObserver.removeOnPreDrawListener(listener)
            restore = null
        }

        fun update(next: List<ChatTarget.Message>, outgoing: List<ChatSession.Pending>) {
            if (!labelsChanged && messages.size == next.size && messages == next && pending == outgoing) return
            val first = history.firstVisiblePosition
            val anchor = history.getChildAt(0)
            val follow = anchor == null || !history.canScrollVertically(1)
            val offset = (anchor?.top ?: 0) - history.paddingTop
            val previous = if (first in 0 until count) getItem(first) else null
            messages = next
            pending = outgoing
            labelsChanged = false
            notifyDataSetChanged()
            if (count == 0) {
                cancelRestore()
                return
            }
            // 同一帧可能收到多条回执，使用变更前的锚点，只恢复一次。
            if (restore != null) return
            if (follow) {
                history.setSelection(count - 1)
            } else {
                val listener = object : ViewTreeObserver.OnPreDrawListener {
                    override fun onPreDraw(): Boolean {
                        if (restore !== this) return true
                        cancelRestore()
                        history.setSelectionFromTop(findAnchor(previous, first), offset)
                        return false
                    }
                }
                restore = listener
                history.viewTreeObserver.addOnPreDrawListener(listener)
            }
        }

        private fun findAnchor(previous: Any?, fallback: Int): Int {
            val position = when (previous) {
                is ChatTarget.Message -> session.positionOf(previous.id)
                is ChatSession.Pending -> pending.indexOfFirst { it.id == previous.id }
                    .let { if (it < 0) -1 else messages.size + it }
                else -> -1
            }
            return if (position >= 0) position else fallback.coerceIn(0, count - 1)
        }

        override fun getCount(): Int = messages.size + pending.size
        override fun getItem(index: Int): Any = messages.getOrNull(index) ?: pending[index - messages.size]
        override fun getItemId(index: Int): Long = index.toLong()
        override fun areAllItemsEnabled(): Boolean = false
        override fun isEnabled(position: Int): Boolean = false

        override fun getView(position: Int, convertView: View?, parent: ViewGroup): View {
            val row = convertView as? MessageRow ?: MessageRow()
            row.bind(getItem(position))
            return row
        }
    }

    private inner class MessageRow : LinearLayout(this@JobsIMChatView.context) {
        private val name = textView(13).apply { setTypeface(null, Typeface.BOLD) }
        private val body = textView(16).apply { setTextIsSelectable(true) }
        private val progress = textView(13)
        private var retry: Button? = null
        private val bubble = LinearLayout(context).apply {
            orientation = VERTICAL
            setPadding(dp(12), dp(8), dp(12), dp(8))
            addView(name)
            addView(body)
            addView(progress)
        }

        init {
            addView(bubble, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT))
        }

        fun bind(item: Any) {
            val target = session.target ?: return
            val message = item as? ChatTarget.Message
            val sending = item as? ChatSession.Pending
            val mine = message == null || target.currentUserId == message.senderId
            val showName = !mine && target.kind == ChatTarget.Kind.GROUP
            name.visibility = if (showName) VISIBLE else GONE
            if (showName) name.text = message?.senderName?.takeIf { it.isNotBlank() } ?: label(Label.MEMBER)
            if (item != tag) {
                body.text = message?.text ?: sending?.text
                tag = item
            }
            progress.visibility = if (sending == null) GONE else VISIBLE
            if (sending != null) progress.text = label(if (sending.failed) Label.SEND_FAILED else Label.SENDING)
            if (sending?.failed == true) {
                val action = retry ?: button().also {
                    retry = it
                    bubble.addView(it)
                }
                action.visibility = VISIBLE
                action.text = label(Label.RETRY)
                action.setOnClickListener { session.retry(sending.id) }
            } else {
                retry?.visibility = GONE
                retry?.setOnClickListener(null)
            }
            setPaddingRelative(if (mine) dp(20) else 0, dp(4), if (mine) 0 else dp(20), dp(4))
            bubble.background = GradientDrawable().apply {
                setColor(if (mine) tintedSurface else surface)
                cornerRadius = dp(10).toFloat()
                setStroke(dp(1), tintedSurface)
            }
        }
    }

    private fun textView(size: Int): TextView = TextView(context).apply { textSize = size.toFloat() }
    private fun button(): Button = Button(context).apply {
        minHeight = dp(48)
        isAllCaps = false
    }
    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).roundToInt()

    private fun checkMainThread() {
        check(Looper.myLooper() == Looper.getMainLooper()) { "Chat views must be used on the Android main thread" }
    }
}
