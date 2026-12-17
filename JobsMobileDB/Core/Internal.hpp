#pragma once

#include <sqlite3.h>
#include <json.hpp>
#include <atomic>
#include <chrono>
#include <memory>
#include <string>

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
    void check() const {
        require(!cancelled.load(), "cancelled");
        require(Clock::now() < deadline, "timeout");
    }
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
struct Database {
    Ownership lock;
    Connection writer, readers[2];
    Json statements;
    std::atomic<bool> failed{false};
    string identity, scope;
    int version = 0;
    void initialize(const string &path, const Json &config);
    Json execute(const Json &input, int reader, Request &request);
    Json capabilities() const;
};
string digest(const string &text);
string canonical(const string &path);
} // namespace jmdb
