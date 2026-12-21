#include "Sync.hpp"
#include "Support.hpp"
#include <picosha2.h>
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
static void schedulingCases(const string &path, bool wide = false) {
    auto settings = config(path);
    settings["migrations"][0].push_back(
        "CREATE TABLE deferred(id INTEGER REFERENCES msg DEFERRABLE INITIALLY DEFERRED)");
    settings["statements"]["missing"] = spec("INSERT INTO deferred VALUES(65536)");
    string h = invoke(settings).at("handle");
    auto blocking = writeBatch(h, "blocking", {step("pause", J::array())});
    blocking["request"] = "gate";
    auto gate = std::async(std::launch::async, [&] { invoke(blocking, "cancelled"); });
    std::this_thread::sleep_for(20ms);
    // Queue enough neighbours to exercise both group commit and isolated rollback.
    std::atomic<int> ready{0}, grouped{0};
    std::vector<std::future<void>> work;
    auto request = [&](int i) {
        auto item = send(i);
        if (wide)
            item["values"][2] = string(70000, char('a' + i % 26));
        return writeBatch(h, "item-" + std::to_string(i), {item});
    };
    for (int i = 1; i <= 36; ++i) {
        work.emplace_back(std::async(std::launch::async, [&, i] {
            auto op = request(i);
            if (i == 9)
                op["steps"][0]["changes"] = 0;
            if (i == 17)
                op["steps"].push_back(step("missing", J::array()));
            ++ready;
            auto result = invoke(op, i == 9 ? "condition" : i == 17 ? "constraint" : "");
            CHECK(result.value("groupSize", 1) <= (wide ? 4 : 32));
            if (result.value("groupSize", 1) > 1)
                ++grouped;
        }));
    }
    while (ready < 36)
        std::this_thread::yield();
    std::this_thread::sleep_for(20ms);
    CHECK(invoke({{"op", "cancel"}, {"handle", h}, {"request", "gate"}}).at("requested"));
    gate.get();
    for (auto &item : work)
        item.get();
    CHECK(grouped > 0);
    counts(h, 34, 0);
    CHECK(!found(h, "blocking") && !found(h, "item-9") && !found(h, "item-17"));
    auto info = invoke({{"op", "checkpoint"}, {"handle", h}});
    CHECK(info.at("receipts") == "34");
    release(h);
    h = invoke(settings).at("handle");
    for (int i = 1; i <= 36; ++i) {
        auto replay = invoke(request(i));
        CHECK(replay.at("replay") == (i != 9 && i != 17));
    }
    counts(h, 36, 0);
    release(h);
}

static void expiryIsolation(const string &path) {
    auto cfg = config(path);
    string h = invoke(cfg).at("handle");
    auto hold = writeBatch(h, "hold", {step("pause", J::array())});
    hold["request"] = "gate";
    auto gate = std::async(std::launch::async, [&] { invoke(hold, "cancelled"); });
    std::this_thread::sleep_for(20ms);
    std::vector<std::future<J>> valid;
    std::future<J> slow;
    for (int i = 0; i < 12; ++i) {
        if (i == 6) {
            auto blocked = writeBatch(h, "expire", {step("pause", J::array())});
            blocked["timeoutMs"] = 160;
            slow = std::async(std::launch::async, [blocked] { return invoke(blocked, "timeout"); });
        }
        valid.emplace_back(std::async(std::launch::async, [&, i] {
            auto item = send(i + 1);
            item["values"][5] = i % 2 ? J(std::to_string(i)) : J(nullptr);
            return invoke(writeBatch(h, "ok-" + std::to_string(i), {item}));
        }));
    }
    std::this_thread::sleep_for(30ms);
    CHECK(invoke({{"op", "cancel"}, {"handle", h}, {"request", "gate"}}).at("requested"));
    gate.get();
    CHECK(slow.get().at("error") == "timeout");
    for (auto &done : valid)
        CHECK(!done.get().at("replay").get<bool>());
    release(h);
    h = invoke(cfg).at("handle");
    CHECK(!found(h, "expire") && !found(h, "hold"));
    counts(h, 12, 0);
    auto rows = invoke(readPage(h, "list", {integer(100), integer(100)})).at("rows");
    for (int i = 0; i < 12; ++i) {
        CHECK(found(h, "ok-" + std::to_string(i)));
        CHECK(rows.at(11 - i).at(5) == (i % 2 ? J(std::to_string(i)) : J(nullptr)));
    }
    release(h);
}

