package com.jobs.im.kits.java;

import android.content.Context;
import android.content.res.TypedArray;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.text.Editable;
import android.text.InputType;
import android.text.TextWatcher;
import android.view.Gravity;
import android.view.inputmethod.EditorInfo;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.function.Function;

public abstract class JobsIMChatView extends LinearLayout implements AutoCloseable {
    public enum Label {
        DIRECT(R.string.jobsimkit_direct), GROUP(R.string.jobsimkit_group),
        CLOSE(R.string.jobsimkit_close), REFRESH(R.string.jobsimkit_refresh),
        LOADING(R.string.jobsimkit_loading), HISTORY_FAILED(R.string.jobsimkit_history_failed),
        EMPTY(R.string.jobsimkit_empty), MESSAGE(R.string.jobsimkit_message),
        SEND(R.string.jobsimkit_send), SENDING(R.string.jobsimkit_sending),
        RETRY(R.string.jobsimkit_retry), SEND_FAILED(R.string.jobsimkit_send_failed),
        MEMBER(R.string.jobsimkit_member), TOO_LONG(R.string.jobsimkit_too_long);

        private final int resource;
        Label(int resource) { this.resource = resource; }
    }

    private final ChatSession session;
    private final TextView title;
    private final TextView status;
    private final Button refresh;
    private final Button close;
    private final Button send;
    private final ScrollView history;
    private final LinearLayout rows;
    private final EditText draft;
    private final int surface;
    private final int accent;
    private Function<Label, CharSequence> labels = label -> null;
    private Runnable onClose = () -> {};

