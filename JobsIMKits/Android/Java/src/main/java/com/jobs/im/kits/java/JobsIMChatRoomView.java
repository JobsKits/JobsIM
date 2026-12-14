package com.jobs.im.kits.java;

import android.content.Context;

public final class JobsIMChatRoomView extends JobsIMChatView {
    public JobsIMChatRoomView(Context context) {
        super(context, ChatTarget.Kind.GROUP);
    }
}
