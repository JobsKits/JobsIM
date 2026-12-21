#!/usr/bin/env python3
"""在独占回环夹具复现 JobsIM 单机消息、补拉和附件压测。"""

import argparse
from concurrent.futures import ThreadPoolExecutor
import base64
import hashlib
import http.client
import json
import math
import os
import re
import secrets
import socket
import struct
import sys
import tempfile
import threading
import time
import urllib.parse
from pathlib import Path
import ssl
import subprocess
import uuid


def unique():
    return str(uuid.uuid4())


def stats(points):
    if not points:
        return {"n": 0}
    ordered = sorted(points)
    return {"n": len(ordered), **{name: round(ordered[math.ceil(len(ordered)*p)-1], 2)
            for name, p in (("p50_ms", .5), ("p95_ms", .95), ("p99_ms", .99), ("max_ms", 1))}}


def measure(trust, port, sql, pg_port, state, nats, nats_binary, nats_config, log, monitor_port, environment):
    requests = threading.local()
    lock = threading.Lock()
    measures = {}
    sent = {}
    seen = {}
    failures = []
    ready = threading.Event()
    stop = threading.Event()
    sample_done = threading.Event()
    nats_samples = []
    queue_samples = []
    broker = [nats]
    W = 8
    ACCOUNTS = 20
    TOTAL = 300
    OFFLINE = 20

    def connect():
        return http.client.HTTPSConnection("127.0.0.1", port, context=trust, timeout=20)

    def record(tag, ms):
        with lock:
            measures.setdefault(tag, []).append(ms)

    class UnexpectedHTTP(RuntimeError):
        def __init__(self, status, path, code):
            super().__init__(f"{path} returned HTTP {status} ({code})")
            self.status = status

    def request(method, path, actor=None, payload=None, content_type="application/json", want=200, tag=None):
        conn = getattr(requests, "connection", None)
        if conn is None:
            conn = requests.connection = connect()
        headers = {"Content-Type": content_type}
        if actor:
            headers["Authorization"] = "Bearer " + actor["token"]
        data = json.dumps(payload).encode() if isinstance(payload, dict) else payload
        start = time.monotonic()
        conn.request(method, path, body=data, headers=headers)
        response = conn.getresponse()
        raw = response.read()
        if not (response.status == want):
            error = json.loads(raw).get("error", {}).get("code", "unknown")
            raise UnexpectedHTTP(response.status, f"{method} {path.partition('?')[0]}", error)
        if tag:
            record(tag, (time.monotonic()-start)*1000)
        return json.loads(raw) if "application/json" in response.headers.get("Content-Type", "") else raw

    class LiveUnavailable(RuntimeError):
        pass

    def websocket(actor):
        start = time.monotonic()
        stream = trust.wrap_socket(socket.create_connection(("127.0.0.1", port), timeout=10), server_hostname="127.0.0.1")
        key = base64.b64encode(os.urandom(16)).decode("ascii")
        data = [f"GET /api/sync/live HTTP/1.1", f"Host: 127.0.0.1:{port}", "Connection: Upgrade",
                "Upgrade: websocket", "Sec-WebSocket-Version: 13", f"Sec-WebSocket-Key: {key}",
                f"Authorization: Bearer {actor['token']}", ""]
        stream.sendall(("\r\n".join(data)+"\r\n").encode("ascii"))
        response = b""
        while not response.endswith(b"\r\n\r\n"):
            piece = stream.recv(1)
            if not piece or len(response) > 8192:
                raise RuntimeError("WSS disconnected before handshake completed")
            response += piece
        status = response.split(b"\r\n")[0]
        if not status.startswith(b"HTTP/1.1 101"):
            stream.close()
            if status.startswith(b"HTTP/1.1 503"):
                raise LiveUnavailable()
            raise RuntimeError(status.decode("ascii"))
        expected = base64.b64encode(hashlib.sha1((key+"258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode("ascii")).digest())
        if expected not in response:
            raise RuntimeError("invalid WSS handshake response")
        record("wss_handshake", (time.monotonic()-start)*1000)
        return stream

    def frame(stream):
        def read(size):
            buf = b""
            while len(buf) < size:
                piece = stream.recv(size-len(buf))
                if not piece:
                    raise RuntimeError("WSS frame ended")
                buf += piece
            return buf
        header = read(2)
        size = header[1] & 127
        if size == 126:
            size = struct.unpack("!H", read(2))[0]
        elif size == 127:
            size = struct.unpack("!Q", read(8))[0]
        data = read(size)
        opcode = header[0] & 15
        if opcode == 9:
            mask = secrets.token_bytes(4)
            stream.sendall(bytes([0x8a, 0x80+size])+mask+bytes(value ^ mask[i%4] for i, value in enumerate(data)))
        if opcode == 1:
            observed = json.loads(data)
            if observed != {"type": "sync_available", "version": 1}:
                raise RuntimeError("unexpected WSS hint")
            return True
        if opcode == 8:
            raise RuntimeError("WSS disconnected during test")
        return False

    print("准备合成账户和测试群", file=sys.stderr, flush=True)
    def register(index):
        return request("POST", "/api/auth/register", payload={"username": f"isolatedload_{index:02d}", "password": "Synthetic fixture phrase "+unique(), "requestId": unique(), "deviceName": "isolated-load"})
    # Registration is setup, not part of the measured workload.
    actors = [register(index) for index in range(ACCOUNTS)]
    group_owner = actors[0]
    for other in actors[1:]:
        friendship = request("POST", "/api/contacts/requests", group_owner, {"userId": other["user"]["id"], "requestId": unique()})
        request("POST", "/api/contacts/requests/"+friendship["id"]+"/accept", other, {})
    group = request("POST", "/api/conversations", group_owner, {"kind": "group", "title": "Synthetic hot group", "memberIds": [actor["user"]["id"] for actor in actors[1:]]})
    conversation = group["id"]
    path = f"/api/conversations/{conversation}/messages"
    writers = actors[:W]
    admissions = {a["user"]["id"]: next(c["sendAdmission"] for c in request("GET", "/api/conversations", a)["items"] if c["id"] == conversation) for a in writers}
    readers = actors[W:]
    live = readers[0]
    offline = readers[1:]
    cursors = {}
    for reader in readers:
        store = unique()
        request("PUT", "/api/sync/device", reader, {"requestId": unique(), "storeGeneration": store, "schemaVersion": "1"})
        snap = request("POST", "/api/sync/snapshots", reader, {"requestId": unique(), "storeGeneration": store, "schemaVersion": "1", "pageSize": 100}, want=201)
        cursors[reader["user"]["id"]] = snap["boundaryToken"]

    def status_file():
        return state / "Logs/pg-Main.log"

    pg_start = status_file().stat().st_size

    def samples():
        # Each sample uses a separate loopback operator connection.
        try:
            while not sample_done.is_set():
                query = """SELECT (SELECT count(*) FROM message.sync_outbox o WHERE o.revision > p.revision),
                 (SELECT COALESCE(extract(epoch FROM clock_timestamp()-min(created_at))*1000,0) FROM message.sync_outbox o WHERE o.revision>p.revision),
                 (SELECT count(*) FROM pg_stat_activity WHERE datname IN ('jobsim_message','jobsim_sync') AND wait_event_type='Lock')
                 FROM message.sync_publication p WHERE singleton"""
                row = sql(pg_port, "jobsim_message", query)
                n, age, waiters = row.split("|")
                queue_samples.append((time.monotonic(), int(n), float(age), int(waiters)))
                monitor = http.client.HTTPConnection("127.0.0.1", monitor_port, timeout=.25)
                try:
                    monitor.request("GET", "/jsz?streams=true&consumers=true")
                    reply = monitor.getresponse()
                    status = json.loads(reply.read())
                    consumer = next(row for account in status.get("account_details", [])
                                    for stream in account.get("stream_detail", [])
                                    for row in stream.get("consumer_detail", []) if row["name"] == "JSIM_SYNC")
                    nats_samples.append((time.monotonic(), consumer["num_pending"], consumer["num_ack_pending"]))
                except (OSError, StopIteration):
                    pass
                finally:
                    monitor.close()
                sample_done.wait(.08)
        except Exception as err:
            with lock:
                failures.append(str(err))

    def drain(reader, scenario):
        user = reader["user"]["id"]
        until_converged = {}
        while True:
            query = urllib.parse.urlencode({"cursor": cursors[user], "schemaVersion": "1", "limit": 50})
            started = time.monotonic()
            for attempt in range(3):
                try:
                    reply = request("GET", "/api/sync/changes?"+query, reader)
                    break
                except UnexpectedHTTP as failure:
                    if failure.status not in (500, 503) or attempt == 2:
                        raise
                    record(f"{scenario}_http_{failure.status}_retry", 1)
                    time.sleep(.15 * (attempt+1))
            record(scenario+"_sync_page", (time.monotonic()-started)*1000)
            if reply["snapshotRequired"]:
                raise RuntimeError("unexpected snapshot requirement")
            for item in reply["items"]:
                if item.get("ref", {}).get("kind") == "message":
                    mid = item["ref"]["id"]
                    until_converged[mid] = time.monotonic()
            cursors[user] = reply["cursor"]
            if not reply["hasMore"]:
                return until_converged

    def send(index, kind="text", attachment=None):
        actor = writers[index % W]
        req = {"clientMsgId": unique(), "type": kind, "text": f"synthetic fixture {kind} {index}", "restoreEpoch": "1",
               "sendAdmission": admissions[actor["user"]["id"]]}
        if attachment:
            req["attachmentId"] = attachment
        start = time.monotonic()
        for attempt in range(4):
            try:
                got = request("POST", path, actor, req)
                break
            except UnexpectedHTTP as failure:
                if failure.status not in (500, 503) or attempt == 3:
                    raise
                record(f"send_http_{failure.status}_retry", 1)
                time.sleep(.25 * (attempt + 1))
                try:
                    got = request("POST", f"/api/conversations/{conversation}/message-results", actor, req)
                    break
                except UnexpectedHTTP as lookup:
                    if lookup.status not in (404, 500, 503):
                        raise
        record("message_send", (time.monotonic()-start)*1000)
        with lock:
            sent[got["id"]] = start
        return got["id"]

    def reader_loop():
        try:
            with websocket(live) as stream:
                stream.settimeout(1.0)
                drain(live, "idle")
                ready.set()
                while not stop.is_set():
                    try:
                        changed = frame(stream)
                        if changed:
                            with lock:
                                measures.setdefault("wss_hints", []).append(1)
                    except TimeoutError:
                        changed = True
                    if changed:
                        new = drain(live, "live")
                        with lock:
                            seen.update(new)
        except Exception as err:
            with lock:
                failures.append(str(err))

    def media(index):
        name = f"fixture-{index}.txt"
        data = (bytes([(index+32)%95+32]) * (1 << 20))
        digest = hashlib.sha256(data).hexdigest()
        actor = writers[index % W]
        bound = "benchmark-"+unique()
        form = b""
        if actor.get("familyId"):
            fields = {"requestId": unique(), "userId": actor["user"]["id"], "deviceId": actor["deviceId"],
                      "familyId": actor["familyId"], "restoreEpoch": "1", "name": name, "size": str(len(data)), "sha256": digest}
            for key, value in fields.items():
                form += f'--{bound}\r\nContent-Disposition: form-data; name="{key}"\r\n\r\n{value}\r\n'.encode()
        form += f'--{bound}\r\nContent-Disposition: form-data; name="file"; filename="{name}"\r\nContent-Type: application/octet-stream\r\n\r\n'.encode()+data+f"\r\n--{bound}--\r\n".encode()
        uploaded = request("POST", "/api/media", actor, form, "multipart/form-data; boundary="+bound, tag="media_upload")
        mid = send(index, "file", uploaded["id"])
        downloaded = request("GET", "/api/media/"+uploaded["id"], live, tag="media_download")
        if hashlib.sha256(downloaded).hexdigest() != digest:
            raise RuntimeError("download did not match original attachment bytes")
        return mid

    def reconnect(reader):
        start = time.monotonic()
        try:
            with websocket(reader):
                replay = drain(reader, "reconnect")
        except LiveUnavailable:
            record("initial_wss_503", 1)
            replay = drain(reader, "reconnect")
            record("reconnect_complete", (time.monotonic()-start)*1000)
            while time.monotonic() < start + 12:
                try:
                    with websocket(reader):
                        record("reconnect_wss_restored", (time.monotonic()-start)*1000)
                        return replay
                except LiveUnavailable:
                    time.sleep(.2)
            raise RuntimeError("WSS did not recover after JetStream restart")
        record("reconnect_complete", (time.monotonic()-start)*1000)
        record("reconnect_wss_restored", (time.monotonic()-start)*1000)
        return replay

    def phase(name, operation, count, workers):
        began = time.monotonic()
        with ThreadPoolExecutor(max_workers=workers) as pool:
            result = list(pool.map(operation, range(count)))
        print(f"{name}，{count} 次用时 {time.monotonic()-began:.2f}s", file=sys.stderr, flush=True)
        return result

    sampler = threading.Thread(target=samples)
    watcher = threading.Thread(target=reader_loop)
    sampler.start()
    watcher.start()

    try:
        if not ready.wait(10):
            raise RuntimeError("live observer not ready")
        hot_start = time.monotonic()
        hot_ids = set(phase("热群发送", send, TOTAL, W))
        hot_rate = TOTAL / (time.monotonic()-hot_start)
        # Exercise actual broker restart and durable owner backlog.
        nats.terminate()
        nats.wait(timeout=8)
        stopped_at = time.monotonic()
        replay_ids = set(phase("JetStream 停机期间发送", lambda i: send(TOTAL+i), OFFLINE, W))
        restart = time.monotonic()
        broker[0] = subprocess.Popen([nats_binary, "-c", nats_config], env=environment, stdout=log, stderr=log)
        # Attachments and the reconnect storm share one loopback node.
        with ThreadPoolExecutor(max_workers=12) as pool:
            media_future = pool.submit(phase, "附件上传、发消息和下载", media, 32, 4)
            recovery = list(pool.map(reconnect, offline))
            attachments = set(media_future.result())
        missing_replays = {i: len((hot_ids | replay_ids)-r.keys()) for i, r in enumerate(recovery) if not (hot_ids | replay_ids) <= r.keys()}
        if missing_replays:
            raise RuntimeError(f"missing after reconnect replay: {missing_replays}")
        want = hot_ids | replay_ids | attachments
        until = time.monotonic()+20
        while not want <= seen.keys() and time.monotonic() < until:
            time.sleep(.1)
        if not want <= seen.keys():
            raise RuntimeError(f"missing {len(want-seen.keys())} live observer messages")
        with lock:
            for item in hot_ids:
                record_ms = (seen[item]-sent[item])*1000
                measures.setdefault("hot_send_start_to_visible", []).append(record_ms)
            for item in attachments:
                measures.setdefault("media_message_send_start_to_visible", []).append((seen[item]-sent[item])*1000)
        drained = None
        for stamp, size, _, _ in queue_samples:
            if stamp > restart and size == 0:
                drained = stamp - restart
                break
        if drained is None:
            until = time.monotonic()+10
            while time.monotonic() < until:
                drained = next((stamp-restart for stamp, size, _, _ in queue_samples if stamp > restart and size == 0), None)
                if drained is not None:
                    break
                time.sleep(.1)
        if drained is None:
            raise RuntimeError("owner backlog never drained after broker restart")
        if not nats_samples:
            raise RuntimeError("NATS monitoring never provided consumer samples")
    finally:
        stop.set()
        sample_done.set()
        watcher.join(timeout=15)
        sampler.join(timeout=15)
        if broker[0] is not nats and broker[0].poll() is None:
            broker[0].terminate()
            broker[0].wait(timeout=10)
    if failures:
        raise RuntimeError(str(failures))
    pg_section = status_file().read_bytes()[pg_start:].decode(errors="replace")
    waits = {"conversation_sequence": [], "owner_sync_clock": [], "owner_import": [],
             "publication_checkpoint": [], "sync_stream_sequence": [], "other": []}
    switches = [("message.heads", "conversation_sequence"), ("sync_clock", "owner_sync_clock"),
                ("sync.owner_import", "owner_import"), ("sync_publication", "publication_checkpoint"),
                ("INSERT INTO sync.events", "sync_stream_sequence")]
    for block in re.split(r'(?m)^(?=\d{4}-\d\d-\d\d [^\n]+?\[\d+\] (?:LOG|ERROR):)', pg_section):
        first = block.splitlines()[0] if block else ''
        match = re.search(r'process \d+ acquired .*? after ([0-9.]+) ms', first)
        if match:
            bucket = next((key for text, key in switches if text in block), "other")
            waits[bucket].append(float(match[1]))
    report = {
        "accounts": ACCOUNTS, "writers": W, "reconnect_clients": len(offline), "hot_messages": TOTAL, "offline_messages": OFFLINE,
        "attachments": len(attachments), "attachment_bytes_each": 1 << 20, "media_workers": 4, "hot_throughput_per_second": round(hot_rate, 2),
        "broker_outage_seconds": round(restart-stopped_at, 2), "sampled_backlog_max": max(v[1] for v in queue_samples),
        "sampled_backlog_max_age_ms": round(max(v[2] for v in queue_samples), 2),
        "owner_backlog_drained_after_restart_seconds": round(drained, 2), "sampled_pg_message_sync_max_concurrent_lock_waiters": max(v[3] for v in queue_samples),
        "backlog_samples": len(queue_samples), "nats_consumer_samples": len(nats_samples),
        "nats_consumer_waiting_peak": max(row[1] for row in nats_samples),
        "nats_consumer_unacked_peak": max(row[2] for row in nats_samples),
        "initial_wss_503": len(measures.pop("initial_wss_503", [])),
        "transient_retries": {key: len(measures.pop(key)) for key in tuple(measures) if key.endswith("_retry")}, "wss_hints": len(measures.pop("wss_hints", [])),
        "postgres_completed_lock_waits_over_1ms": {key:stats(points) for key,points in waits.items()},
        "latency": {key:stats(points) for key,points in measures.items()},
    }
    return report


def reserve_ports():
    listeners = []
    try:
        for _ in range(5):
            listener = socket.socket()
            listeners.append(listener)
            listener.bind(("127.0.0.1", 0))
        ports = [listener.getsockname()[1] for listener in listeners]
        for base in range(42000, 54000, 13):
            block = []
            try:
                for port in range(base, base + 9):
                    listener = socket.socket()
                    block.append(listener)
                    listener.bind(("127.0.0.1", port))
                return ports, base
            except OSError:
                continue
            finally:
                for listener in block:
                    listener.close()
    finally:
        for listener in listeners:
            listener.close()
    raise RuntimeError("没有可用的九个连续回环端口")


def wait_ready(process, check):
    deadline = time.monotonic() + 20
    while time.monotonic() < deadline and process.poll() is None:
        try:
            if check():
                return
        except OSError:
            pass
        time.sleep(.1)
    raise RuntimeError("隔离服务启动失败")


def stop_child(process):
    if process is None or process.poll() is not None:
        return
    process.terminate()
    try:
        process.wait(timeout=10)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()


def run_fixture(args, root):
    state = root / "instance"
    app_state = state / "Application"
    secrets_dir = state / "Secrets"
    logs = state / "Logs"
    for folder in (app_state, secrets_dir, logs):
        folder.mkdir(parents=True, mode=0o700)
    ([pg_port, journal_port, https_port, nats_port, monitor_port], role_base) = reserve_ports()
    password = secrets.token_hex(24)
    password_file = secrets_dir / "postgres.password"
    password_file.write_text(password + "\n")
    token = secrets.token_hex(32)
    token_file = secrets_dir / "nats.token"
    token_file.write_text(token + "\n")
    nats_config = secrets_dir / "nats.conf"
    store = app_state / "JetStream"
    nats_config.write_text(f'''host: "127.0.0.1"
port: {nats_port}
http: "127.0.0.1:{monitor_port}"
authorization {{ token: "{token}" }}
jetstream {{ store_dir: "{store}", max_file_store: 536870912, max_memory_store: 33554432 }}
''')
    cert, key = secrets_dir / "ca.crt", secrets_dir / "server.key"
    subprocess.run([args.openssl, "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
                    "-keyout", key, "-out", cert, "-subj", "/CN=isolated-jobsim-test",
                    "-addext", "subjectAltName=IP:127.0.0.1"],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    trust = ssl.create_default_context(cafile=str(cert))
    env = {name: value for name, value in os.environ.items() if not name.startswith(("JOBS_IM_", "PG"))}
    env.update(
        PGPASSWORD=password, LC_ALL="C",
        JOBS_IM_NATS_URL=f"nats://127.0.0.1:{nats_port}",
        JOBS_IM_NATS_TOKEN_FILE=str(token_file),
        JOBS_IM_PUBLIC_URL=f"https://127.0.0.1:{https_port}",
    )

    def pg(tool, *arguments, check=True):
        result = subprocess.run([args.pg_bin / tool, *map(str, arguments)], env=env, capture_output=True,
                                text=True, timeout=35, check=False)
        if check and result.returncode:
            raise RuntimeError(f"隔离 {tool} 失败，退出码 {result.returncode}")
        return result.stdout.strip()

    def sql(port, database, statement):
        return pg("psql", "-XqAt", "-U", "jobsim_operator", "-h", "127.0.0.1", "-p", port,
                  "-d", database, "-v", "ON_ERROR_STOP=1", "-c", statement)

    started = []
    services = []
    try:
        for name, port in (("Main", pg_port), ("Journal", journal_port)):
            cluster = state / (name + "Database")
            pg("initdb", "-D", cluster, "-U", "jobsim_operator", "--auth-host=scram-sha-256",
               "--encoding=UTF8", "--locale=C", "--pwfile", password_file)
            pg("pg_ctl", "-D", cluster, "-l", logs / ("pg-" + name + ".log"), "-w", "-t", "10",
               "-o", f"-p {port} -h 127.0.0.1 -k '' -c log_lock_waits=on -c deadlock_timeout=1ms", "start")
            started.append(cluster)
        for name in ("identity", "directory", "conversation", "message", "media", "control", "sync", "journal"):
            port = journal_port if name == "journal" else pg_port
            role = "jobsim_" + name
            sql(port, "postgres", f"CREATE ROLE {role} LOGIN PASSWORD '{password}'")
            sql(port, "postgres", f"CREATE DATABASE {role} OWNER {role}")
            sql(port, role, f"GRANT EXECUTE ON FUNCTION pg_control_system() TO {role}")
            env[f"JOBS_IM_{name.upper()}_DATABASE_URL"] = f"postgresql://{role}:{password}@127.0.0.1:{port}/{role}?sslmode=disable"
        env["JOBS_IM_DATABASE_URL"] = env["JOBS_IM_IDENTITY_DATABASE_URL"]
        env["JOBS_IM_GOVERNANCE_DATABASE_URL"] = env["JOBS_IM_IDENTITY_DATABASE_URL"]

        def nats_ready():
            with socket.create_connection(("127.0.0.1", nats_port), timeout=.5):
                return True

        def app_ready():
            conn = http.client.HTTPSConnection("127.0.0.1", https_port, context=trust, timeout=3)
            try:
                conn.request("GET", "/api/health")
                reply = conn.getresponse()
                reply.read()
                return reply.status == 200
            finally:
                conn.close()

        with (logs / "services.log").open("wb") as log:
            nats = subprocess.Popen([args.nats_server, "-c", nats_config], env=env, stdout=log, stderr=log)
            services.append(nats)
            wait_ready(nats, nats_ready)
            server = subprocess.Popen([args.jobsimd, "--addr", f"127.0.0.1:{https_port}", "--internal-base-port", str(role_base),
                                       "--state-dir", app_state, "--tls-cert", cert, "--tls-key", key, "--local-test-registration"],
                                      env=env, stdout=log, stderr=log)
            services.append(server)
            wait_ready(server, app_ready)
            return measure(trust, https_port, sql, pg_port, state, nats, args.nats_server, nats_config, log, monitor_port, env)
    finally:
        for service in reversed(services):
            stop_child(service)
        for cluster in reversed(started):
            pg("pg_ctl", "-D", cluster, "-m", "fast", "-w", "-t", "10", "stop", check=False)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("pg-bin", "jobsimd", "nats-server", "openssl"):
        parser.add_argument("--" + name, type=lambda p: Path(p).resolve(), required=True)
    args = parser.parse_args()
    os.umask(0o077)
    with tempfile.TemporaryDirectory(prefix="jobsim-single-node-benchmark-") as directory:
        print(json.dumps(run_fixture(args, Path(directory).resolve()), indent=2))


if __name__ == "__main__":
    main()
