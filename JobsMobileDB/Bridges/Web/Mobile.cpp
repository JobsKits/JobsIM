#include "jmdb.h"
#include <emscripten/wasmfs.h>

// Each worker owns one instance. Calls run serially, including OPFS suspension.
static jmdb_result reply{};
extern "C" int mount_db() {
    auto backend = wasmfs_create_opfs_backend();
    return wasmfs_create_directory("/opfs", 0700, backend);
}
extern "C" jmdb_result *call_db(const char *input, size_t size) {
    reply = jmdb_call(JMDB_ABI, input, size);
    return &reply;
}
extern "C" void release_db() {
    jmdb_free(reply);
    reply = {};
}
