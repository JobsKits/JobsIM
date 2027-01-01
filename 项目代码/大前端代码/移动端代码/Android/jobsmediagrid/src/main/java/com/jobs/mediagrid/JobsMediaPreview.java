package com.jobs.mediagrid;

import android.app.Dialog;
import android.content.Context;
import android.graphics.Color;
import android.graphics.drawable.Animatable;
import android.graphics.drawable.ColorDrawable;
import android.net.Uri;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.ScaleGestureDetector;
import android.view.Window;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.VideoView;

import java.util.ArrayList;
import java.util.List;

final class JobsMediaPreview {
    private final Dialog dialog;
    private final FrameLayout panel;
    private final FrameLayout content;
    private final TextView volume;
    private final LinearLayout dots;
    private final List<JobsMediaItem> items;
    private final JobsMediaGrid.PreviewResolver resolver;
    private int current;
    private int ticket;
    private boolean muted = true;
    private android.media.MediaPlayer player;
    private VideoView videoView;
    private ImageView image;
    private Runnable cancel;
    private float startX;
    private float startY;
    private float zoom = 1;
    private boolean scaling;
    private boolean multiplePointers;
    private float lastX;
    private float lastY;
    private final ScaleGestureDetector detector;

    JobsMediaPreview(Context context, ArrayList<JobsMediaItem> items, JobsMediaGrid.PreviewResolver resolver) {
        this.items = items;
        this.resolver = resolver;
        dialog = new Dialog(context, android.R.style.Theme_Material_NoActionBar);
        dialog.requestWindowFeature(Window.FEATURE_NO_TITLE);
        detector = new ScaleGestureDetector(context, new ScaleGestureDetector.SimpleOnScaleGestureListener() {
            @Override public boolean onScale(ScaleGestureDetector detector) {
                if (image == null) return false;
                zoom = Math.max(1, Math.min(4, zoom * detector.getScaleFactor()));
                image.setScaleX(zoom);
                image.setScaleY(zoom);
                if (zoom == 1) {
                    image.setTranslationX(0);
                    image.setTranslationY(0);
                }
                return true;
            }
        });
        panel = new FrameLayout(context) {
            @Override public boolean dispatchTouchEvent(MotionEvent e) {
                if (super.dispatchTouchEvent(e)) return true;
                return touch(e);
            }
        };
        panel.setBackgroundColor(Color.BLACK);
        panel.setOnApplyWindowInsetsListener((v, insets) -> {
            panel.setPadding(insets.getSystemWindowInsetLeft(), insets.getSystemWindowInsetTop(),
                    insets.getSystemWindowInsetRight(), insets.getSystemWindowInsetBottom());
            return insets;
        });
        content = new FrameLayout(context);
        panel.addView(content, new FrameLayout.LayoutParams(-1, -1));
        TextView back = control(context, "×", "关闭");
        back.setOnClickListener(v -> close());
        panel.addView(back, new FrameLayout.LayoutParams(dp(52), dp(48), Gravity.TOP | Gravity.START));
        volume = control(context, "◌", "开启声音");
        volume.setOnClickListener(v -> {
            muted = !muted;
            updateVolume();
        });
        panel.addView(volume, new FrameLayout.LayoutParams(dp(52), dp(48), Gravity.TOP | Gravity.END));
        dots = new LinearLayout(context);
        dots.setGravity(Gravity.CENTER);
        panel.addView(dots, new FrameLayout.LayoutParams(-1, dp(42), Gravity.BOTTOM));
        dialog.setContentView(panel);
        dialog.setOnDismissListener(v -> stopPage());
    }

    private TextView control(Context context, String title, String label) {
        TextView view = new TextView(context);
        view.setText(title);
        view.setTextSize(26);
        view.setTextColor(Color.WHITE);
        view.setGravity(Gravity.CENTER);
        view.setBackgroundColor(0x66000000);
        view.setContentDescription(label);
        view.setFocusable(true);
        return view;
    }

    void show(int index) {
        dialog.show();
        Window window = dialog.getWindow();
        if (window != null) {
            window.setLayout(-1, -1);
            window.setBackgroundDrawable(new ColorDrawable(Color.BLACK));
            window.setStatusBarColor(Color.BLACK);
            window.setNavigationBarColor(Color.BLACK);
        }
        select(index);
    }

    void close() {
        dialog.dismiss();
    }

