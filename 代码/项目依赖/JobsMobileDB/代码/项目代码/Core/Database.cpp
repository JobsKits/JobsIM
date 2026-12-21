#include "Internal.hpp"
#ifdef __APPLE__
#include <CommonCrypto/CommonDigest.h>
#else
#include <picosha2.h>
#endif
#include <algorithm>
#include <cerrno>
#include <cmath>
#include <cstring>
#include <fcntl.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>

namespace jmdb {
string digest(const string &text) {
#ifdef __APPLE__
    require(text.size() <= UINT32_MAX, "size");
    unsigned char bytes[CC_SHA256_DIGEST_LENGTH];
    require(CC_SHA256(text.data(), static_cast<CC_LONG>(text.size()), bytes) != nullptr);
    static constexpr char digits[] = "0123456789abcdef";
    string encoded;
    encoded.reserve(2 * sizeof(bytes));
    for (auto byte : bytes) {
        encoded.push_back(digits[byte >> 4]);
        encoded.push_back(digits[byte & 15]);
    }
    return encoded;
#else
    return picosha2::hash256_hex_string(text);
#endif
}

namespace {
void check(int rc, const char *phase = "execute") {
    if (rc == SQLITE_OK)
        return;
    const char *code = "sqlite";
    switch (rc & 255) {
    case SQLITE_LOCKED:
    case SQLITE_BUSY:
        code = "busy";
        break;
    case SQLITE_INTERRUPT:
        code = "interrupted";
        break;
    case SQLITE_PERM:
    case SQLITE_READONLY:
        code = "permission";
        break;
    case SQLITE_CANTOPEN:
        code = "cannot_open";
        break;
    case SQLITE_FULL:
        code = "full";
        break;
    case SQLITE_IOERR:
        code = "io";
        break;
    case SQLITE_CORRUPT:
    case SQLITE_NOTADB:
        code = "unverified";
        break;
    case SQLITE_AUTH:
        code = "forbidden";
        break;
    case SQLITE_CONSTRAINT:
        code = "constraint";
        break;
    case SQLITE_TOOBIG:
        code = "too_large";
        break;
    }
    throw Error{code, rc, phase};
}
void exec(sqlite3 *db, const char *sql) {
    check(sqlite3_exec(db, sql, nullptr, nullptr, nullptr));
}

// Only migrations may change the schema. Business SQL cannot forge receipts.
int authorize(void *ctx, int action, const char *a, const char *b, const char *, const char *) {
    const bool migration = ctx != nullptr;
    if (a && sqlite3_strnicmp(a, "_jmdb_", 6) == 0)
        return SQLITE_DENY;
    switch (action) {
    case SQLITE_SELECT:
    case SQLITE_READ:
    case SQLITE_RECURSIVE:
    case SQLITE_INSERT:
    case SQLITE_UPDATE:
    case SQLITE_DELETE:
        return SQLITE_OK;
    case SQLITE_FUNCTION:
        return b && sqlite3_stricmp(b, "load_extension") ? SQLITE_OK : SQLITE_DENY;
    case SQLITE_CREATE_INDEX:
    case SQLITE_CREATE_TABLE:
    case SQLITE_CREATE_TRIGGER:
    case SQLITE_DROP_INDEX:
    case SQLITE_DROP_TABLE:
    case SQLITE_DROP_TRIGGER:
    case SQLITE_CREATE_VIEW:
    case SQLITE_DROP_VIEW:
    case SQLITE_REINDEX:
        return migration && (!b || sqlite3_strnicmp(b, "_jmdb_", 6)) ? SQLITE_OK : SQLITE_DENY;
    case SQLITE_ALTER_TABLE:
        return migration && b && sqlite3_strnicmp(b, "_jmdb_", 6) ? SQLITE_OK : SQLITE_DENY;
    default:
        return SQLITE_DENY;
    }
}
struct Guard {
    sqlite3 *db;
    Guard(sqlite3 *db, bool migration = false) : db(db) {
        check(sqlite3_set_authorizer(db, authorize, migration ? this : nullptr));
    }
    ~Guard() {
        sqlite3_set_authorizer(db, nullptr, nullptr);
    }
};
struct Statement {
    sqlite3_stmt *s = nullptr;
    explicit Statement(sqlite3 *db, const string &sql) {
        const char *tail = nullptr;
        check(sqlite3_prepare_v2(db, sql.c_str(), -1, &s, &tail), "prepare");
        if (!s || sql.find('\0') != string::npos || *tail) {
            sqlite3_finalize(s);
            throw Error{"invalid_sql"};
        }
    }
    Statement(const Statement &) = delete;
    ~Statement() {
        sqlite3_finalize(s);
    }
    bool next() {
        int rc = sqlite3_step(s);
        if (rc == SQLITE_DONE)
            return false;
        if (rc == SQLITE_ROW)
            return true;
        check(rc);
        return false;
    }
    void text(int i, const string &str) {
        check(sqlite3_bind_text(s, i, str.data(), int(str.size()), SQLITE_TRANSIENT));
    }
    string str(int i = 0) {
        const auto *data = sqlite3_column_text(s, i);
        require(data, "unverified");
        return {reinterpret_cast<const char *>(data), size_t(sqlite3_column_bytes(s, i))};
    }
};
string scalar(sqlite3 *db, const char *sql) {
    Statement q(db, sql);
    require(q.next(), "unverified");
    return q.str();
}
void verify(sqlite3 *db) {
    require(scalar(db, "PRAGMA quick_check") == "ok" && !Statement(db, "PRAGMA foreign_key_check").next(),
            "unverified");
}
void settings(sqlite3 *db) {
    exec(db, "PRAGMA synchronous=FULL; PRAGMA foreign_keys=ON; PRAGMA trusted_schema=OFF;");
    require(scalar(db, "PRAGMA synchronous") == "2" && scalar(db, "PRAGMA foreign_keys") == "1", "durability");
#ifdef __APPLE__
    exec(db, "PRAGMA fullfsync=ON; PRAGMA checkpoint_fullfsync=ON;");
    require(scalar(db, "PRAGMA fullfsync") == "1" && scalar(db, "PRAGMA checkpoint_fullfsync") == "1",
            "durability");
#endif
}
struct Transaction {
    sqlite3 *db;
    std::atomic<bool> &failed;
    explicit Transaction(sqlite3 *db, std::atomic<bool> &failed) : db(db), failed(failed) {
        exec(db, "BEGIN IMMEDIATE");
    }
    ~Transaction() {
        if (!sqlite3_get_autocommit(db) && sqlite3_exec(db, "ROLLBACK", nullptr, nullptr, nullptr) != SQLITE_OK)
            failed = true;
    }
    void commit() {
        int rc = sqlite3_exec(db, "COMMIT", nullptr, nullptr, nullptr);
        if (rc != SQLITE_OK && sqlite3_get_autocommit(db)) {
            failed = true;
            throw Error{"unknown", rc, "commit"};
        }
        check(rc, "commit");
    }
};
void schema(sqlite3 *db, const Json &migrations, const string &scope, bool fresh) {
    if (fresh) {
        exec(db, "PRAGMA application_id=1246577730;"
                 "CREATE TABLE _jmdb_meta(scope TEXT NOT NULL,format INTEGER NOT NULL);"
                 "CREATE TABLE _jmdb_history(v INTEGER PRIMARY KEY,hash TEXT NOT NULL);"
                 "CREATE TABLE _jmdb_receipts(id TEXT PRIMARY KEY NOT NULL,hash TEXT NOT NULL) WITHOUT ROWID;");
        Statement init(db, "INSERT INTO _jmdb_meta VALUES(?,1)");
        init.text(1, scope);
        init.next();
    }
    Statement meta(db, "SELECT scope,format FROM _jmdb_meta");
    require(meta.next() && meta.str() == scope, "scope");
    require(meta.str(1) == "1" && !meta.next(), "format");
    int done = 0;
    Statement history(db, "SELECT v,hash FROM _jmdb_history ORDER BY v");
    while (history.next()) {
        require(size_t(done) < migrations.size() && sqlite3_column_int64(history.s, 0) == done + 1 &&
                    history.str(1) == digest(migrations.at(done).dump()),
                "version");
        ++done;
    }
    require(scalar(db, "PRAGMA user_version") == std::to_string(done), "version");
    for (size_t i = done; i < migrations.size(); ++i) {
        const auto &group = migrations.at(i);
        require(group.is_array() && !group.empty());
        for (const auto &sql : group) {
            Guard guard(db, true);
            Statement q(db, sql.get<string>());
            require(!sqlite3_column_count(q.s) && !sqlite3_bind_parameter_count(q.s), "migration");
            q.next();
        }
        Statement note(db, "INSERT INTO _jmdb_history VALUES(?,?)");
        check(sqlite3_bind_int(note.s, 1, int(i + 1)));
        note.text(2, digest(group.dump()));
        note.next();
        exec(db, ("PRAGMA user_version=" + std::to_string(i + 1)).c_str());
    }
    // Missing metadata must never be repaired by treating a damaged file as a new database.
    Statement receipts(db, "SELECT id,hash FROM _jmdb_receipts LIMIT 0");
}
void validate(Statement &q, const Json &spec) {
    const string args = spec.at("args"), cols = spec.at("cols");
    require(args.find_first_not_of("iItTfFbB") == string::npos &&
                cols.find_first_not_of("iItTfFbB") == string::npos &&
                sqlite3_bind_parameter_count(q.s) == int(args.size()) &&
                sqlite3_column_count(q.s) == int(cols.size()) && bool(sqlite3_stmt_readonly(q.s)) == !cols.empty(),
            "signature");
}
void bind(Statement &q, const Json &spec, const Json &values) {
    const string args = spec.at("args");
    require(values.is_array() && values.size() == args.size(), "signature");
    for (size_t n = 0; n < args.size(); ++n) {
        int i = int(n + 1);
        const auto &v = values.at(n);
        if (v.is_null() && std::isupper(args[n])) {
            check(sqlite3_bind_null(q.s, i));
            continue;
        }
        switch (std::tolower(args[n])) {
        case 'i': {
            require(v.size() == 1);
            string digits = field(v, "i", 20);
            char *end = nullptr;
            errno = 0;
            auto value = std::strtoll(digits.c_str(), &end, 10);
            require(!errno && !*end && std::to_string(value) == digits, "integer");
            check(sqlite3_bind_int64(q.s, i, value));
            break;
        }
        case 'f': {
            require(v.is_number());
            check(sqlite3_bind_double(q.s, i, v.get<double>()));
            break;
        }
        case 't': {
            // Input is immutable until the page or the entire group's statements
            // are finalized. Never borrow temporary IDs, receipts or decoded blobs.
            const auto &text = v.get_ref<const string &>();
            check(sqlite3_bind_text(q.s, i, text.data(), int(text.size()), SQLITE_STATIC));
            break;
        }
        case 'b': {
            require(v.size() == 1);
            const auto &hex = v.at("b").get_ref<const string &>();
            require(hex.size() % 2 == 0);
            string buf;
            buf.reserve(hex.size() / 2);
            for (size_t k = 0; k < hex.size(); k += 2) {
                auto digit = [](char c) {
                    if (c >= '0' && c <= '9')
                        return c - '0';
                    require(c >= 'a' && c <= 'f');
                    return 10 + c - 'a';
                };
                buf += char(digit(hex[k]) * 16 + digit(hex[k + 1]));
            }
            check(sqlite3_bind_blob(q.s, i, buf.c_str(), int(buf.size()), SQLITE_TRANSIENT));
            break;
        }
        }
    }
}
Json column(Statement &q, int i, char type) {
    int actual = sqlite3_column_type(q.s, i);
    if (actual == SQLITE_NULL && std::isupper(type))
        return nullptr;
    switch (std::tolower(type)) {
    case 't':
        require(actual == SQLITE_TEXT, "result_type");
        return q.str(i);
    case 'i':
        require(actual == SQLITE_INTEGER, "result_type");
        return Json{{"i", std::to_string(sqlite3_column_int64(q.s, i))}};
    case 'f':
        require(actual == SQLITE_FLOAT && std::isfinite(sqlite3_column_double(q.s, i)), "result_type");
        return sqlite3_column_double(q.s, i);
    default: {
        require(actual == SQLITE_BLOB, "result_type");
        const auto *data = static_cast<const unsigned char *>(sqlite3_column_blob(q.s, i));
        constexpr char digits[] = "0123456789abcdef";
        string hex;
        hex.reserve(size_t(sqlite3_column_bytes(q.s, i)) * 2);
        for (int n = sqlite3_column_bytes(q.s, i); n > 0; --n, ++data) {
            hex += digits[*data >> 4];
            hex += digits[*data & 15];
        }
        return Json{{"b", std::move(hex)}};
    }
    }
}

struct Progress {
    sqlite3 *db;
    Progress(sqlite3 *db, Request &request) : db(db) {
        request.check();
        sqlite3_progress_handler(
            db, 1000,
            [](void *data) -> int {
                auto &r = *static_cast<Request *>(data);
                return r.cancelled.load() || Clock::now() >= r.deadline;
            },
            &request);
    }
    ~Progress() {
        sqlite3_progress_handler(db, 0, nullptr, nullptr);
    }
};

// Count the compact UTF-8 JSON representation without serializing each cell twice.
int encodedBytes(const Json &value) {
    if (value.is_null())
        return 4;
    if (value.is_object())
        return 8 + int(value.front().get_ref<const string &>().size()); // {"i":"…"} or {"b":"…"}
    if (!value.is_string())
        return int(value.dump().size());
    const auto &text = value.get_ref<const string &>();
    int bytes = 2 + int(text.size());
    for (unsigned char c : text) {
        if (c == '"' || c == '\\' || c == '\b' || c == '\f' || c == '\n' || c == '\r' || c == '\t')
            ++bytes;
        else if (c < 0x20)
            bytes += 5;
    }
    return bytes;
}

Json page(Database &store, sqlite3 *db, const string &key, const Json &input, Request &request) {
    const Json &spec = store.statements.at(key);
    int limit = number(input.value("limit", Json(50)), 500);
    int budget = number(input.value("maxBytes", Json(MiB)), MiB);
    require(limit > 0 && budget > 0);
    const string cols = spec.at("cols");
    require(!cols.empty(), "signature");
    Guard guard(db);
    Statement q(db, spec.at("sql").get<string>());
    bind(q, spec, input.at("values"));
    Json rows = Json::array();
    budget -= 2; // The enclosing rows array.
    bool more = false;
    while (q.next()) {
        request.check();
        if (int(rows.size()) == limit) {
            more = true;
            break;
        }
        Json row = Json::array();
        int remaining = budget - 2 - int(!rows.empty());
        for (size_t i = 0; i < cols.size(); ++i) {
            const int index = int(i);
            int type = sqlite3_column_type(q.s, index);
            if (type == SQLITE_BLOB || type == SQLITE_TEXT) {
                int bytes = sqlite3_column_bytes(q.s, index);
                if (bytes > remaining / (type == SQLITE_BLOB ? 2 : 1)) {
                    remaining = -1;
                    break;
                }
            }
            auto value = column(q, index, cols[i]);
            remaining -= encodedBytes(value) + int(i != 0);
            if (remaining < 0)
                break;
            row.push_back(std::move(value));
        }
        if (remaining < 0) {
            require(!rows.empty(), "too_large");
            more = true;
            break;
        }
        budget = remaining;
        rows.push_back(std::move(row));
    }
    // Learn from actual work, so an indexed first page does not need a host hint.
    if (sqlite3_stmt_status(q.s, SQLITE_STMTSTATUS_FULLSCAN_STEP, 0) >= 4096 ||
        sqlite3_stmt_status(q.s, SQLITE_STMTSTATUS_VM_STEP, 0) >= 100000) {
        std::lock_guard<std::mutex> guard(store.scansMutex);
        store.scans.insert(key);
    }
    return {{"rows", std::move(rows)}, {"more", more}};
}

string receipt(sqlite3 *db, const string &id) {
    Statement q(db, "SELECT hash FROM _jmdb_receipts WHERE id=?");
    q.text(1, id);
    return q.next() ? q.str() : "";
}

// Match compact Json::dump byte for byte. The parser already validated UTF-8.
// Keep the library's encoding of keys, numbers, escaped text and all other leaves.
void appendReceipt(string &out, const Json &item) {
    if (item.is_structured()) {
        const bool object = item.is_object();
        out += object ? '{' : '[';
        for (auto it = item.begin(); it != item.end(); ++it) {
            if (it != item.begin())
                out += ',';
            if (object) {
                out += Json(it.key()).dump();
                out += ':';
            }
            appendReceipt(out, *it);
        }
        out += object ? '}' : ']';
        return;
    }
    if (item.is_string()) {
        const auto &text = item.get_ref<const string &>();
        if (text.size() >= 16384 && std::none_of(text.begin(), text.end(), [](unsigned char c) {
                return c < 0x20 || c == '"' || c == '\\';
            })) {
            out += '"';
            out += text;
            out += '"';
            return;
        }
    }
    out += item.dump();
}
} // namespace

string Database::writeHash(const Json &input) const {
    const auto &steps = input.at("steps");
    require(steps.is_array() && !steps.empty() && steps.size() <= 4096);
    // Rebinding an existing statement ID must not silently reuse its previous receipt.
    Json signatures = Json::object();
    size_t wideBytes = 0;
    for (const auto &step : steps) {
        const auto key = field(step, "stmt");
        if (!signatures.contains(key))
            signatures[key] = statements.at(key);
        if (steps.size() <= 8 && step.contains("values")) {
            for (const auto &value : step.at("values")) {
                if (value.is_string() && value.get_ref<const string &>().size() >= 16384)
                    wideBytes += value.get_ref<const string &>().size();
            }
        }
    }
    if (wideBytes) {
        auto encoded = signatures.dump();
        encoded.reserve(encoded.size() + wideBytes + 1024);
        appendReceipt(encoded, steps);
        return digest(encoded);
    }
    return digest(signatures.dump() + steps.dump());
}

namespace {
// Install one authorizer per transaction. Only the two fixed receipt statements
// are prepared before business SQL is allowed to enter the cache.
struct WritePolicy {
    sqlite3 *db;
    bool setup = true;
    explicit WritePolicy(sqlite3 *db) : db(db) {
        check(sqlite3_set_authorizer(db, [](void *ctx, int op, const char *a, const char *b,
                                            const char *schema, const char *source) {
            auto &policy = *static_cast<WritePolicy *>(ctx);
            if (policy.setup && !source && a && !std::strcmp(a, "_jmdb_receipts") &&
                (op == SQLITE_READ || op == SQLITE_INSERT))
                return SQLITE_OK;
            return authorize(nullptr, op, a, b, schema, source);
        }, this));
    }
    ~WritePolicy() {
        sqlite3_set_authorizer(db, nullptr, nullptr);
    }
};
struct WriteStatements {
    WritePolicy policy;
    Statement lookup, insert;
    std::map<string, std::unique_ptr<Statement>> business;
    explicit WriteStatements(sqlite3 *db)
        : policy(db), lookup(db, "SELECT hash FROM _jmdb_receipts WHERE id=?"),
          insert(db, "INSERT INTO _jmdb_receipts VALUES(?,?)") {
        policy.setup = false;
    }
};
Json applyWrite(Database &store, const Json &input, Request &request, WriteStatements &sql) {
    auto db = store.writer.db;
    string id = field(input, "id");
    const auto &steps = input.at("steps");
    // A rolled-back group may be retried in smaller pieces with identical input.
    if (request.preparedHash.empty())
        request.preparedHash = store.writeHash(input);
    const auto &hash = request.preparedHash;
    Json response = {{"state", "committed"}, {"replay", false}, {"hash", hash}};
    {
        Progress monitor(db, request);
        auto &query = sql.lookup;
        query.text(1, id);
        const auto old = query.next() ? query.str() : string{};
        check(sqlite3_reset(query.s));
        if (!old.empty()) {
            require(old == hash, "conflict");
            response["replay"] = true;
            return response;
        }
        {
            auto &prepared = sql.business;
            for (const auto &step : steps) {
                request.check();
                auto key = field(step, "stmt");
                const auto &spec = store.statements.at(key);
                require(spec.at("cols") == "", "signature");
                auto &q = prepared[key];
                if (!q)
                    q = std::make_unique<Statement>(db, spec.at("sql").get<string>());
                check(sqlite3_reset(q->s));
                bind(*q, spec, step.at("values"));
                require(!q->next(), "signature");
                if (step.contains("changes"))
                    require(sqlite3_changes64(db) == number(step.at("changes"), INT32_MAX), "condition");
            }
        }
        auto &record = sql.insert;
        check(sqlite3_reset(record.s));
        record.text(1, id);
        record.text(2, hash);
        record.next();
    }
    request.check();
    return response;
}
Json write(Database &store, const Json &input, Request &request) {
    Transaction tx(store.writer.db, store.failed);
    Json response;
    {
        WriteStatements sql(store.writer.db);
        response = applyWrite(store, input, request, sql);
    }
    if (response.at("replay").get<bool>())
        return response;
    auto start = Clock::now();
    tx.commit();
    response["commitUs"] = std::chrono::duration_cast<std::chrono::microseconds>(Clock::now() - start).count();
    return response;
}
void backup(sqlite3 *source, const string &path, Request &request) {
    Ownership destination;
    require(destination.acquire(path), "exists");
    {
        Connection out;
        out.open(path);
        settings(out.db);
        auto *copy = sqlite3_backup_init(out.db, "main", source, "main");
        if (!copy)
            throw Error{"backup", sqlite3_errcode(out.db), "backup"};
        int rc;
        do {
            rc = sqlite3_backup_step(copy, 128);
        } while (rc == SQLITE_OK && !request.cancelled && Clock::now() < request.deadline);
        check(sqlite3_backup_finish(copy), "backup");
        request.check();
        if (rc != SQLITE_DONE)
            check(rc, "backup");
    }
    // Verification may scan the entire copy. Release the WAL snapshot first
    // so it cannot keep new writes pinned for the duration of quick_check.
    string scope, version, receipts;
    {
        Progress original(source, request);
        scope = scalar(source, "SELECT scope FROM _jmdb_meta");
        version = scalar(source, "PRAGMA user_version");
        receipts = scalar(source, "SELECT count(*) FROM _jmdb_receipts");
    }
    exec(source, "ROLLBACK");
    Connection reopen;
    reopen.open(path, true);
    Progress verification(reopen.db, request);
    verify(reopen.db);
    require(scope == scalar(reopen.db, "SELECT scope FROM _jmdb_meta") &&
                version == scalar(reopen.db, "PRAGMA user_version") &&
                receipts == scalar(reopen.db, "SELECT count(*) FROM _jmdb_receipts"),
            "unverified");
    request.check();
}
} // namespace

string canonical(const string &path) {
    require(path.front() == '/' && path.size() > 3 && path.substr(path.size() - 3) == ".db", "path");
    const auto slash = path.rfind('/');
    char *parent = realpath(path.substr(0, slash + 1).c_str(), nullptr);
    require(parent, "path");
    string dir(parent);
    free(parent);
    return dir + path.substr(slash);
}
Ownership::~Ownership() {
    if (fd >= 0)
        ::close(fd);
}
bool Ownership::acquire(const string &path) {
#ifndef __EMSCRIPTEN__
    fd = ::open((path + ".owner").c_str(), O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0600);
    require(fd >= 0, "permission");
    require(flock(fd, LOCK_EX | LOCK_NB) == 0, "busy");
#endif
    struct stat st{};
    if (lstat(path.c_str(), &st) == 0) {
        require(S_ISREG(st.st_mode) && st.st_nlink == 1, "alias");
        return false;
    }
    require(errno == ENOENT, "permission");
    for (const char *suffix : {"-wal", "-shm", "-journal"})
        require(lstat((path + suffix).c_str(), &st) != 0 && errno == ENOENT, "unverified");
    int file = ::open(path.c_str(), O_RDWR | O_CREAT | O_EXCL, 0600);
    require(file >= 0, errno == ENOSPC ? "full" : "permission");
    ::close(file);
    return true;
}

void Connection::open(const string &path, bool readOnly) {
    int flags = (readOnly ? SQLITE_OPEN_READONLY : SQLITE_OPEN_READWRITE) | SQLITE_OPEN_NOFOLLOW;
    check(sqlite3_open_v2(path.c_str(), &db, flags, nullptr), "open");
    // SQLite may silently fall back to a read-only descriptor on a writable open.
    if (!readOnly && sqlite3_db_readonly(db, "main") != 0)
        throw Error{"permission", SQLITE_READONLY, "open"};
    sqlite3_extended_result_codes(db, 1);
    sqlite3_busy_timeout(db, 250);
    sqlite3_limit(db, SQLITE_LIMIT_LENGTH, int(MiB * 2));
    sqlite3_limit(db, SQLITE_LIMIT_COLUMN, 128);
    check(sqlite3_db_config(db, SQLITE_DBCONFIG_DEFENSIVE, 1, nullptr));
}
#ifndef __EMSCRIPTEN__
Checkpoints::~Checkpoints() {
    if (!worker.joinable())
        return;
    {
        std::lock_guard<std::mutex> guard(wakeMutex);
        stopping = true;
    }
    wake.notify_one();
    worker.join();
}

void Checkpoints::consume(const string &path) {
    try {
        Connection copy;
        copy.open(path);
        settings(copy.db);
        require(scalar(copy.db, "PRAGMA journal_mode") == "wal", "durability");
        for (;;) {
            {
                std::unique_lock<std::mutex> guard(wakeMutex);
                wake.wait(guard, [&] { return pending || stopping; });
                if (stopping)
                    return;
                pending = false;
            }
            std::lock_guard<std::mutex> guard(running);
            int rc = sqlite3_wal_checkpoint_v2(copy.db, "main", SQLITE_CHECKPOINT_PASSIVE, nullptr, nullptr);
            if (rc != SQLITE_BUSY)
                check(rc, "checkpoint");
        }
    } catch (...) {
        fallback = true;
    }
}

int Checkpoints::committed(void *context, sqlite3 *writer, const char *, int frames) noexcept {
    auto &self = *static_cast<Checkpoints *>(context);
    // This hook runs after durable commit. A checkpoint failure must not turn
    // that success into a retryable write failure.
    if (frames < 1000) {
        self.scheduled = 0;
        return SQLITE_OK;
    }
    // Long reads can pin the WAL. Do not repeat a futile checkpoint on
    // every commit. A reset starts another cycle even with a large first batch.
    constexpr int interval = 256, highWater = 4096;
    if (frames >= self.scheduled && frames - self.scheduled < interval)
        return SQLITE_OK;
    self.scheduled = frames;
    try {
        // Give an in-flight checkpoint two scheduling intervals to catch up.
        // Keep synchronous help for a failed worker or sustained backlog.
        if (self.fallback || frames >= highWater) {
            std::unique_lock<std::mutex> guard(self.running, std::defer_lock);
            if (self.fallback || frames >= highWater + 2 * interval)
                guard.lock();
            else
                guard.try_lock();
            if (guard.owns_lock()) {
                sqlite3_wal_checkpoint_v2(writer, "main", SQLITE_CHECKPOINT_PASSIVE, nullptr, nullptr);
                return SQLITE_OK;
            }
        }
        if (!self.worker.joinable())
            self.worker = std::thread(&Checkpoints::consume, &self, string(sqlite3_db_filename(writer, "main")));
        {
            std::lock_guard<std::mutex> guard(self.wakeMutex);
            self.pending = true;
        }
        self.wake.notify_one();
    } catch (...) {
        self.fallback = true;
    }
    return SQLITE_OK;
}
#endif

void Database::initialize(const string &path, const Json &input) {
    const auto &migrations = input.at("migrations");
    require(migrations.is_array() && !migrations.empty());
    scope = digest(field(input, "scope", 512));
    statements = input.at("statements");
    require(statements.is_object() && !statements.empty());
    bool fresh = lock.acquire(path);
    file = path;
    writer.open(path);
    auto db = writer.db;
    if (!fresh) {
        require(scalar(db, "PRAGMA application_id") == "1246577730", "format");
        require(scalar(db, "SELECT scope FROM _jmdb_meta") == scope, "scope");
    }
    settings(db);
#ifndef __EMSCRIPTEN__
    require(scalar(db, "PRAGMA journal_mode=WAL") == "wal", "durability");
    exec(db, "PRAGMA cache_size=-4096");
    if (fresh) {
        // Persist an identifiable, scoped version-zero database first. A bad
        // initial migration can then roll back and retry without deleting files.
        Transaction bootstrap(db, failed);
        schema(db, Json::array(), scope, true);
        bootstrap.commit();
        fresh = false;
    }
#else
    // Larger pages reduce synchronous OPFS calls for large messages. Existing
    // databases keep their original page size without a rewrite.
    if (fresh)
        exec(db, "PRAGMA page_size=16384");
    require(scalar(db, "PRAGMA journal_mode=DELETE") == "delete", "durability");
#endif
    Transaction tx(db, failed);
    schema(db, migrations, scope, fresh);
    for (auto &item : statements.items()) {
        require(!item.key().empty() && item.key().size() <= 128);
        Guard guard(db);
        Statement q(db, field(item.value(), "sql", MiB));
        validate(q, item.value());
    }
    tx.commit();
    version = int(migrations.size());
#ifndef __EMSCRIPTEN__
    sqlite3_wal_hook(db, Checkpoints::committed, &checkpoints);
#endif
    for (auto &reader : readers) {
        reader.open(path, true);
        settings(reader.db);
#ifndef __EMSCRIPTEN__
        require(scalar(reader.db, "PRAGMA journal_mode") == "wal", "durability");
#endif
    }
}
Json Database::capabilities() const {
    return {{"abi", 1},
            {"version", "0.1.0-dev"},
            {"engine", sqlite3_libversion()},
            {"source", sqlite3_sourceid()},
            {"schema", version},
            {"format", 1},
#ifdef __EMSCRIPTEN__
            {"journal", "delete"},
#else
            {"journal", "wal"},
#endif
            {"synchronous", "FULL"},
            {"encrypted", false},
            {"foreignKeys", true}};
}
bool Database::isScan(const string &statement) {
    std::lock_guard<std::mutex> guard(scansMutex);
    return scans.count(statement) != 0;
}

void Database::writeTogether(const std::vector<Write *> &group) {
    // A failed preparation must not let one request poison its neighbours.
    // Split only after a known rollback, never after COMMIT.
    require(!failed, "reopen");
    require(group.size() > 1);
    bool committing = false;
    try {
        Transaction tx(writer.db, failed);
        {
            WriteStatements sql(writer.db);
            for (auto *item : group) {
                item->check();
                item->result = applyWrite(*this, *item->input, *item, sql);
                item->result["groupSize"] = group.size();
                int deferred = 0, unused = 0;
                check(sqlite3_db_status(writer.db, SQLITE_DBSTATUS_DEFERRED_FKS, &deferred, &unused, 0));
                require(!deferred, "constraint");
            }
        }
        for (auto *item : group)
            item->check();
        committing = true;
        const auto start = Clock::now();
        tx.commit();
        auto us = std::chrono::duration_cast<std::chrono::microseconds>(Clock::now() - start).count();
        for (auto *item : group)
            if (!item->result.at("replay").get<bool>())
                item->result["commitUs"] = us;
        return;
    } catch (...) {
        if (failed)
            throw Error{"unknown"};
        if (committing)
            throw;
    }
    // Rollback is confirmed. Discard expired work before splitting, so a single
    // timeout does not force every live neighbour through extra commits.
    std::vector<Write *> live;
    live.reserve(group.size());
    for (auto *item : group) {
        try {
            item->check();
            live.push_back(item);
        } catch (const Error &) {
            item->failure = std::current_exception();
        }
    }
    // Retry the remaining group intact only when it has strictly shrunk.
    auto middle = live.size() < group.size() ? live.end() : live.begin() + live.size() / 2;
    std::vector<Write *> left(live.begin(), middle), right(middle, live.end());
    for (auto *part : {&left, &right}) {
        if (part->empty())
            continue;
        try {
            if (part->size() > 1) {
                writeTogether(*part);
            } else {
                auto *item = part->front();
                item->result = execute(*item->input, -1, *item);
            }
        } catch (...) {
            for (auto *item : *part)
                item->failure = std::current_exception();
        }
    }
}

Json Database::execute(const Json &input, int reader, Request &request) {
    try {
        require(!failed, "reopen");
        request.check();
        const string op = field(input, "op");
        if (op == "read") {
            auto db = readers[reader].db;
            Progress monitor(db, request);
            return page(*this, db, field(input, "stmt"), input, request);
        }
        if (op == "write")
            return write(*this, input, request);
        if (op == "resolve") {
            auto hash = receipt(writer.db, field(input, "id"));
            return {{"found", !hash.empty()}, {"hash", hash}};
        }
        if (op == "backup") {
            // Pin one WAL snapshot for both the copy and the receipt comparison.
            Connection snapshot;
            snapshot.open(file, true);
            settings(snapshot.db);
            exec(snapshot.db, "BEGIN");
            scalar(snapshot.db, "SELECT scope FROM _jmdb_meta");
            backup(snapshot.db, canonical(field(input, "path", 4096)), request);
            return {{"verified", true}};
        }
        if (op == "checkpoint") {
            int pages = 0, flushed = 0;
#ifndef __EMSCRIPTEN__
            std::lock_guard<std::mutex> guard(checkpoints.running);
#endif
            check(sqlite3_wal_checkpoint_v2(writer.db, "main", SQLITE_CHECKPOINT_PASSIVE, &pages, &flushed));
            return {{"pages", pages}, {"flushed", flushed},
                    {"receipts", scalar(writer.db, "SELECT count(*) FROM _jmdb_receipts")},
                    {"databasePages", scalar(writer.db, "PRAGMA page_count")}};
        }
        throw Error{"invalid"};
    } catch (const Error &e) {
        if (failed)
            throw Error{"unknown", e.engine, e.phase};
        if (e.engine == SQLITE_INTERRUPT)
            request.check();
        throw;
    }
}
} // namespace jmdb
