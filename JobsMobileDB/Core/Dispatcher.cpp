#include "Internal.hpp"
#include "jmdb.h"

#include <condition_variable>
#include <cstring>
#include <list>
#include <mutex>
#include <set>

namespace jmdb {
namespace {
struct Job : Request {
    string handle, token, sequence;
    size_t bytes = 0;
    int reader = -1;
    bool read = false, priority = false, started = false;
};

struct Store {
    Database db;
    std::mutex mutex;
    std::condition_variable changed;
    std::set<string> leases;
    std::list<Job *> jobs;
    size_t bytes = 0;
    bool writer = false, reading[2]{};
    unsigned streak = 0;

    // Only an independent sequence may overtake pending background work.
    bool eligible(Job &job) {
        if (job.read)
            return !reading[0] || !reading[1];
        if (writer)
            return false;
        Job *first = nullptr;
        for (auto *other : jobs) {
            if (other->read || other->started || other->cancelled)
                continue;
            if (!first)
                first = other;
            if (!other->priority || streak >= 4)
                continue;
            bool blocked = false;
            for (auto *ahead : jobs) {
                if (ahead == other)
                    break;
                if (!ahead->read && (ahead->sequence.empty() || ahead->sequence == other->sequence)) {
                    blocked = true;
                    break;
                }
            }
            if (!blocked)
                return other == &job;
        }
        return first == &job;
    }

    void finish(Job &job) {
        if (job.started) {
            if (job.read)
                reading[job.reader] = false;
            else
                writer = false;
        }
        jobs.remove(&job);
        bytes -= job.bytes;
        changed.notify_all();
    }

