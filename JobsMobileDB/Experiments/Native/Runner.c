#include "Probe.h"

#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <sqlite3.h>

#define CHECK(expr) do { if (!(expr)) { fprintf(stderr, "failed at %d: %s\n", __LINE__, #expr); return 1; } } while (0)

static uint64_t ns(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return 1000000000ULL * t.tv_sec + t.tv_nsec;
}

int main(int argc, char **argv) {
    CHECK(argc == 2);
    const char *path = argv[1];
    const int fd = open(path, O_RDWR | O_CREAT | O_EXCL, 0600);
    CHECK(fd >= 0);
    close(fd);

    sqlite3 *db = NULL;
    sqlite3_stmt *stmt = NULL;
    uint8_t data[4096];
    for (size_t i = 0; i < sizeof(data); ++i) data[i] = (uint8_t)(i * 31 + 17);
    CHECK(sqlite3_open(path, &db) == SQLITE_OK);
    CHECK(sqlite3_exec(db, "PRAGMA journal_mode=WAL;CREATE TABLE sample(id INTEGER PRIMARY KEY,body BLOB)", NULL, NULL, NULL) == SQLITE_OK);
    CHECK(sqlite3_close(db) == SQLITE_OK);
    CHECK(probe(2, data, sizeof(data), NULL, 0).data == NULL);
    CHECK(probe(1, data, sizeof(data), path, 1).data == NULL);
    CHECK(sqlite3_open(path, &db) == SQLITE_OK);
    CHECK(sqlite3_prepare_v2(db, "SELECT count(*) FROM sample", -1, &stmt, NULL) == SQLITE_OK);
    CHECK(sqlite3_step(stmt) == SQLITE_ROW && sqlite3_column_int(stmt, 0) == 0);
    CHECK(sqlite3_finalize(stmt) == SQLITE_OK && sqlite3_close(db) == SQLITE_OK);
    Bytes result = probe(1, data, sizeof(data), path, 0);
    CHECK(result.size == sizeof(data) && memcmp(result.data, data, sizeof(data)) == 0);
    release_probe(result);
    CHECK(sqlite3_open(path, &db) == SQLITE_OK);
    CHECK(sqlite3_prepare_v2(db, "SELECT id,body FROM sample WHERE id<? ORDER BY id DESC LIMIT 50", -1, &stmt, NULL) == SQLITE_OK);
    int next = 102;
    for (int page = 0; page < 3; ++page) {
        CHECK(sqlite3_bind_int(stmt, 1, next) == SQLITE_OK);
        int rc, n = 0;
        while ((rc = sqlite3_step(stmt)) == SQLITE_ROW) {
            CHECK(sqlite3_column_int(stmt, 0) == --next);
            CHECK(sqlite3_column_bytes(stmt, 1) == sizeof(data));
            CHECK(memcmp(sqlite3_column_blob(stmt, 1), data, sizeof(data)) == 0);
            ++n;
        }
        CHECK(rc == SQLITE_DONE && n == (page == 2 ? 1 : 50));
        CHECK(sqlite3_reset(stmt) == SQLITE_OK);
    }
    CHECK(next == 1 && sqlite3_finalize(stmt) == SQLITE_OK && sqlite3_close(db) == SQLITE_OK);
    CHECK(unlink(path) == 0);
    unsigned sum = 0;
    printf("SQLite %s rollback=0 committed=101 page=50+50+1 copy_ns_per_4096B=", sqlite3_libversion());
    for (int round = -1; round < 7; ++round) {
        uint64_t start = ns();
        for (int i = 0; i < 100000; ++i) {
            Bytes bytes = probe(1, data, sizeof(data), NULL, 0);
            CHECK(bytes.size == sizeof(data) && bytes.data != data);
            sum += bytes.data[i % sizeof(data)];
            release_probe(bytes);
        }
        if (round >= 0) printf("%s%.2f", round ? "," : "", (ns() - start) / 100000.0);
    }
    printf(" sum=%u\n", sum);
    return 0;
}
