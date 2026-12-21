#pragma once

#include <sqlite3.h>
#include <json.hpp>
#include <atomic>
#include <chrono>
#include <memory>
#include <mutex>
#include <set>
#include <string>
#include <vector>
#ifndef __EMSCRIPTEN__
#include <condition_variable>
#include <thread>
#endif

namespace jmdb {
using Json = nlohmann::json;
using Clock = std::chrono::steady_clock;
using std::string;
constexpr size_t MiB = 1 << 20;

struct Error {
    const char *code;
    int engine = 0;
    const char *phase = "validate";
};
inline void require(bool valid, const char *error = "invalid") {
    if (!valid)
        throw Error{error};
}
inline string field(const Json &j, const char *key, size_t max = 128) {
    const auto &s = j.at(key).get_ref<const string &>();
    require(!s.empty() && s.size() <= max && s.find('\0') == string::npos);
    return s;
}
inline int number(const Json &value, int maximum) {
    require(value.is_number_integer() && value >= 0 && value <= maximum);
    return value.get<int>();
}
struct Request {
    std::atomic<bool> cancelled{false};
    Clock::time_point deadline;
    string preparedHash;
    void check() const {
        require(!cancelled.load(), "cancelled");
        require(Clock::now() < deadline, "timeout");
    }
};
struct Write : Request {
    const Json *input = nullptr;
    Json result;
    std::exception_ptr failure;
};
struct Connection {
    sqlite3 *db = nullptr;
    Connection() = default;
    Connection(const Connection &) = delete;
    ~Connection() {
        if (db)
            sqlite3_close_v2(db);
    }
    void open(const string &path, bool readOnly = false);
};
struct Ownership {
    int fd = -1;
    ~Ownership();
    bool acquire(const string &path);
};
#ifndef __EMSCRIPTEN__
// One lazy consumer per active WAL. Destruction joins it before the owner unlocks.
struct Checkpoints {
    std::mutex wakeMutex, running;
    std::condition_variable wake;
    std::thread worker;
    bool pending = false, stopping = false;
    std::atomic<bool> fallback{false};
    int scheduled = 0;
    ~Checkpoints();
    void consume(const string &path);
    static int committed(void *, sqlite3 *, const char *, int) noexcept;
};
#endif
struct Database {
    Ownership lock;
    Connection writer, readers[2];
    Json statements;
    std::atomic<bool> failed{false};
    string identity, scope, file;
    std::mutex scansMutex;
    std::set<string> scans;
#ifndef __EMSCRIPTEN__
    Checkpoints checkpoints;
#endif
    int version = 0;
    void initialize(const string &path, const Json &config);
    string writeHash(const Json &input) const;
    Json execute(const Json &input, int reader, Request &request);
    void writeTogether(const std::vector<Write *> &group);
    bool isScan(const string &statement);
    Json capabilities() const;
};
string digest(const string &text);
string canonical(const string &path);
} // namespace jmdb
