#!/usr/bin/env python3
"""在一次性文件库重放三端查询和补拉竞争，标准输出为 JSON 或临时样例库路径，不访问用户数据库。"""
import argparse
import hashlib
import json
import math
import platform
import sqlite3
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from pathlib import Path
from time import perf_counter_ns as clock

SEED = 20261215
PAGE = 50
PULL = 1024
CHUNK = 64
DEADLINE_MS = 5000
ROOT = Path(__file__).resolve().parents[4] / "项目代码/大前端代码/移动端代码"
ROOM = ROOT / "Android/app/schemas/com.jobs.im.ChatDatabase/9.json"
SOURCES = {
    "iOS": ROOT / "iOS/JobsByPods/JobsIMStorage/Core/IMLocalStore/IMLocalStore.swift",
    "Android": ROOT / "Android/app/src/main/java/com/jobs/im/Store.kt",
    "HarmonyOS": ROOT / "HarmonyOS/entry/src/main/ets/Data/Store.ets",
    "Room9": ROOM,
}
QUERIES = {
    "iOS": ("body", "records", "collection", "ordering,id"),
    "Android": ("*", "messages", "conversationId", "createdAt,LENGTH(sequence),sequence,id"),
    "HarmonyOS": ("*", "messages", "conversation", "created"),
}
MODES = ("original", "page", "split")
SCOPE = ("a", "hot")


def verify(condition, reason):
    if not condition:
        raise RuntimeError(reason)


def connect(path):
    db = sqlite3.connect(path, timeout=DEADLINE_MS / 1000, isolation_level=None)
    verify(db.execute("PRAGMA journal_mode=WAL").fetchone() == ("wal",), "缺少 WAL")
    for name, value in (("synchronous", 2), ("foreign_keys", 1), ("fullfsync", 1),
                        ("checkpoint_fullfsync", 1), ("secure_delete", 1)):
        db.execute(f"PRAGMA {name}={value}")
        verify(db.execute(f"PRAGMA {name}").fetchone() == (value,), name)
    return db


def check_sources():
    """当前查询或结构变化后要求重新核对，阻止把旧模型误报成现状。"""
    for client, markers in {
        "iOS": (select_sql("iOS", False), "DatabaseQueue(path:"),
        "Android": ("ORDER BY createdAt, LENGTH(sequence), sequence, id", "version = 9,"),
        "HarmonyOS": (".orderByAsc('created');", "this.writeTail.then(() => this.listNow("),
    }.items():
        source = SOURCES[client].read_text(encoding="utf-8")
        verify(all(marker in source for marker in markers), client + " 的查询发生变化，须复核重放模型")


def schema(db, client, indexed):
    _, table, scope, order = QUERIES[client]
    if client == "iOS":
        db.execute("CREATE TABLE records(namespace TEXT NOT NULL, collection TEXT NOT NULL,"
                   "id TEXT NOT NULL, body BLOB NOT NULL, ordering TEXT NOT NULL,"
                   "PRIMARY KEY(namespace,collection,id))")
    elif client == "HarmonyOS":
        db.execute("CREATE TABLE messages(namespace TEXT NOT NULL, conversation TEXT NOT NULL,"
                   "id TEXT NOT NULL, payload TEXT NOT NULL, state TEXT NOT NULL, created TEXT NOT NULL,"
                   "PRIMARY KEY(namespace,id))")
        db.execute("CREATE INDEX message_order ON messages(namespace,conversation,created)")
    else:
        entities = json.loads(ROOM.read_text(encoding="utf-8"))["database"]["entities"]
        room = next(entity for entity in entities if entity["tableName"] == "messages")
        for spec in (room, *room["indices"]):
            db.execute(spec["createSql"].replace("${TABLE_NAME}", "messages"))
    if indexed:
        key = order + (",id" if client == "HarmonyOS" else "")
        db.execute(f"CREATE INDEX recent ON {table}(namespace,{scope},{key})")
    db.executescript("""
        CREATE TABLE progress (namespace TEXT PRIMARY KEY, position INTEGER NOT NULL);
        INSERT INTO progress VALUES ('a',0);
        CREATE TABLE outbox (namespace TEXT, id TEXT, body TEXT NOT NULL, PRIMARY KEY(namespace,id));
    """)


def message(number, account="a", state="received"):
    # 每八条同一时间戳，每五条有一条冷会话记录。补拉只插入更早的历史。
    size = (64, 128, 256, 512)[(number * 1103515245 + SEED) % 4]
    conversation = "cold" if number > 0 and number % 5 == 0 else "hot"
    sequence = 100000000 + number
    return {
        "id": f"m{sequence:09d}", "namespace": account, "conversationId": conversation,
        "createdAt": 1700000000000 + number // 8, "sequence": str(sequence),
        "text": account + "x" * (size - 1), "state": state,
    }


