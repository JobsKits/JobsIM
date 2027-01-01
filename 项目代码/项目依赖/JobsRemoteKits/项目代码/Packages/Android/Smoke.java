package com.jobskits.remote;

public final class Smoke {
    static void check(boolean result) {
        if (!result) throw new AssertionError("JNI contract failed");
    }

    public static void main(String[] args) {
        check(SmokeKt.checkKotlin());
        for (int round = 0; round < 1000; ++round) {
            try (Session s = new Session()) {
                check(s.state() == Session.IDLE && !s.request() && s.grant(50) == 0);
                check(s.start() && s.state() == Session.VIEWING);
                check(s.request() && s.deny() && s.request());
                check(s.grant(3_600_001) == 0);
                long revision = s.grant(10_000);
                check(revision > 0 && s.state() == Session.CONTROL);
                check(!s.accept(revision + 0x100000000L, 1));
                check(s.accept(revision, 1) && !s.accept(revision, 1));
                check(s.revoke() && !s.accept(revision, 2));
                check(s.state() == Session.VIEWING && s.stop());
            }
        }
        check(Session.pixel(1,4,800) == 200);
        check(Session.pixel(1,1,1080) == 1079);
        check(Session.pixel(-1,4,1080) == -1 && Session.pixel(1,4,-1) == -1);
        System.out.println("JobsRemoteKits Android JNI OK: Kotlin + 1000 Java sessions");
    }
}
