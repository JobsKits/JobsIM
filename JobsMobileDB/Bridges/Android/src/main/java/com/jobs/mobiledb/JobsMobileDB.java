package com.jobs.mobiledb;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.CancellationException;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CompletionException;
import java.util.concurrent.Executor;
import java.util.concurrent.Executors;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.Semaphore;
import java.util.concurrent.ThreadFactory;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;

/** One native lease per instance. Keep it in the owner of the database, not a View. */
public final class JobsMobileDB implements AutoCloseable {
    static {
        System.loadLibrary("jmdb_jni");
    }

    private static native byte[] nativeCall(byte[] utf8);

    private static final ThreadFactory FACTORY = task -> {
        Thread worker = new Thread(task, "JobsMobileDB");
        worker.setDaemon(true);
        return worker;
    };
    private static final Executor IO = new ThreadPoolExecutor(4, 4, 30, TimeUnit.SECONDS,
            new ArrayBlockingQueue<>(64), FACTORY);
    // Closing and interrupting must not wait behind the operations they cancel.
    private static final Executor CANCEL = new ThreadPoolExecutor(1, 1, 30, TimeUnit.SECONDS,
            new ArrayBlockingQueue<>(64), FACTORY);
    private static final Executor RELEASE = Executors.newSingleThreadExecutor(FACTORY);
    private static final Semaphore BYTES = new Semaphore(8 * 1024 * 1024);
    private final CompletableFuture<JSONObject> opening;
    private volatile boolean closed;
    private CompletableFuture<JSONObject> closing;

    public JobsMobileDB(File file, JSONObject config) throws JSONException {
        if (!file.isAbsolute()) {
            throw new IllegalArgumentException("Expected an absolute app-private file");
        }
        JSONObject request = new JSONObject(config.toString())
                .put("op", "open").put("path", file.getAbsolutePath());
        opening = dispatch(request, IO, false);
    }

    private CompletableFuture<JSONObject> dispatch(JSONObject request, Executor executor, boolean check) {
        byte[] input = request.toString().getBytes(StandardCharsets.UTF_8);
        if (input.length > 1024 * 1024) {
            throw new IllegalArgumentException("Request exceeds 1 MiB");
        }
        int reserved = executor == RELEASE ? 0 : input.length;
        if (!BYTES.tryAcquire(reserved)) {
            throw new RejectedExecutionException("Bridge queue full");
        }
        try {
            return CompletableFuture.supplyAsync(() -> invoke(input, check), executor)
                    .whenComplete((value, failure) -> BYTES.release(reserved));
        } catch (RuntimeException error) {
            BYTES.release(reserved);
            throw error;
        }
    }

    private JSONObject invoke(byte[] input, boolean check) {
        if (check && closed) {
            throw new CancellationException();
        }
        byte[] output = nativeCall(input);
        if (output == null) {
            // The transaction may have committed before the copy failed.
            throw new IllegalStateException("No result. Resolve by operation ID.");
        }
        try {
            return new JSONObject(new String(output, StandardCharsets.UTF_8));
        } catch (JSONException e) {
            throw new CompletionException(e);
        }
    }

    private JSONObject deliver(JSONObject value) {
        if (closed) {
            throw new CancellationException();
        }
        try {
            return new JSONObject(value.toString());
        } catch (JSONException e) {
            throw new CompletionException(e);
        }
    }

    public CompletableFuture<JSONObject> ready() {
        return opening.thenApply(this::deliver);
    }

    /** Only the original open operation controls this lease. Each request is copied before scheduling. */
    public CompletableFuture<JSONObject> call(JSONObject command) throws JSONException {
        if (!opening.isDone()) {
            throw new IllegalStateException("Wait for ready() before submitting work");
        }
        JSONObject request = new JSONObject(command.toString());
        String op = request.getString("op");
        if (op.equals("open") || op.equals("close")) {
            throw new IllegalArgumentException("Use the constructor or closeAsync()");
        }
        if (closed) {
            throw new CancellationException();
        }
        return opening.thenCompose(info -> {
            if (!info.optBoolean("ok")) {
                return CompletableFuture.completedFuture(info);
            }
            try {
                request.put("handle", info.getString("handle"));
                return dispatch(request, op.equals("cancel") ? CANCEL : IO, true);
            } catch (JSONException e) {
                throw new CompletionException(e);
            }
        }).thenApply(this::deliver);
    }

    public CompletableFuture<JSONObject> cancel(String request) throws JSONException {
        return call(new JSONObject().put("op", "cancel").put("request", request));
    }

    public synchronized CompletableFuture<JSONObject> closeAsync() {
        if (closing == null) {
            closed = true;
            closing = opening.thenCompose(info -> {
                if (!info.optBoolean("ok")) {
                    return CompletableFuture.completedFuture(info);
                }
                try {
                    return dispatch(new JSONObject().put("op", "close")
                            .put("handle", info.getString("handle")), RELEASE, false);
                } catch (JSONException e) {
                    throw new CompletionException(e);
                }
            });
        }
        // Exposing closing itself would allow caller cancellation to leak a lease during open.
        return closing.thenApply(value -> value);
    }

    @Override
    public void close() {
        closeAsync();
    }
}
