#!/usr/bin/env python3
"""仅新隔离实例：实际fzf、原生双PG/NATS、TLS、聊天及配对反部署。"""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import pty
import re
import select
import shutil
import signal
import socket
import struct
import subprocess
import termios
import time
import uuid
import ssl
import urllib.request
from urllib.parse import urlsplit


ROOT = Path(__file__).resolve().parents[4]
RUN = ROOT / "部署/MacOS/【MacOS】部署.command/【MacOS】部署.command"
UNDEPLOY = ROOT / "部署/MacOS/【MacOS】反部署.command/【MacOS】反部署.command"


def build_inputs():
    """只记录自有构建输入，排除缓存、生成物及第三方挂载。"""
    paths = [RUN, UNDEPLOY, ROOT / "部署/deploy-tools.lock.tsv"]
    paths.extend(ROOT / "代码/项目依赖/JobsMobileDB/代码/项目代码" / sample for sample in (
        "Tests/Example.cpp", "Tests/Support.hpp", "Include/jmdb.h",
    ))
    for directory in [
        ROOT / "代码/项目代码/后端/Go",
        ROOT / "代码/项目代码/项目代码/Web",
        ROOT / "官网",
        ROOT / "代码/项目依赖/JobsIMKits/官网",
        ROOT / "代码/项目依赖/JobsMobileDB/官网/Src",
        ROOT / "代码/项目依赖/JobsMobileDB/官网/public",
        ROOT / "部署/公共组件/依赖版本",
        ROOT / "部署/公共组件/地址二维码",
    ]:
        for path in directory.rglob("*"):
            if (path.is_file() and not path.is_symlink()
                    and not any(part in {"node_modules", "Dist", "Build", ".git", "第三方依赖", "vendor"}
                                for part in path.relative_to(directory).parts)
                    and path.suffix in {".go", ".mod", ".sum", ".ts", ".tsx", ".js", ".mjs", ".css", ".json", ".html", ".svg"}):
                paths.append(path)
    return {str(path.relative_to(ROOT)): hashlib.sha256(path.read_bytes()).hexdigest() for path in sorted(set(paths))}


def verify_web_entries(opener, origin, runtime):
    """逐一校验网关返回的网页、脚本与公开示例，避免误用客户端首页兜底。"""
    entries = {"/": "index.html", "/admin/": "index.html"}
    for page in ("website/", "website/JobsIMKits/", "website/JobsMobileDB/"):
        entries["/" + page] = page + "index.html"
    for asset in (
        "style.css", "earth.js", "JobsIMKits/site.js", "JobsIMKits/languages.js", "JobsIMKits/report-help.js", "JobsMobileDB/report-help.js",
        "JobsMobileDB/Results/latest.json", "JobsMobileDB/Dist/main.js",
        "JobsMobileDB/Dist/layers.js", "JobsMobileDB/Dist/Example.cpp.txt",
    ):
        entries[f"/website/{asset}"] = f"website/{asset}"

    verified = {}
    for route, asset in entries.items():
        with opener.open(origin + route, timeout=5) as response:
            if route.endswith(".js") and response.headers.get_content_type() not in {"application/javascript", "text/javascript"}:
                raise RuntimeError(f"官网脚本的响应类型不正确 {route}")
            if response.status != 200 or response.geturl() != origin + route or response.read() != (runtime / asset).read_bytes():
                raise RuntimeError(f"严格 HTTPS 页面与发布资源不同 {route}")
            verified[route] = response.status
    return verified


def free_port():
    """让内核选择当前未被占用的回环端口。"""
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        return listener.getsockname()[1]


def start_pty(arguments, environment):
    """用真实伪终端运行正式入口，保持fzf键盘路径。"""
    child, master = pty.fork()
    if child == 0:
        os.chdir("/")
        os.execvpe(arguments[0], arguments, environment)
    fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 140, 0, 0))
    return child, master


