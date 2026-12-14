package com.jobs.im.kits.java;

import android.content.Context;

public final class JobsIMDirectChatView extends JobsIMChatView {
    public JobsIMDirectChatView(Context context) {
        super(context, ChatTarget.Kind.DIRECT);
    }
}
