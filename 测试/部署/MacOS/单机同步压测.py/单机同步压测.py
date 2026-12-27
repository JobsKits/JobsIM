#!/usr/bin/env python3
"""在独占回环夹具复现 JobsIM 单机消息、补拉和附件压测。"""

import argparse
from collections import Counter, defaultdict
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


def identity(message):
    return tuple(message.get(key) for key in
                 ("clientMsgId", "id", "conversationId", "senderId", "creationEpoch", "creationSequence"))


def position(value):
    if not isinstance(value, str) or not re.fullmatch(r"0|[1-9][0-9]{0,18}", value):
        raise ValueError("invalid decimal position")
    return int(value)


class Observer:
    """Per-reader HTTP evidence. Keep every sighting, not just the last ID in a page."""

    def __init__(self, name, snapshot):
        self.name = name
        self.cursor = snapshot["boundaryToken"]
        self.cursors = {self.cursor}
        self.position = position(snapshot["boundary"])
        self.permission = snapshot["permissionGeneration"]
        self.epoch = snapshot["restoreEpoch"]
        self.rows = []
        self.pages = []
        self.counts = Counter({key: 0 for key in (
            "gaps", "stalls", "invalid_pages", "oversize", "snapshot_required",
            "redacted_positions", "unavailable", "withdrawn", "more_pages",
        )})

    def reject(self, reason):
        self.counts[reason] += 1
        raise ValueError(reason)

    def accept(self, reply, decoded_at, size, scenario):
        # Publish neither a partially checked page nor its cursor.
        try:
            return self._accept(reply, decoded_at, size, scenario)
        except (KeyError, TypeError, ValueError) as error:
            self.counts["invalid_pages"] += 1
            raise RuntimeError(f"{self.name}: rejected sync page after {self.position}") from error

    def _accept(self, reply, decoded_at, size, scenario):
        if size > 1 << 20:
            self.reject("oversize")
        if (reply["snapshotRequired"] is not False or reply["permissionGeneration"] != self.permission
                or reply["restoreEpoch"] != self.epoch):
            self.reject("snapshot_required")
        end, head = position(reply["position"]), position(reply["head"])
        more, token = reply["hasMore"], reply["cursor"]
        if not isinstance(more, bool) or more != (end < head) or head < end or not isinstance(token, str) or not token:
            self.reject("gaps")
        idle = not more and end == self.position and token == self.cursor
        if (more and end <= self.position) or (not idle and token in self.cursors):
            self.reject("stalls")
        at, staged, refs, counts = self.position, [], [], Counter()
        for item in reply["items"]:
            if item["kind"] == "redacted":
                first, last = position(item["from"]), position(item["to"])
                if first != at + 1 or last < first:
                    self.reject("gaps")
                counts["redacted_positions"] += last - at
                at = last
                continue
            if item["kind"] != "reference" or position(item["position"]) != at + 1:
                self.reject("gaps")
            at += 1
            if item["ref"]["kind"] != "message":
                continue
            mid, projection = item["ref"]["id"], item["projection"]
            refs.append(mid)
            if projection["state"] != "available":
                counts["withdrawn" if projection["state"] == "global" else "unavailable"] += 1
                continue
            body = projection["object"]
            if body["id"] != mid:
                self.reject("identity_mismatch")
            if body.get("deleted") or body.get("contentUnavailable"):
                counts["withdrawn" if body.get("deleted") else "unavailable"] += 1
                continue
            staged.append((item["originEventId"], identity(body), decoded_at))
        if at != end:
            self.reject("gaps")
        counts["more_pages"] += int(more)
        self.pages.append({"phase": scenario, "after": str(self.position), "position": str(end),
                           "head": str(head), "has_more": more, "bytes": size})
        self.rows.extend(staged)
        self.counts.update(counts)
        self.cursor, self.position = token, end
        self.cursors.add(token)
        return refs

    def reconcile(self, sent):
        counts = Counter()
        first, origins = {}, set()
        distinct = Counter()
        pairs = set()
        ids_by_request = defaultdict(set)
        wrong = 0
        for origin, key, decoded_at in self.rows:
            client, mid = key[:2]
            if (origin, mid) not in origins:
                distinct[mid] += 1
            origins.add((origin, mid))
            ids_by_request[client].add(mid)
            pairs.add((client, mid))
            if client not in sent or sent[client]["key"] != key:
                wrong += 1
                continue
            counts[client] += 1
            first.setdefault(client, decoded_at)
        required = {client for client, send in sent.items() if self.name == "live" or send["phase"] != "media"}
        missing = sorted(sent[c]["label"] for c in required - counts.keys())
        extra = sum(len(values - {sent[c]["key"][1]}) for c, values in ids_by_request.items() if c in sent)
        return {
            **self.counts, "last_position": str(self.position), "pages": self.pages,
            "required": len(required), "missing": missing, "matching_requests": len(counts),
            "available_projections": len(self.rows), "unique_server_ids": len(distinct),
            "repeated_origins": len(self.rows) - len(origins),
            "additional_projections": sum(n - 1 for n in distinct.values()),
            "unexpected_client_server_pairs": len(pairs - {s["key"][:2] for s in sent.values()}),
            "identity_or_order_mismatches": wrong, "additional_server_ids_for_request": extra,
        }, counts, first


