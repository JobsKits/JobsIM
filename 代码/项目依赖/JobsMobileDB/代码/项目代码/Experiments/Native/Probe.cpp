#include "Probe.h"

#include <cstring>
#include <new>
#include <sqlite3.h>

static bool batch(const char *path, const uint8_t *data, size_t size, bool fail) {
    sqlite3 *db = nullptr;
    sqlite3_stmt *stmt = nullptr;
    bool ok = sqlite3_open(path, &db) == SQLITE_OK &&
              sqlite3_exec(db, "PRAGMA synchronous=FULL;BEGIN IMMEDIATE", nullptr, nullptr, nullptr) == SQLITE_OK &&
              sqlite3_prepare_v2(db, "INSERT INTO sample VALUES(?,?)", -1, &stmt, nullptr) == SQLITE_OK &&
              sqlite3_bind_blob(stmt, 2, data, int(size), SQLITE_STATIC) == SQLITE_OK;
    for (int i = 1; ok && i <= 101; ++i) {
        const int id = fail && i == 101 ? 1 : i;
        ok = sqlite3_bind_int(stmt, 1, id) == SQLITE_OK &&
             sqlite3_step(stmt) == SQLITE_DONE &&
             sqlite3_reset(stmt) == SQLITE_OK;
    }
    sqlite3_finalize(stmt);
    ok = ok && sqlite3_exec(db, "COMMIT", nullptr, nullptr, nullptr) == SQLITE_OK;
    if (!ok && db) {
        sqlite3_exec(db, "ROLLBACK", nullptr, nullptr, nullptr);
    }
    sqlite3_close(db);
    return ok;
}

Bytes probe(uint32_t abi, const uint8_t *data, size_t size, const char *path, int fail) {
    if (abi != 1 || !data || !size || size > (1 << 20)) {
        return {};
    }
    auto *copy = new (std::nothrow) uint8_t[size];
    if (!copy) {
        return {};
    }
    std::memcpy(copy, data, size);
    if (path && !batch(path, copy, size, fail)) {
        delete[] copy;
        return {};
    }
    return {copy, size};
}

void release_probe(Bytes result) {
    delete[] result.data;
}
