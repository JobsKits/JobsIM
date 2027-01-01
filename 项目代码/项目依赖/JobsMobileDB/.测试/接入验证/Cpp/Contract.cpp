#include "jmdb_demo.h"
#include "../Tests/Support.hpp"

int main() {
    Sandbox sandbox;
    auto run = [&](string action, string account = "A", int page = 0, bool ok = true) {
        J input = {{"dir", sandbox.dir.substr(0, sandbox.dir.size() - 1)}, {"action", action},
                   {"account", account}, {"page", page}};
        auto result = jmdb_demo_run(input.dump().c_str());
        CHECK(result);
        auto output = J::parse(result);
        jmdb_demo_release(result);
        if (!output.at("ok")) std::cout << action << " " << output << std::endl;
        CHECK(output.at("ok") == ok);
        if (ok) {
            CHECK(output.at("verified"));
            std::cout << account << " " << action << " " << output["count"] << " " << output["elapsedMs"] << " ms" << std::endl;
        }
        return output;
    };
    CHECK(run("send", "A", 0, false)["error"] == "seed_first");
    CHECK(run("status", "../B", 0, false)["error"] == "input");
    CHECK(run("seed")["count"] == 1000);
    CHECK(run("seed")["count"] == 1000);
    CHECK(run("send")["pending"] == 1);
    CHECK(run("send")["pending"] == 1);
    CHECK(run("status", "B")["count"] == 0);
    CHECK(run("reopen")["pending"] == 1);
    CHECK(run("ack")["sent"] == 1);
    CHECK(run("ack")["pending"] == 0);
    CHECK(run("page", "A", 20)["rows"].size() == 1);
    CHECK(run("rollback")["count"] == 1001);
    CHECK(run("bench")["count"] == 10000);
    CHECK(run("bench")["count"] == 10000);
    CHECK(run("reopen")["count"] == 1001);
    CHECK(run("seed", "B")["count"] == 1000);
    CHECK(run("reset")["count"] == 0);
    CHECK(run("reopen", "B")["count"] == 1000);
    CHECK(run("seed")["count"] == 1000);
}
