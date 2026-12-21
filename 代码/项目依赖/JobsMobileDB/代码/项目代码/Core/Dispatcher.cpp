#include "Internal.hpp"
#include "jmdb.h"

#include <condition_variable>
#include <cstring>
#include <list>
#include <mutex>
#include <set>
#include <string_view>

namespace jmdb {
namespace {
// A large plain ASCII value needs no unescaping. Let the usual parser check
// the complete structure and restore that value by token position, never by
// matching a magic string supplied by a caller.
struct PlainValue {
    size_t token = 0;
    std::string_view text;
    string compact;

    void locate(std::string_view json) {
        constexpr size_t minimum = 64 * 1024;
        size_t offset = 0, index = 0;
        while (offset + minimum < json.size()) {
            const auto quote = json.find('"', offset);
            if (quote == string::npos)
                return;
            const auto end = json.find('"', quote + 1);
            if (end == string::npos)
                return;
            const auto value = json.substr(quote + 1, end - quote - 1);
            // An escape can change quote pairing. Fall back to the full parser.
            if (value.find('\\') != string::npos)
                return;
            ++index;
            offset = end + 1;
            if (value.size() < minimum)
                continue;
            const auto next = json.find_first_not_of(" \n\r\t", offset);
            if (next == string::npos || json[next] == ':')
                return;
            for (unsigned char c : value)
                if (c < 0x20 || c >= 0x80)
                    return;
            token = index;
            text = value;
            compact.reserve(json.size() - value.size());
            compact.append(json.data(), quote + 1);
            compact.append(json.data() + end, json.size() - end);
            return;
        }
    }
};

struct Job : Write {
    string handle, token, sequence;
    size_t bytes = 0;
    int reader = -1;
    bool read = false, priority = false, started = false;
    bool scan = false, backup = false, small = false, wideReady = false, completed = false;
    Clock::time_point start, until;
};

struct Store {
    Database db;
    std::mutex mutex;
    std::condition_variable changed;
    std::condition_variable filled;
    Clock::time_point burstUntil{};
    static constexpr size_t groupLimit = 32;
    size_t burstTarget = groupLimit;
    Job *collecting = nullptr;
    bool firstSmallWrite = true;
    std::set<string> leases;
    std::list<Job *> jobs;
    size_t bytes = 0;
    bool writer = false, reading[2]{};
    bool scanning = false, copying = false;
    unsigned streak = 0;