def wait_pty(child, master, log, responders, ready=None, timeout=300):
    """按实际提示发送方向键；任何业务失败都保留原始PTY日志。"""
    start = time.monotonic()
    output = b""
    sent = set()
    with log.open("ab") as stream:
        while time.monotonic() - start < timeout:
            readable, _, _ = select.select([master], [], [], 0.2)
            if readable:
                try:
                    data = os.read(master, 65536)
                except OSError:
                    data = b""
                if data:
                    if b"\x1b[6n" in data:
                        os.write(master, b"\x1b[30;1R")
                    if b"\x1b[?2004$p" in data:
                        os.write(master, b"\x1b[?2004;2$y")
                    output += data
                    stream.write(data)
                    stream.flush()
                    text = output.decode("utf-8", "replace")
                    for index, (prompt, answer) in enumerate(responders):
                        if index not in sent and prompt in text:
                            time.sleep(0.25)
                            if answer.endswith(b"\r") and len(answer) > 1:
                                os.write(master, answer[:-1])
                                time.sleep(0.5)
                                os.write(master, b"\r")
                            else:
                                os.write(master, answer)
                            sent.add(index)
            if ready is not None and ready():
                return {"running": True, "responses": sorted(sent)}
            waited, status = os.waitpid(child, os.WNOHANG)
            if waited:
                return {"exitCode": os.waitstatus_to_exitcode(status), "responses": sorted(sent)}
        raise RuntimeError("正式入口等待超时；原始PTY日志保留")


