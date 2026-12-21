package com.jobs.im.example;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import com.jobs.im.kits.java.ChatTarget;
import com.jobs.im.kits.java.JobsIMChatRoomView;
import com.jobs.im.kits.java.JobsIMDirectChatView;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.concurrent.CompletableFuture;

public final class JavaChat extends Activity {
    private final History direct = new History("direct");
    private final History group = new History("group");

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        menu();
    }

    private void menu() {
        LinearLayout host = new LinearLayout(this);
        host.setOrientation(LinearLayout.VERTICAL);
        add(host, "Java · 单聊", v -> {
            var panel = new JobsIMDirectChatView(this);
            setContentView(inset(panel));
            panel.setOnClose(this::menu);
            panel.bind(new ChatTarget(ChatTarget.Kind.DIRECT, "direct", "me", "顾问", direct));
        });
        add(host, "Java · 聊天室", v -> {
            var panel = new JobsIMChatRoomView(this);
            setContentView(inset(panel));
            panel.setOnClose(this::menu);
            panel.bind(new ChatTarget(ChatTarget.Kind.GROUP, "group", "me", "项目组", group));
        });
        add(host, "Kotlin", v -> startActivity(new Intent(this, KotlinChat.class)));
        setContentView(inset(host));
    }

    static View inset(View view) {
        view.setFitsSystemWindows(true);
        return view;
    }

    static void add(LinearLayout host, String label, View.OnClickListener click) {
        Button button = new Button(host.getContext());
        button.setText(label);
        button.setOnClickListener(click);
        host.addView(button);
    }

    private static final class History implements ChatTarget.Transport {
        private final LinkedHashMap<String, ChatTarget.Message> rows = new LinkedHashMap<>();
        History(String id) {
            rows.put("welcome", new ChatTarget.Message("0", id, "peer", "小林", null, "你好，来自 Java"));
        }

        @Override public CompletableFuture<List<ChatTarget.Message>> listMessages(String id) {
            return CompletableFuture.completedFuture(new ArrayList<>(rows.values()));
        }

        @Override public CompletableFuture<ChatTarget.Message> sendText(String id, String text, String key) {
            return CompletableFuture.completedFuture(rows.computeIfAbsent(key,
                k -> new ChatTarget.Message("sent-" + k, id, "me", "我", k, text)));
        }
    }
}
