package com.jobs.example;

import com.jobskits.remote.Session;

public final class Consent {
    private Consent() {}

    // 返回本地演练是否符合预期。approved 只来自共享端的本机决定。
    public static boolean check(boolean approved) {
        try (Session session = new Session()) {
            if (!session.start() || !session.request()) return false;
            if (!approved) return session.deny() && session.state() == Session.VIEWING;
            long grant = session.grant(30_000);
            return grant != 0 && session.accept(grant, 1)
                    && !session.accept(grant, 1)
                    && session.revoke() && !session.accept(grant, 2);
        }
    }
}
