#include "jmdb_demo.h"
#include "jmdb.h"
#include <json.hpp>
#include <algorithm>
#include <chrono>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <stdexcept>

namespace {
using J = nlohmann::json;
using std::string;
using Clock = std::chrono::steady_clock;
std::mutex serial;

void check(bool condition, const char *code = "verification") {
    if (!condition) throw std::runtime_error(code);
}

J invoke(const J &request, const string &expected = "") {
    auto bytes = request.dump();
    auto raw = jmdb_call(JMDB_ABI, bytes.data(), bytes.size());
    check(raw.data, "allocation");
    auto result = J::parse(raw.data, raw.data + raw.size, nullptr, false);
    jmdb_free(raw);
    check(!result.is_discarded(), "response");
    if (!result.at("ok")) {
        if (result.at("error") != expected) throw std::runtime_error(result.at("error").get<string>());
    } else {
        check(expected.empty());
    }
    return result;
}

J spec(string sql, string args = "", string cols = "") {
    return {{"sql", sql}, {"args", args}, {"cols", cols}};
}
J integer(int value) {
    return {{"i", std::to_string(value)}};
}
int value(const J &cell) {
    return std::stoi(cell.at("i").get<string>());
}
J step(string stmt, int changes = -1, J args = J::array()) {
    J item = {{"stmt", stmt}, {"values", args}};
    if (changes >= 0) item["changes"] = changes;
    return item;
}

struct Session {
    J info;
    string handle;
    explicit Session(const string &path, const string &scope) {
        info = invoke({
            {"op", "open"}, {"path", path}, {"scope", scope},
            {"migrations", J::array({J::array({
                "CREATE TABLE messages(id INTEGER PRIMARY KEY,body TEXT NOT NULL,state TEXT NOT NULL)",
                "CREATE TABLE outbox(id INTEGER PRIMARY KEY REFERENCES messages(id))",
                "CREATE TABLE generation(n INTEGER NOT NULL)", "INSERT INTO generation VALUES(0)"})})},
            {"statements", {
                {"stats", spec("SELECT (SELECT n FROM generation),count(*),(SELECT count(*) FROM outbox),"
                               "count(CASE WHEN state='sent' THEN 1 END),count(CASE WHEN state='pending' THEN 1 END),"
                               "count(CASE WHEN state='history' THEN 1 END) FROM messages", "", "iiiiii")},
                {"list", spec("SELECT id,body,state FROM messages ORDER BY id DESC LIMIT 50 OFFSET ?", "i", "itt")},
                {"seed", spec("WITH RECURSIVE seq(i) AS (VALUES(1) UNION ALL SELECT i+1 FROM seq WHERE i<?) "
                              "INSERT INTO messages SELECT i,'JobsMobileDB #'||i,'history' FROM seq", "i")},
                {"send", spec("INSERT INTO messages VALUES(1001,'Offline #1001','pending')")},
                {"queue", spec("INSERT INTO outbox VALUES(1001)")},
                {"ack", spec("UPDATE messages SET state='sent' WHERE id=1001 AND state='pending'")},
                {"dequeue", spec("DELETE FROM outbox WHERE id=1001")},
                {"probe", spec("INSERT INTO messages VALUES(-1,'Rollback','probe')")},
                {"clearQueue", spec("DELETE FROM outbox")}, {"clear", spec("DELETE FROM messages")},
                {"next", spec("UPDATE generation SET n=n+1")}
            }}
        });
        handle = info.at("handle");
    }
    ~Session() {
        if (!handle.empty()) {
            try { close(); } catch (...) {}
        }
    }
    void close() {
        invoke({{"op", "close"}, {"handle", handle}});
        handle.clear();
    }
    J read(string stmt, J args = J::array()) {
        return invoke({{"op", "read"}, {"handle", handle}, {"stmt", stmt}, {"values", args}}).at("rows");
    }
    J stats() {
        return read("stats").at(0);
    }
    bool write(string id, J steps, string expected = "") {
        auto result = invoke({{"op", "write"}, {"handle", handle}, {"id", id}, {"steps", steps}}, expected);
        return result.value("replay", false);
    }
};

J perform(const J &input) {
    const string dir = input.at("dir"), account = input.at("account"), action = input.at("action");
    const int page = input.value("page", 0);
    check(!dir.empty() && dir.front() == '/' && dir.find('\0') == string::npos &&
          (account == "A" || account == "B") && page >= 0 && page <= 199, "input");
    const bool bench = action == "bench";
    const string name = "JobsMobileDB-Demo-" + account + (bench ? "-bench" : "");
    const string path = dir + "/" + name + ".db";
    const auto start = Clock::now();
    Session db(path, name);
    const auto before = db.stats();
    const auto suffix = "-" + before[0].at("i").get<string>();
    const int size = bench ? 10000 : 1000;
    if (action == "reset" || bench) {
        db.write("reset" + suffix, {step("clearQueue"), step("clear"), step("next", 1)});
    }
    if (action == "seed" || bench) {
        db.write("seed" + suffix, J::array({step("seed", size, J::array({integer(size)}))}));
    } else if (action == "send") {
        check(value(before[5]) == 1000, "seed_first");
        db.write("send" + suffix, {step("send", 1), step("queue", 1)});
    } else if (action == "ack") {
        check(value(before[1]) == 1001, "send_first");
        J steps = {step("ack", 1), step("dequeue", 1)};
        db.write("ack" + suffix, steps);
        check(db.write("ack" + suffix, steps));
    } else if (action == "rollback") {
        db.write("rollback" + suffix, {step("probe", 1), step("probe", 1)}, "constraint");
    } else {
        check(action == "status" || action == "reset" || action == "reopen" || action == "page", "input");
    }
    auto after = db.stats();
    db.close();
    Session disk(path, name);
    check(after == disk.stats());
    const int count = value(after[1]), pending = value(after[2]), sent = value(after[3]), history = value(after[5]);
    check(pending == value(after[4]) && pending + sent <= 1 && count == history + pending + sent);
    if (action == "rollback" || action == "reopen") check(before == after);
    if (action == "reset") check(count == 0);
    if (action == "seed" || bench) check(history == size);
    if (action == "send") check(count == 1001 && pending + sent == 1);
    if (action == "ack") check(count == 1001 && pending == 0 && sent == 1);
    J rows = J::array();
    for (const auto &row : disk.read("list", J::array({integer(page * 50)}))) {
        check(value(row.at(0)) == count - page * 50 - int(rows.size()));
        rows.push_back({{"id", value(row[0])}, {"body", row[1]}, {"state", row[2]}});
    }
    check(int(rows.size()) == std::clamp(count - page * 50, 0, 50));
    disk.close();
    auto elapsed = std::chrono::duration<double, std::milli>(Clock::now() - start).count();
    return {{"ok", true}, {"version", disk.info.at("version")}, {"engine", disk.info.at("engine")},
            {"count", count}, {"pending", pending}, {"sent", sent}, {"rows", rows}, {"page", page},
            {"elapsedMs", elapsed}, {"verified", true}};
}
}

char *jmdb_demo_run(const char *json) {
    try {
        std::lock_guard<std::mutex> lock(serial);
        auto text = perform(J::parse(json ? json : "")).dump();
        return strdup(text.c_str());
    } catch (const std::runtime_error &e) {
        try { return strdup(J{{"ok", false}, {"error", e.what()}}.dump().c_str()); }
        catch (...) { return nullptr; }
    } catch (...) {
        return strdup(R"({"ok":false,"error":"input"})");
    }
}
void jmdb_demo_release(char *result) {
    std::free(result);
}