class Evidence:
    def __init__(self):
        self.readers = {}
        self.started = {}
        self.sent = {}
        self.status = Counter()
        self.lock = threading.Lock()

    def response(self, phase, status):
        with self.lock:
            self.status[f"{phase}_{status}"] += 1

    def begin(self, phase, index, request):
        client = request["clientMsgId"]
        with self.lock:
            if client in self.started:
                raise RuntimeError("duplicate synthetic request ID")
            self.started[client] = f"{phase}-{index}"

    def confirm(self, phase, index, request, sender, conversation, reply, start, received):
        key = identity(reply)
        client, mid, group, author, epoch, seq = key
        if (client != request["clientMsgId"] or not mid or group != conversation or author != sender
                or position(epoch) < 1 or position(seq) < 1):
            raise RuntimeError("synthetic send identity or creation order mismatch")
        with self.lock:
            if client in self.sent or self.started.get(client) != f"{phase}-{index}":
                raise RuntimeError("unmatched synthetic client ID")
            self.sent[client] = {"phase": phase, "label": self.started[client], "key": key,
                                 "start": start, "received": received}

    def report(self):
        observers, occurrences, first_seen = {}, {}, {}
        for probe in self.readers.values():
            info, counts, first = probe.reconcile(self.sent)
            observers[probe.name] = info
            occurrences[probe.name] = counts
            if probe.name == "live":
                first_seen = first
        ledger, phases = [], defaultdict(list)
        early = 0
        for client, send in sorted(self.sent.items(), key=lambda pair: pair[1]["label"]):
            _, mid, _, _, epoch, seq = send["key"]
            ledger.append({"sample": send["label"], "clientMsgId": client, "messageId": mid,
                           "creationEpoch": epoch, "creationSequence": seq,
                           "matching_projections": [counts[client] for counts in occurrences.values()]})
            phase = send["phase"]
            phases[phase + "_start_to_send_reply"].append(1000 * (send["received"] - send["start"]))
            if client in first_seen:
                decoded = first_seen[client]
                phases[phase + "_start_to_first_decode"].append(1000 * (decoded - send["start"]))
                if decoded >= send["received"]:
                    phases[phase + "_reply_to_first_decode"].append(1000 * (decoded - send["received"]))
                else:
                    early += 1
        duplicate_ids = len(ledger) - len({row["messageId"] for row in ledger})
        duplicate_order = len(ledger) - len({(row["creationEpoch"], row["creationSequence"]) for row in ledger})
        return {
            "scope": "HTTP decode only", "device_commit": None, "visible_bubbles": None, "qualified_ack": None,
            "requests": len(self.started), "confirmed_requests": len(ledger),
            "unconfirmed_samples": sorted(self.started[c] for c in self.started.keys() - self.sent.keys()),
            "duplicate_server_ids": duplicate_ids, "duplicate_creation_order": duplicate_order,
            "decode_before_send_reply": early, "response_counts": dict(self.status),
            "http_429": sum(n for key, n in self.status.items() if key.endswith("_429")),
            "latency": {key: stats(values) for key, values in phases.items()},
            "observer_order": list(occurrences), "observers": observers, "messages": ledger,
        }


def require_matches(report):
    if (report["unconfirmed_samples"] or report["duplicate_server_ids"] or report["duplicate_creation_order"]
            or any(row["missing"] or row["identity_or_order_mismatches"] or row["invalid_pages"]
                   for row in report["observers"].values())):
        raise RuntimeError("synthetic message reconciliation failed")


