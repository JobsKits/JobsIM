package com.jobs.mediagrid;

import android.content.ClipData;
import android.content.Context;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.view.DragEvent;
import android.view.Gravity;
import android.view.View;
import android.view.ViewTreeObserver;
import android.view.animation.AnimationUtils;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.function.Consumer;

/** Three-column media grid. The host supplies media access and owns all files. */
public final class JobsMediaGrid extends LinearLayout {
    public static final int LIMIT = 9;

    private final ArrayList<JobsMediaItem> items = new ArrayList<>();
    private final Map<String, View> visibleTiles = new HashMap<>();
    private boolean editable;
    private int surface = 0xffe4e8f1;
    private int foreground = 0xff252a37;
    private int border = 0xff7a8495;
    private String addLabel = "添加媒体";
    private String deleteLabel = "拖动到此处进行删除";
    private Runnable addAction;
    private Consumer<List<JobsMediaItem>> change;
    private PreviewResolver resolver;
    private View deleteTarget;
    private JobsMediaPreview preview;
    private Drag drag;

    @FunctionalInterface
    public interface PreviewResolver {
        Runnable resolve(JobsMediaItem item, Consumer<android.net.Uri> done);
    }

    static final class Drag {
        final JobsMediaGrid grid;
        final String id;
        Drag(JobsMediaGrid grid, String id) {
            this.grid = grid;
            this.id = id;
        }
    }

    public JobsMediaGrid(Context context) {
        super(context);
        setOrientation(VERTICAL);
    }

    public void style(int surface, int foreground, int border, String addLabel, String deleteLabel) {
        boolean changed = this.surface != surface || this.foreground != foreground || this.border != border
                || !this.addLabel.equals(addLabel) || !this.deleteLabel.equals(deleteLabel);
        this.surface = surface;
        this.foreground = foreground;
        this.border = border;
        this.addLabel = addLabel;
        this.deleteLabel = deleteLabel;
        if (changed) redraw(null);
    }

    public void bind(List<JobsMediaItem> media, boolean editable, Runnable addAction,
                     Consumer<List<JobsMediaItem>> change, PreviewResolver resolver) {
        this.addAction = addAction;
        this.change = change;
        this.resolver = resolver;
        LinkedHashMap<String, JobsMediaItem> unique = new LinkedHashMap<>();
        for (JobsMediaItem item : media) {
            if (unique.size() == LIMIT) break;
            unique.putIfAbsent(item.id, item);
        }
        List<JobsMediaItem> normalized = new ArrayList<>(unique.values());
        if (this.editable != editable || !items.equals(normalized)) {
            endDrag();
            this.editable = editable;
            items.clear();
            items.addAll(normalized);
            redraw(null);
        }
    }