    Json run(const Json &input, const string &handle, size_t size) {
        auto start = Clock::now();
        const string op = field(input, "op");
        std::unique_lock<std::mutex> guard(mutex);
        require(leases.count(handle), "stale");
        if (op == "capabilities")
            return db.capabilities();
        if (op == "cancel") {
            auto token = field(input, "request");
            for (auto *other : jobs) {
                if (other->handle == handle && other->token == token) {
                    other->cancelled = true;
                    changed.notify_all();
                    return {{"requested", true}};
                }
            }
            return {{"requested", false}};
        }
        require(jobs.size() < 64 && bytes + size <= 8 * MiB, "queue_full");
        Job job;
        job.handle = handle;
        job.bytes = size;
        job.read = op == "read";
        if (op == "write" && input.contains("sequence")) {
            job.sequence = field(input, "sequence");
            job.priority = input.value("foreground", false);
        }
        if (input.contains("request")) {
            job.token = field(input, "request");
            for (auto *other : jobs)
                require(other->handle != handle || other->token != job.token, "duplicate_request");
        }
        int ms = number(input.value("timeoutMs", Json(5000)), 60000);
        job.deadline = start + std::chrono::milliseconds(ms);
        jobs.push_back(&job);
        bytes += size;
        try {
            auto until = std::min(job.deadline, start + std::chrono::seconds(5));
            changed.notify_all();
            require(changed.wait_until(guard, until, [&] { return job.cancelled || eligible(job); }), "timeout");
            job.check();
            require(Clock::now() < until, "timeout");
            if (job.read) {
                job.reader = reading[0] ? 1 : 0;
                reading[job.reader] = true;
            } else {
                writer = true;
                streak = job.priority ? std::min(streak + 1, 4u) : 0;
            }
            job.started = true;
            guard.unlock();
            auto begin = Clock::now();
            auto result = db.execute(input, job.reader, job);
            auto end = Clock::now();
            result["queueUs"] = std::chrono::duration_cast<std::chrono::microseconds>(begin - start).count();
            result["executeUs"] = std::chrono::duration_cast<std::chrono::microseconds>(end - begin).count();
            guard.lock();
            // A concurrent close cannot turn a confirmed commit into a rejection.
            require(op == "write" || leases.count(handle), "stale");
            finish(job);
            return result;
        } catch (...) {
            if (!guard.owns_lock())
                guard.lock();
            finish(job);
            throw;
        }
    }
};

std::mutex registry;
std::map<string, std::weak_ptr<Store>> paths;
std::map<string, std::shared_ptr<Store>> handles;
std::set<string> opening;

Json acquire(const Json &input) {
    require(!input.value("encrypted", false) && !input.contains("key") && !input.contains("keyRef") &&
                !input.contains("encryption"),
            "encryption_unavailable");
    for (auto &item : input.items())
        require(item.key() == "op" || item.key() == "path" || item.key() == "scope" ||
                item.key() == "migrations" || item.key() == "statements" || item.key() == "encrypted");
    const string path = canonical(field(input, "path", 4096));
    auto options = input;
    options.erase("path");
    const string identity = digest(options.dump());
    std::unique_lock<std::mutex> lock(registry);
    require(!opening.count(path), "busy");
    for (auto it = paths.begin(); it != paths.end();)
        if (it->second.expired())
            it = paths.erase(it);
        else
            ++it;
    auto store = paths[path].lock();
    if (store) {
        require(!store->leases.empty(), "busy");
        require(identity == store->db.identity, "incompatible");
    } else {
        store = std::make_shared<Store>();
        opening.insert(path);
        lock.unlock();
        try {
            store->db.initialize(path, input);
            store->db.identity = identity;
        } catch (...) {
            lock.lock();
            opening.erase(path);
            throw;
        }
        lock.lock();
        opening.erase(path);
        paths[path] = store;
    }
    std::lock_guard<std::mutex> guard(store->mutex);
    require(!store->db.failed, "reopen");
    string random(24, '\0');
    sqlite3_randomness(int(random.size()), random.data());
    string handle = digest(random);
    require(!handles.count(handle), "busy");
    auto result = store->db.capabilities();
    result["handle"] = handle;
    store->leases.insert(handle);
    handles.emplace(handle, store);
    return result;
}

Json dispatch(const Json &input, size_t size) {
    const string op = field(input, "op");
    if (op == "open")
        return acquire(input);
    string handle = field(input, "handle");
    std::unique_lock<std::mutex> lock(registry);
    auto it = handles.find(handle);
    require(it != handles.end(), "stale");
    auto store = it->second;
    if (op != "close") {
        lock.unlock();
        return store->run(input, handle, size);
    }
    handles.erase(it);
    std::unique_lock<std::mutex> guard(store->mutex);
    store->leases.erase(handle);
    lock.unlock();
    for (auto *job : store->jobs)
        if (job->handle == handle && (!job->started || job->read))
            job->cancelled = true;
    store->changed.notify_all();
    store->changed.wait(guard, [&] {
        for (auto *job : store->jobs)
            if (job->handle == handle)
                return false;
        return true;
    });
    return Json::object();
}

jmdb_result copy(const string &s) {
    auto data = static_cast<char *>(std::malloc(s.size()));
    if (!data)
        return {nullptr, 0};
    std::memcpy(data, s.data(), s.size());
    return {data, s.size()};
}
} // namespace
} // namespace jmdb

extern "C" jmdb_result jmdb_call(uint32_t abi, const char *json, size_t size) {
    using namespace jmdb;
    try {
        try {
            require(abi == JMDB_ABI, "abi");
            require(json && size && size <= MiB, "size");
            require(!std::memchr(json, 0, size));
            std::vector<std::set<string>> keys;
            auto input = Json::parse(json, json + size, [&](int depth, Json::parse_event_t event, Json &item) {
                require(depth <= 32, "depth");
                if (event == Json::parse_event_t::object_start)
                    keys.emplace_back();
                if (event == Json::parse_event_t::object_end)
                    keys.pop_back();
                if (event == Json::parse_event_t::key)
                    require(keys.back().insert(item.get<string>()).second);
                return true;
            });
            auto result = dispatch(input, size);
            result["ok"] = true;
            return copy(result.dump());
        } catch (const Error &error) {
            return copy(
                Json{{"ok", false}, {"error", error.code}, {"phase", error.phase}, {"sqlite", error.engine}}
                    .dump());
        } catch (const Json::exception &) {
            return copy(R"({"ok":false,"error":"invalid"})");
        }
    } catch (...) {
        return {nullptr, 0};
    }
}
extern "C" void jmdb_free(jmdb_result result) {
    std::free(result.data);
}