def measure(trust, port, sql, pg_port, state, nats, nats_binary, nats_config, log, monitor_port, environment, evidence):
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

    def request(method, path, actor=None, payload=None, content_type="application/json", want=200,
                tag=None, stage=None, wire=None):
        conn = getattr(requests, "connection", None)
        if conn is None:
            conn = requests.connection = connect()
        headers = {"Content-Type": content_type}
        if actor:
            headers["Authorization"] = "Bearer " + actor["token"]
        data = json.dumps(payload).encode() if isinstance(payload, dict) else payload
        start = time.monotonic()
        try:
            conn.request(method, path, body=data, headers=headers)
            response = conn.getresponse()
            headers_at = time.monotonic()
            evidence.response(stage or tag or "setup", response.status)
            raw = response.read()
        except (OSError, http.client.HTTPException):
            evidence.response(stage or tag or "setup", "transport_failure")
            raise
        read_at = time.monotonic()
        if not (response.status == want):
            try:
                error = json.loads(raw).get("error", {}).get("code", "unknown")
            except (ValueError, AttributeError):
                error = "invalid_error_response"
            raise UnexpectedHTTP(response.status, f"{method} {path.partition('?')[0]}", error)
        if tag:
            record(tag, (read_at-start)*1000)
        result = json.loads(raw) if "application/json" in response.headers.get("Content-Type", "") else raw
        decoded_at = time.monotonic()
        if stage:
            record(stage + "_to_headers", (headers_at-start)*1000)
            record(stage + "_read_body", (read_at-headers_at)*1000)
            record(stage + "_decode_json", (decoded_at-read_at)*1000)
        if wire is not None:
            wire.update(size=len(raw), decoded_at=decoded_at)
        return result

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
        evidence.response("wss_upgrade", int(status.split()[1]))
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
    for index, reader in enumerate(readers):
        store = unique()
        request("PUT", "/api/sync/device", reader, {"requestId": unique(), "storeGeneration": store, "schemaVersion": "1"})
        snap = request("POST", "/api/sync/snapshots", reader, {"requestId": unique(), "storeGeneration": store, "schemaVersion": "1", "pageSize": 100}, want=201)
        name = "live" if not index else f"reconnect-{index}"
        evidence.readers[reader["user"]["id"]] = Observer(name, snap)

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
        probe = evidence.readers[reader["user"]["id"]]
        until_converged = {}
        while True:
            query = urllib.parse.urlencode({"cursor": probe.cursor, "schemaVersion": "1", "limit": 50})
            started = time.monotonic()
            wire = {}
            for attempt in range(3):
                try:
                    reply = request("GET", "/api/sync/changes?"+query, reader, stage=scenario+"_changes", wire=wire)
                    break
                except UnexpectedHTTP as failure:
                    if failure.status not in (500, 503) or attempt == 2:
                        raise
                    record(f"{scenario}_http_{failure.status}_retry", 1)
                    time.sleep(.15 * (attempt+1))
            decoded_at = wire["decoded_at"]
            record(scenario+"_sync_page", (decoded_at-started)*1000)
            references = probe.accept(reply, decoded_at, wire["size"], scenario)
            record(scenario+"_check_page", (time.monotonic()-decoded_at)*1000)
            # Preserve the original last-reference sample independently of first complete projections.
            for mid in references:
                until_converged[mid] = decoded_at
            if not reply["hasMore"]:
                return until_converged

    def send(index, kind="text", attachment=None):
        actor = writers[index % W]
        req = {"clientMsgId": unique(), "type": kind, "text": f"synthetic fixture {kind} {index}", "restoreEpoch": "1",
               "sendAdmission": admissions[actor["user"]["id"]]}
        if attachment:
            req["attachmentId"] = attachment
        phase_name = "media" if attachment else "hot" if index < TOTAL else "offline"
        evidence.begin(phase_name, index, req)
        start = time.monotonic()
        wire = {}
        for attempt in range(4):
            try:
                got = request("POST", path, actor, req, stage=phase_name+"_send", wire=wire)
                break
            except UnexpectedHTTP as failure:
                if failure.status not in (500, 503) or attempt == 3:
                    raise
                record(f"send_http_{failure.status}_retry", 1)
                time.sleep(.25 * (attempt + 1))
                try:
                    got = request("POST", f"/api/conversations/{conversation}/message-results", actor, req,
                                  stage=phase_name+"_original_lookup", wire=wire)
                    break
                except UnexpectedHTTP as lookup:
                    if lookup.status not in (404, 500, 503):
                        raise
        record("message_send", (wire["decoded_at"]-start)*1000)
        evidence.confirm(phase_name, index, req, actor["user"]["id"], conversation, got, start, wire["decoded_at"])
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
                        evidence.response("wss", "poll_timeout")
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
    if watcher.is_alive() or sampler.is_alive():
        raise RuntimeError("observer did not stop before reconciliation")
    reconciliation = evidence.report()
    require_matches(reconciliation)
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
        "sync_evidence": reconciliation,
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
            evidence = Evidence()
            try:
                return measure(trust, https_port, sql, pg_port, state, nats, args.nats_server, nats_config,
                               log, monitor_port, env, evidence)
            except Exception:
                print(json.dumps({"partial_sync_evidence": evidence.report()}), file=sys.stderr)
                raise
    finally:
        for service in reversed(services):
            stop_child(service)
        for cluster in reversed(started):
            pg("pg_ctl", "-D", cluster, "-m", "fast", "-w", "-t", "10", "stop", check=False)


