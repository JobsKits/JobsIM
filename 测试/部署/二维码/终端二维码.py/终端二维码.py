#!/usr/bin/env python3
"""只运行二维码/PTY夹具，不启动业务服务，不使用已有实例。"""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import pty
import re
import select
import struct
import subprocess
import termios
import time


ROOT = Path(__file__).resolve().parents[4]
MAC = [
    ROOT / "部署" / "MacOS" / name / name
    for name in ("【MacOS】部署.command", "【MacOS】反部署.command")
]
PUBLIC_ORIGIN = "https://closer-measured-theoretical-himself.trycloudflare.com"
LAN_ORIGIN = "https://192.168.1.15:9443"
NON_PRIVATE_ORIGIN = "https://192.0.2.15:19443"
ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]")
FULL_ROW = re.compile(r"(?:\x1b\[(?:37;47|30;40)m██)+\x1b\[0m")
COMPACT_ROW = re.compile(r"(?:\x1b\[(?:(?:37;47|30;40)m█|(?:37;40|30;47)m▄))+\x1b\[0m")
MATRIX_MODES = {"inline": FULL_ROW, "compact": COMPACT_ROW, "scrollback": FULL_ROW}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pty_run(script, arguments, rows, columns, environment, menu=""):
    """用真实 PTY 和 fzf 验证一次按需打开，默认浏览器命令由夹具替代。"""
    pid, fd = pty.fork()
    if pid == 0:
        os.execve("/bin/zsh", ["/bin/zsh", str(script)] + arguments, environment)
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", rows, columns, 0, 0))
    result = b""
    deadline = time.monotonic() + 30
    ready_at = None
    menu_at = None
    state = "ready"
    while time.monotonic() < deadline:
        readable, _, _ = select.select([fd], [], [], .1)
        if readable:
            try:
                data = os.read(fd, 65536)
            except OSError:
                break
            if not data:
                break
            result += data
            if b"\x1b[6n" in data:
                os.write(fd, b"\x1b[30;1R")
        if not menu or b"QR-READY" not in result:
            continue
        screen = result.decode("utf-8", "replace")
        now = time.monotonic()
        if ready_at is None:
            ready_at = now
        if state == "ready" and now - ready_at > .5:
            assert "JobsIM >" not in screen, "回车前运行菜单遮挡文字结果"
            assert not (Path(arguments[2]) / "open-args").exists()
            if menu == "open":
                fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 64, 0, 0))
            os.write(fd, b"\r")
            state = "menu"
        if state == "menu" and "JobsIM >" in screen:
            menu_at = now
            if menu != "open":
                os.write(fd, b"\x1b")
                state = "done"
            else:
                state = "query"
        if state == "query" and now - menu_at > .2:
            os.write(fd, "打开网页二维码".encode())
            state = "select"
        if state == "select" and now - menu_at > .65:
            os.write(fd, b"\r")
            state = "done"
    else:
        os.kill(pid, 15)
        raise RuntimeError("二维码PTY等待超时")
    _, status = os.waitpid(pid, 0)
    os.close(fd)
    exit_code = os.waitstatus_to_exitcode(status)
    if exit_code != 0 or (menu and state != "done"):
        failure = Path(arguments[2]) / "failed-PTY.log"
        failure.write_bytes(result)
        raise RuntimeError(f"PTY未完成预期操作，退出码 {exit_code}；原件见 {failure}")
    return result


def decode_png(path):
    source = """ObjC.import('AppKit');ObjC.import('CoreImage');function run(argv){var d=$.CIDetector.detectorOfTypeContextOptions($.CIDetectorTypeQRCode,$.CIContext.contextWithOptions($.NSDictionary.dictionary),$({CIDetectorAccuracy:'CIDetectorAccuracyHigh'}));var i=$.CIImage.imageWithContentsOfURL($.NSURL.fileURLWithPath(argv[0]));var a=d.featuresInImage(i);if(Number(a.count)!==1)throw Error('cannot decode '+argv[0]);return ObjC.unwrap(a.objectAtIndex(0).messageString);}"""
    return subprocess.check_output(["/usr/bin/osascript", "-l", "JavaScript", "-e", source, str(path)], text=True).strip()


