#include "Support.hpp"
#include <sqlite3.h>
#include <chrono>
#include <fstream>

// Test-only access to the bundled engine. The host SQLite uses unprefixed names and a different file.
extern "C" {
int jmdb_sqlite3_open(const char *, sqlite3 **);
int jmdb_sqlite3_close(sqlite3 *);
int jmdb_sqlite3_exec(sqlite3 *, const char *, sqlite3_callback, void *, char **);
sqlite3_vfs *jmdb_sqlite3_vfs_find(const char *);
int jmdb_sqlite3_vfs_register(sqlite3_vfs *, int);
int jmdb_sqlite3_vfs_unregister(sqlite3_vfs *);
}

namespace {
J config(const string &path) {
    return {{"op", "open"}, {"scope", "upstream"}, {"path", path},
        {"migrations", J::array({J::array({
            "CREATE TABLE note(id INTEGER PRIMARY KEY, body TEXT NOT NULL)",
            "CREATE TABLE pending(id INTEGER PRIMARY KEY REFERENCES note)",
            "CREATE TABLE progress(n INTEGER NOT NULL)",
            "INSERT INTO progress VALUES(0)",
            "CREATE TABLE audit(id INTEGER PRIMARY KEY)",
            "CREATE TRIGGER logged AFTER INSERT ON note BEGIN INSERT INTO audit VALUES(new.id); END",
            "CREATE VIEW unsent AS SELECT id,body FROM note JOIN pending USING(id)"
        })})},
        {"statements", {
            {"add", spec("INSERT INTO note VALUES(?,?)", "it")},
            {"push", spec("INSERT INTO pending VALUES(?)", "i")},
            {"advance", spec("UPDATE progress SET n=? WHERE n=?", "ii")},
            {"state", spec("SELECT count(*), (SELECT count(*) FROM audit), (SELECT n FROM progress),"
                           "(SELECT count(*) FROM note) FROM unsent", "", "iiii")},
            {"list", spec("SELECT body FROM unsent ORDER BY id", "", "t")}
        }}};
}

J save(const string &h, int id) {
    return writeBatch(h, std::to_string(id), {
        step("add", {integer(id), "entry-" + std::to_string(id)}),
        step("push", {integer(id)}),
        step("advance", {integer(id), integer(id - 1)})
    });
}

void verify(const string &h, int expected) {
    auto n = integer(expected);
    CHECK(invoke(readPage(h, "state")).at("rows").at(0) == J::array({n, n, n, n}));
    auto rows = invoke(readPage(h, "list")).at("rows");
    for (int id = 1; id <= expected + 1; ++id) {
        bool found = invoke({{"op", "resolve"}, {"handle", h}, {"id", std::to_string(id)}}).at("found");
        CHECK(found == (id <= expected));
        if (found) CHECK(rows.at(id - 1) == J::array({"entry-" + std::to_string(id)}));
    }
}

// Simulate a legacy database with FTS5. The public migration API restricts virtual-table creation.
void installSearchFixture(const string &path) {
    sqlite3 *db = nullptr;
    CHECK(jmdb_sqlite3_open(path.c_str(), &db) == SQLITE_OK);
    CHECK(jmdb_sqlite3_exec(db, "CREATE VIRTUAL TABLE idx USING fts5(body);"
        "INSERT INTO idx(rowid,body) SELECT id,body FROM note", nullptr, nullptr, nullptr) == SQLITE_OK);
    CHECK(jmdb_sqlite3_close(db) == SQLITE_OK);
}

void verifySearch(const string &path) {
    sqlite3 *db = nullptr;
    CHECK(jmdb_sqlite3_open(path.c_str(), &db) == SQLITE_OK);
    int hits = 0;
    auto match = [](void *count, int, char **data, char **) {
        CHECK(string(data[0]) == "entry-1");
        ++*static_cast<int *>(count);
        return 0;
    };
    CHECK(jmdb_sqlite3_exec(db, "INSERT INTO idx(idx) VALUES('integrity-check');"
           "SELECT body FROM idx WHERE idx MATCH 'entry'", match, &hits, nullptr) == SQLITE_OK);
    CHECK(hits == 1);
    CHECK(jmdb_sqlite3_close(db) == SQLITE_OK);
}

void busyAndBackup(const string &dir) {
    auto primary = config(dir + "live.db");
    string handle = invoke(primary).at("handle");
    invoke(save(handle, 1));
    release(handle);
    installSearchFixture(dir + "live.db");
    handle = invoke(primary).at("handle").get<string>();

    // Only this fixture deliberately holds an uncoordinated writer to exercise SQLITE_BUSY.
    sqlite3 *maintenance = nullptr;
    CHECK(jmdb_sqlite3_open((dir + "live.db").c_str(), &maintenance) == SQLITE_OK);
    CHECK(jmdb_sqlite3_exec(maintenance, "BEGIN IMMEDIATE; INSERT INTO idx(idx) VALUES('integrity-check')",
                            nullptr, nullptr, nullptr) == SQLITE_OK);
    auto start = std::chrono::steady_clock::now();
    auto error = invoke(save(handle, 2), "busy");
    auto wait = std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - start);
    CHECK((error.at("sqlite").get<int>() & 255) == SQLITE_BUSY);
    CHECK(wait < std::chrono::seconds(5));
    verify(handle, 1);
    CHECK(jmdb_sqlite3_exec(maintenance, "ROLLBACK", nullptr, nullptr, nullptr) == SQLITE_OK);
    // A pinned read snapshot prevents the passive checkpoint from copying all new frames.
    CHECK(jmdb_sqlite3_exec(maintenance, "BEGIN; SELECT count(*) FROM note",
                            nullptr, nullptr, nullptr) == SQLITE_OK);
    CHECK(!invoke(save(handle, 2)).at("replay"));
    J checkpoint = {{"op", "checkpoint"}, {"handle", handle}};
    auto pinned = invoke(checkpoint);
    CHECK(pinned.at("flushed") < pinned.at("pages"));
    CHECK(jmdb_sqlite3_exec(maintenance, "ROLLBACK", nullptr, nullptr, nullptr) == SQLITE_OK);
    CHECK(jmdb_sqlite3_close(maintenance) == SQLITE_OK);
    auto drained = invoke(checkpoint);
    CHECK(drained.at("flushed") == drained.at("pages"));
    std::cout << "WAL pinned=" << pinned.at("flushed") << "/" << pinned.at("pages")
              << " released=" << drained.at("flushed") << "/" << drained.at("pages") << "\n";
    verify(handle, 2);
    std::cout << "DB-01 busy_ms=" << wait.count() << " visible=1 after_retry=2\n";

