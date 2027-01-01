#pragma once

#include <JobsRemoteKits.h>

namespace jobs::remote {

// Callers supply local monotonic milliseconds, never a remote clock.
enum class Phase : uint32_t {
    idle = JR_IDLE,
    viewing = JR_VIEWING,
    requested = JR_REQUESTED,
    control = JR_CONTROL
};

struct Point {
    int32_t x;
    int32_t y;

    [[nodiscard]] bool valid() const noexcept {
        return x >= 0 && y >= 0;
    }
};

struct Position {
    double x;
    double y;

    // Position relative to the visible video rectangle, excluding black bars.
    static Position fromView(double x, double y, double width, double height) noexcept {
        return { jr_map(x, width), jr_map(y, height) };
    }
};

class Session final {
public:
    Session() noexcept : handle_(jr_new()) {}

    ~Session() {
        close();
    }

    Session(const Session&) = delete;
    Session& operator=(const Session&) = delete;

    Session(Session&& other) noexcept : handle_(other.handle_) {
        other.handle_ = 0;
    }

    Session& operator=(Session&& other) noexcept {
        if (this != &other) {
            close();
            handle_ = other.handle_;
            other.handle_ = 0;
        }
        return *this;
    }

    [[nodiscard]] bool valid() const noexcept { return handle_ != 0; }
    [[nodiscard]] bool start() noexcept { return jr_start(handle_) != 0; }
    [[nodiscard]] bool request() noexcept { return jr_request(handle_) != 0; }
    [[nodiscard]] bool deny() noexcept { return jr_deny(handle_) != 0; }
    [[nodiscard]] bool revoke() noexcept { return jr_revoke(handle_) != 0; }
    [[nodiscard]] bool stop() noexcept { return jr_stop(handle_) != 0; }

    [[nodiscard]] Phase phase(double nowMs) noexcept {
        return static_cast<Phase>(jr_state(handle_, nowMs));
    }

    // Local consent only. Never call this in response to a remote input packet.
    [[nodiscard]] uint32_t grant(double nowMs, double ttlMs) noexcept {
        return jr_grant(handle_, nowMs, ttlMs);
    }

    [[nodiscard]] Point accept(Position pos, uint32_t width, uint32_t height,
                               uint32_t revision, uint32_t sequence, double nowMs) noexcept {
        const Point point{ jr_pixel(pos.x, width), jr_pixel(pos.y, height) };
        if (!point.valid() || !jr_accept(handle_, revision, sequence, nowMs)) {
            return { -1, -1 };
        }
        return point;
    }

    void close() noexcept {
        if (handle_) {
            jr_stop(handle_);
            jr_free(handle_);
            handle_ = 0;
        }
    }

private:
    uint32_t handle_;
};

} // namespace jobs::remote