    private void select(int index) {
        stopPage();
        current = index;
        zoom = 1;
        content.setTranslationX(0);
        content.setTranslationY(0);
        content.removeAllViews();
        image = null;
        JobsMediaItem item = items.get(index);
        volume.setVisibility(item.video ? android.view.View.VISIBLE : android.view.View.GONE);
        updateVolume();
        dots.removeAllViews();
        for (int position = 0; position < items.size(); position++) {
            TextView dot = new TextView(panel.getContext());
            dot.setText(position == index ? "●" : "○");
            dot.setTextColor(Color.WHITE);
            dot.setPadding(dp(3), 0, dp(3), 0);
            dot.setImportantForAccessibility(android.view.View.IMPORTANT_FOR_ACCESSIBILITY_NO);
            dots.addView(dot);
        }
        dots.setContentDescription((index + 1) + " / " + items.size());
        dots.setImportantForAccessibility(android.view.View.IMPORTANT_FOR_ACCESSIBILITY_YES);
        if (item.source != null) render(item, item.source);
        else if (resolver != null) {
            ProgressBar loading = new ProgressBar(panel.getContext());
            content.addView(loading, new FrameLayout.LayoutParams(dp(46), dp(46), Gravity.CENTER));
            int accepted = ticket;
            cancel = resolver.resolve(item, uri -> panel.post(() -> {
                if (!dialog.isShowing() || accepted != ticket) return;
                content.removeAllViews();
                render(item, uri);
            }));
        } else render(item, null);
    }

    private void render(JobsMediaItem item, Uri uri) {
        if (uri == null) {
            TextView unavailable = control(panel.getContext(), "无法载入媒体", "无法载入媒体");
            unavailable.setTextSize(16);
            content.addView(unavailable, new FrameLayout.LayoutParams(-1, -1));
        } else if (item.video) {
            VideoView view = new VideoView(panel.getContext());
            videoView = view;
            content.addView(view, new FrameLayout.LayoutParams(-1, -1, Gravity.CENTER));
            view.setOnPreparedListener(media -> {
                player = media;
                updateVolume();
                view.start();
            });
            view.setOnErrorListener((viewPlayer, what, extra) -> {
                if (videoView != view) return true;
                content.removeView(view);
                render(item, null);
                return true;
            });
            view.setVideoURI(uri);
        } else {
            image = new ImageView(panel.getContext());
            image.setScaleType(ImageView.ScaleType.FIT_CENTER);
            image.setContentDescription(item.label);
            content.addView(image, new FrameLayout.LayoutParams(-1, -1));
            MediaImages.load(image, uri, false, true, 2048);
        }
    }

    private boolean touch(MotionEvent event) {
        detector.onTouchEvent(event);
        float x = event.getX();
        float y = event.getY();
        switch (event.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
                startX = lastX = x;
                startY = lastY = y;
                multiplePointers = false;
                scaling = zoom > 1;
                return true;
            case MotionEvent.ACTION_POINTER_DOWN:
                multiplePointers = true;
                scaling = true;
                return true;
            case MotionEvent.ACTION_MOVE:
                if (image != null && zoom > 1 && event.getPointerCount() == 1) {
                    float maximumX = image.getWidth() * (zoom - 1) / 2;
                    float maximumY = image.getHeight() * (zoom - 1) / 2;
                    image.setTranslationX(bound(image.getTranslationX() + x - lastX, maximumX));
                    image.setTranslationY(bound(image.getTranslationY() + y - lastY, maximumY));
                } else if (!scaling) {
                    float dx = x - startX;
                    float dy = y - startY;
                    if (Math.abs(dx) > Math.abs(dy)) content.setTranslationX(dx / 2);
                    else content.setTranslationY(dy / 2);
                }
                lastX = x;
                lastY = y;
                return true;
            case MotionEvent.ACTION_UP:
                float dx = x - startX;
                float dy = y - startY;
                if (!scaling && !multiplePointers) {
                    if (Math.abs(dy) > Math.abs(dx) && Math.abs(dy) > dp(68)) {
                        close();
                        return true;
                    }
                    if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) > dp(45)) {
                        int next = current + (dx < 0 ? 1 : -1);
                        if (next >= 0 && next < items.size()) select(next);
                    } else if (Math.abs(dx) < dp(6) && Math.abs(dy) < dp(6) && videoView != null) {
                        if (videoView.isPlaying()) videoView.pause();
                        else videoView.start();
                    }
                }
                content.animate().translationX(0).translationY(0).setDuration(160);
                return true;
            case MotionEvent.ACTION_CANCEL:
                content.setTranslationX(0);
                content.setTranslationY(0);
                return true;
            default:
                return true;
        }
    }

    private static float bound(float value, float limit) {
        return Math.max(-limit, Math.min(limit, value));
    }

    private void stopPage() {
        ticket++;
        if (image != null) {
            image.setTag(null);
            if (image.getDrawable() instanceof Animatable) ((Animatable) image.getDrawable()).stop();
        }
        if (videoView != null) videoView.stopPlayback();
        if (cancel != null) cancel.run();
        cancel = null;
        player = null;
        videoView = null;
    }

    private void updateVolume() {
        volume.setText(muted ? "◌" : "◖");
        volume.setContentDescription(muted ? "开启声音" : "关闭声音");
        if (player != null) player.setVolume(muted ? 0 : 1, muted ? 0 : 1);
    }

    private int dp(float value) {
        return Math.round(value * panel.getResources().getDisplayMetrics().density);
    }
}