    // Only an independent sequence may overtake pending background work.
    bool eligible(Job &job) {
        if (job.backup)
            return !copying;
        if (job.read)
            return (!job.scan || !scanning) && (!reading[0] || !reading[1]);
        if (writer)
            return false;
        Job *first = nullptr;
        for (auto *other : jobs) {
            if (other->read || other->backup || other->started || other->cancelled)
                continue;
            if (!first)
                first = other;
            if (!other->priority || streak >= 4)
                continue;
            bool blocked = false;
            for (auto *ahead : jobs) {
                if (ahead == other)
                    break;
                if (!ahead->read && !ahead->backup && (ahead->sequence.empty() || ahead->sequence == other->sequence)) {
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
            if (job.backup)
                copying = false;
            else if (job.read) {
                reading[job.reader] = false;
                if (job.scan)
                    scanning = false;
            } else
                writer = false;
        }
        jobs.remove(&job);
        bytes -= job.bytes;
        changed.notify_all();
    }

    bool stopsBurst(const Job &leader, const Job &next) const {
        return !next.small || next.cancelled || next.handle != leader.handle ||
               next.priority != leader.priority || next.sequence != leader.sequence ||
               next.until <= burstUntil + std::chrono::milliseconds(2);
    }

    // A burst of writers often resubmits just after the preceding commit. Share
    // one bounded window, measured from completion, never from each arrival.
    void collectBurst(Job &job, std::unique_lock<std::mutex> &guard) {
        if (!job.small)
            return;
        // On a cold store the first durable commit can hold up the whole burst.
        // Charge this one-off window to the original arrival, including lock time.
        if (firstSmallWrite) {
            firstSmallWrite = false;
            burstUntil = job.start + std::chrono::microseconds(300);
        }
        if (jobs.size() >= burstTarget || Clock::now() >= burstUntil || stopsBurst(job, job))
            return;
        writer = true;
        collecting = &job;
        try {
            filled.wait_until(guard, burstUntil, [&] {
                if (jobs.size() >= burstTarget)
                    return true;
                for (auto *next : jobs)
                    if (stopsBurst(job, *next))
                        return true;
                return false;
            });
        } catch (...) {
            collecting = nullptr;
            writer = false;
            throw;
        }
        collecting = nullptr;
        writer = false;
        job.check();
        require(Clock::now() < job.until, "timeout");
    }

    // Large writes use only already prepared peers, never waiting to fill a group.
    std::vector<Write *> neighbours(Job &job) {
        std::vector<Write *> group;
        if (!job.small && !job.wideReady)
            return group;
        const size_t maxItems = job.small ? groupLimit : 4;
        const size_t maxBytes = job.small ? 256 * 1024 : 4 * MiB;
        size_t inputBytes = 0, steps = 0;
        for (auto *next : jobs) {
            if (next->read || next->backup)
                continue;
            if ((group.empty() && next != &job) || !(job.small ? next->small : next->wideReady) ||
                next->started || next->cancelled ||
                next->handle != job.handle || next->sequence != job.sequence || next->priority != job.priority ||
                next->until <= Clock::now() || group.size() == maxItems)
                break;
            inputBytes += next->bytes;
            steps += next->input->at("steps").size();
            if (inputBytes > maxBytes || steps > 128)
                break;
            group.push_back(next);
        }
        // Limit overtaking even when several foreground calls share a commit.
        if (job.priority && group.size() > 1) {
            for (auto *next : jobs) {
                if (!next->read && !next->backup && !next->priority) {
                    group.resize(std::min(group.size(), size_t(streak < 4 ? 4 - streak : 1)));
                    break;
                }
            }
        }
        return group;
    }

    void runGroup(const std::vector<Write *> &group, std::unique_lock<std::mutex> &guard) {
        auto begin = Clock::now();
        for (auto *member : group)
            static_cast<Job *>(member)->started = true;
        guard.unlock();
        std::exception_ptr error;
        try {
            db.writeTogether(group);
            auto end = Clock::now();
            for (auto *member : group) {
                auto &entry = *static_cast<Job *>(member);
                if (!entry.failure) {
                    entry.result["queueUs"] = std::chrono::duration_cast<std::chrono::microseconds>(begin - entry.start).count();
                    entry.result["executeUs"] = std::chrono::duration_cast<std::chrono::microseconds>(end - begin).count();
                }
            }
        } catch (...) {
            error = std::current_exception();
        }
        guard.lock();
        for (auto *member : group) {
            auto &entry = *static_cast<Job *>(member);
            if (error)
                entry.failure = error;
            entry.completed = true;
            bytes -= entry.bytes;
        }
        jobs.remove_if([](Job *entry) { return entry->completed; });
        writer = false;
        if (group.size() >= 8 && !error) {
            // Near saturation, avoid a second fsync for a few late arrivals.
            burstTarget = 8;
            while (burstTarget < group.size())
                burstTarget *= 2;
            const int windowUs = group.size() >= 24 ? 950 : 400;
            burstUntil = Clock::now() + std::chrono::microseconds(windowUs);
        } else
            burstUntil = {};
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
                    filled.notify_one();
                    changed.notify_all();
                    return {{"requested", true}};
                }
            }
            return {{"requested", false}};
        }
        require(jobs.size() < 64 && bytes + size <= 8 * MiB, "queue_full");
        Job job;
        job.input = &input;
        job.start = start;
        job.handle = handle;
        job.bytes = size;
        job.read = op == "read";
        job.backup = op == "backup";
        job.scan = job.read && (db.isScan(field(input, "stmt")) || input.value("background", false));
        job.small = op == "write" && size <= 16384 && input.contains("steps") &&
                    input.at("steps").is_array() && input.at("steps").size() <= 8;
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
        job.until = std::min(job.deadline, start + std::chrono::seconds(5));
        jobs.push_back(&job);
        bytes += size;
        if (collecting && (jobs.size() >= burstTarget || stopsBurst(*collecting, job)))
            filled.notify_one();
        try {
            // Keep the sequence reservation, but let unrelated foreground writes
            // proceed while a large sync batch is being encoded and fingerprinted.
            // Publish readiness under the queue lock only after hashing finishes.
            if (op == "write" && !job.small) {
                guard.unlock();
                job.check();
                job.preparedHash = db.writeHash(input);
                guard.lock();
                job.wideReady = size >= 64 * 1024 && input.at("steps").size() <= 8;
            }
            require(changed.wait_until(guard, job.until, [&] {
                return job.started || job.cancelled || eligible(job);
            }), "timeout");
            // A leader may still own this caller's request after its deadline.
            if (job.started) {
                changed.wait(guard, [&] { return job.completed; });
                if (job.failure)
                    std::rethrow_exception(job.failure);
                return std::move(job.result);
            }
            job.check();
            require(Clock::now() < job.until, "timeout");
            if (job.backup) {
                copying = true;
            } else if (job.read) {
                job.reader = reading[0] ? 1 : 0;
                reading[job.reader] = true;
                if (job.scan)
                    scanning = true;
            } else {
                collectBurst(job, guard);
                auto group = neighbours(job);
                writer = true;
                streak = job.priority ? std::min(streak + unsigned(std::max(size_t(1), group.size())), 4u) : 0;
                if (group.size() > 1) {
                    runGroup(group, guard);
                    if (job.failure)
                        std::rethrow_exception(job.failure);
                    return std::move(job.result);
                }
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
            if (!job.completed)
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
    store->filled.notify_one();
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
            PlainValue plain;
            plain.locate({json, size});
            const auto bytes = plain.token ? std::string_view(plain.compact) : std::string_view(json, size);
            size_t token = 0;
            std::vector<std::set<string>> keys;
            auto input = Json::parse(bytes.begin(), bytes.end(), [&](int depth, Json::parse_event_t event, Json &item) {
                require(depth <= 32, "depth");
                if (plain.token && item.is_string() && ++token == plain.token) {
                    require(event == Json::parse_event_t::value && item.get_ref<const string &>().empty());
                    item.get_ref<string &>().assign(plain.text.data(), plain.text.size());
                    plain.token = 0;
                }
                if (event == Json::parse_event_t::object_start)
                    keys.emplace_back();
                if (event == Json::parse_event_t::object_end)
                    keys.pop_back();
                if (event == Json::parse_event_t::key)
                    require(keys.back().insert(item.get<string>()).second);
                return true;
            });
            require(!plain.token);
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

#ifdef __EMSCRIPTEN__
// Private Worker transport. The owning Worker serializes every call, including
// JSPI suspensions. Validate the entire frame before starting any transaction.
jmdb_result webWrites(const char *data, size_t size) {
    using namespace jmdb;
    try {
        require(size <= 4 * MiB + 16 * sizeof(uint32_t));
        std::vector<Json> inputs;
        string handle;
        size_t steps = 0, total = 0;
        while (size) {
            require(size >= sizeof(uint32_t) && inputs.size() < 16);
            uint32_t count;
            std::memcpy(&count, data, sizeof(count));
            data += sizeof(count);
            size -= sizeof(count);
            require(count && count <= MiB && count <= size);
            total += count;
            require(total <= 4 * MiB);
            auto item = Json::parse(data, data + count, [](int depth, Json::parse_event_t, Json &) {
                require(depth <= 32, "depth");
                return true;
            });
            require(item.size() == 4 && field(item, "op") == "write" && item.contains("id"));
            if (inputs.empty())
                handle = field(item, "handle");
            require(handle == field(item, "handle") && item.at("steps").is_array());
            steps += item.at("steps").size();
            require(steps <= 128);
            inputs.push_back(std::move(item));
            data += count;
            size -= count;
        }
        require(inputs.size() > 1);
        auto store = handles.at(handle);
        std::vector<Write> jobs(inputs.size());
        std::vector<Write *> group;
        const auto start = Clock::now();
        for (size_t i = 0; i < jobs.size(); ++i) {
            jobs[i].input = &inputs[i];
            jobs[i].deadline = start + std::chrono::seconds(5);
            group.push_back(&jobs[i]);
        }
        std::exception_ptr failure;
        try {
            store->db.writeTogether(group);
        } catch (...) {
            failure = std::current_exception();
        }
        auto duration = std::chrono::duration_cast<std::chrono::microseconds>(Clock::now() - start).count();
        Json replies = Json::array();
        for (auto &job : jobs) {
            try {
                if (auto error = job.failure ? job.failure : failure)
                    std::rethrow_exception(error);
                job.result["ok"] = true;
                job.result["executeUs"] = duration;
                job.result["queueUs"] = 0;
                replies.push_back(std::move(job.result));
            } catch (const Error &e) {
                replies.push_back({{"ok", false}, {"error", e.code}, {"phase", e.phase}, {"sqlite", e.engine}});
            } catch (const Json::exception &) {
                replies.push_back({{"ok", false}, {"error", "invalid"}});
            } catch (...) {
                replies.push_back({{"ok", false}, {"error", "unknown"}});
            }
        }
        return copy(replies.dump());
    } catch (...) {
        return {nullptr, 0};
    }
}
#endif
