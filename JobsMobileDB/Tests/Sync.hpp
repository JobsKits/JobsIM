#pragma once
#include "Support.hpp"

// The host owns the ordering and revocation rules. A rejected watermark rolls back the entire delivery.
inline void syncCases(const string &dir) {
    J options = {
        {"op", "open"},
        {"path", dir + "feed.db"},
        {"scope", "demo/A"},
        {"migrations",
         J::array({J::array(
             {"CREATE TABLE feed(id INTEGER PRIMARY KEY, stamp INTEGER, body TEXT)",
              "CREATE INDEX timeline ON feed(stamp,id)", "CREATE TABLE tombstone(id INTEGER PRIMARY KEY)",
              "CREATE TABLE state(cursor INTEGER, epoch INTEGER)", "INSERT INTO state VALUES(0,1)"})})},
        {"statements",
         {{"event",
           spec("INSERT OR IGNORE INTO feed SELECT ?1,?2,?3 WHERE NOT EXISTS(SELECT 1 FROM tombstone WHERE id=?1)",
                "iit")},
          {"advance", spec("UPDATE state SET cursor=cursor+1 WHERE cursor=? AND epoch=?", "ii")},
          {"hide", spec("INSERT INTO tombstone VALUES(?)", "i")},
          {"remove", spec("DELETE FROM feed WHERE id=?", "i")},
          {"revoke", spec("UPDATE state SET epoch=epoch+1")},
          {"page", spec("SELECT id FROM feed WHERE (stamp,id)<(?,?) AND EXISTS(SELECT 1 FROM state WHERE epoch=?) "
                        "ORDER BY stamp DESC,id DESC",
                        "iii", "i")},
          {"state", spec("SELECT cursor,epoch FROM state", "", "ii")}}}};
    string h = invoke(options).at("handle");
    auto advance = [](int from) { return step("advance", {integer(from), integer(1)}); };
    auto event = [](int id, int changes = 1) { return step("event", {integer(id), integer(8), "body"}, changes); };
    auto page = readPage(h, "page", {integer(9), integer(4), integer(1)}, 1);
    invoke(writeBatch(h, "one", {event(1), event(2), event(3), advance(0)}));
    CHECK(invoke(page).at("rows").at(0).at(0) == integer(3));
    page["values"] = {integer(8), integer(3), integer(1)};
    auto del = writeBatch(h, "two", {step("hide", {integer(2)}), step("remove", {integer(2)}), advance(1)});
    invoke(del);
    CHECK(invoke(del).at("replay"));
    CHECK(invoke(page).at("rows").at(0).at(0) == integer(1));
    invoke(writeBatch(h, "gap", {event(4), advance(3)}), "condition");
    CHECK(invoke(readPage(h, "state")).at("rows").at(0).at(0) == integer(2));
    invoke(writeBatch(h, "three", {event(4), event(2, 0), advance(2)}));
    CHECK(invoke(page).at("rows").at(0).at(0) == integer(1));
    invoke(writeBatch(h, "revoke", {step("revoke", J::array())}));
    CHECK(invoke(page).at("rows").empty());
    invoke(writeBatch(h, "stale", {event(5), advance(3)}), "condition");
    release(h);
    page["handle"] = invoke(options).at("handle");
    CHECK(invoke(page).at("rows").empty());
    page["values"] = {integer(9), integer(4), integer(2)};
    page["limit"] = 50;
    CHECK(invoke(page).at("rows") ==
          J::array({J::array({integer(4)}), J::array({integer(3)}), J::array({integer(1)})}));
    options["scope"] = "demo/B";
    options["path"] = dir + "other.db";
    string other = invoke(options).at("handle");
    release(page.at("handle"));
    page["handle"] = other;
    page["values"] = {integer(9), integer(4), integer(1)};
    CHECK(invoke(page).at("rows").empty());
    release(other);
}
