import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { copyFileSync, mkdirSync, mkdtempSync, renameSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import test from "node:test";

const script = ".测试/前端/离线预览/parity.mjs";
const client = "项目代码/大前端代码/";
const mobile = client + "移动端代码/iOS/JobsIM/UI/IMChatVC/IMChatVC.swift";
const admin = client + "PC／Web端代码/Web/Src/AdminWorkspace.tsx";
const lookup = client + "PC／Web端代码/Web/Src/MessageLookup.tsx";
const cli = client + "CLI端代码/cmd/jobsim/chat.go";

function fixture(t, installed = true) {
  const dir = mkdtempSync(join(tmpdir(), "JobsIM 离线核对 "));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const env = {
    ...process.env, GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1",
    GIT_AUTHOR_NAME: "Fixture", GIT_AUTHOR_EMAIL: "test@example.invalid",
    GIT_COMMITTER_NAME: "Fixture", GIT_COMMITTER_EMAIL: "test@example.invalid",
  };
  for (const name of ["GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR"]) delete env[name];
  const git = (...args) => execFileSync("git", args, { cwd: dir, env, encoding: "utf8" }).trim();
  const write = (file, text = "new") => {
    mkdirSync(dirname(join(dir, file)), { recursive: true });
    writeFileSync(join(dir, file), text);
  };
  const save = () => {
    git("add", "-A");
    git("commit", "-q", "-m", "fixture");
    return git("rev-parse", "HEAD");
  };
  function check(ok, ...args) {
    const result = spawnSync(process.execPath, [join(dir, script), ...args], { env, encoding: "utf8" });
    const output = result.stdout + result.stderr;
    assert.equal(result.status, ok ? 0 : 1, output);
    return output;
  }
  git("init", "-q");
  mkdirSync(dirname(join(dir, script)), { recursive: true });
  copyFileSync(new URL("./parity.mjs", import.meta.url), join(dir, script));
  // 夹具仅模拟构建器的校验接口，真实成品由两期分别运行 --check。
  const install = () => {
    for (const page of ["index", "全端预览", "移动端", "电脑端", "Web端", "命令行", "管理端", "内部日志平台", "搜索与收藏", "登录注册"]) {
      write(".UI/" + page + ".html", "<main></main>");
    }
    write(".UI/build.mjs", [
      "import {readFileSync as read} from 'node:fs';",
      "if (!process.argv.includes('--check') || !process.env.JOBSIM_UI_INPUTS) throw Error('没有核对成品');",
      "const inputs = " + JSON.stringify({ "admin.js": [admin], "lookup.js": [lookup] }) + ";",
      "for (const [file,[source]] of Object.entries(inputs))",
      "  if (!read('.UI/'+file).equals(read(source))) throw Error('成品已过期');",
      "console.log('JOBSIM_UI_INPUTS=' + JSON.stringify(inputs));",
    ].join("\n"));
    write(".UI/admin.js", "v1");
    write(".UI/lookup.js", "v1");
    write(".UI/Src/admin.tsx", "v1");
    write(".UI/Src/lookup.tsx", "v1");
  };
  for (const file of [admin, lookup, mobile, cli, ".官网/Src/demo.js"]) write(file, "v1");
  if (installed) install();
  const base = save();
  return { check, write, git, save, base, dir, install };
}

test("忽略说明、测试、供应商、非界面源码、预览外壳和纯样例", t => {
  const { check, write } = fixture(t);
  for (const file of [".UI/Src/frame.js", ".UI/Src/preview.js", ".UI/Src/admin-fixtures.ts", ".UI/Src/lookup-build.mjs", ".UI/README.md",
    client + "PC／Web端代码/Web/Src/api.ts", client + "PC／Web端代码/Web/Src/App.test.tsx", client + "PC／Web端代码/Web/Src/ThirdParty/Button.tsx",
    client + "移动端代码/iOS/JobsIM/Services/Network.swift", client + "CLI端代码/cmd/jobsim/chat_test.go"]) write(file);
  assert.match(check(true), /正式前端 0 预览源码 0/);
});

test("预览样式分端核对，导航和设备边框不遮盖聊天、命令行或断点改动", t => {
  const { check, write, dir } = fixture(t);
  const shell = ".topbar {gap:8px} #demo [data-end=phone] {border-radius:12px}";
  const phone = "@media (max-width:900px) { #demo [data-end=phone] .im-history {padding:8px} }";
  write(".UI/Src/preview.css", shell);
  check(true);
  write(".UI/Src/preview.css", shell + phone);
  assert.match(check(false), /缺正式前端 mobile/);
  write(mobile);
  write(".官网/space.css", ".im-terminal .im-compose {padding:8px}");
  assert.match(check(false), /缺正式前端 cli/);
  write(cli);
  check(true);
  write("saved.json", check(true, "--snapshot"));
  const args = ["--since", join(dir, "saved.json")];
  write(".UI/Src/preview.css", shell.replace("8px", "9px") + phone);
  check(true, ...args);
  write(".UI/Src/preview.css", shell + phone.replace("900px", "800px"));
  assert.match(check(false, ...args), /缺正式前端 mobile/);
});

test("正式界面与预览任一侧漏改都会报错，不能跨端抵消", t => {
  const { check, write, git } = fixture(t);
  write(mobile);
  git("add", mobile);
  write(".官网/Src/demo.js", "v1\n// 同步于 2026-12-28\n");
  assert.match(check(false), /缺离线预览 mobile/);
  write(".UI/Src/admin.tsx");
  assert.match(check(false), /缺正式前端 admin/);
  write(".官网/Src/demo-parking.js", "changed");
  write(admin);
  write(".UI/admin.js");
  check(true);
});

test("共用演示中只改 CLI 不会掩盖手机端遗漏", t => {
  const { check, write, save } = fixture(t);
  const source = "  function terminal() {\n    return 'v1';\n  }\n  function phoneScreen() {\n    return 'phone';\n  }\n";
  write(".官网/Src/demo.js", source);
  save();
  write(mobile);
  write(".官网/Src/demo.js", source.replace("v1", "v2"));
  const output = check(false);
  assert.match(output, /缺离线预览 mobile/);
  assert.match(output, /缺正式前端 cli/);
  write(cli);
  write(".官网/Src/demo.js", source.replace("v1", "v2").replace("'phone'", "'mobile'"));
  check(true);
});

test("共享正式组件变化必须重建，其他组件不能借同端打包蒙混通过", t => {
  const { check, write } = fixture(t);
  write(lookup);
  assert.match(check(false), /成品已过期/);
  write(".UI/lookup.js");
  assert.match(check(true), /同源打包 1/);
  write(client + "PC／Web端代码/Web/Src/VideoCall.tsx");
  assert.match(check(false), /缺离线预览 web/);
  write(".UI/Src/web.tsx");
  check(true);
});

test("Android、鸿蒙与两套原生桌面分别对应移动端、桌面预览", t => {
  const { check, write } = fixture(t);
  for (const file of ["移动端代码/Android/app/src/main/java/com/jobs/im/MobileChatUi.kt", "移动端代码/HarmonyOS/entry/src/main/ets/pages/Index.ets",
    "PC／Web端代码/MacOS/Sources/Desktop/Workspace.swift", "PC／Web端代码/WindowsOS/MainWindow.xaml"]) write(client + file);
  write(".官网/Src/demo-profile.js");
  const output = check(false);
  assert.match(output, /缺离线预览 desktop/);
  assert.doesNotMatch(output, /缺离线预览 mobile/);
  write(".UI/Src/desktop.css");
  assert.match(check(true), /正式前端 4 预览源码 2/);
});

test("缺失端入口时即使没有源码变化也不能通过", t => {
  const { check, write } = fixture(t);
  write(".UI/通话设备.html");
  assert.match(check(false), /只应在标准版提供/);
  write(client + "PC／Web端代码/Web/Src/AdminMembership.tsx");
  write(".UI/Src/admin-edition.ts");
  check(true);
  write(".UI/内部日志平台.html", "");
  assert.match(check(false), /缺少入口 内部日志平台/);
});

test("比较基线提交，覆盖移出目录、未跟踪和提交后的改动", t => {
  const { check, save, write, base, dir } = fixture(t);
  renameSync(join(dir, cli), join(dir, "archived.go"));
  save();
  check(true);
  assert.match(check(false, "--base", base), /缺离线预览 cli/);
  write(".UI/Src/cli.js");
  check(true, "--base", base);
});

test("已有脏工作树按开工内容核对，旧双端改动无法掩盖新改动", t => {
  const { check, write, dir, install } = fixture(t, false);
  install();
  assert.match(check(true), /首次接入/);
  write(".UI/Src/cli.js", "v1");
  write(cli, "v2");
  write("before.json", check(true, "--snapshot"));
  const args = ["--since", join(dir, "before.json")];
  check(true, ...args);
  write(".UI/Src/cli.js", "v2");
  assert.match(check(false, ...args), /缺正式前端 cli/);
  write(cli, "v1");
  check(true, ...args);
});

test("豁免须给出本轮新增的确切文件、原因和验证，原记录不能复用", t => {
  const { check, write, dir } = fixture(t);
  const path = "说明.md";
  const proof = "- 无可见变化：只提取终端格式化实现。\n- 验证依据：前后执行相同命令回显一致。\n";
  const args = ["--evidence", path];
  write(cli);
  write(path, proof);
  assert.match(check(false, ...args), /完整相对路径/);
  write(path, proof + "- \x60" + cli + "\x60");
  check(true, ...args);
  write("before.json", check(true, "--snapshot"));
  write(cli, "v3");
  assert.match(check(false, "--since", join(dir, "before.json"), ...args), /完整相对路径/);
});
