#include "Support.hpp"

int main() {
    Sandbox sandbox;
    J config = {
        {"op", "open"},
        {"path", sandbox.dir + "notes.db"},
        {"scope", "example/A"},
        {"migrations", J::array({J::array({"CREATE TABLE note(id INTEGER PRIMARY KEY, body TEXT NOT NULL)",
                                           "CREATE TABLE upload(id INTEGER PRIMARY KEY REFERENCES note(id))"})})},
        {"statements",
         {{"save", spec("INSERT INTO note VALUES(?,?)", "it")},
          {"queue", spec("INSERT INTO upload VALUES(?)", "i")},
          {"pending",
           spec("SELECT note.id,body FROM note JOIN upload USING(id) ORDER BY note.id DESC", "", "it")}}}};
    string handle = invoke(config).at("handle");
    auto id = integer(9007199254740993LL);
    auto save = writeBatch(handle, "op-42", {step("save", {id, "离线笔记"}), step("queue", {id})});
    CHECK(!invoke(save).at("replay"));
    release(handle);

    handle = invoke(config).at("handle").get<string>();
    CHECK(invoke({{"op", "resolve"}, {"handle", handle}, {"id", "op-42"}}).at("found"));
    save["handle"] = handle;
    CHECK(invoke(save).at("replay"));
    auto pending = invoke(readPage(handle, "pending"));
    CHECK(pending.at("rows") == J::array({J::array({id, "离线笔记"})}));
    std::cout << pending << std::endl;
    release(handle);
}
