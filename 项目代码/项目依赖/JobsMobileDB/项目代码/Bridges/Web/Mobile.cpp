#include "jmdb.h"
#include <emscripten/wasmfs.h>

// Each worker owns one instance. Calls run serially, including OPFS suspension.
static jmdb_result reply{};
jmdb_result webWrites(const char *, size_t);
extern "C" int mount_db() {
    auto backend = wasmfs_create_opfs_backend();
    return wasmfs_create_directory("/opfs", 0700, backend);
}
extern "C" jmdb_result *call_db(const char *input, size_t size) {
    // A zero prefix is reserved for length-prefixed Worker write frames.
    reply = size && !input[0] ? webWrites(input + 1, size - 1) : jmdb_call(JMDB_ABI, input, size);
    return &reply;
}
extern "C" void release_db() {
    jmdb_free(reply);
    reply = {};
}
