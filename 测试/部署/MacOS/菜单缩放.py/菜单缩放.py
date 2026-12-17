#!/usr/bin/env python3
# 用途：真实 PTY／fzf 缩放与键盘回归；只运行临时假服务，不部署或停止用户实例。
# 运行：显式 --yes；证据写入新的中央报告子目录，Python 仅为测试依赖。
"""隔离验证 MacOS 成对入口的备用屏、窗口缩放与菜单生命周期。"""

from __future__ import annotations

import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import pty
import select
import shutil
import signal
import struct
import subprocess
import tempfile
import termios
import time


ROOT = Path(__file__).resolve().parents[4]
SOURCES = [
    ROOT / "部署" / "MacOS" / name / name
    for name in ("【MacOS】部署.command", "【MacOS】反部署.command")
]
RESET_SOURCE = ROOT / "部署/公共组件/数据库数据归零/reset.sh"
SIZES = [(48, 210), (18, 80), (40, 160), (15, 55), (32, 120)]
CONFIG_BACK_KEYS = {
    "config-line-csi": (b"typed\x1b[D\r",),
    "config-line-dumb": (b"typed\x1bOD\r",),
    "config-line-split": (b"\x1b", b"[1;", b"5D", b"\r"),
    "config-line-held": (b"\x1b[D",) * 8 + (b"\r",),
    "config-fzf-shift": (b"no-match-jobsim-fixture\x1b[1;2D\r",),
}
ALT_ON = b"\x1b[?1049h"
ALT_OFF = b"\x1b[?1049l"
HARNESS = r'''
setopt NO_NOMATCH
eval "$(<"$1")"
RUN_DIR="$2"; FZF_EXECUTABLE="$3"; mode="$4"
DEPLOY_MODE=local; LOCAL_ACCESS=private; PUBLIC_URL=''; QR_PAGE=''; HTTPS_PORT=19443
BROWSER_MENU_PID=''; BROWSER_MENU_IDENTITY=''; CLEANING=1; RUN_ACTIVE=0; LOCK_HELD=0
MOCK_CLEANED=0
TUNNEL_PID=''
# 仅替换业务清理；生产 INT/TERM/HUP trap 与真实菜单身份核验保持原样。
cleanup() {
    (( ZSH_SUBSHELL == 0 && MOCK_CLEANED == 0 )) || return 0
    MOCK_CLEANED=1
    stop_browser_menu
    if [[ -n "${sentinel:-}" ]]; then
        kill -TERM "$sentinel" 2>/dev/null || true
        wait "$sentinel" 2>/dev/null || true
        sentinel=''
        print -r -- 'FIXTURE_CLEANED'
    fi
}
sleep 120 &
sentinel=$!
SERVER_PID="$sentinel"
print -r -- "$sentinel" > "$RUN_DIR/service.pid"
if [[ "$mode" == browser-cli ]]; then
    CLEANING=0
    set -eu
    REPO="$RUN_DIR/中文 ' \" \$(date)"
    STATE="$REPO/本机 实例"
    JOBS_IM_PUBLIC_URL=https://192.168.50.77:19443
    PRODUCTION_ADMIN_TOKEN=fixture-private-value
    GO_TOOL="$REPO/build fixture"
    mkdir -p "$REPO/代码/项目代码/项目代码/CLI"
    ln -s "$FZF_EXECUTABLE" "$REPO/菜单 fzf"
    FZF_EXECUTABLE="$REPO/菜单 fzf"
    cat > "$GO_TOOL" <<'BUILD'
#!/bin/zsh -f
[[ "$1" == build && "$4" == -o && "$6" == ./cmd/jobsim ]] || exit 91
print 'FIXTURE_BUILD'
cat > "$5" <<'CLIENT'
#!/bin/zsh -f
print -r -- "交互菜单 $TTY"
print -rl -- "$@"
CLIENT
chmod 700 "$5"
BUILD
    chmod 700 "$GO_TOOL"
    # 只替换打开系统窗口这一步。前两次交给不同的伪终端，第三次模拟启动器不可用。
    open() {
        [[ "$1" == -b && "$2" == com.apple.Terminal && -x "$3" ]] || return 92
        [[ ! -s "$RUN_DIR/public" ]] || return 1
        if [[ -z "$PUBLIC_URL" ]]; then
            print -r -- "$3" > "$RUN_DIR/local"
            PUBLIC_URL=https://jobsim.example.com
        else
            print -r -- "$3" > "$RUN_DIR/public"
        fi
    }
    print -r -- "$TTY" > "$RUN_DIR/deployment.tty"
    print -r -- '━━━━━━━━━━ 部署结果 ━━━━━━━━━━'
    monitor_im_session
    exit 86
elif [[ "$mode" == browser-return ]]; then
    CLEANING=0
    set -e
    open_im_web_entry() { print "UNEXPECTED_OPEN=$1"; }
    print -r -- '━━━━━━━━━━ 部署结果 ━━━━━━━━━━'
    monitor_im_session
    exit 86
elif [[ "$mode" == browser-interrupt* || "$mode" == baseline-interrupt ]]; then
    CLEANING=0
    set -e
    monitor_im_session
    exit 86
elif [[ "$mode" == pick-* ]]; then
    code=0
    pick_operation '选择测试' '默认取消；↑/↓选择；回车确认；Esc取消' 0 $'cancel\t取消本轮' $'chosen\t选择本轮' || code=$?
    print -r -- "PICK=$code:${SELECTED_OPERATION:-}"
elif [[ "$mode" == reset-* ]]; then
    export HOME="$RUN_DIR/隔离用户"
    mkdir -p "$HOME/Library/Application Support/JobsIM/CLI"
    source "$5" || exit 81
    STATE="$RUN_DIR/instance"; LOG_FILE="$RUN_DIR/deploy.log"; YES=0; BACKUPS="$RUN_DIR"
    mkdir -p "$STATE/Application"
    print '{}' > "$STATE/Application/instance.json"
    : > "$LOG_FILE"
    find_database_reset_tools() { return 0; }
    # 菜单尚未进入已确认的归零事务，保留、返回及错误输入均不得触碰 CLI。
    jobsim_reset_cli() { exit 85; }
    jobsim_reset_main() { print -r -- 'RESET_MENU_ENTERED'; }
    pick_operation '联机方式' '隔离归零测试' 0 $'lan\t本轮局域网' || exit 82
    print -r -- 'RESET_TRANSITION'
    if [[ "$mode" == reset-default-back ]]; then
        export JOBS_IM_FZF_BIN="$FZF_EXECUTABLE"
        RECOVERY="$RUN_DIR/recovery"
        jobsim_reset_desktop() { print -r -- "$RUN_DIR"; }
        code=0
        jobsim_reset_prompt 1 || code=$?
        [[ "$code" == 10 ]] || exit 83
        print -r -- 'RESET_BACK'
    elif [[ "$mode" == reset-clear-reprompt ]]; then
        export JOBS_IM_FZF_BIN="$FZF_EXECUTABLE"
        RECOVERY="$RUN_DIR/recovery"
        jobsim_reset_prompt 1 || exit 83
        [[ -z "$RESET_BACKUP_ROOT" ]] || exit 83
        print -r -- 'RESET_CONFIRMED'
    else
        flow=deploy
        if [[ "$mode" == reset-undeploy-* ]]; then flow=undeploy; fi
        jobsim_reset_maybe "$flow" 1 || exit 83
    fi
    print -r -- 'RESET_DECIDED'
elif [[ "$mode" == config-* ]]; then
    code=0
    if [[ "$mode" == config-fzf-* ]]; then
        pick_operation '配置子页' '隔离配置测试' 1 $'child\t本轮子页' || code=$?
    else
        [[ "$mode" != config-line-dumb ]] || export TERM=dumb
        jobs_config_read '配置子页 > ' || code=$?
        export TERM=xterm-256color
    fi
    print -r -- "CONFIG_RESULT=$code"
    (( code == 10 )) || exit 85
    pick_operation '配置上一页' '隔离配置测试' 0 $'parent\t本轮上一页' || exit 84
    print -r -- "PARENT_ACCEPTED=$SELECTED_OPERATION"
else
    start_im_browser_menu
    code=0; wait "$BROWSER_MENU_PID" || code=$?
    print -r -- "MENU=$code:$(cat "$RUN_DIR/menu-result")"
    kill -0 "$sentinel" || exit 89
    print -r -- 'SERVICE_STILL_ALIVE'
    if [[ "$mode" == browser-resume ]]; then
        print -r -- 'PAUSED_WAITING_ENTER'
        IFS= read -r input || exit 88
        start_im_browser_menu
        code=0; wait "$BROWSER_MENU_PID" || code=$?
        print -r -- "RESUMED=$code:$(cat "$RUN_DIR/menu-result")"
        kill -0 "$sentinel" || exit 87
    fi
fi
cleanup
'''


