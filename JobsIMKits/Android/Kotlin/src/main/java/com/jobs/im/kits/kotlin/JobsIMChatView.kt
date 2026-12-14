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
import android.view.inputmethod.EditorInfo
import android.widget.Button
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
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
    private val rows = LinearLayout(context).apply { orientation = VERTICAL }
    private val history = ScrollView(context).apply {
        isFillViewport = true
        addView(rows, FrameLayout.LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT))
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
        history.scrollTo(0, 0)
        session.bind(target)
    }

    /** Return null to use the platform resource for a label. */
    fun setLabels(provider: ((Label) -> CharSequence?)?) {
        checkMainThread()
        labels = provider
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
        val follow = !history.canScrollVertically(1)
        rows.removeAllViews()
        visibility = if (target == null) GONE else VISIBLE
        if (target == null) return

        titleView.text = target.title?.takeIf { it.isNotBlank() }
            ?: label(if (target.kind == ChatTarget.Kind.GROUP) Label.GROUP else Label.DIRECT)
        refresh.text = label(Label.REFRESH)
        refresh.isEnabled = !session.loading
        close.text = label(Label.CLOSE)
        send.text = label(Label.SEND)
        draft.hint = label(Label.MESSAGE)

        val pending = session.pending
        for (item in session.messages) {
            val mine = target.currentUserId == item.senderId
            val bubble = bubble(mine)
            if (!mine && target.kind == ChatTarget.Kind.GROUP) {
                bubble.addView(textView(13).apply {
                    setTypeface(null, Typeface.BOLD)
                    text = item.senderName?.takeIf { it.isNotBlank() } ?: label(Label.MEMBER)
                })
            }
            showBody(bubble, item.text)
        }
        for (item in pending) {
            val bubble = bubble(mine = true)
            showBody(bubble, item.text)
            bubble.addView(textView(13).apply { text = label(if (item.failed) Label.SEND_FAILED else Label.SENDING) })
            if (item.failed) {
                bubble.addView(button().apply {
                    text = label(Label.RETRY)
                    setOnClickListener { session.retry(item.id) }
                })
            }
        }
        renderStatus()
        if (follow) post {
            if (target === session.target) history.scrollTo(0, rows.height)
        }
    }

    private fun showBody(bubble: LinearLayout, content: String) {
        bubble.addView(textView(16).apply {
            setTextIsSelectable(true)
            text = content
        })
    }

    private fun bubble(mine: Boolean): LinearLayout {
        val bubble = LinearLayout(context).apply {
            orientation = VERTICAL
            setPadding(dp(12), dp(8), dp(12), dp(8))
            background = GradientDrawable().apply {
                setColor(if (mine) tintedSurface else surface)
                cornerRadius = dp(10).toFloat()
                setStroke(dp(1), tintedSurface)
            }
        }
        rows.addView(bubble, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT).apply {
            setMargins(0, dp(4), 0, dp(4))
            marginStart = if (mine) dp(20) else 0
            marginEnd = if (mine) 0 else dp(20)
        })
        return bubble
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
