#include "Sync.hpp"
#include "Support.hpp"
#include <atomic>
#include <fstream>
#include <future>
#include <thread>
#include <signal.h>
#include <sys/wait.h>

using namespace std::chrono_literals;
static J config(const string &path) {
    return {
        {"op", "open"},
        {"scope", "dev/A"},
        {"path", path},
        {"migrations",
         J::array({J::array({"CREATE TABLE msg(id INTEGER PRIMARY KEY, stamp INTEGER, body TEXT, extra BLOB, "
                             "quality REAL, ref TEXT)",
                             "CREATE INDEX recent ON msg(stamp,id)",
                             "CREATE TABLE pending(id INTEGER PRIMARY KEY REFERENCES msg)",
                             "CREATE TABLE log(id INTEGER PRIMARY KEY)",
                             "CREATE TRIGGER logged AFTER INSERT ON msg BEGIN INSERT INTO log VALUES(new.id); END",
                             "CREATE TABLE ballast(block BLOB)"})})},
        {"statements",
         {{"send", spec("INSERT INTO msg VALUES(?,?,?,?,?,?)", "iitbfT")},
          {"out", spec("INSERT INTO pending VALUES(?)", "i")},
          {"ack", spec("DELETE FROM pending WHERE id=?", "i")},
          {"list", spec("SELECT id,stamp,body,extra,quality,ref FROM msg WHERE (stamp,id)<(?,?) ORDER BY stamp "
                        "DESC,id DESC",
                        "ii", "iitbfT")},
          {"count",
           spec("SELECT (SELECT count(*) FROM msg),(SELECT count(*) FROM pending),(SELECT count(*) FROM log)", "",
                "iii")},
          {"change", spec("UPDATE msg SET body=? WHERE id=? AND stamp=?", "tii")},
          {"huge", spec("WITH RECURSIVE n(i) AS (VALUES(0) UNION ALL SELECT i+1 FROM n WHERE i<999999999) SELECT "
                        "sum(i) FROM n",
                        "", "i")},
          {"fill", spec("WITH RECURSIVE n(i) AS (VALUES(0) UNION ALL SELECT i+1 FROM n WHERE i<255) INSERT INTO "
                        "ballast SELECT zeroblob(16384) FROM n")},
          {"pause", spec("WITH RECURSIVE n(i) AS (VALUES(0) UNION ALL SELECT i+1 FROM n WHERE i<999999999) INSERT "
                         "INTO log SELECT sum(i) FROM n")}}}};
}
static J send(int id) {
    return step("send",
                {integer(id), integer(id / 5), string("hello\0", 6) + "🍎", J{{"b", "00ff80"}}, 2.5, nullptr});
}
static void counts(string h, int messages, int pending) {
    auto response = invoke(readPage(h, "count"));
    CHECK(response.at("rows").at(0) == J::array({integer(messages), integer(pending), integer(messages)}));
}
static bool found(string h, string id) {
    return invoke({{"op", "resolve"}, {"handle", h}, {"id", id}}).at("found");
}
static void terminateAt(const string &path, int position) {
    // The child never acknowledges the save to an application.
    auto input = config(path);
    int ready[2];
    CHECK(pipe(ready) == 0);
    auto pid = fork();
    CHECK(pid >= 0);
    if (!pid) {
        close(ready[0]);
        string h = invoke(input).at("handle");
        auto write = writeBatch(h, "once", {send(1), step("out", {integer(1)})});
        if (position == 1) {
            write["steps"].push_back(step("fill", J::array(), 256));
            write["steps"].push_back(step("pause", J::array()));
        }
        if (position == 2)
            invoke(write);
        CHECK(::write(ready[1], "x", 1) == 1);
        if (position == 1)
            invoke(write);
        pause();
        _exit(2);
    }
    close(ready[1]);
    char signal;
    CHECK(read(ready[0], &signal, 1) == 1);
    close(ready[0]);
    if (position == 1) {
        for (int i = 0; i < 2000 && fs::file_size(path + "-wal") < 262144; ++i)
            std::this_thread::sleep_for(1ms);
        CHECK(fs::file_size(path + "-wal") >= 262144);
    }
    invoke(input, "busy");
    int status;
    CHECK(kill(pid, SIGKILL) == 0 && waitpid(pid, &status, 0) == pid && WIFSIGNALED(status));
    string h = invoke(input).at("handle");
    counts(h, position == 2, position == 2);
    CHECK(found(h, "once") == (position == 2));
    auto saved = invoke(writeBatch(h, "once", {send(1), step("out", {integer(1)})}));
    CHECK(saved.at("replay") == (position == 2));
    counts(h, 1, 1);
    release(h);
}

