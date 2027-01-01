#pragma once
#include "jmdb.h"
#include <json.hpp>
#include <filesystem>
#include <iostream>
#include <unistd.h>

using J = nlohmann::json;
using std::string;
namespace fs = std::filesystem;
#define CHECK(expression)                                                                                         \
    do {                                                                                                          \
        if (!(expression)) {                                                                                      \
            std::cerr << __FILE__ << ":" << __LINE__ << " " #expression << std::endl;                             \
            std::abort();                                                                                         \
        }                                                                                                         \
    } while (false)

struct Sandbox {
    string dir;
    Sandbox() {
        auto pattern = (fs::temp_directory_path() / "jmdb-XXXXXX").string();
        CHECK(mkdtemp(pattern.data()));
        dir = pattern + "/";
    }
    ~Sandbox() {
        fs::remove_all(dir);
    }
};
inline J invoke(const J &input, string expected = "", unsigned abi = 1) {
    auto bytes = input.dump();
    auto result = jmdb_call(abi, bytes.data(), bytes.size());
    CHECK(result.data);
    auto output = J::parse(result.data, result.data + result.size);
    jmdb_free(result);
    if (output.at("ok") != expected.empty() || (!expected.empty() && output.at("error") != expected)) {
        std::cerr << input.at("op") << " expected " << expected << " got " << output << std::endl;
        std::abort();
    }
    return output;
}
inline J integer(int64_t x) {
    return {{"i", std::to_string(x)}};
}
inline J spec(string sql, string args = "", string cols = "") {
    return {{"sql", sql}, {"args", args}, {"cols", cols}};
}
inline J step(string name, J values, int count = 1) {
    return {{"stmt", name}, {"values", values}, {"changes", count}};
}
inline J writeBatch(string handle, string id, J steps) {
    return {{"op", "write"}, {"handle", handle}, {"id", id}, {"steps", steps}};
}
inline J readPage(string handle, string name, J values = J::array(), int limit = 50) {
    return {{"op", "read"}, {"handle", handle}, {"stmt", name}, {"values", values}, {"limit", limit}};
}
inline void release(string handle) {
    invoke({{"op", "close"}, {"handle", handle}});
}