    private void redraw(Map<String, int[]> oldPositions) {
        removeAllViews();
        visibleTiles.clear();
        boolean add = editable && items.size() < LIMIT;
        int count = items.size() + (add ? 1 : 0);
        TextView addTile = null;
        for (int i = 0; i < count; i += 3) {
            LinearLayout row = new LinearLayout(getContext());
            row.setOrientation(HORIZONTAL);
            LayoutParams line = new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT);
            if (i != 0) line.topMargin = dp(4);
            addView(row, line);
            for (int column = 0; column < 3; column++) {
                int index = i + column;
                LayoutParams params = new LayoutParams(0, LayoutParams.WRAP_CONTENT, 1f);
                if (column != 0) params.setMarginStart(dp(4));
                if (index < items.size()) {
                    JobsMediaItem item = items.get(index);
                    View lastTile = resourceTile(item);
                    visibleTiles.put(item.id, lastTile);
                    row.addView(lastTile, params);
                } else if (index < count) {
                    FrameLayout slot = square();
                    addTile = label("+", 30, foreground);
                    addTile.setContentDescription(addLabel);
                    addTile.setBackground(shape(surface, border));
                    addTile.setOnClickListener(v -> {
                        if (addAction != null) addAction.run();
                    });
                    addTile.setFocusable(true);
                    slot.addView(addTile, new FrameLayout.LayoutParams(-1, -1));
                    row.addView(slot, params);
                    visibleTiles.put("", slot);
                } else {
                    row.addView(new View(getContext()), params);
                }
            }
        }
        if (visibleTiles.isEmpty()) return;
        if (oldPositions != null && android.animation.ValueAnimator.areAnimatorsEnabled()) {
            ViewTreeObserver layout = getViewTreeObserver();
            layout.addOnPreDrawListener(new ViewTreeObserver.OnPreDrawListener() {
                @Override public boolean onPreDraw() {
                    getViewTreeObserver().removeOnPreDrawListener(this);
                    for (Map.Entry<String, View> pair : visibleTiles.entrySet()) {
                        int[] previous = oldPositions.get(pair.getKey());
                        if (previous == null) continue;
                        View tile = pair.getValue();
                        int[] current = new int[2];
                        tile.getLocationOnScreen(current);
                        tile.setTranslationX(previous[0] - current[0]);
                        tile.setTranslationY(previous[1] - current[1]);
                        tile.animate().translationX(0).translationY(0).setDuration(190)
                                .setInterpolator(AnimationUtils.loadInterpolator(getContext(), android.R.interpolator.fast_out_slow_in));
                    }
                    return true;
                }
            });
        }
    }

    private FrameLayout resourceTile(JobsMediaItem item) {
        FrameLayout tile = square();
        tile.setBackground(shape(surface, 0));
        tile.setClipToOutline(true);
        tile.setContentDescription(item.label);
        tile.setOnClickListener(v -> open(item));
        tile.setOnLongClickListener(v -> {
            if (editable) beginDrag(tile, item);
            else open(item);
            return true;
        });
        tile.setFocusable(true);
        ImageView image = new ImageView(getContext());
        image.setScaleType(ImageView.ScaleType.CENTER_CROP);
        image.setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);
        image.setImageResource(item.video ? android.R.drawable.ic_media_play : android.R.drawable.ic_menu_gallery);
        tile.addView(image, new FrameLayout.LayoutParams(-1, -1));
        android.net.Uri uri = item.thumbnail != null ? item.thumbnail : item.source;
        if (uri != null) {
            MediaImages.load(image, uri, item.thumbnail == null && item.video, false, 420);
        }
        if (item.video) {
            TextView play = label("▶", 15, Color.WHITE);
            play.setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);
            play.setBackground(shape(0xcc101318, 0));
            FrameLayout.LayoutParams corner = new FrameLayout.LayoutParams(dp(26), dp(26), Gravity.BOTTOM | Gravity.END);
            corner.setMargins(dp(5), dp(5), dp(5), dp(5));
            tile.addView(play, corner);
        }
        if (editable) tile.setOnDragListener((view, event) -> handleDrag(event, item.id));
        return tile;
    }

    private void open(JobsMediaItem item) {
        int index = items.indexOf(item);
        if (index < 0) return;
        if (preview != null) preview.close();
        preview = new JobsMediaPreview(getContext(), new ArrayList<>(items), resolver);
        preview.show(index);
    }

    private void beginDrag(View tile, JobsMediaItem item) {
        if (drag != null) return;
        View root = getRootView().findViewById(android.R.id.content);
        if (!(root instanceof FrameLayout)) return;
        FrameLayout overlay = (FrameLayout) root;
        TextView target = label(deleteLabel, 16, Color.WHITE);
        target.setCompoundDrawablesRelativeWithIntrinsicBounds(android.R.drawable.ic_menu_delete, 0, 0, 0);
        target.setCompoundDrawableTintList(android.content.res.ColorStateList.valueOf(Color.WHITE));
        target.setCompoundDrawablePadding(dp(8));
        target.setBackgroundColor(0xffbb2533);
        target.setContentDescription(deleteLabel);
        target.setPadding(dp(12), 0, dp(12), dp(16));
        FrameLayout.LayoutParams params = new FrameLayout.LayoutParams(-1, dp(68), Gravity.BOTTOM);
        deleteTarget = target;
        target.setOnDragListener((view, event) -> handleDrag(event, null));
        overlay.addView(target, params);
        drag = new Drag(this, item.id);
        if (!tile.startDragAndDrop(ClipData.newPlainText("", ""), new View.DragShadowBuilder(tile), drag, 0)) {
            endDrag();
        } else if (android.animation.ValueAnimator.areAnimatorsEnabled()) {
            int index = 0;
            for (Map.Entry<String, View> tileEntry : visibleTiles.entrySet()) {
                if (tileEntry.getKey().isEmpty()) continue;
                android.animation.ObjectAnimator jitter = android.animation.ObjectAnimator.ofFloat(
                        tileEntry.getValue(), View.ROTATION, -2f, 2f);
                jitter.setDuration(100 + (index++ % 3) * 25L);
                jitter.setRepeatMode(android.animation.ValueAnimator.REVERSE);
                jitter.setRepeatCount(android.animation.ValueAnimator.INFINITE);
                tileEntry.getValue().setTag(jitter);
                jitter.start();
            }
        }
    }

    private boolean handleDrag(DragEvent event, String destination) {
        Object data = event.getLocalState();
        if (!(data instanceof Drag) || ((Drag) data).grid != this) return false;
        if (event.getAction() == DragEvent.ACTION_DROP) {
            Drag transfer = (Drag) data;
            post(() -> applyDrop(transfer.id, destination));
        } else if (event.getAction() == DragEvent.ACTION_DRAG_ENDED) {
            post(this::endDrag);
        }
        return true;
    }

    private void applyDrop(String source, String destination) {
        if (!editable || source.equals(destination)) return;
        int from = indexOf(source);
        int to = destination == null ? -1 : indexOf(destination);
        if (from == -1 || (destination != null && to == -1)) return;
        Map<String, int[]> positions = new HashMap<>();
        visibleTiles.forEach((id, tile) -> {
            int[] point = new int[2];
            tile.getLocationOnScreen(point);
            positions.put(id, point);
        });
        if (destination == null) items.remove(from);
        else java.util.Collections.swap(items, from, to);
        endDrag();
        redraw(positions);
        if (change != null) change.accept(new ArrayList<>(items));
    }

    private int indexOf(String id) {
        for (int index = 0; index < items.size(); index++) {
            if (items.get(index).id.equals(id)) return index;
        }
        return -1;
    }

    private void endDrag() {
        drag = null;
        if (deleteTarget != null && deleteTarget.getParent() instanceof FrameLayout) {
            ((FrameLayout) deleteTarget.getParent()).removeView(deleteTarget);
        }
        deleteTarget = null;
        for (View tile : visibleTiles.values()) {
            if (tile.getTag() instanceof android.animation.ObjectAnimator) {
                ((android.animation.ObjectAnimator) tile.getTag()).cancel();
                tile.setTag(null);
                tile.setRotation(0);
            }
        }
    }

    @Override
    protected void onDetachedFromWindow() {
        endDrag();
        if (preview != null) preview.close();
        super.onDetachedFromWindow();
    }

    private FrameLayout square() {
        return new FrameLayout(getContext()) {
            @Override protected void onMeasure(int width, int height) {
                super.onMeasure(width, MeasureSpec.makeMeasureSpec(MeasureSpec.getSize(width), MeasureSpec.EXACTLY));
            }
        };
    }

    private TextView label(String text, int size, int color) {
        TextView label = new TextView(getContext());
        label.setText(text);
        label.setTextSize(size);
        label.setGravity(Gravity.CENTER);
        label.setTextColor(color);
        return label;
    }

    private GradientDrawable shape(int color, int stroke) {
        GradientDrawable shape = new GradientDrawable();
        shape.setColor(color);
        shape.setCornerRadius(dp(7));
        if (stroke != 0) shape.setStroke(dp(1), stroke);
        return shape;
    }

    private int dp(float value) {
        return Math.round(getResources().getDisplayMetrics().density * value);
    }
}
