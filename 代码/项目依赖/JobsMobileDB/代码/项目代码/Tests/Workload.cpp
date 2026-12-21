#include "Support.hpp"
#include <algorithm>
#include <chrono>
#include <condition_variable>
#include <future>
#include <mutex>

namespace {
using Clock = std::chrono::steady_clock;
constexpr int rounds = 100, block = 128, seed = 20261215;
constexpr int64_t epoch = 1700000000000;
constexpr int64_t ceiling = 2000000;

int64_t since(Clock::time_point start) {
    return std::chrono::duration_cast<std::chrono::microseconds>(Clock::now() - start).count();
}
int64_t stamp(int id) {
    return epoch + (id < 0 ? (id - 7) / 8 : id / 8);
}
string body(int id) {
    size_t size = 64u << ((uint32_t(id) * 1103515245u + seed) % 4);
    return "a" + string(size - 1, 'x');
}
string room(int id, int count) {
    return id > 0 && id <= count && id % 5 == 0 ? "cold" : "hot";
}
J message(int id, int count) {
    return step("put", {integer(id), integer(stamp(id)), room(id, count), body(id)});
}
J chunk(const string &h, int position, int count, bool pulling) {
    auto rows = J::array();
    const int end = pulling ? position + block : std::min(position + 512, count + 1);
    for (int i = position; i < end; ++i) rows.push_back(message(pulling ? -i : i, count));
    auto batch = writeBatch(h, (pulling ? "pull-" : "seed-") + std::to_string(position), std::move(rows));
    batch["sequence"] = "sync";
    return batch;
}
J outgoing(const string &h, int count, int round) {
    int id = count + round;
    auto batch = writeBatch(h, "send-" + std::to_string(id),
                            {message(id, count), step("enqueue", {integer(id)})});
    batch["sequence"] = "send";
    batch["foreground"] = true;
    return batch;
}
J config(const string &path) {
    return {{"op", "open"}, {"path", path}, {"scope", "A"},
        {"migrations", J::array({J::array({
            "CREATE TABLE msg(id INTEGER PRIMARY KEY, stamp INTEGER, room TEXT, body TEXT)",
            "CREATE INDEX recent ON msg(room,stamp,id)",
            "CREATE TABLE pending(id INTEGER PRIMARY KEY REFERENCES msg)"
        })})},
        {"statements", {
            {"put", spec("INSERT INTO msg VALUES(?,?,?,?)", "iitt")},
            {"enqueue", spec("INSERT INTO pending VALUES(?)", "i")},
            {"ack", spec("DELETE FROM pending WHERE id=?", "i")},
            {"list", spec("SELECT id,stamp,body FROM msg WHERE room=? AND (stamp,id)<(?,?) ORDER BY stamp DESC,id DESC", "tii", "iit")},
            {"all", spec("SELECT id,stamp,room,body FROM msg WHERE id<? ORDER BY id DESC", "i", "iitt")},
            {"pending", spec("SELECT id FROM pending ORDER BY id", "", "i")}
        }}};
}
J page(const string &h, int before) {
    return readPage(h, "list", {"hot", integer(stamp(before)), integer(before)});
}

struct Start {
    std::mutex mutex;
    std::condition_variable ready;
    int waiting = 0;
    Clock::time_point start;
    void join() {
        std::unique_lock<std::mutex> lock(mutex);
        if (++waiting == 3) {
            start = Clock::now();
            ready.notify_all();
        } else {
            ready.wait(lock, [&] { return waiting == 3; });
        }
    }
};
struct Sample {
    J metrics, reply;
};

Sample measure(Start &gate, const string &path, const J &request, bool join = true) {
    auto bytes = request.dump();
    if (join) gate.join();
    auto start = Clock::now();
    auto result = jmdb_call(1, bytes.data(), bytes.size());
    J reply = result.data ? J::parse(result.data, result.data + result.size, nullptr, false) : J();
    jmdb_free(result);
    int64_t elapsed = since(start);
    std::error_code ec;
    auto wal = fs::file_size(path + "-wal", ec);
    J metrics = {{"us", elapsed}, {"finishUs", since(gate.start)}, {"walBytes", ec ? 0 : wal}};
    if (!reply.is_object() || !reply.value("ok", false)) {
        metrics["error"] = reply.is_object() ? reply.value("error", "unknown") : "no_result";
    } else {
        for (const auto key : {"queueUs", "executeUs", "commitUs"})
            if (reply.contains(key)) metrics[key] = reply[key];
    }
    return {std::move(metrics), std::move(reply)};
}

bool verifyPage(const J &rows, int count, int &next) {
    if (rows.size() != 50) return false;
    for (const auto &row : rows) {
        while (room(next, count) != "hot") --next;
        if (row != J::array({integer(next), integer(stamp(next)), body(next)})) return false;
        --next;
    }
    return true;
}

J summary(const J &raw) {
    J result;
    int errors = 0, timeouts = 0;
    uintmax_t peak = 0;
    for (auto &row : raw) {
        if (row.contains("error")) ++errors;
        if (row.value("error", "") == "timeout") ++timeouts;
        peak = std::max(peak, row.at("walBytes").get<uintmax_t>());
    }
    result = {{"samples", raw.size()}, {"errors", errors}, {"timeouts", timeouts},
              {"errorRate", double(errors) / raw.size()}, {"maxObservedWalBytes", peak}};
    for (const auto key : {"us", "queueUs", "executeUs", "commitUs"}) {
        std::vector<int64_t> values;
        for (auto &sample : raw)
            if (sample.contains(key)) values.push_back(sample[key].get<int64_t>());
        if (values.empty()) continue;
        std::sort(values.begin(), values.end());
        const auto n = values.size();
        result[key] = {{"n", n}, {"p50", values[(n * 50 - 1) / 100]},
                       {"p95", values[(n * 95 - 1) / 100]}, {"p99", values[(n * 99 - 1) / 100]}};
    }
    return result;
}

bool audit(const J &settings, int count) {
    auto wrong = settings;
    wrong["scope"] = "B";
    invoke(wrong, "scope");
    string h = invoke(settings).at("handle");
    int next = count + rounds;
    for (;;) {
        auto rows = invoke(readPage(h, "all", {integer(next + 1)}, 500)).at("rows");
        if (rows.empty()) break;
        for (const auto &row : rows) {
            if (row != J::array({integer(next), integer(stamp(next)), room(next, count), body(next)}))
                return false;
            if (--next == 0) --next;
        }
    }
    if (next != -rounds * block - 1) return false;
    auto pending = invoke(readPage(h, "pending", J::array(), 500)).at("rows");
    if (pending.size() != rounds) return false;
    auto ack = J::array();
    for (int i = 1; i <= rounds; ++i) {
        if (pending[i - 1] != J::array({integer(count + i)})) return false;
        if (!invoke(outgoing(h, count, i)).at("replay").get<bool>()) return false;
        ack.push_back(step("ack", {integer(count + i)}));
    }
    auto confirm = writeBatch(h, "ack", std::move(ack));
    if (invoke(confirm).at("replay").get<bool>() || !invoke(confirm).at("replay").get<bool>()) return false;
    release(h);
    string reopened = invoke(settings).at("handle");
    bool empty = invoke(readPage(reopened, "pending")).at("rows").empty();
    release(reopened);
    return empty;
}
}