def encode(client, row):
    account, conversation, mid = row["namespace"], row["conversationId"], row["id"]
    if client == "Android":
        return (account + mid, account, conversation, mid, "", "sender", "text", row["text"],
                "", "", row["state"], row["createdAt"], 0, 0, "", "1", 0, 0, "1",
                row["sequence"], 0, "", "", "[]", 0, 0, "", 0, 0, "", "", "", "")
    body = json.dumps(row, separators=(",", ":"))
    if client == "iOS":
        return account, conversation, mid, body.encode(), str(row["createdAt"])
    return account, conversation, mid, body, row["state"], str(row["createdAt"])


def select_sql(client, paged):
    columns, table, scope, order = QUERIES[client]
    base = f"SELECT {columns} FROM {table} WHERE namespace=? AND {scope}=? ORDER BY "
    if not paged:
        return base + order
    if client == "HarmonyOS":
        order += ",id"
    return base + " DESC, ".join(order.split(",")) + " DESC LIMIT 50"


def fetch(db, client, sql, start):
    before = clock()
    result = db.execute(sql, SCOPE)
    names = [column[0] for column in result.description]
    rows = result.fetchall()
    read = clock()
    if client == "Android":
        records = [dict(zip(names, row)) for row in rows]
    else:
        position = 0 if client == "iOS" else 3
        records = [json.loads(row[position]) for row in rows]
    page = records[::-1] if sql.endswith("LIMIT 50") else records[-PAGE:]
    done = clock()
    return {
        "read_queue_ms": ms(before - start), "query_ms": ms(read - before),
        "decode_ms": ms(done - read), "ready_ms": ms(done - start), "rows": len(rows),
    }, [(item["id"], item["text"]) for item in page]


def read_snapshot(path, client, sql, start):
    with closing(connect(path)) as reader:
        return fetch(reader, client, sql, start)


def ms(ns):
    return round(ns / 1e6, 4)


def seed_fixture(db, client, count, paged):
    table = QUERIES[client][1]
    placeholders = ",".join("?" for _ in encode(client, message(1)))
    insert = f"INSERT INTO {table} VALUES ({placeholders})"
    schema(db, client, paged)
    db.execute("BEGIN IMMEDIATE")
    db.executemany(insert, (encode(client, message(i)) for i in range(1, count + 1)))
    db.execute(insert, encode(client, message(count - 2, "b")))
    db.execute(f"DELETE FROM {table} WHERE namespace='a' AND id=?", (message(count - 1)["id"],))
    db.execute("COMMIT")
    db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
    return table, insert


def native_fixture(client, count):
    """把同一份历史和待导入输入留给模拟器，后者只写独立副本。"""
    path = Path(tempfile.mkdtemp(prefix="JobsIM-Native-")) / "seed.db"
    with closing(connect(path)) as db:
        table, _ = seed_fixture(db, client, count, False)
        db.execute("BEGIN IMMEDIATE")
        db.execute("PRAGMA application_id=1246585430")
        db.execute(f"CREATE TABLE staging AS SELECT * FROM {table} WHERE 0")
        rows = [encode(client, message(-i)) for i in range(1, PULL + 1)]
        rows.extend(rows[::50])
        rows.append(encode(client, message(count + 11, state="pending")))
        placeholders = ",".join("?" for _ in rows[0])
        db.executemany(f"INSERT INTO staging VALUES ({placeholders})", rows)
        db.execute("COMMIT")
    print(path)