    protected JobsIMChatView(Context context, ChatTarget.Kind kind) {
        super(context);
        setOrientation(VERTICAL);
        setPadding(dp(12), dp(12), dp(12), dp(12));
        TypedArray colors = context.obtainStyledAttributes(
                new int[] { android.R.attr.colorBackground, android.R.attr.colorAccent });
        try {
            surface = colors.getColor(0, Color.WHITE);
            accent = colors.getColor(1, Color.DKGRAY);
        } finally {
            colors.recycle();
        }
        setBackgroundColor(surface);

        title = text(20);
        title.setTypeface(null, Typeface.BOLD);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) title.setAccessibilityHeading(true);
        addView(title, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT));
        LinearLayout controls = new LinearLayout(context);
        refresh = button();
        close = button();
        controls.addView(refresh, new LayoutParams(0, LayoutParams.WRAP_CONTENT, 1));
        controls.addView(close, new LayoutParams(0, LayoutParams.WRAP_CONTENT, 1));
        addView(controls);

        status = text(14);
        status.setAccessibilityLiveRegion(ACCESSIBILITY_LIVE_REGION_POLITE);
        addView(status, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT));
        history = new ScrollView(context);
        history.setFillViewport(true);
        rows = new LinearLayout(context);
        rows.setOrientation(VERTICAL);
        history.addView(rows, new ScrollView.LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT));
        addView(history, new LayoutParams(LayoutParams.MATCH_PARENT, 0, 1));

        LinearLayout composer = new LinearLayout(context);
        composer.setGravity(Gravity.BOTTOM);
        draft = new EditText(context);
        draft.setSaveEnabled(false);
        draft.setFreezesText(false);
        draft.setMinHeight(dp(48));
        draft.setMaxLines(4);
        draft.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE);
        draft.setImeOptions(EditorInfo.IME_ACTION_SEND);
        composer.addView(draft, new LayoutParams(0, LayoutParams.WRAP_CONTENT, 2));
        send = button();
        composer.addView(send, new LayoutParams(0, LayoutParams.WRAP_CONTENT, 1));
        addView(composer, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT));

        Handler main = new Handler(Looper.getMainLooper());
        session = new ChatSession(kind, work -> main.post(work), this::render);
        refresh.setOnClickListener(view -> session.refresh());
        close.setOnClickListener(view -> {
            close();
            onClose.run();
        });
        send.setOnClickListener(view -> sendDraft());
        draft.setOnEditorActionListener((view, action, event) -> action == EditorInfo.IME_ACTION_SEND && sendDraft());
        draft.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence text, int start, int count, int after) {}
            @Override public void onTextChanged(CharSequence text, int start, int before, int count) { renderStatus(); }
            @Override public void afterTextChanged(Editable text) {}
        });
        render();
    }

    /** Call on the main thread with a server-authorized target. */
    public final void bind(ChatTarget target) {
        checkMainThread();
        draft.setText("");
        history.scrollTo(0, 0);
        session.bind(target);
    }

    /** Return null to use the platform resource for a label. */
    public final void setLabels(Function<Label, CharSequence> labels) {
        checkMainThread();
        this.labels = labels == null ? label -> null : labels;
        render();
    }

    public final void setOnClose(Runnable callback) {
        checkMainThread();
        onClose = callback == null ? () -> {} : callback;
    }

    @Override public final void close() {
        checkMainThread();
        draft.setText("");
        draft.clearFocus();
        session.close();
    }

    @Override protected void onDetachedFromWindow() {
        close();
        super.onDetachedFromWindow();
    }

    private CharSequence label(Label label) {
        CharSequence value = labels.apply(label);
        return value == null ? getResources().getText(label.resource) : value;
    }

    private boolean sendDraft() {
        if (!session.send(draft.getText().toString())) return false;
        draft.setText("");
        return true;
    }

    private void renderStatus() {
        String value = draft.getText().toString();
        boolean canSend = session.canSend(value);
        send.setEnabled(canSend);
        Label state = null;
        if (session.loading()) state = Label.LOADING;
        else if (session.loadFailed()) state = Label.HISTORY_FAILED;
        else if (session.empty()) state = Label.EMPTY;
        if (value.getBytes(StandardCharsets.UTF_8).length > 16384) state = Label.TOO_LONG;
        status.setText(state == null ? "" : label(state));
        status.setVisibility(state == null ? GONE : VISIBLE);
    }

    private void render() {
        ChatTarget target = session.target();
        boolean follow = !history.canScrollVertically(1);
        rows.removeAllViews();
        setVisibility(target == null ? GONE : VISIBLE);
        if (target == null) return;

        title.setText(target.title() == null || target.title().trim().isEmpty() ?
                label(target.kind() == ChatTarget.Kind.GROUP ? Label.GROUP : Label.DIRECT) : target.title());
        refresh.setText(label(Label.REFRESH));
        refresh.setEnabled(!session.loading());
        close.setText(label(Label.CLOSE));
        send.setText(label(Label.SEND));
        draft.setHint(label(Label.MESSAGE));

        List<ChatSession.Pending> pending = session.pending();
        for (ChatTarget.Message item : session.messages()) {
            boolean mine = target.currentUserId().equals(item.senderId());
            LinearLayout bubble = bubble(mine);
            if (!mine && target.kind() == ChatTarget.Kind.GROUP) {
                TextView name = text(13);
                name.setTypeface(null, Typeface.BOLD);
                name.setText(item.senderName() == null || item.senderName().trim().isEmpty()
                        ? label(Label.MEMBER) : item.senderName());
                bubble.addView(name);
            }
            showBody(bubble, item.text());
        }
        for (ChatSession.Pending item : pending) {
            LinearLayout bubble = bubble(true);
            showBody(bubble, item.text());
            TextView progress = text(13);
            progress.setText(label(item.failed() ? Label.SEND_FAILED : Label.SENDING));
            bubble.addView(progress);
            if (item.failed()) {
                Button retry = button();
                retry.setText(label(Label.RETRY));
                retry.setOnClickListener(view -> session.retry(item.id()));
                bubble.addView(retry);
            }
        }
        renderStatus();
        if (follow) post(() -> {
            if (target == session.target()) history.scrollTo(0, rows.getHeight());
        });
    }

    private void showBody(LinearLayout bubble, String content) {
        TextView body = text(16);
        body.setTextIsSelectable(true);
        body.setText(content);
        bubble.addView(body);
    }

    private LinearLayout bubble(boolean mine) {
        LinearLayout bubble = new LinearLayout(getContext());
        bubble.setOrientation(VERTICAL);
        bubble.setPadding(dp(12), dp(8), dp(12), dp(8));
        GradientDrawable background = new GradientDrawable();
        background.setColor(mine ? blendedAccent() : surface);
        background.setCornerRadius(dp(10));
        background.setStroke(dp(1), blendedAccent());
        bubble.setBackground(background);
        LayoutParams layout = new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT);
        layout.setMargins(0, dp(4), 0, dp(4));
        layout.setMarginStart(mine ? dp(20) : 0);
        layout.setMarginEnd(mine ? 0 : dp(20));
        rows.addView(bubble, layout);
        return bubble;
    }

    private int blendedAccent() {
        return Color.rgb(
                (Color.red(surface) * 7 + Color.red(accent)) / 8,
                (Color.green(surface) * 7 + Color.green(accent)) / 8,
                (Color.blue(surface) * 7 + Color.blue(accent)) / 8);
    }

    private TextView text(int size) {
        TextView view = new TextView(getContext());
        view.setTextSize(size);
        return view;
    }

    private Button button() {
        Button button = new Button(getContext());
        button.setMinHeight(dp(48));
        button.setAllCaps(false);
        return button;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private static void checkMainThread() {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            throw new IllegalStateException("Chat views must be used on the Android main thread");
        }
    }
}