def web_addresses(origin):
    return [
        ("项目官网", f"{origin}/website/"),
        ("后端管理", f"{origin}/admin/"),
        ("用户端", f"{origin}/"),
    ]


def decode_inline_matrices(output, addresses, directory, matrix_row):
    lines = output.replace("\r", "").splitlines()
    plain_lines = [ANSI.sub("", line) for line in lines]
    decoded = []
    consumed = set()
    renderer = Path(__file__).with_name("渲染终端码.js")
    for number, (_, address) in enumerate(addresses, start=1):
        row = plain_lines.index(address) + 1
        first = row
        while row < len(lines) and matrix_row.fullmatch(lines[row]):
            row += 1
        assert row > first, f"QR matrix did not immediately follow {address}"
        matrix_height = row - first
        # QR module counts are odd. The last compact row pairs the quiet zone with a blank half-cell.
        matrix_width = 2 * matrix_height - (1 if matrix_row is COMPACT_ROW else 0)
        assert {len(line) for line in plain_lines[first:row]} == {matrix_width}, "Unexpected QR matrix geometry"
        consumed.update(range(first, row))
        matrix = directory / f"{number:02d}-terminal.ansi"
        matrix.write_text("\n".join(lines[first:row]) + "\n")
        for theme in ("light", "dark"):
            png = directory / f"{number:02d}-terminal-{theme}.png"
            rendered = subprocess.check_output(
                ["/usr/bin/osascript", "-l", "JavaScript", str(renderer), str(matrix), str(png), theme, "ansi"], text=True
            )
            assert json.loads(rendered)["decoded"] == [address], f"Cannot decode {theme} terminal matrix: {address}"
        decoded.append(address)
    assert consumed == {
        index for index, line in enumerate(lines) if FULL_ROW.fullmatch(line) or COMPACT_ROW.fullmatch(line)
    }, "Unexpected terminal matrix"
    return decoded


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    report = args.report.resolve()
    report.mkdir(parents=True, exist_ok=False)
    go = Path(os.environ["JOBS_IM_GO"])
    inputs = MAC + [ROOT / "部署/公共组件/地址二维码" / name for name in ["main.go", "entry_images.go", "Logo.png", "go.mod", "go.sum"]]
    before = {str(path.relative_to(ROOT)): sha(path) for path in inputs}
    result = {"source": before, "scope": "QR-only; no Go application, PG, NATS, tunnels or user instance", "cases": []}
    body = r'''
setopt NO_NOMATCH PIPE_FAIL
set -eu
TRAPEXIT(){ return 0; }
TRAPZERR(){ exit $?; }
REPO="$1"; GO_TOOL="$2"; RUN_DIR="$3"
LOG_FILE="$RUN_DIR/deploy.log"
STATE="$RUN_DIR/state"; HTTPS_PORT=9443; PUBLIC_HOST=192.168.1.15
if [[ "$5" == non-private ]]; then PUBLIC_HOST=192.0.2.15; HTTPS_PORT=19443; fi
PUBLIC_URL="$4"; JOBS_IM_PUBLIC_URL="https://$PUBLIC_HOST:$HTTPS_PORT"; LOCAL_ACCESS=lan
[[ -z "$PUBLIC_URL" ]] || LOCAL_ACCESS=quick
QUICK_REQUESTED=0
if [[ "$LOCAL_ACCESS" == quick ]]; then QUICK_REQUESTED=1; fi
if [[ "$5" == loopback ]]; then
    LOCAL_ACCESS=private
    JOBS_IM_PUBLIC_URL=https://127.0.0.1:19443
fi
COLUMNS=0; QR_PAGE=""; QR_ORIGIN=""; QR_BINARY=""
BROWSER_MENU_PID=""; TUNNEL_PID=""; DEPLOY_MODE=local
if [[ "$5" == online ]]; then DEPLOY_MODE=server; QUICK_REQUESTED=0; fi
WEB_ENTRIES_ORIGIN="${PUBLIC_URL:-$JOBS_IM_PUBLIC_URL}"
FZF_EXECUTABLE=/opt/homebrew/bin/fzf
open(){ printf '%s\n' "$@" >> "$RUN_DIR/open-args"; }
if [[ "$5" == failed ]]; then prepare_im_qr_binary() { return 4; }; fi
prepare_im_qr
if [[ "$5" == refresh ]]; then
    first="$QR_PAGE"
    print keep > "${first:h}/other.txt"
    print QR-SWITCH-PUBLIC
    PUBLIC_URL=https://next.trycloudflare.com
    WEB_ENTRIES_ORIGIN="$PUBLIC_URL"
    prepare_im_qr
    second="$QR_PAGE"
    print QR-SWITCH-LAN
    PUBLIC_URL=''
    WEB_ENTRIES_ORIGIN="$JOBS_IM_PUBLIC_URL"
    prepare_im_qr
    printf '%s\n' "$first" "$second" "$QR_PAGE" > "$RUN_DIR/page-generations"
    im_qr_page_ready
elif [[ "$5" == expire ]]; then
    print keep > "${QR_PAGE:h}/other.txt"
    expire_im_qr
fi
print QR-READY
if [[ "$5" == menu || "$5" == open || "$5" == failed ]]; then
    sleep 6 & SERVER_PID=$!
    IFS= read -r confirmation
    [[ -z "$confirmation" ]]
    monitor_im_session
    stop_browser_menu
fi
'''
    fixtures = [
        ("局域网整方格", 50, 80, {}, "", "inline"),
        ("局域网80列24行紧凑方格", 24, 80, {}, "", "compact"),
        ("局域网42列35行紧凑方格", 35, 42, {}, "", "compact"),
        ("局域网窄32列", 30, 32, {}, "", "dimensions-warning"),
        ("局域网矮12行保留滚屏码", 12, 80, {}, "", "scrollback"),
        ("局域网NO_COLOR空值", 30, 80, {"NO_COLOR": ""}, "", "no-color"),
        ("局域网TERM-dumb", 30, 80, {"TERM": "dumb"}, "", "no-color"),
        ("非私有IPv4不作为局域网终端码", 50, 80, {}, "", "non-private"),
        ("快速穿透公网整方格", 60, 169, {}, PUBLIC_ORIGIN, "inline"),
        ("快速穿透80列紧凑方格", 55, 80, {}, PUBLIC_ORIGIN, "compact"),
        ("快速穿透92列27行紧凑方格", 27, 92, {}, PUBLIC_ORIGIN, "compact"),
        ("快速穿透窄终端", 40, 30, {}, PUBLIC_ORIGIN, "dimensions-warning"),
        ("快速穿透未取得行列数", 0, 80, {}, PUBLIC_ORIGIN, "unknown-dimensions"),
        ("快速穿透矮终端保留滚屏码", 12, 120, {}, PUBLIC_ORIGIN, "scrollback"),
        ("快速穿透NO_COLOR空值", 50, 120, {"NO_COLOR": ""}, PUBLIC_ORIGIN, "no-color"),
        ("快速穿透TERM-dumb", 50, 120, {"TERM": "dumb"}, PUBLIC_ORIGIN, "no-color"),
        ("正式公网地址", 50, 120, {}, PUBLIC_ORIGIN, "online"),
        ("仅本机回环", 50, 80, {}, "", "loopback"),
        ("扫码停留与回车菜单", 50, 80, {}, "", "menu"),
        ("窄终端放大后按需打开扫码页", 12, 32, {}, "", "open"),
        ("图片生成失败只留地址", 24, 57, {}, "", "failed"),
        ("地址切换与回退", 60, 169, {}, "", "refresh"),
        ("会话结束标记失效", 50, 80, {}, "", "expire"),
    ]
    try:
        for index, source in enumerate(MAC):
            loader = report / f"{index}-生产二维码函数.zsh"
            text = source.read_text()
            assert text.endswith('main "$@"\n')
            loader.write_text(text[:-len('main "$@"\n')] + body)
            for name, rows, columns, extra, public, action in fixtures:
                directory = report / f"{index}-{name}"
                directory.mkdir()
                environment = dict(os.environ, TERM="xterm-256color", GOPROXY="off", GOTOOLCHAIN="local")
                environment.pop("NO_COLOR", None)
                environment.update(extra)
                menu = action if action in {"menu", "open", "failed"} else ""
                raw = pty_run(loader, [str(ROOT), str(go), str(directory), public, action], rows, columns, environment, menu)
                (directory / "PTY.log").write_bytes(raw)
                output = raw.decode("utf-8", "replace")
                plain = ANSI.sub("", output).replace("\r", "")
                assert "终端二维码（" not in output
                matrix_mode = "inline" if action in {"menu", "expire"} else action
                if matrix_mode not in MATRIX_MODES and action != "refresh":
                    assert not any(char in output for char in "▀▄█"), "回退扫码入口输出了字符码"
                if action == "dimensions-warning":
                    assert plain.count(f"终端二维码未显示（{columns} 列 × {rows} 行）") == 3
                    assert plain.count("显示二维码至少需要") == 3
                if action == "unknown-dimensions":
                    assert plain.count("未读到当前终端的行列数") == 3
                if action == "no-color":
                    assert plain.count("终端已关闭彩色显示") == 3
                assert not re.search(r"\x1b#[345]", output), "重叠的 DEC 双高度标题"
                assert "\x1b[?1049h" not in output.split("QR-READY", 1)[0], "输出部署结果时进入了备用屏幕"
                opened = directory / "open-args"
                offline = directory / "AccessQR/index.html"
                if action == "open":
                    assert opened.read_text().splitlines() == [str(offline)]
                    assert "打开网页二维码" in (directory / "menu.tsv").read_text()
                else:
                    assert not opened.exists(), "二维码自动启动了浏览器"
                if "NO_COLOR" in extra or extra.get("TERM") == "dumb":
                    assert "\x1b" not in output
                if action == "loopback":
                    assert not offline.exists() and "网页二维码：" not in plain
                    assert plain.count("https://127.0.0.1:19443/admin/\n") == 1
                    result["cases"].append({"script": index, "name": name, "status": "passed"})
                    continue
                origin = public or (NON_PRIVATE_ORIGIN if action == "non-private" else LAN_ORIGIN)
                addresses = web_addresses(origin)
                if action == "failed":
                    assert not offline.exists() and "网页二维码：" not in plain
                    assert "打开网页二维码" not in (directory / "menu.tsv").read_text()
                    assert "扫码页准备失败" in plain
                elif action in {"refresh", "expire"}:
                    expired = [offline]
                    if action == "refresh":
                        paths = [Path(line) for line in (directory / "page-generations").read_text().splitlines()]
                        assert paths[0] == offline and len(set(paths)) == 3
                        expired = paths[:2]
                        offline = paths[2]
                        assert "https://next.trycloudflare.com/admin/" in plain
                    for old in expired:
                        assert "二维码已失效" in old.read_text()
                        assert not list(old.parent.glob("0*.png"))
                        assert not list(old.parent.glob("0*.svg"))
                    assert (directory / "AccessQR/other.txt").read_text().strip() == "keep"
                if action != "refresh":
                    for label, address in addresses:
                        assert plain.count(f"{label}\n{address}\n") == 1
                details = {}
                if matrix_mode in MATRIX_MODES:
                    details["matrixMode"] = matrix_mode
                    details["decodedTerminalQR"] = decode_inline_matrices(output, addresses, directory, MATRIX_MODES[matrix_mode])
                    if matrix_mode == "scrollback":
                        for number in range(1, 4):
                            assert len((directory / f"{number:02d}-terminal.ansi").read_text().splitlines()) > rows
                    log = (directory / "deploy.log").read_text()
                    assert not any(char in log for char in "\x1b▀▄█"), "终端矩阵或 ANSI 泄漏到部署日志"
                    for _, address in addresses:
                        assert log.splitlines().count(address) == 1
                elif action == "refresh":
                    lan, remainder = output.split("QR-SWITCH-PUBLIC", 1)
                    tunnel, fallback = remainder.split("QR-SWITCH-LAN", 1)
                    details["decodedByStage"] = {}
                    for stage, stage_output, stage_origin in [
                        ("lan", lan, LAN_ORIGIN),
                        ("tunnel", tunnel, "https://next.trycloudflare.com"),
                        ("fallback", fallback, LAN_ORIGIN),
                    ]:
                        stage_path = directory / stage
                        stage_path.mkdir()
                        details["decodedByStage"][stage] = decode_inline_matrices(
                            stage_output, web_addresses(stage_origin), stage_path, FULL_ROW
                        )
                        inactive_origin = LAN_ORIGIN if stage == "tunnel" else "https://next.trycloudflare.com"
                        assert inactive_origin not in stage_output
                    log = (directory / "deploy.log").read_text()
                    assert not any(char in log for char in "\x1b▀▄█"), "切换时终端矩阵或 ANSI 泄漏到部署日志"
                if action not in {"expire", "failed"}:
                    page = offline.read_text()
                    assert page.count("<svg ") == 3
                    for number, (_, address) in enumerate(addresses, start=1):
                        assert address in page
                        assert decode_png(offline.parent / f"{number:02d}.png") == address
                        assert (offline.parent / f"{number:02d}.svg").read_text().startswith("<svg ")
                    assert not list(offline.parent.glob("*-terminal.txt"))
                    if action != "refresh":
                        assert plain.count(f"网页二维码：{offline}\n") == 1
                result["cases"].append({"script": index, "name": name, "status": "passed", "ttyRows": rows, "ttyColumns": columns, "browserOpenedOnRequest": action == "open", **details})
            for name, public in [("公网非TTY", PUBLIC_ORIGIN), ("局域网非TTY", "")]:
                directory = report / f"{index}-{name}"
                directory.mkdir()
                done = subprocess.run(
                    ["/bin/zsh", str(loader), str(ROOT), str(go), str(directory), public, "qr"],
                    env=dict(os.environ, TERM="xterm-256color", COLUMNS="120", GOPROXY="off", GOTOOLCHAIN="local"),
                    check=True, capture_output=True,
                )
                assert b"\x1b" not in done.stdout and not (directory / "open-args").exists()
                plain = done.stdout.decode()
                assert plain.count("网页二维码：") == 1 and "终端二维码" not in plain
                assert not any(char in plain for char in "▀▄█")
                for number, (_, address) in enumerate(web_addresses(public or LAN_ORIGIN), start=1):
                    assert plain.count(address + "\n") == 1
                    assert decode_png(directory / f"AccessQR/{number:02d}.png") == address
                (directory / "output.log").write_bytes(done.stdout)
                result["cases"].append({"script": index, "name": name, "status": "passed", "noBlockingInput": True, "noANSIOrGUI": True})
        result["after"] = {str(path.relative_to(ROOT)): sha(path) for path in inputs}
        assert result["source"] == result["after"]
        result["status"] = "passed"
    except Exception as error:
        result["status"] = "failed"
        result["error"] = str(error)
        raise
    finally:
        result["pass"] = sum(case["status"] == "passed" for case in result["cases"])
        (report / "summary.json").write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n")
        print(json.dumps({key: value for key, value in result.items() if key not in {"source", "after", "cases"}}, ensure_ascii=False))


if __name__ == "__main__":
    main()
