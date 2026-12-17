package com.jobs.mobiledb;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.nio.charset.StandardCharsets;

/** Blocking offline-message example. Run on a worker, never on the UI thread. */
public final class Demo {
    static {
        System.loadLibrary("jmdb_jni");
    }

    private Demo() {}

    private static native byte[] run(byte[] input);

    public static JSONObject execute(File directory, String account, String action, int page)
            throws JSONException {
        if (!directory.isAbsolute() || !directory.isDirectory()) {
            throw new IllegalArgumentException("Expected an existing app-private directory");
        }
        JSONObject request = new JSONObject()
                .put("dir", directory.getAbsolutePath())
                .put("account", account)
                .put("action", action)
                .put("page", page);
        byte[] data = run(request.toString().getBytes(StandardCharsets.UTF_8));
        if (data == null) {
            throw new IllegalStateException("Missing response. Reopen to verify the operation.");
        }
        return new JSONObject(new String(data, StandardCharsets.UTF_8));
    }
}