static void byteLimits(const string &path) {
    auto settings = config(path);
    settings["statements"]["echo"] = spec("SELECT ?1,?2,?3,?4,?5 UNION ALL SELECT ?1,?2,?3,?4,?5",
                                         "tibfT", "tibfT");
    string h = invoke(settings).at("handle");
    string text = "中文🍎\"\\";
    for (char c = 0; c < 32; ++c)
        text += c;
    J row = {text, integer(INT64_MIN), J{{"b", "00fe"}}, 1.25e-18, nullptr};
    auto query = readPage(h, "echo", row);
    auto one = J::array({row}), two = J::array({row, row});
    for (size_t n : {one.dump().size(), two.dump().size()}) {
        query["maxBytes"] = n;
        auto reply = invoke(query);
        CHECK(reply.at("rows").dump().size() == n);
        CHECK(reply.at("more") == (reply.at("rows").size() == 1));
        query["maxBytes"] = n - 1;
        if (n == one.dump().size())
            invoke(query, "too_large");
        else {
            reply = invoke(query);
            CHECK(reply.at("rows") == one && reply.at("more"));
        }
    }
    auto large = send(1);
    large["values"][2] = string(256 * 1024, 'x');
    auto batch = writeBatch(h, "large", {large});
    auto result = invoke(batch);
    CHECK(!result.at("replay"));
    release(h);
    h = invoke(settings).at("handle");
    batch["handle"] = h;
    auto replay = invoke(batch);
    CHECK(replay.at("replay") && replay.at("hash") == result.at("hash"));
    batch["steps"][0]["values"][2] = "changed";
    invoke(batch, "conflict");
    counts(h, 1, 0);
    release(h);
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

static void largeValues(const string &path) {
    auto cfg = config(path);
    string h = invoke(cfg).at("handle");
    const J signatures = {{"send", cfg.at("statements").at("send")}};
    std::vector<string> values{string(16383, 'a'), string(16384, 'b'), string(65535, 'c'),
                               string(65536, 'd'), string(1000000, 'x'), "消息🍎" + string(80000, 'e'),
                               string(70000, 'f') + string("\0\n\"\\", 4)};
    auto command = [&](int i) {
        auto item = send(i + 1);
        item["values"][2] = values.at(i);
        item["values"][5] = string("");
        item["extra"] = {{"nested", J::array({0.25, "", nullptr, false})}};
        return writeBatch(h, "wide-" + std::to_string(i), {item});
    };
    for (int i = 0; i < int(values.size()); ++i) {
        auto op = command(i);
        const auto expected = picosha2::hash256_hex_string(signatures.dump() + op.at("steps").dump());
        CHECK(invoke(op).at("hash") == expected);
        op["steps"][0]["values"][2].get_ref<string &>().back() = '!';
        invoke(op, "conflict");
    }
    auto malformed = [](const string &bytes) {
        auto r = jmdb_call(1, bytes.data(), bytes.size());
        CHECK(r.data);
        auto response = J::parse(r.data, r.data + r.size);
        jmdb_free(r);
        CHECK(response.at("error") == "invalid");
    };
    const auto raw = command(4).dump();
    const auto start = raw.find(values.at(4));
    CHECK(start != string::npos);
    malformed(raw.substr(0, raw.size() - 1) + R"(,"op":"write"})");
    for (char c : {'\n', '\0', char(0xff), '"', '\\'}) {
        auto bad = raw;
        bad[start + 50000] = c;
        malformed(bad);
    }
    release(h);
    h = invoke(cfg).at("handle");
    for (int i = 0; i < int(values.size()); ++i) {
        CHECK(invoke(command(i)).at("replay") == true);
        auto row = invoke(readPage(h, "list", {integer((i + 1) / 5), integer(i + 2)}, 1)).at("rows").at(0);
        CHECK(row.at(0) == integer(i + 1) && row.at(2) == values.at(i) && row.at(5) == "");
    }
    release(h);
    std::cout << "large values: canonical receipts, boundaries, UTF-8, escapes, invalid input, reopen\n";
}

static void initialRecovery(const string &dir) {
    auto good = config(dir + "retry.db");
    auto broken = good;
    broken["migrations"][0].push_back("CREATE TABLE msg(id)");
    invoke(broken, "sqlite");
    auto wrong = good;
    wrong["scope"] = "dev/B";
    invoke(wrong, "scope");
    auto invalid = good;
    invalid["statements"]["bad"] = spec("SELECT * FROM missing");
    invoke(invalid, "sqlite");
    string h = invoke(good).at("handle");
    counts(h, 0, 0);
    CHECK(!invoke(writeBatch(h, "after-retry", {send(1)})).at("replay"));
    release(h);
    h = invoke(good).at("handle").get<string>();
    CHECK(invoke(writeBatch(h, "after-retry", {send(1)})).at("replay"));
    counts(h, 1, 0);
    release(h);
    auto empty = dir + "empty.db";
    std::ofstream(empty).close();
    invoke(config(empty), "format");
    CHECK(fs::file_size(empty) == 0);
    std::cout << "initial recovery: migration + statement rollback, scope, retry, replay, empty untouched\n";
}

int main() {
    Sandbox tmp;
    for (int p = 0; p < 3; ++p)
        terminateAt(tmp.dir + std::to_string(p) + ".db", p);
    initialRecovery(tmp.dir);
    largeValues(tmp.dir + "wide.db");
    syncCases(tmp.dir);
    byteLimits(tmp.dir + "limits.db");
    schedulingCases(tmp.dir + "scheduling.db");
    schedulingCases(tmp.dir + "wide-scheduling.db", true);
    expiryIsolation(tmp.dir + "expiry.db");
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
    // Start the replay contenders together, even on a busy build host.
    std::promise<void> start;
    auto ready = start.get_future().share();
    std::atomic<int> waiting{0};
    for (int i = 0; i < 12; ++i)
        workers.emplace_back(std::async(std::launch::async, [&] {
            ++waiting;
            ready.wait();
            if (!invoke(writeBatch(h, "race", {send(103)})).at("replay"))
                ++fresh;
        }));
    while (waiting < 12)
        std::this_thread::yield();
    start.set_value();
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