def replay(path, client, mode, count, pool):
    paged = mode != "original"
    split = mode == "split"
    separate_read = client == "Android" or split
    sql = select_sql(client, paged)
    expected = [message(i) for i in range(count - 100, count + 1)
                if i % 5 and i != count - 1][-PAGE:]
    reference = [(item["id"], item["text"]) for item in expected]
    sent = message(count + 11, state="pending")
    with closing(connect(path)) as db:
        table, insert = seed_fixture(db, client, count, paged)
        plan = [r[-1] for r in db.execute("EXPLAIN QUERY PLAN " + sql, SCOPE)]
        pull = [encode(client, message(-i)) for i in range(1, PULL + 1)]
        # 约 2% 重投。已存在的业务主键由约束拒绝，额外核对落盘总量与进度。
        pull.extend(pull[::50])
        batch = CHUNK if split else len(pull)
        started = clock()
        for offset in range(0, len(pull), batch):
            db.execute("BEGIN IMMEDIATE")
            end = min(offset + batch, len(pull))
            if offset == 0:
                db.executemany(insert, pull[:32])
                request = clock()
                if separate_read:
                    future = pool.submit(read_snapshot, path, client, sql, request)
            db.executemany(insert.replace("INSERT", "INSERT OR IGNORE"), pull[max(offset, 32):end])
            db.execute("UPDATE progress SET position=? WHERE namespace='a'", (end,))
            db.execute("COMMIT")
            if offset == 0:
                if not separate_read:
                    metrics, page = fetch(db, client, sql, request)
                queued = clock()
                db.execute("BEGIN IMMEDIATE")
                db.execute(insert, encode(client, sent))
                db.execute("INSERT INTO outbox VALUES (?,?,?)", ("a", sent["id"], json.dumps(sent)))
                committing = clock()
                db.execute("COMMIT")
                saved = clock()
        elapsed = clock() - started
        if separate_read:
            metrics, page = future.result(timeout=DEADLINE_MS / 1000)
        verify(page == reference or (separate_read and page == reference[1:] + [(sent["id"], sent["text"])]),
               "页面与参考序列不符")
        metrics.update(send_queue_ms=ms(queued - request), write_ms=ms(committing - queued),
                       commit_ms=ms(saved - committing), send_ms=ms(saved - request),
                       pull_rows_s=round(PULL * 1e9 / elapsed), wal_bytes=Path(str(path) + "-wal").stat().st_size,
                       page_includes_send=page[-1][0] == sent["id"])
        metrics["late"] = max(metrics["ready_ms"], metrics["send_ms"]) > DEADLINE_MS
    with closing(connect(path)) as reopened:
        verify(reopened.execute(f"SELECT count(*) FROM {table} WHERE namespace='a' AND id=?",
                                (message(count - 1)["id"],)).fetchone() == (0,), "删除项复活")
        actual = reopened.execute(f"SELECT count(*) FROM {table} WHERE namespace='a'").fetchone()
        verify(actual == (count + PULL,), "去重或删除错误")
        verify(reopened.execute("SELECT position FROM progress").fetchall() == [(len(pull),)], "进度错误")
        verify(reopened.execute("SELECT id, body FROM outbox").fetchall() ==
               [(sent["id"], json.dumps(sent))], "原单错误")
        _, latest = fetch(reopened, client, select_sql(client, True), clock())
        verify(latest == reference[1:] + [(sent["id"], sent["text"])], "重开后页面错误")
        other = reopened.execute(f"SELECT id FROM {table} WHERE namespace='b'").fetchall()
        verify(other == [(message(count - 2)["id"],)], "账号隔离错误")
    return metrics, plan


def summarize(samples):
    def percentile(key, fraction):
        ordered = sorted(row[key] for row in samples)
        return ordered[math.ceil(len(ordered) * fraction) - 1]
    return {key: [percentile(key, p) for p in (0.50, 0.95, 0.99)]
            for key in samples[0] if key.endswith(("_ms", "_s", "_bytes"))}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run", action="store_true", help="显式执行隔离测试，缺省只显示帮助")
    parser.add_argument("--rows", type=int, choices=[10000, 100000, 1000000], default=10000)
    parser.add_argument("--rounds", type=int, choices=range(1, 101), metavar="1..100", default=3)
    parser.add_argument("--fixture", choices=["iOS", "Android"], help="只为模拟器生成一个新的临时库并输出路径")
    args = parser.parse_args()
    if not args.run:
        parser.print_help()
        return
    print(__doc__, file=sys.stderr)
    check_sources()
    if args.fixture:
        native_fixture(args.fixture, args.rows)
        return
    with closing(sqlite3.connect(":memory:")) as db:
        source_id = db.execute("SELECT sqlite_source_id()").fetchone()[0]
    evidence = {
        "kind": "host-sql-replay", "seed": SEED, "rows": args.rows, "rounds": args.rounds,
        "sqlite": sqlite3.sqlite_version, "source_id": source_id, "python": platform.python_version(),
        "os": platform.platform(), "deadline_ms": DEADLINE_MS, "percentiles": [50, 95, 99],
        "sha256": {name: hashlib.sha256(path.read_bytes()).hexdigest()
                   for name, path in {**SOURCES, "Replay": Path(__file__)}.items()},
        "cases": {},
    }
    failures = 0
    with ThreadPoolExecutor(max_workers=1) as pool:
        for n in range(args.rounds):
            for client in QUERIES:
                for mode in MODES[n % 3:] + MODES[:n % 3]:
                    key = client + "/" + mode
                    case = evidence["cases"].setdefault(key, {"samples": [], "errors": [], "late": 0})
                    try:
                        with tempfile.TemporaryDirectory(prefix="JobsIM-Replay-") as folder:
                            sample, plan = replay(Path(folder) / "fixture.db", client, mode, args.rows, pool)
                        sample["round"] = n + 1
                        case["samples"].append(sample)
                        case["plan"] = plan
                        case["late"] += int(sample["late"])
                        failures += int(sample["late"])
                    except Exception as error:
                        case["errors"].append({"round": n + 1, "type": type(error).__name__,
                                               "reason": str(error) if isinstance(error, RuntimeError)
                                               else getattr(error, "sqlite_errorname", "unknown")})
                        failures += 1
    for case in evidence["cases"].values():
        if case["samples"]:
            case["summary"] = summarize(case["samples"])
    print(json.dumps(evidence, ensure_ascii=False, indent=2))
    if failures:
        sys.exit(1)


if __name__ == "__main__":
    main()