    const auto copy = dir + "snapshot.db";
    J backup = {{"op", "backup"}, {"path", copy}, {"handle", handle}};
    CHECK(invoke(backup).at("verified"));
    invoke(save(handle, 3));
    invoke(backup, "exists");
    verify(handle, 3);
    release(handle);
    auto restored = invoke(config(copy)).at("handle").get<string>();
    verify(restored, 2);
    CHECK(invoke(save(restored, 2)).at("replay"));
    invoke(save(restored, 3));
    verify(restored, 3);
    release(restored);
    verifySearch(copy);
    std::cout << "DB-04 independent_snapshot=2 trigger_after_restore=3 fts_hits=1\n";
}

void checkpointPressure(const string &path) {
    auto input = config(path);
    input["migrations"][0].push_back("CREATE TABLE ballast(b BLOB)");
    input["statements"]["fill"] = spec(
        "WITH RECURSIVE n(i) AS (VALUES(0) UNION ALL SELECT i+1 FROM n WHERE i<255) "
        "INSERT INTO ballast SELECT zeroblob(16384) FROM n");
    input["statements"]["size"] = spec("SELECT count(*) FROM ballast", "", "i");
    string h = invoke(input).at("handle");
    sqlite3 *reader = nullptr;
    CHECK(jmdb_sqlite3_open(path.c_str(), &reader) == SQLITE_OK);
    CHECK(jmdb_sqlite3_exec(reader, "BEGIN; SELECT count(*) FROM ballast", nullptr, nullptr, nullptr) == SQLITE_OK);
    J checkpoint = {{"op", "checkpoint"}, {"handle", h}};
    // Cross both the opportunistic and synchronous checkpoint thresholds.
    for (int i = 1; i <= 6; ++i) {
        auto write = writeBatch(h, "fill-" + std::to_string(i), {step("fill", J::array(), 256)});
        CHECK(!invoke(write).at("replay"));
        CHECK(invoke(write).at("replay"));
        auto result = invoke(checkpoint);
        CHECK(result.at("flushed") < result.at("pages"));
    }
    CHECK(jmdb_sqlite3_close(reader) == SQLITE_OK);
    auto drained = invoke(checkpoint);
    CHECK(drained.at("pages") >= 4608 && drained.at("flushed") == drained.at("pages"));
    invoke(writeBatch(h, "close-active", {step("fill", J::array(), 256)}));
    release(h);
    h = invoke(input).at("handle").get<string>();
    CHECK(invoke(readPage(h, "size")).at("rows")[0][0] == integer(1792));
    checkpoint["handle"] = h;
    CHECK(invoke(checkpoint).at("receipts") == "7");
    release(h);
    std::cout << "WAL automatic/explicit, pinned/released, close/reopen: " << drained << "\n";
}

// Wrap only the bundled VFS in this test process. Refuse one WAL write without filling a device.
sqlite3_vfs *base;
sqlite3_io_methods wal;
decltype(sqlite3_io_methods::xWrite) realWrite;
bool armed = false;
bool forceReadOnly = false;
int failures = 0;
int writeWal(sqlite3_file *file, const void *buf, int size, sqlite3_int64 offset) {
    if (armed) {
        armed = false;
        ++failures;
        return SQLITE_FULL;
    }
    return realWrite(file, buf, size, offset);
}

