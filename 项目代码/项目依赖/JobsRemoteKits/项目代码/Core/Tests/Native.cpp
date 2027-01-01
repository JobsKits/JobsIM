#include "JobsRemoteKits.h"
#include <atomic>
#include <cassert>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <thread>
#include <vector>

static void check_contract() {
    const auto h = jr_new();
    assert(h && jr_state(h, 0) == JR_IDLE);
    assert(!jr_request(h) && !jr_grant(h, 0, 50));
    assert(jr_start(h) && jr_state(h, 0) == JR_VIEWING);
    assert(jr_request(h) && jr_state(h, 0) == JR_REQUESTED);
    assert(jr_deny(h) && !jr_grant(h, 1, 50));
    assert(jr_request(h) && !jr_grant(h, NAN, 50));
    const auto g = jr_grant(h, 1, 50);
    assert(g && jr_state(h, 2) == JR_CONTROL);
    assert(jr_accept(h, g, 7, 3));
    assert(!jr_accept(h, g, 7, 4));
    assert(!jr_accept(h, g, 6, 5));
    assert(!jr_accept(h, g, 8, 51));
    assert(jr_state(h, 51) == JR_VIEWING);
    assert(jr_request(h));
    const auto fresh = jr_grant(h, 60, 20);
    assert(fresh && !jr_accept(h, g, 1, 60));
    assert(jr_accept(h, fresh, 1, 61));
    assert(!jr_accept(h, fresh, 2, 60));
    assert(jr_state(h, 62) == JR_VIEWING);
    assert(jr_stop(h) && jr_free(h) && !jr_free(h) && !jr_start(h));

    assert(jr_map(-1, 3) == -1 && jr_map(1, 0) == -1 && jr_map(1, INFINITY) == -1);
    assert(jr_pixel(jr_map(1, 4), 800) == 200);
    assert(jr_pixel(1, 1080) == 1079 && jr_pixel(NAN, 20) == -1);

    // Simultaneous delivery of an identical event must apply at most once.
    const auto target = jr_new();
    assert(jr_start(target) && jr_request(target));
    const auto grant = jr_grant(target, 0, 200);
    std::atomic<int> applied{0};
    std::vector<std::thread> race;
    for (int i = 0; i < 16; ++i) {
        race.emplace_back([&] { applied += jr_accept(target, grant, 1, 1); });
    }
    for (auto &worker : race) worker.join();
    assert(applied == 1 && jr_free(target));
}

int main() {
    check_contract();
    constexpr int threads = 8;
    constexpr int rounds = 12500;
    constexpr int events = 20;
    std::atomic<int> accepted{0};
    std::atomic<int> blocked{0};
    const auto start = std::chrono::steady_clock::now();
    std::vector<std::thread> workers;
    for (int i = 0; i < threads; ++i) {
        workers.emplace_back([&] {
            int ok = 0, rejected = 0;
            for (int j = 0; j < rounds; ++j) {
                const auto h = jr_new();
                assert(h && jr_start(h) && jr_request(h));
                const auto g = jr_grant(h, 0, 500);
                assert(g);
                for (int n = 1; n <= events; ++n) ok += jr_accept(h, g, n, n);
                assert(jr_revoke(h));
                rejected += 1 - jr_accept(h, g, events + 1, events + 1);
                assert(jr_stop(h) && jr_free(h));
            }
            accepted += ok;
            blocked += rejected;
        });
    }
    for (auto &worker : workers) worker.join();
    const auto elapsed = std::chrono::steady_clock::now() - start;
    assert(accepted == threads * rounds * events && blocked == threads * rounds);
    std::printf("native threads=%d runs=%d accepted=%d blocked=%d elapsedMs=%.2f\n",
                threads, threads * rounds, accepted.load(), blocked.load(),
                std::chrono::duration<double, std::milli>(elapsed).count());
}