int main(int argc, char **argv) {
    if (argc != 2 || (string(argv[1]) != "10000" && string(argv[1]) != "100000" && string(argv[1]) != "1000000")) {
        std::cerr << "usage: Workload 10000|100000|1000000\n";
        return 2;
    }
    const int count = std::stoi(argv[1]);
    Sandbox sandbox;
    const string path = sandbox.dir + "sample.db";
    auto settings = config(path);
    auto info = invoke(settings);
    string h = info.at("handle");
    info.erase("handle");
    J report = {{"scope", "host-only"}, {"seed", seed}, {"initialRows", count},
                {"rounds", rounds}, {"pullRows", block}, {"capabilities", info}};
    auto begin = Clock::now();
    for (int i = 1; i <= count; i += 512) invoke(chunk(h, i, count, false));
    report["seedUs"] = since(begin);
    J raw;
    bool ok = true;
    int64_t mixedUs = 0;
    for (int r = 1; r <= rounds; ++r) {
        Start gate;
        auto pull = std::async(std::launch::async, [&] { return measure(gate, path, chunk(h, 1 + (r - 1) * block, count, true)); });
        auto send = std::async(std::launch::async, [&] { return measure(gate, path, outgoing(h, count, r)); });
        auto first = measure(gate, path, page(h, ceiling));
        int next = count + r;
        if (!first.metrics.contains("error")) {
            auto &rows = first.reply.at("rows");
            if (!rows.empty() && rows[0][0] != integer(next)) --next;
            if (!verifyPage(rows, count, next)) { report["firstMismatch"] = r; ok = false; }
        }
        auto second = measure(gate, path, page(h, next + 1), false);
        if (!second.metrics.contains("error") && !verifyPage(second.reply.at("rows"), count, next)) {
            report["secondMismatch"] = r;
            ok = false;
        }
        raw["first"].push_back(first.metrics);
        raw["second"].push_back(second.metrics);
        raw["send"].push_back(send.get().metrics);
        raw["pull"].push_back(pull.get().metrics);
        mixedUs += since(gate.start);
    }
    release(h);
    for (auto &group : raw.items()) {
        auto stats = summary(group.value());
        ok &= stats["errors"] == 0;
        report["summary"][group.key()] = stats;
    }
    report["mixedUs"] = mixedUs;
    report["raw"] = std::move(raw);
    if (ok) ok = audit(settings, count);
    report["passed"] = ok;
    if (ok) report["activeRowsPerSecond"] = int64_t(rounds * (block + 1)) * 1000000 / mixedUs;
    std::cout << report.dump() << '\n';
    return ok ? 0 : 1;
}