int openFile(sqlite3_vfs *, const char *path, sqlite3_file *file, int flags, int *out) {
    if (forceReadOnly && (flags & SQLITE_OPEN_MAIN_DB))
        flags = (flags & ~(SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE)) | SQLITE_OPEN_READONLY;
    int rc = base->xOpen(base, path, file, flags, out);
    if (rc == SQLITE_OK && (flags & SQLITE_OPEN_WAL)) {
        wal = *file->pMethods;
        realWrite = wal.xWrite;
        wal.xWrite = writeWal;
        file->pMethods = &wal;
    }
    return rc;
}

void full(const string &path) {
    base = jmdb_sqlite3_vfs_find(nullptr);
    CHECK(base);
    sqlite3_vfs wrapper = *base;
    wrapper.zName = "test-full";
    wrapper.xOpen = openFile;
    CHECK(jmdb_sqlite3_vfs_register(&wrapper, 1) == SQLITE_OK);
    auto input = config(path);
    string h = invoke(input).at("handle");
    invoke(save(h, 1));
    armed = true;
    auto error = invoke(save(h, 2), "unknown");
    CHECK(failures == 1 && error.at("sqlite") == SQLITE_FULL && error.at("phase") == "commit");
    release(h);
    forceReadOnly = true;
    auto refused = invoke(input, "permission");
    CHECK(refused.at("phase") == "open" && refused.at("sqlite") == SQLITE_READONLY);
    forceReadOnly = false;
    CHECK(jmdb_sqlite3_vfs_unregister(&wrapper) == SQLITE_OK);
    CHECK(jmdb_sqlite3_vfs_find(nullptr) == base);
    h = invoke(input).at("handle").get<string>();
    verify(h, 1);
    CHECK(!invoke(save(h, 2)).at("replay"));
    CHECK(invoke(save(h, 2)).at("replay"));
    verify(h, 2);
    release(h);
    std::cout << "DB-02 injected=SQLITE_FULL commit=unknown reopened=1 after_retry=2\n";
}

void coexist(const string &dir) {
    sqlite3 *host = nullptr;
    CHECK(sqlite3_open((dir + "host.db").c_str(), &host) == SQLITE_OK);
    CHECK(sqlite3_exec(host, "CREATE TABLE note(id); BEGIN; INSERT INTO note VALUES(1)",
                       nullptr, nullptr, nullptr) == SQLITE_OK);
    auto db = invoke(config(dir + "bundled.db"));
    CHECK(jmdb_sqlite3_open != sqlite3_open);
    auto h = db.at("handle").get<string>();
    invoke(save(h, 1));
    verify(h, 1);
    CHECK(sqlite3_exec(host, "COMMIT", nullptr, nullptr, nullptr) == SQLITE_OK);
    sqlite3_stmt *q = nullptr;
    CHECK(sqlite3_prepare_v2(host, "SELECT id FROM note", -1, &q, nullptr) == SQLITE_OK);
    CHECK(sqlite3_step(q) == SQLITE_ROW && sqlite3_column_int(q, 0) == 1);
    CHECK(sqlite3_step(q) == SQLITE_DONE && sqlite3_finalize(q) == SQLITE_OK);
    CHECK(sqlite3_close(host) == SQLITE_OK);
    release(h);
    std::cout << "DB-03 host=" << sqlite3_sourceid() << "\n      bundled=" << db.at("source") << "\n";
}

string contents(const string &path) {
    std::ifstream stream(path, std::ios::binary);
    CHECK(stream.good());
    return {std::istreambuf_iterator<char>(stream), std::istreambuf_iterator<char>()};
}

void requireEncryption(const string &dir) {
    auto path = dir + "plain.db";
    auto input = config(path);
    auto h = invoke(input).at("handle").get<string>();
    invoke(save(h, 1));
    release(h);
    auto before = contents(path);
    auto cipher = input;
    cipher["encrypted"] = true;
    invoke(cipher, "encryption_unavailable");
    CHECK(before == contents(path));
    cipher = config(dir + "encrypted.db");
    cipher["keyRef"] = "test-reference";
    invoke(cipher, "encryption_unavailable");
    CHECK(!fs::exists(dir + "encrypted.db") && !fs::exists(dir + "encrypted.db.owner"));
    h = invoke(input).at("handle").get<string>();
    verify(h, 1);
    release(h);
    std::cout << "DB-05 encryption_unavailable original_unchanged=1 no_target=1\n";
}
} // namespace

int main() {
    Sandbox tmp;
    busyAndBackup(tmp.dir);
    checkpointPressure(tmp.dir + "pressure.db");
    full(tmp.dir + "full.db");
    coexist(tmp.dir);
    requireEncryption(tmp.dir);
}
