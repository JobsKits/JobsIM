package com.jobs.mediagrid;

import android.net.Uri;

import java.util.Objects;

public final class JobsMediaItem {
    public final String id;
    public final String label;
    public final Uri thumbnail;
    public final Uri source;
    public final boolean video;

    public JobsMediaItem(String id, String label, Uri thumbnail, Uri source, boolean video) {
        this.id = Objects.requireNonNull(id);
        this.label = Objects.requireNonNull(label);
        this.thumbnail = thumbnail;
        this.source = source;
        this.video = video;
    }

    public static JobsMediaItem local(Uri source, String label, boolean video) {
        return new JobsMediaItem(source.toString(), label, null, source, video);
    }

    @Override
    public boolean equals(Object other) {
        if (!(other instanceof JobsMediaItem)) return false;
        JobsMediaItem item = (JobsMediaItem) other;
        return id.equals(item.id) && label.equals(item.label) && video == item.video
                && Objects.equals(thumbnail, item.thumbnail) && Objects.equals(source, item.source);
    }

    @Override
    public int hashCode() {
        return Objects.hash(id, label, thumbnail, source, video);
    }
}
