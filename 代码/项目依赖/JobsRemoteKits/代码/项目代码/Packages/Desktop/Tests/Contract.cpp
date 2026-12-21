#include "RemoteSession.hpp"

using namespace jobs::remote;

// Keep the same contract linkable on a cross host without importing a C++ runtime.
extern "C" int jr_desktop_contract() {
    for (unsigned i = 0; i < JR_CAPACITY + 1; ++i) {
        Session source;
        if (!source.valid() || !source.start() || !source.request()) return 1;
        if (!source.deny() || source.phase(1) != Phase::viewing) return 2;
        if (!source.request()) return 3;
        auto revision = source.grant(1, 1000);
        if (!revision || source.phase(2) != Phase::control) return 4;
        Session target(static_cast<Session&&>(source));
        if (source.valid() || !target.valid()) return 5;
        const auto outside = Position::fromView(9, 12, 12, 10);
        const auto inside = Position::fromView(9, 5, 12, 10);
        if (target.accept(outside, 800, 480, revision, 1, 2).valid()) return 6;
        auto point = target.accept(inside, 800, 480, revision, 1, 2);
        if (point.x != 600 || point.y != 240) return 7;
        if (target.accept(inside, 800, 480, revision, 1, 2).valid()) return 8;
        Session next;
        next = static_cast<Session&&>(target);
        if (target.valid() || !next.revoke()) return 9;
        if (next.accept(inside, 800, 480, revision, 2, 3).valid()) return 10;
        if (!next.request() || !next.grant(4, 20) || next.phase(24) != Phase::viewing) return 11;
        if (!next.stop() || next.phase(25) != Phase::idle) return 12;
    }
    return 0;
}
