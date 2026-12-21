package com.jobskits.remote;

import android.os.SystemClock;

/**
 * A single confirmed peer and shared surface. Close it when either changes.
 * Only invoke grant in response to a sharer's explicit consent.
 */
public final class Session implements AutoCloseable {
    public static final int IDLE = 0, VIEWING = 1, REQUESTED = 2, CONTROL = 3;
    static {
        System.loadLibrary("jobsremote_jni");
    }

    private int handle;

    public Session() {
        handle = create();
        if (handle == 0) throw new IllegalStateException("JobsRemoteKits capacity reached");
    }

    private int current() {
        if (handle == 0) throw new IllegalStateException("Session closed");
        return handle;
    }

    public synchronized boolean start() { return startView(current()); }
    public synchronized boolean request() { return requestInput(current()); }
    public synchronized boolean deny() { return denyInput(current()); }
    public synchronized boolean revoke() { return revokeInput(current()); }
    public synchronized boolean stop() { return stopView(current()); }

    public synchronized int state() {
        return readState(current(), SystemClock.elapsedRealtime());
    }

    /** Returns an unsigned grant revision or zero when denied. */
    public synchronized long grant(long ttlMillis) {
        return grantInput(current(), SystemClock.elapsedRealtime(), ttlMillis);
    }

    public synchronized boolean accept(long revision, long sequence) {
        int id = current();
        if (revision <= 0 || revision > 0xffffffffL || sequence <= 0 || sequence > 0xffffffffL) {
            return false;
        }
        return acceptInput(id, revision, sequence, SystemClock.elapsedRealtime());
    }

    /** Returns -1 for invalid dimensions or an offset outside the visible surface. */
    public static native int pixel(double offset, double extent, int pixels);

    @Override public synchronized void close() {
        if (handle == 0) return;
        stopView(handle);
        release(handle);
        handle = 0;
    }

    private static native int create();
    private static native void release(int id);
    private static native int readState(int id, long now);
    private static native boolean startView(int id);
    private static native boolean requestInput(int id);
    private static native boolean denyInput(int id);
    private static native boolean revokeInput(int id);
    private static native boolean stopView(int id);
    private static native long grantInput(int id, long now, long ttl);
    private static native boolean acceptInput(int id, long revision, long sequence, long now);
}
