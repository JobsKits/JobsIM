package com.jobs.mediagrid;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.ImageDecoder;
import android.graphics.drawable.Animatable;
import android.graphics.drawable.BitmapDrawable;
import android.graphics.drawable.Drawable;
import android.media.MediaMetadataRetriever;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.widget.ImageView;

import java.io.IOException;
import java.io.InputStream;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

final class MediaImages {
    private static final ExecutorService WORKERS = Executors.newFixedThreadPool(2);
    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    static void load(ImageView view, Uri uri, boolean video, boolean animated, int maximumSize) {
        Object token = new Object();
        view.setTag(token);
        Context context = view.getContext().getApplicationContext();
        WORKERS.execute(() -> {
            Drawable image = decode(context, uri, video, animated, maximumSize);
            MAIN.post(() -> {
                if (view.getTag() == token && image != null) {
                    view.setImageDrawable(image);
                    if (image instanceof Animatable) ((Animatable) image).start();
                }
            });
        });
    }

    private static Drawable decode(Context context, Uri uri, boolean video, boolean animated, int maximumSize) {
        try {
            if (video) {
                MediaMetadataRetriever retriever = new MediaMetadataRetriever();
                try {
                    retriever.setDataSource(context, uri);
                    Bitmap bitmap = Build.VERSION.SDK_INT >= 27
                            ? retriever.getScaledFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC, maximumSize, maximumSize)
                            : retriever.getFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC);
                    return bitmap == null ? null : new BitmapDrawable(context.getResources(), bitmap);
                } finally {
                    retriever.release();
                }
            }
            if (animated && Build.VERSION.SDK_INT >= 28) {
                return ImageDecoder.decodeDrawable(ImageDecoder.createSource(context.getContentResolver(), uri),
                        (decoder, info, source) -> {
                            int width = info.getSize().getWidth();
                            int height = info.getSize().getHeight();
                            float ratio = Math.min(1f, maximumSize / (float) Math.max(width, height));
                            decoder.setTargetSize(Math.max(1, Math.round(width * ratio)), Math.max(1, Math.round(height * ratio)));
                        });
            }
            BitmapFactory.Options bounds = new BitmapFactory.Options();
            bounds.inJustDecodeBounds = true;
            try (InputStream input = context.getContentResolver().openInputStream(uri)) {
                BitmapFactory.decodeStream(input, null, bounds);
            }
            BitmapFactory.Options options = new BitmapFactory.Options();
            options.inSampleSize = 1;
            while ((long) Math.max(bounds.outWidth, bounds.outHeight) / options.inSampleSize > (long) maximumSize * 2) {
                options.inSampleSize *= 2;
            }
            try (InputStream input = context.getContentResolver().openInputStream(uri)) {
                Bitmap bitmap = BitmapFactory.decodeStream(input, null, options);
                return bitmap == null ? null : new BitmapDrawable(context.getResources(), bitmap);
            }
        } catch (IOException | RuntimeException unavailable) {
            return null;
        }
    }

    private MediaImages() { }
}
