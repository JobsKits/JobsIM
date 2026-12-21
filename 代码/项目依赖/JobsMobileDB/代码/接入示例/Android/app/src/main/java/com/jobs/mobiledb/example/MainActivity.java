package com.jobs.mobiledb.example;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.widget.Button;
import android.widget.TextView;

import com.jobs.mobiledb.Demo;

import org.json.JSONObject;

import java.io.File;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public final class MainActivity extends Activity {
    // Serialize across configuration changes, so a new page reads the last finished write.
    private static final ExecutorService WORKER = Executors.newSingleThreadExecutor();
    private TextView counts, total, status;
    private Button send, reopen, ack, reset;
    private int history, pending, sent;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setContentView(R.layout.activity_main);
        counts = findViewById(R.id.counts);
        total = findViewById(R.id.total);
        status = findViewById(R.id.status);
        send = findViewById(R.id.send);
        reopen = findViewById(R.id.reopen);
        ack = findViewById(R.id.ack);
        reset = findViewById(R.id.reset);
        send.setOnClickListener(view -> run("send", R.string.send));
        reopen.setOnClickListener(view -> run("reopen", R.string.reopen));
        ack.setOnClickListener(view -> run("ack", R.string.ack));
        reset.setOnClickListener(view -> new AlertDialog.Builder(this)
                .setMessage(R.string.confirm_reset)
                .setNegativeButton(android.R.string.cancel, null)
                .setPositiveButton(R.string.reset, (dialog, which) -> run("reset", R.string.reset))
                .show());
        run("status", R.string.status);
    }

    private void run(String action, int title) {
        send.setEnabled(false);
        ack.setEnabled(false);
        reopen.setEnabled(false);
        reset.setEnabled(false);
        status.setText(R.string.working);
        File directory = getNoBackupFilesDir();
        boolean seed = action.equals("send") && history == 0;
        WORKER.execute(() -> {
            try {
                if (seed) {
                    checked(directory, "seed");
                }
                JSONObject response = checked(directory, action);
                runOnUiThread(() -> render(response, title));
            } catch (Exception | LinkageError error) {
                runOnUiThread(() -> {
                    if (isFinishing() || isDestroyed()) return;
                    status.setText(R.string.failed);
                    reopen.setEnabled(true);
                });
            }
        });
    }

    private static JSONObject checked(File directory, String action) throws Exception {
        JSONObject response = Demo.execute(directory, "A", action, 0);
        if (!response.optBoolean("ok") || !response.optBoolean("verified")) {
            throw new IllegalStateException(response.optString("error"));
        }
        return response;
    }

    private void render(JSONObject response, int title) {
        if (isFinishing() || isDestroyed()) return;
        history = response.optInt("count");
        pending = response.optInt("pending");
        sent = response.optInt("sent");
        counts.setText(getString(R.string.counts, pending, sent));
        total.setText(getString(R.string.total, history, response.optString("engine")));
        status.setText(getString(R.string.checked, getString(title)));
        send.setEnabled(pending + sent == 0);
        ack.setEnabled(pending > 0);
        reopen.setEnabled(true);
        reset.setEnabled(history > 0);
    }
}