def run_case(source: Path, mode: str, report: Path, fixture: Path) -> dict:
    """载入正式函数，仅去掉唯一 main 调用；包管理器和实例动作均不调用。"""
    name = f"{source.stem}-{mode}"
    work = fixture / name
    work.mkdir()
    content = source.read_text()
    definitions, last = content.rsplit('\nmain "$@"', 1)
    assert not last.strip(), "入口末尾合同已变化，拒绝猜测如何载入"
    if mode.startswith("baseline"):
        assert definitions.count("--no-height") == 3
        definitions = definitions.replace("--no-height", "--height=40%")
        definitions = definitions.replace(",ctrl-c:print(__jobsim_interrupt)+accept", "")
        definitions = definitions.replace('[[ "${result%%$\'\\n\'*}" != __jobsim_interrupt ]] || return 130', ':')
    copied = work / "生产函数.command"
    copied.write_text(definitions + "\n")
    harness = work / "fixture.command"
    harness.write_text(HARNESS)
    child, master = pty.fork()
    if child == 0:
        os.chdir("/")
        environment = {**os.environ, "TERM": "xterm-256color", "NO_COLOR": "1",
                       "FZF_DEFAULT_OPTS": "--height=4 --multi", "FZF_DEFAULT_COMMAND": "exit 99"}
        if mode == "reset-clear-reprompt":
            environment.pop("NO_COLOR", None)
            environment.pop("PLAIN_OUTPUT", None)
        os.execve("/bin/zsh", ["/bin/zsh", str(harness), str(copied), str(work), shutil.which("fzf"), mode,
                               str(RESET_SOURCE)], environment)
    transcript = bytearray()
    resize_bytes = []
    waited = False

    def pump(seconds: float) -> bytes:
        start = len(transcript)
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            if select.select([master], [], [], 0.02)[0]:
                try:
                    data = os.read(master, 65536)
                except OSError:
                    break
                if not data:
                    break
                transcript.extend(data)
                if b"\x1b[6n" in data:
                    os.write(master, b"\x1b[30;1R")
        return bytes(transcript[start:])

    def await_text(target: bytes, start: int = 0) -> None:
        deadline = time.monotonic() + 8
        while target not in transcript[start:] and time.monotonic() < deadline:
            pump(0.05)
        assert target in transcript[start:], f"未出现预期提示：{target!r}"

    try:
        fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 140, 0, 0))
        if mode in ("reset-clear-reprompt", "reset-default-back"):
            await_text("联机方式 >".encode())
            pump(0.08)
            os.write(master, b"\r")
            await_text("归零方式 ·".encode())
            pump(0.08)
        if mode == "reset-default-back":
            os.write(master, b"\r")
            await_text("备份目录 ·".encode())
            pump(0.08)
            start = len(transcript)
            os.write(master, b"\x1b[D\r")
            await_text("归零方式 ·".encode(), start)
            pump(0.08)
            os.write(master, b"\x1b[A\r")
            await_text(b"RESET_BACK")
        elif mode == "reset-clear-reprompt":
            os.write(master, b"\x1b[B\r")
            prompt = ("⚠️  \x1b[33m高危操作\x1b[0m  👉  \x1b[37m输入大写\x1b[31mYES"
                      "\x1b[37m进行二次确认。← 回到上一页配置。\x1b[0m").encode()
            await_text(prompt)
            for invalid in (b"\r", b"yes\r"):
                start = len(transcript)
                os.write(master, invalid)
                await_text(prompt, start)
                assert b"RESET_CONFIRMED" not in transcript
            os.write(master, b"YES\r")
            await_text(b"RESET_CONFIRMED")
        elif mode.startswith("reset-"):
            await_text("联机方式 >".encode())
            pump(0.08)
            os.write(master, b"\r")
            await_text(b"RESET_TRANSITION")
            os.write(master, b"\r")
            await_text(b" = ")
            pump(0.18)
            assert b"RESET_DECIDED" not in transcript, "上一页排队的回车误触发了归零选择"
            os.write(master, b"x\r" if mode in ("reset-enter-menu", "reset-undeploy-skip") else b"\r")
        elif mode in CONFIG_BACK_KEYS:
            await_text("配置子页 >".encode())
            pump(0.08)
            for key in CONFIG_BACK_KEYS[mode]:
                os.write(master, key)
                pump(0.04)
            await_text(b"CONFIG_RESULT=10")
            await_text("配置上一页 >".encode())
            pump(0.2)
            assert b"PARENT_ACCEPTED" not in transcript, "上一页消费了回退前的回车"
            os.write(master, b"\r")
        else:
            await_text("选择测试 >".encode() if mode.startswith("pick-") else b"JobsIM >")
            for rows, columns in SIZES:
                fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack("HHHH", rows, columns, 0, 0))
                os.killpg(child, signal.SIGWINCH)
                resize_bytes.append(len(pump(0.18)))
            assert all(resize_bytes), "窗口尺寸变化没有产生重绘"

        if mode == "browser-cli":
            for route in ("local", "public", "failure"):
                os.write(master, b"cli")
                pump(0.15)
                start = len(transcript)
                os.write(master, b"\r")
                await_text(ALT_OFF, start)
                if route == "failure":
                    await_text("无法打开系统终端".encode(), start)
                    await_text("按回车重新打开运行菜单".encode(), start)
                    os.write(master, b"\r")
                await_text(b"JobsIM >", transcript.index(ALT_OFF, start))
                os.kill(int((work / "service.pid").read_text()), 0)
            ca = work / "中文 ' \" $(date)" / "本机 实例/TLS/ca.crt"
            menu = ["--fzf", str(ca.parents[2] / "菜单 fzf"), "interactive"]
            for route, args in [
                ("local", ["--server", "https://192.168.50.77:19443", "--ca", str(ca), *menu]),
                ("public", ["--server", "https://jobsim.example.com", *menu]),
            ]:
                launcher = Path((work / route).read_text().strip())
                assert launcher.stat().st_mode & 0o777 == 0o700
                assert "fixture-private-value" not in launcher.read_text()
                window = subprocess.run(
                    ["/usr/bin/script", "-q", "/dev/null", str(launcher)],
                    cwd="/", stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                    check=True, timeout=8, text=True,
                )
                assert ("FIXTURE_BUILD" in window.stdout) == (route == "local")
                _, marker, interactive = window.stdout.partition("交互菜单 ")
                assert marker and interactive.splitlines()[0] != (work / "deployment.tty").read_text().strip()
                assert interactive.splitlines()[1:] == args
                assert not launcher.exists()
                os.kill(int((work / "service.pid").read_text()), 0)
            os.write(master, b"\x03")
        elif mode == "browser-resume":
            os.write(master, b"\x1b")
            await_text(b"PAUSED_WAITING_ENTER")
            start = len(transcript)
            os.write(master, b"\r")
            await_text(b"JobsIM >", start)
            os.write(master, b"\r")
        elif mode == "browser-return":
            prompt = "服务运行中。按回车重新打开运行菜单".encode()
            start = len(transcript)
            os.write(master, b"\r")
            await_text(prompt, start)
            os.kill(int((work / "service.pid").read_text()), 0)
            start = len(transcript)
            os.write(master, b"\r")
            await_text(b"JobsIM >", start)
            os.write(master, b"\x1b")
            await_text(prompt, start)
            os.kill(int((work / "service.pid").read_text()), 0)
            start = len(transcript)
            os.write(master, b"\r")
            await_text(b"JobsIM >", start)
            os.write(master, "其他".encode())
            pump(0.15)
            os.write(master, b"\r")
            await_text("其他 >".encode(), start)
            start = len(transcript)
            os.write(master, b"\x1b[D")
            await_text(b"JobsIM >", start)
            os.write(master, b"\x03")
        elif mode in ("browser-interrupt", "browser-interrupt-empty"):
            if mode.endswith("-empty"):
                os.write(master, b"no-match-jobsim-fixture")
                pump(0.15)
            os.write(master, b"\x03")
        elif mode == "pick-choose":
            os.write(master, b"\x1b[B")
            pump(0.1)
            os.write(master, b"\r")
        elif mode == "pick-cancel":
            os.write(master, b"\x1b")
        elif mode not in CONFIG_BACK_KEYS and not mode.startswith("reset-"):
            os.write(master, b"\r")
        deadline = time.monotonic() + 8
        status = None
        while time.monotonic() < deadline:
            pump(0.05)
            pid, status = os.waitpid(child, os.WNOHANG)
            if pid:
                waited = True
                break
        assert waited, "本轮隔离控制器未退出"
        code = os.waitstatus_to_exitcode(status)
        data = bytes(transcript)
        expected = 130 if mode.startswith("browser-interrupt") or mode in ("browser-return", "browser-cli") else 0
        assert code == expected, f"退出码 {code} != {expected}"
        if mode.startswith("baseline"):
            assert ALT_ON not in data and ALT_OFF not in data
        else:
            assert data.count(ALT_ON) == data.count(ALT_OFF) >= 1, "备用屏进入／退出不成对"
            assert data.rfind(ALT_OFF) < data.rfind(b"FIXTURE_CLEANED"), "退出未先归还原终端屏幕"
        if mode in ("browser-choose", "baseline"):
            assert b"MENU=0:result\t" in data and b"SERVICE_STILL_ALIVE" in data
        elif mode == "browser-resume":
            assert b"MENU=130:" in data and b"RESUMED=0:result\t" in data
            assert data.count(ALT_ON) == 2
        elif mode == "browser-cli":
            assert data.count("━━━━━━━━━━ 部署结果 ━━━━━━━━━━".encode()) == 1
            assert data.count(ALT_ON) == 4
            assert "交互菜单".encode() not in data and b"FIXTURE_BUILD" not in data
            assert "编译 JobsIM CLI".encode() not in data
        elif mode == "browser-return":
            assert data.count("━━━━━━━━━━ 部署结果 ━━━━━━━━━━".encode()) == 1
            assert data.count("服务运行中。按回车重新打开运行菜单".encode()) == 2
            assert data.count(ALT_ON) == 5 and b"UNEXPECTED_OPEN" not in data
        elif mode == "pick-choose":
            assert b"PICK=0:chosen" in data
        elif mode == "pick-cancel":
            assert b"PICK=130:" in data
        elif mode in CONFIG_BACK_KEYS:
            assert data.count(b"PARENT_ACCEPTED=parent") == 1
        elif mode == "reset-clear-reprompt":
            log = (work / "deploy.log").read_text()
            assert log.count("⚠️  高危操作  👉  输入大写YES进行二次确认。← 回到上一页配置。") == 3
            assert log.count("确认未通过，数据库未清理") == 2
            assert "重新确认不备份归零".encode() not in data
        elif mode == "reset-default-back":
            assert b"RESET_BACK" in data
        elif mode.startswith("reset-"):
            log = (work / "deploy.log").read_text()
            prompt_text = "是否保留PostgreSQL里的生产数据？"
            prompt_line = next(line for line in data.decode(errors="replace").splitlines() if prompt_text in line)
            assert "← 回到上一页配置" not in prompt_line
            if mode.startswith("reset-undeploy-"):
                assert "回车 = 进入归零菜单；任意字符 + 回车 = 保留" in prompt_line
            else:
                assert "回车 = 保留；任意字符 + 回车 = 归零" in prompt_line
            opens_menu = mode in ("reset-enter-menu", "reset-undeploy-enter")
            assert ("进入归零菜单，等待确认归零方式" in log) == opens_menu
            assert (b"RESET_MENU_ENTERED" in data) == opens_menu
        assert b"FIXTURE_CLEANED" in data
        return {"source": str(source.relative_to(ROOT)), "mode": mode, "passed": True,
                "exitCode": code, "resizeOutputBytes": resize_bytes,
                "alternateScreenEnters": data.count(ALT_ON), "alternateScreenExits": data.count(ALT_OFF)}
    finally:
        (report / f"{name}.pty.bin").write_bytes(transcript)
        if not waited:
            waited = os.waitpid(child, os.WNOHANG)[0] != 0
        if not waited:
            os.killpg(child, signal.SIGTERM)
        os.close(master)
        if not waited:
            deadline = time.monotonic() + 3
            while time.monotonic() < deadline:
                if os.waitpid(child, os.WNOHANG)[0]:
                    break
                time.sleep(0.05)
            else:
                os.killpg(child, signal.SIGKILL)
                os.waitpid(child, 0)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--yes", action="store_true", help="授权仅运行隔离菜单与临时假服务")
    args = parser.parse_args()
    print("真实 PTY／fzf 菜单缩放专项：仅临时假服务，不启停用户部署。")
    if not args.yes:
        parser.error("需要 --yes；未创建测试目录")
    fzf = shutil.which("fzf")
    if not fzf:
        parser.error("缺少现有 fzf；本测试不安装依赖")
    report = ROOT / "项目相关报告/测试/部署/MacOS/20261118-终端菜单缩放" / str(time.time_ns())
    report.mkdir(parents=True)
    fixture = Path(tempfile.mkdtemp(prefix="JobsIM 菜单缩放 "))
    summary = {"fzfVersion": subprocess.check_output([fzf, "--version"], text=True).strip(),
               "fixture": str(fixture), "terminalGuiDragVerified": False,
               "scope": "真实PTY协议/窗口尺寸/键盘；未连接Terminal图形界面，未启停现有服务",
               "sources": {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in SOURCES}, "cases": []}
    try:
        for source in SOURCES:
            for mode in ["browser-return", "browser-cli", "browser-interrupt", "browser-interrupt-empty", "baseline", "browser-choose", "browser-resume",
                         "pick-choose", "pick-cancel", "reset-enter-menu", "reset-skip",
                         "reset-undeploy-enter", "reset-undeploy-skip",
                         "reset-clear-reprompt", "reset-default-back", *CONFIG_BACK_KEYS]:
                result = run_case(source, mode, report, fixture)
                summary["cases"].append(result)
                print(f"PASS {source.stem} {mode}", flush=True)
    finally:
        (report / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
        print(f"证据：{report}", flush=True)


if __name__ == "__main__":
    main()
