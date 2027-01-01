#!/usr/bin/env python3
"""Run this phase's temporary HTTPS gateway with a new, local PG and NATS."""
import argparse
from contextlib import contextmanager
import ipaddress
import os
from pathlib import Path
import platform
import secrets
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time
import uuid


ROOT = Path(__file__).resolve().parents[5]
PG_PORT = 62381


def environment():
    # No inherited production endpoint, PG service, proxy or toolchain download.
    env = {k: os.environ[k] for k in ("HOME", "PATH", "TMPDIR", "LANG", "GOPATH", "GOCACHE")
           if k in os.environ}
    tools = Path.home() / "Library/Developer/JobsServices/IMServer/Toolchains"
    arch = "arm64" if platform.machine() == "arm64" else "amd64"
    for name, pattern in (
        ("go", f"Go/*/MacOS-{arch}/go/bin/go"),
        ("pg_ctl", "PostgreSQL/*/bin/pg_ctl"),
        ("nats-server", f"Tools/nats-server/*/MacOS-{arch}/payload/nats-server"),
    ):
        if not shutil.which(name, path=env["PATH"]):
            choices = sorted(tools.glob(pattern), key=lambda p: p.stat().st_mtime)
            if choices:
                env["PATH"] = str(choices[-1].parent) + os.pathsep + env["PATH"]
    for name in ("go", "initdb", "pg_ctl", "psql", "node", "nats-server"):
        if not shutil.which(name, path=env["PATH"]):
            raise SystemExit(f"缺少本地工具 {name}")
    env.update(GOENV="off", GOPROXY="off", GOTOOLCHAIN="local", GOWORK="off",
               GOFLAGS="-mod=readonly -run=^TestIOSLiveGateway$ -timeout=35m -count=1 -v",
               JOBS_IM_IOS_GATEWAY="1", JOBS_IM_SYNC_SCHEMAS_TEST="1",
               JOBS_IM_SYNC_SCHEMAS_REALM_URL="https://127.0.0.1:62483")
    for name in ("IOS_STATE", "IOS_ADDR", "IOS_CRT", "IOS_KEY", "IOS_CA", "IOS_FILE",
                 "IOS_FILE_NAME", "IOS_SMOKE", "IOS_TEST_REGISTRATION", "IOS_TEST_ONLY"):
        if name in os.environ:
            env[name] = os.environ[name]
    host, port = env["IOS_ADDR"].rsplit(":", 1)
    address = ipaddress.IPv4Address(host)
    private = any(address in ipaddress.ip_network(v)
                  for v in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"))
    if not (address.is_loopback or private) or not 1024 <= int(port) <= 65535:
        raise SystemExit("只接受回环或本机私有 IPv4 和非特权测试端口")
    if env.get("IOS_SMOKE") == "1" and not address.is_loopback:
        raise SystemExit("自动回环测试禁止对外监听")
    for name in ("IOS_CRT", "IOS_KEY", "IOS_CA", "IOS_FILE"):
        if not env.get(name) and name in ("IOS_CA", "IOS_FILE"):
            continue
        path = Path(env[name])
        if not path.is_absolute() or not path.is_file():
            raise SystemExit(f"{name} 需要文件绝对路径")
    state = Path(env["IOS_STATE"])
    if not state.is_absolute() or state.is_symlink() or state.resolve().is_relative_to(ROOT):
        raise SystemExit("IOS_STATE 需要工程外独立临时目录的绝对路径")
    state.mkdir(mode=0o700, exist_ok=True)
    if state.stat().st_uid != os.getuid() or state.stat().st_mode & 0o077:
        raise SystemExit("IOS_STATE 需要当前用户所有的 0700 临时目录")
    for item in ("ready.json", "events.jsonl", "stop", "nats.log", "echoOne", "echoGroup", "fileOK"):
        if os.path.lexists(state / item):
            raise SystemExit("请为本轮使用新的 IOS_STATE")
    return env, state


@contextmanager
def postgres(env, folder):
    with socket.socket() as sock:
        # Match PostgreSQL's TIME_WAIT handling. No SO_REUSEPORT or connection
        # probe: bind + listen must both succeed without sharing a live listener.
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        sock.bind(("127.0.0.1", PG_PORT))
        sock.listen(1)
    run = uuid.uuid4()
    role = "s2_owner_" + run.hex[:12]
    password = secrets.token_hex(32)
    home = Path.home() / "Library/Application Support/JobsIM/Integration"
    if home.resolve() != home:
        raise SystemExit("PG 测试凭据目录不能经由软链接")
    home.mkdir(mode=0o700, parents=True, exist_ok=True)
    private = home / str(run)
    private.mkdir(mode=0o700)
    db = folder / "cluster"
    try:
        pgpass = private / "Safety/Secrets/pgpass"
        pgpass.parent.mkdir(parents=True)
        pgpass.write_text(f"127.0.0.1:{PG_PORT}:*:{role}:{password}\n")
        url = f"postgres://{role}@127.0.0.1:{PG_PORT}/postgres?sslmode=disable"
        env.update(PGPASSFILE=str(pgpass), PGCONNECT_TIMEOUT="4", JOBS_IM_SYNC_SCHEMAS_ADMIN_URL=url)
        pw = folder / "password"
        pw.write_text(password + "\n")
        subprocess.run(["initdb", "-D", db, "-U", role, "--auth=scram-sha-256",
                        "--locale=C", "--encoding=UTF8", f"--pwfile={pw}"],
                       env=env, check=True, stdout=subprocess.DEVNULL)
        pw.unlink()
        control = ["pg_ctl", "-w", "-D", db]
        flags = f"-h 127.0.0.1 -p {PG_PORT} -k {folder} -c log_min_error_statement=panic"

        def query(sql):
            return subprocess.check_output(["psql", "-X", "-At", "-w", url, "-c", sql],
                                           env=env, text=True).strip()

        try:
            subprocess.run([*control, "-l", folder / "postgres.log", "-o", flags, "start"],
                           env=env, check=True)
            # Confirm that our own data directory published this loopback
            # listener before making even the first maintenance connection.
            pid = (db / "postmaster.pid").read_text().splitlines()
            if len(pid) < 6 or pid[1] != str(db) or pid[3] != str(PG_PORT) or pid[5] != "127.0.0.1":
                raise RuntimeError("测试库未在指定回环端口完成独立启动")
            if query("SHOW data_directory") != str(db):
                raise RuntimeError("本机 PG 数据目录不属于本次测试")
            yield
            if query("SELECT count(*) FROM pg_database WHERE datname LIKE 'jobsim_sync_schemas_%'") != "0":
                raise RuntimeError("本期临时子库未正常退出")
        finally:
            if (db / "postmaster.pid").exists():
                subprocess.run([*control, "stop", "-m", "fast"], env=env, check=True)
    finally:
        shutil.rmtree(private)


@contextmanager
def jetstream(env, folder, state):
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    token = secrets.token_hex(32)
    secret = folder / "token"
    secret.write_text(token)
    config = folder / "nats.conf"
    config.write_text(f'listen: "127.0.0.1:{port}"\nauthorization {{ token: "{token}" }}\n'
                      f'jetstream {{ store_dir: "{folder}/nats" }}\n')
    env.update(IOS_NATS=f"nats://127.0.0.1:{port}", IOS_TOKEN=str(secret))
    command = [shutil.which("nats-server", path=env["PATH"]), "-c", config]
    with (state / "nats.log").open("x") as log, \
            subprocess.Popen(command, env={}, stdout=log, stderr=log) as server:
        try:
            time.sleep(0.3)
            if server.poll() is not None:
                raise RuntimeError("启动独立 NATS 失败")
            yield
        finally:
            server.terminate()
            server.wait(timeout=10)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--execute", required=True, action="store_true", help="明确授权启动本轮隔离测试")
    parser.parse_args()
    print("仅启动本期临时测试服务。每次创建独立数据库、消息队列和测试账号，退出时自动清理。", flush=True)
    os.umask(0o077)
    env, state = environment()

    def stop(*_):
        (state / "stop").touch(exist_ok=True)

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    with tempfile.TemporaryDirectory(dir="/tmp", prefix="jobsim-ios-") as ephemeral:
        folder = Path(ephemeral).resolve()
        with postgres(env, folder), jetstream(env, folder, state):
            try:
                command = [sys.executable, ROOT / ".测试/后端/运行测试.py", "--backend-only"]
                result = subprocess.run(command, env=env, start_new_session=True)
            finally:
                (state / "ready.json").unlink(missing_ok=True)
            return result.returncode


if __name__ == "__main__":
    sys.exit(main())