def self_test():
    """Exercise the same accumulator without opening sockets or launching any service."""
    import unittest

    check = unittest.TestCase()
    snapshot = {"boundaryToken": "private-cursor", "boundary": "0",
                "permissionGeneration": "fixture", "restoreEpoch": "1"}
    message = {"id": "server", "clientMsgId": "client", "senderId": "writer", "conversationId": "group",
               "creationEpoch": "1", "creationSequence": "9007199254740993", "text": "private-text"}

    def ref(at, origin, body=message):
        return {"kind": "reference", "position": str(at), "originEventId": origin,
                "ref": {"kind": "message", "id": body["id"]}, "projection": {"state": "available", "object": body}}

    def page(end, head, items):
        return {"cursor": f"private-cursor-{end}", "position": str(end), "head": str(head), "hasMore": end < head,
                "snapshotRequired": False, "restoreEpoch": "1", "permissionGeneration": "fixture", "items": items}

    evidence = Evidence()
    live = evidence.readers["reader"] = Observer("live", snapshot)
    evidence.begin("hot", 0, message)
    evidence.confirm("hot", 0, message, "writer", "group", message, 10, 12)
    live.accept(page(1, 5, [ref(1, "origin")]), 11, 1 << 20, "live")
    live.accept(page(5, 5, [ref(2, "origin"), ref(3, "edit"),
                             {"kind": "redacted", "from": "4", "to": "5"}]), 14, 2048, "live")
    evidence.response("live_changes", 429)
    report = evidence.report()
    require_matches(report)
    observation = report["observers"]["live"]
    check.assertEqual(observation["additional_projections"], 1)
    check.assertEqual(observation["repeated_origins"], 1)
    check.assertEqual(observation["redacted_positions"], 2)
    check.assertEqual(observation["unique_server_ids"], 1)
    check.assertEqual(report["messages"][0]["matching_projections"], [3])
    check.assertEqual(report["latency"]["hot_start_to_first_decode"]["p99_ms"], 1000)
    check.assertEqual(report["decode_before_send_reply"], 1)
    check.assertEqual(report["http_429"], 1)
    check.assertNotIn("private-", json.dumps(report))
    check.assertIsNone(report["qualified_ack"])

    for bad, size in [(page(5, 6, []), 100), (page(7, 7, [ref(7, "gap")]), 100),
                      (dict(page(6, 6, [ref(6, "loop")]), cursor="private-cursor-1"), 100),
                      (page(6, 6, [ref(6, "large")]), (1 << 20) + 1),
                      (dict(page(5, 5, []), snapshotRequired=True), 100)]:
        with check.assertRaises(RuntimeError):
            live.accept(bad, 15, size, "live")
        check.assertEqual((live.position, live.cursor, len(live.rows)), (5, "private-cursor-5", 3))
    check.assertEqual([live.counts[key] for key in ("stalls", "gaps", "oversize", "snapshot_required")], [2, 1, 1, 1])

    reconnect = evidence.readers["other"] = Observer("reconnect-1", snapshot)
    with check.assertRaises(RuntimeError):
        require_matches(evidence.report())
    check.assertEqual(evidence.report()["observers"]["reconnect-1"]["missing"], ["hot-0"])
    reconnect.accept(page(2, 2, [ref(1, "original"), ref(2, "duplicate", dict(message, id="another"))]),
                     16, 1200, "reconnect")
    other = evidence.report()["observers"]["reconnect-1"]
    check.assertEqual(other["additional_server_ids_for_request"], 1)
    check.assertEqual(other["identity_or_order_mismatches"], 1)
    evidence.begin("hot", 1, {"clientMsgId": "second"})
    check.assertEqual(evidence.report()["unconfirmed_samples"], ["hot-1"])
    evidence.confirm("hot", 1, {"clientMsgId": "second"}, "writer", "group",
                     dict(message, clientMsgId="second"), 16, 17)
    check.assertEqual(evidence.report()["duplicate_server_ids"], 1)
    check.assertEqual(evidence.report()["duplicate_creation_order"], 1)
    print(json.dumps({"self_test": "passed", "scope": "synthetic HTTP observations only"}))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true", help="仅验证合成同步页与对账，不启动服务")
    tools = ("pg-bin", "jobsimd", "nats-server", "openssl")
    for name in tools:
        parser.add_argument("--" + name, type=lambda p: Path(p).resolve())
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return
    for name in tools:
        if not getattr(args, name.replace("-", "_")):
            parser.error(f"missing required argument --{name}")
    os.umask(0o077)
    with tempfile.TemporaryDirectory(prefix="jobsim-single-node-benchmark-") as directory:
        print(json.dumps(run_fixture(args, Path(directory).resolve()), indent=2))


if __name__ == "__main__":
    main()