int main() {
    Sandbox tmp;
    for (int p = 0; p < 3; ++p)
        terminateAt(tmp.dir + std::to_string(p) + ".db", p);
    syncCases(tmp.dir);
    auto input = config(tmp.dir + "a.db");
    invoke(input, "abi", 2);
    auto secret = input;
    secret["encrypted"] = true;
    invoke(secret, "encryption_unavailable");
    CHECK(!fs::exists(tmp.dir + "a.db"));
    auto opened = invoke(input);
    CHECK(opened.at("engine") == "3.53.0" && opened.at("journal") == "wal");
    string h = opened.at("handle");
    string other = invoke(input).at("handle");
    auto wrong = input;
    wrong["scope"] = "dev/B";
    invoke(wrong, "incompatible");
    fs::create_symlink(tmp.dir + "a.db", tmp.dir + "alias.db");
    invoke(config(tmp.dir + "alias.db"), "alias");
    auto first = writeBatch(h, "fail", {send(1), step("out", {integer(2)})});
    invoke(first, "constraint");
    counts(other, 0, 0);
    CHECK(!found(other, "fail"));
    J batch = J::array();
    for (int i = 1; i <= 101; ++i)
        batch.push_back(send(i));
    batch.push_back(step("out", {integer(101)}));
    auto save = writeBatch(h, "save", batch);
    CHECK(!invoke(save).at("replay"));
    CHECK(invoke(save).at("replay"));
    invoke(writeBatch(h, "save", {send(102)}), "conflict");
    invoke(writeBatch(h, "condition", {send(102), step("change", {"changed", integer(1), integer(7)})}),
           "condition");
    counts(h, 101, 1);
    auto ack = writeBatch(h, "ack", {step("ack", {integer(101)})});
    invoke(ack);
    CHECK(invoke(ack).at("replay"));
    counts(h, 101, 0);
    auto list = readPage(h, "list", {integer(1000), integer(1000)});
    auto tiny = list;
    tiny["maxBytes"] = 2;
    invoke(tiny, "too_large");
    auto partial = list;
    partial["maxBytes"] = 150;
    auto limited = invoke(partial);
    CHECK(limited.at("rows").size() > 0 && limited.at("rows").size() < 50 && limited.at("more"));
    auto invalid = list;
    invalid["values"][0]["i"] = "9223372036854775808";
    invoke(invalid, "integer");
    int next = 101;
    for (int n : {50, 50, 1}) {
        auto page = invoke(list);
        CHECK(page.at("rows").size() == size_t(n) && page.at("more") == (n == 50));
        for (auto &row : page.at("rows"))
            CHECK(row == send(next--).at("values"));
        const auto &last = page.at("rows").back();
        list["values"] = {last.at(1), last.at(0)};
        if (next == 51)
            invoke(writeBatch(other, "new", {send(102)}));
    }
    CHECK(next == 0);
    auto slow = readPage(other, "huge");
    slow["timeoutMs"] = 1;
    invoke(slow, "timeout");
    slow["timeoutMs"] = 15000;
    slow["request"] = "cancel-me";
    auto reading = std::async(std::launch::async, [&] { invoke(slow, "cancelled"); });
    bool cancelled = false;
    for (int i = 0; i < 2000 && !cancelled; ++i) {
        std::this_thread::sleep_for(1ms);
        cancelled = invoke({{"op", "cancel"}, {"handle", other}, {"request", "cancel-me"}}).at("requested");
    }
    CHECK(cancelled);
    reading.get();
    std::vector<std::future<void>> workers;
    std::atomic<int> fresh{0};
    for (int i = 0; i < 12; ++i)
        workers.emplace_back(std::async(std::launch::async, [&] {
            if (!invoke(writeBatch(h, "race", {send(103)})).at("replay"))
                ++fresh;
        }));
    for (auto &worker : workers)
        worker.get();
    CHECK(fresh == 1);
    counts(h, 103, 0);
    auto snapshot = tmp.dir + "snapshot.db";
    J backup = {{"op", "backup"}, {"handle", h}, {"path", snapshot}};
    CHECK(invoke(backup).at("verified"));
    invoke(backup, "exists");
    invoke({{"op", "checkpoint"}, {"handle", h}});
    release(other);
    release(h);
    invoke(list, "stale");
    invoke(wrong, "scope");
    auto rebound = input;
    rebound["statements"]["send"]["sql"] = "INSERT OR REPLACE INTO msg VALUES(?,?,?,?,?,?)";
    string newHandle = invoke(rebound).at("handle");
    CHECK(newHandle != h);
    save["handle"] = newHandle;
    invoke(save, "conflict");
    counts(newHandle, 103, 0);
    release(newHandle);
    auto copy = invoke(config(snapshot)).at("handle").get<string>();
    counts(copy, 103, 0);
    CHECK(found(copy, "race"));
    release(copy);

    for (auto sql :
         {"COMMIT", "PRAGMA user_version=5", "DELETE FROM _jmdb_receipts", "ATTACH 'other.db' AS extra"}) {
        auto bad = input;
        bad["statements"]["evil"] = spec(sql);
        invoke(bad, "forbidden");
    }
    auto broken = input;
    broken["migrations"].push_back(J::array({"CREATE TABLE later(a)", "CREATE TABLE later(b)"}));
    invoke(broken, "sqlite");
    auto upgrade = input;
    upgrade["migrations"].push_back(J::array({"CREATE TABLE later(a)"}));
    auto migrated = invoke(upgrade);
    CHECK(migrated.at("schema") == 2);
    counts(migrated.at("handle"), 103, 0);
    release(migrated.at("handle"));
    invoke(input, "version");
    upgrade["migrations"][1][0] = "CREATE TABLE later(b)";
    invoke(upgrade, "version");
    std::cout << "PASS crash x3, exclusivity, isolation, atomicity, typed keyset pages, cancellation, "
                 "concurrency, backup and migration\n";
}
