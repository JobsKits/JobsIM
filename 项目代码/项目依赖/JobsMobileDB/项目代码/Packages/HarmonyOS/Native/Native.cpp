#include "jmdb.h"
#include "jmdb_demo.h"
#include <cstring>
#ifdef JMDB_NODE_TEST
#include <node_api.h>
#else
#include <napi/native_api.h>
#endif
#include <atomic>
#include <memory>
#include <new>

namespace {
std::atomic<unsigned> active{0};
std::atomic<size_t> bytes{0};

struct Task {
    napi_async_work work = nullptr;
    napi_deferred promise = nullptr;
    std::unique_ptr<char[]> input;
    size_t size = 0;
    size_t reserved = 0;
    bool demo = false;
    jmdb_result result{};

    ~Task() {
        if (demo) {
            jmdb_demo_release(result.data);
        } else {
            jmdb_free(result);
        }
        bytes -= reserved;
        --active;
    }
};

napi_value failure(napi_env env, const char *message) {
    napi_throw_error(env, nullptr, message);
    return nullptr;
}

void run(napi_env, void *context) {
    auto *task = static_cast<Task *>(context);
    if (task->demo) {
        auto *result = jmdb_demo_run(task->input.get());
        task->result = {result, result ? std::strlen(result) : 0};
    } else {
        task->result = jmdb_call(JMDB_ABI, task->input.get(), task->size);
    }
    task->input.reset();
}

void complete(napi_env env, napi_status status, void *context) {
    std::unique_ptr<Task> task(static_cast<Task *>(context));
    if (!env) {
        return;
    }
    napi_delete_async_work(env, task->work);
    napi_value value = nullptr;
    const auto &result = task->result;
    if (status == napi_ok && result.data &&
        napi_create_string_utf8(env, result.data, result.size, &value) == napi_ok) {
        napi_resolve_deferred(env, task->promise, value);
    } else {
        napi_value message = nullptr;
        if (napi_create_string_utf8(env, "No result. Resolve by operation ID.",
                                    NAPI_AUTO_LENGTH, &message) == napi_ok &&
            napi_create_error(env, nullptr, message, &value) == napi_ok) {
            napi_reject_deferred(env, task->promise, value);
        }
    }
}

template <bool demo>
napi_value submit(napi_env env, napi_callback_info info) {
    size_t count = 2, size = 0;
    napi_value args[2]{};
    if (napi_get_cb_info(env, info, &count, args, nullptr, nullptr) != napi_ok ||
        count != 1 || napi_get_value_string_utf8(env, args[0], nullptr, 0, &size) != napi_ok ||
        !size || size > 1024 * 1024) {
        return failure(env, "Expected one request up to 1 MiB");
    }
    std::unique_ptr<Task> task(new (std::nothrow) Task{});
    if (!task) {
        return failure(env, "Allocation failed");
    }
    task->demo = demo;
    if (++active > 64) {
        return failure(env, "Bridge queue full");
    }
    task->reserved = size;
    if ((bytes += size) > 8 * 1024 * 1024) {
        return failure(env, "Bridge queue full");
    }
    task->input.reset(new (std::nothrow) char[size + 1]);
    if (!task->input ||
        napi_get_value_string_utf8(env, args[0], task->input.get(), size + 1, &task->size) != napi_ok ||
        task->size != size || std::memchr(task->input.get(), 0, size)) {
        return failure(env, "Request copy failed");
    }
    napi_value promise = nullptr, resource = nullptr;
    if (napi_create_string_utf8(env, "JobsMobileDB", NAPI_AUTO_LENGTH, &resource) != napi_ok ||
        napi_create_promise(env, &task->promise, &promise) != napi_ok ||
        napi_create_async_work(env, nullptr, resource, run, complete, task.get(), &task->work) != napi_ok) {
        return failure(env, "Could not allocate worker");
    }
    if (napi_queue_async_work(env, task->work) != napi_ok) {
        napi_delete_async_work(env, task->work);
        return failure(env, "Could not queue worker");
    }
    task.release();
    return promise;
}

napi_value init(napi_env env, napi_value exports) {
    napi_value call = nullptr;
    napi_value demo = nullptr;
    if (napi_create_function(env, "run", NAPI_AUTO_LENGTH, submit<true>, nullptr, &demo) != napi_ok ||
        napi_set_named_property(env, exports, "run", demo) != napi_ok ||
        napi_create_function(env, "call", NAPI_AUTO_LENGTH, submit<false>, nullptr, &call) != napi_ok ||
        napi_set_named_property(env, exports, "call", call) != napi_ok) {
        return failure(env, "Failed to export call");
    }
    return exports;
}
}

#ifdef JMDB_NODE_TEST
NAPI_MODULE(jmdb, init)
#else
static napi_module module = {1, 0, nullptr, init, "jmdb_demo", nullptr, {nullptr}};
extern "C" __attribute__((constructor)) void registerJobsMobileDB() {
    napi_module_register(&module);
}
#endif