def main():
    """合成资料的完整新实例只在显式授权后创建。"""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--yes", action="store_true")
    parser.add_argument("--local-only", action="store_true", help="实际局域网调试部署并仅停保留，不建立穿透或清理数据")
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    if not args.yes:
        parser.error("需要--yes，仅授权本轮新隔离实例")
    developer_dir = "/Library/Developer/CommandLineTools"
    fixture_env = dict(os.environ, DEVELOPER_DIR=developer_dir)
    if not Path(developer_dir).is_dir() or subprocess.run(
        ["/usr/bin/xcrun", "--find", "devicectl"], env=fixture_env,
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5
    ).returncode == 0:
        parser.error("隔离测试使用不包含真机直传工具的 Command Line Tools")
    os.umask(0o077)
    token = uuid.uuid4().hex
    private = Path.home() / "Library/Application Support/JobsIM/DeploymentTests/Paired" / token
    private.mkdir(parents=True, mode=0o700)
    state, backups, recovery, tls = [private / name for name in ["State", "Backups", "Recovery", "TLSInput"]]
    tls.mkdir(mode=0o700)
    formal_host = "jobsim-online-fixture.invalid"
    report = args.report or ROOT / ".项目相关报告/测试/部署/20261118-成对部署反部署/MacOS" / ("原生集成-" + token)
    report.mkdir(parents=True, exist_ok=False)
    openssl = os.environ.get("JOBS_IM_OPENSSL", "/opt/homebrew/bin/openssl")
    with (private / "tls.log").open("wb") as log:
        def command(arguments):
            subprocess.run(arguments, check=True, stdout=log, stderr=log, timeout=30)
        command([openssl, "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-keyout", str(tls / "ca.key"), "-out", str(tls / "ca.crt"), "-subj", "/CN=JobsIM Synthetic Paired Test CA", "-addext", "basicConstraints=critical,CA:TRUE", "-addext", "keyUsage=critical,keyCertSign,cRLSign", "-addext", "subjectKeyIdentifier=hash"])
        command([openssl, "req", "-new", "-newkey", "rsa:2048", "-nodes", "-keyout", str(tls / "server.key"), "-out", str(tls / "server.csr"), "-subj", "/CN=localhost"])
        (tls / "server.ext").write_text(f"subjectAltName=DNS:localhost,DNS:{formal_host},IP:127.0.0.1\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nsubjectKeyIdentifier=hash\nauthorityKeyIdentifier=keyid,issuer\n")
        command([openssl, "x509", "-req", "-in", str(tls / "server.csr"), "-CA", str(tls / "ca.crt"), "-CAkey", str(tls / "ca.key"), "-set_serial", "0x" + uuid.uuid4().hex, "-days", "2", "-out", str(tls / "server.crt"), "-extfile", str(tls / "server.ext")])
    ports = [free_port() for _ in range(4)]
    role_base = 49101
    while True:
        probes = []
        try:
            for port in range(role_base, role_base + 9):
                probe = socket.socket()
                probe.bind(("127.0.0.1", port))
                probes.append(probe)
            break
        except OSError:
            role_base += 20
        finally:
            for probe in probes:
                probe.close()
    environment = dict(fixture_env, TERM="xterm-256color", GOMAXPROCS="2", GOFLAGS="-p=1", JOBS_IM_DEPENDENCY_CHECK_TIMEOUT_SECONDS="5", JOBS_IM_PG_PORT=str(ports[0]), JOBS_IM_JOURNAL_PORT=str(ports[1]), JOBS_IM_HTTPS_PORT=str(ports[2]), JOBS_IM_NATS_PORT=str(ports[3]), JOBS_IM_INTERNAL_PORT=str(role_base), JOBS_IM_BACKUP_DIR=str(backups), JOBS_IM_RECOVERY_DIR=str(recovery), JOBS_IM_PUBLIC_URL=f"https://{formal_host}:{ports[2]}", JOBS_IM_TLS_CERT=str(tls / "server.crt"), JOBS_IM_TLS_KEY=str(tls / "server.key"), JOBS_IM_TLS_CA=str(tls / "ca.crt"))
    if not args.local_only:
        tools = private / "Tools"
        tools.mkdir(mode=0o700)
        curl = tools / "curl"
        curl.write_text(
            '#!/bin/sh\n'
            'for item do\n'
            '  case "$item" in\n'
            '    "$JOBS_IM_TEST_FORMAL_URL"/*)\n'
            '      exec /usr/bin/curl --noproxy "*" --resolve "$JOBS_IM_TEST_FORMAL_RESOLVE" '
            '--cacert "$JOBS_IM_TEST_FORMAL_CA" "$@" ;;\n'
            '  esac\n'
            'done\n'
            'exec /usr/bin/curl "$@"\n'
        )
        curl.chmod(0o700)
        environment.update(PATH=os.pathsep.join([str(tools), environment.get("PATH", os.defpath)]),
                           JOBS_IM_TEST_FORMAL_URL=f"https://{formal_host}:{ports[2]}",
                           JOBS_IM_TEST_FORMAL_CA=str(tls / "ca.crt"),
                           JOBS_IM_TEST_FORMAL_RESOLVE=f"{formal_host}:{ports[2]}:127.0.0.1")
    before = {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in [RUN, UNDEPLOY]}
    summary = {"mode": "local-lan-stop" if args.local_only else "server-preserving-undeploy", "privateFixture": str(private), "ports": ports, "roleBase": role_base, "inputs": before, "buildInputs": build_inputs(), "realInstanceTouched": False, "physicalJournalDeletionAuthorized": False}
    controller = None
    try:
        controller, master = start_pty(["/bin/zsh", str(RUN), "run", "--yes", "--state", str(state)], environment)
        def web_runtime():
            roots = (tree / "site" for tree in state.glob("WebDist.*"))
            return next((tree for tree in roots if (tree / "index.html").is_file()), None)

        def healthy():
            receipt = state / "frontend-build.json"
            if not receipt.is_file() or web_runtime() is None or (state / "Lock").exists():
                return False
            console = (report / "部署PTY.log").read_text(errors="replace")
            lines = [line.strip() for line in re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", console).splitlines() if line.strip()]
            public = json.loads(receipt.read_text())["url"].rstrip("/")
            entries = (("项目官网", "/website/"), ("后端管理", "/admin/"), ("用户端", "/"))
            pairs = set(zip(lines, lines[1:]))
            if not all((label, public + route) in pairs for label, route in entries):
                return False
            origin = public if args.local_only else f"https://localhost:{ports[2]}"
            return subprocess.run(["/usr/bin/curl", "--noproxy", "*", "--fail", "--silent", "--cacert", str(state / "TLS/ca.crt"), "--max-time", "1", f"{origin}/api/health"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0
        responders = [("部署模式 >", b"\r"), ("本地调试访问方式 >", b"\r")] if args.local_only else [("部署模式 >", b"\x1b[B\r")]
        responders.append(("部署前是否归零", b"\r"))
        # 二维码先留屏，测试若读到提示则显式回车打开菜单；健康等待不依赖菜单选择。
        responders.append(("按回车打开项目官网和后端管理，再进入运行菜单", b"\r"))
        summary["deployment"] = wait_pty(controller, master, report / "部署PTY.log", responders, healthy)
        if not summary["deployment"].get("running"):
            raise RuntimeError("部署未就绪，请检查 PTY 日志和本轮入口地址")
        descriptor = json.loads((state / "connection.json").read_text())
        build_receipt = json.loads((state / "frontend-build.json").read_text())
        expected_mode = "debug" if args.local_only else "online"
        if build_receipt["deploymentId"] != descriptor["deploymentId"] or build_receipt["mode"] != expected_mode or urlsplit(build_receipt["url"]).port != ports[2]:
            raise RuntimeError("前端构建收据的实例、模式或实际 HTTPS 端口不符")
        summary["frontendBuildReceipt"] = build_receipt
        origin = build_receipt["url"] if args.local_only else f"https://localhost:{ports[2]}"
        summary["deploymentID"] = descriptor["deploymentId"]
        summary["ledgerCreated"] = (state / ".Deployment/origin").is_file()
        context = ssl.create_default_context(cafile=str(state / "TLS/ca.crt"))
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), urllib.request.HTTPSHandler(context=context))
        with opener.open(f"{origin}/", timeout=5) as response:
            homepage = response.read()
        assets = re.findall(rb'(?:src|href)="(/assets/[^"?#]+)"', homepage)
        summary["servedAssets"] = []
        runtime = web_runtime()
        summary["verifiedWebEntries"] = verify_web_entries(opener, origin, runtime)
        for asset in assets:
            route = asset.decode()
            with opener.open(f"{origin}{route}", timeout=5) as response:
                actual = response.read()
            expected = (runtime / route.lstrip("/")).read_bytes()
            if actual != expected:
                raise RuntimeError("严格HTTPS静态资源与本轮运行资产不同")
            summary["servedAssets"].append({"route": route, "sha256": hashlib.sha256(actual).hexdigest(), "runtimeBytesMatch": True})
        summary["backendBinarySHA256"] = hashlib.sha256((state / "Bin/JobsIMd").read_bytes()).hexdigest()
        toolchains = Path.home() / "Library/Application Support/JobsIM/Toolchains"
        node_paths = [os.environ.get("PATH", os.defpath), "/opt/homebrew/opt/node/bin", "/usr/local/opt/node/bin"]
        node_paths.extend(str(tool.parent) for tool in toolchains.glob("node-*/bin/node"))
        node = shutil.which("node", path=os.pathsep.join(node_paths))
        if node is None:
            raise RuntimeError("缺少可执行的 Node，无法执行严格 HTTPS 聊天验证。")
        smoke_environment = dict(environment, NODE_EXTRA_CA_CERTS=str(state / "TLS/ca.crt"), JOBS_IM_TEST_URL=origin)
        with (report / "严格TLS双账户链路.log").open("wb") as log:
            smoke = subprocess.run([node, str(ROOT / "测试/部署/MacOS/ContractSmoke.mjs")], env=smoke_environment, stdout=log, stderr=log, timeout=60)
        summary["contractSmokeExit"] = smoke.returncode
        if smoke.returncode:
            raise RuntimeError("严格TLS聊天链路失败")
        if args.local_only:
            summary["noTunnelStarted"] = not (state / "Processes/tunnel.pid").exists()
            with (report / "仅停保留.log").open("wb") as log:
                stopped = subprocess.run(["/bin/zsh", str(UNDEPLOY), "stop", "--yes", "--no-backup", "--state", str(state)], env=environment, stdout=log, stderr=log, timeout=60)
            summary["stopExit"] = stopped.returncode
            summary["allDataRetained"] = all((state / p).exists() for p in ["MainDatabase/PG_VERSION", "JournalDatabase/PG_VERSION", "Application/instance.json", "Secrets/operator.password", "TLS/ca.key"])
            summary["inputStable"] = {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in [RUN, UNDEPLOY]} == before
            summary["buildInputsAfter"] = build_inputs()
            summary["buildInputsStable"] = summary["buildInputsAfter"] == summary["buildInputs"]
            summary["status"] = "passed-local-lan-stop" if all([stopped.returncode == 0, summary["noTunnelStarted"], summary["allDataRetained"], summary["inputStable"], summary["buildInputsStable"]]) else "failed"
            if summary["status"] != "passed-local-lan-stop":
                raise RuntimeError("同网调试启动／不建穿透／仅停保留验证失败")
            return
        unchild, unmaster = start_pty(["/bin/zsh", str(UNDEPLOY), "undeploy", "--yes", "--state", str(state)], environment)
        summary["undeployment"] = wait_pty(unchild, unmaster, report / "反部署PTY.log", [("反部署 >", b"\x1b[B\r"), ("按回车执行以上清理", b"\r")], timeout=420)
        os.close(unmaster)
        if summary["undeployment"].get("exitCode") != 0:
            raise RuntimeError("正式反部署未成功；保留源资料")
        summary["deploymentBinaryRemoved"] = not (state / "Bin").exists()
        summary["businessDataRetained"] = all((state / p).exists() for p in ["MainDatabase/PG_VERSION", "Application/instance.json"])
        summary["dataPolicy"] = (state / ".Deployment/undeploy/data-choice").read_text().strip()
        summary["journalAndKeysPreserved"] = all((state / p).exists() for p in ["JournalDatabase/PG_VERSION", "Application/instance.json", "Secrets/operator.password", "Secrets/journal.password", "TLS/server.key", ".Deployment/undeploy/phase"])
        summary["archives"] = [p.name for p in backups.glob("*.cms")]
        summary["recoveryKeyPreserved"] = (recovery / "key.pem").is_file()
        summary["portsReleased"] = True
        for port in ports:
            with socket.socket() as probe:
                if probe.connect_ex(("127.0.0.1", port)) == 0:
                    summary["portsReleased"] = False
        summary["status"] = "passed-partial-protected-retained" if all([summary["deploymentBinaryRemoved"], summary["businessDataRetained"], summary["dataPolicy"] == "preserve", summary["journalAndKeysPreserved"], summary["portsReleased"]]) else "failed"
        summary["after"] = {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in [RUN, UNDEPLOY]}
        summary["inputStable"] = summary["after"] == before
        summary["buildInputsAfter"] = build_inputs()
        summary["buildInputsStable"] = summary["buildInputsAfter"] == summary["buildInputs"]
        if not summary["inputStable"] or not summary["buildInputsStable"]:
            summary["status"] = "failed-input-drift"
        if summary["status"] != "passed-partial-protected-retained":
            raise RuntimeError("清理、保护、资源释放或输入稳定性检查未全部通过")
    except Exception as error:
        summary["status"] = "failed"
        summary["error"] = str(error)
        raise
    finally:
        if controller:
            try:
                if os.getpgid(controller) == controller:
                    os.killpg(controller, signal.SIGTERM)
                else:
                    os.kill(controller, signal.SIGTERM)
            except ProcessLookupError:
                pass
            try:
                wait_pty(controller, master, report / "部署收尾PTY.log", [], timeout=30)
            except (OSError, ChildProcessError, RuntimeError):
                pass
            os.close(master)
        (report / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
        print(json.dumps(summary, ensure_ascii=False))


if __name__ == "__main__":
    main()
