// JobsIM 基线。仅对 Replay.py 创建的隔离样本副本进行读写，使用 AndroidX 的实际打包驱动。
import androidx.sqlite.SQLiteConnection;
import androidx.sqlite.SQLiteStatement;
import androidx.sqlite.driver.bundled.BundledSQLiteDriver;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.json.JSONObject;

public final class AndroidProbe {
    private static final String FILTER = "FROM messages WHERE namespace=? AND conversationId=? ORDER BY ";
    private static final String OLD = "SELECT * " + FILTER + "createdAt, LENGTH(sequence), sequence, id";
    private static final String PAGE = "SELECT * " + FILTER
            + "createdAt DESC, LENGTH(sequence) DESC, sequence DESC, id DESC LIMIT 50";

    private static void check(boolean ok, String cause) {
        if (!ok) throw new IllegalStateException(cause);
    }

    private static String execute(SQLiteConnection db, String sql) {
        try (SQLiteStatement statement = db.prepare(sql)) {
            return statement.step() ? statement.getText(0) : "";
        }
    }

    private static SQLiteConnection connect(Path path) {
        SQLiteConnection db = new BundledSQLiteDriver().open(path.toString());
        check(execute(db, "PRAGMA application_id").equals("1246585430"), "fixture");
        check(execute(db, "PRAGMA journal_mode=WAL").equals("wal"), "WAL");
        execute(db, "PRAGMA synchronous=FULL");
        check(execute(db, "PRAGMA synchronous").equals("2"), "FULL");
        execute(db, "PRAGMA busy_timeout=5000");
        return db;
    }

    private static JSONObject read(SQLiteConnection db, boolean paged, long started) throws Exception {
        JSONObject report = new JSONObject();
        long before = System.nanoTime();
        List<String[]> rows = new ArrayList<>();
        long materialize = 0;
        try (SQLiteStatement query = db.prepare(paged ? PAGE : OLD)) {
            query.bindText(1, "a");
            query.bindText(2, "hot");
            while (query.step()) {
                long step = System.nanoTime();
                String[] row = new String[query.getColumnCount()];
                for (int i = 0; i < row.length; i++) row[i] = query.getText(i);
                rows.add(row);
                materialize += System.nanoTime() - step;
            }
        }
        long done = System.nanoTime();
        report.put("rows", rows.size());
        report.put("ready_ms", (done - started) / 1e6);
        report.put("query_ms", (done - before - materialize) / 1e6);
        report.put("copy_ms", materialize / 1e6);
        report.put("read_queue_ms", (before - started) / 1e6);
        int latest = paged ? 0 : rows.size() - 1;
        boolean includesSend = rows.get(latest)[3].equals("m100010011");
        report.put("page_includes_send", includesSend);
        int expected = 9998;
        for (int i = 0; i < 50; ++i) {
            String[] row = rows.get(paged ? i : latest - i);
            check(row[1].equals("a") && row[2].equals("hot") && row[7].startsWith("a"), "scope");
            if (includesSend && i == 0) continue;
            check(row[3].equals("m" + (100000000 + expected)), "order");
            if (--expected % 5 == 0) expected--;
        }
        return report;
    }

    private static void pull(SQLiteConnection db, int first, int last) {
        execute(db, "INSERT OR IGNORE INTO messages SELECT * FROM staging WHERE rowid BETWEEN "
                + first + " AND " + last);
        execute(db, "UPDATE progress SET position=" + last + " WHERE namespace='a'");
    }

    private static JSONObject run(Path path, int mode, ExecutorService pool) throws Exception {
        JSONObject report;
        int chunk = mode == 2 ? 64 : 1045;
        try (SQLiteConnection writer = connect(path)) {
            if (mode != 0) {
                execute(writer, "CREATE INDEX recent ON messages(namespace,conversationId,"
                        + "createdAt,LENGTH(sequence),sequence,id)");
            }
            execute(writer, "BEGIN IMMEDIATE");
            pull(writer, 1, 32);
            long start = System.nanoTime();
            Future<JSONObject> pending = pool.submit(() -> {
                try (SQLiteConnection reader = connect(path)) {
                    return read(reader, mode != 0, start);
                }
            });
            pull(writer, 33, chunk);
            execute(writer, "COMMIT");
            long queue = System.nanoTime();
            execute(writer, "BEGIN IMMEDIATE");
            execute(writer, "INSERT INTO messages SELECT * FROM staging WHERE rowid=1046");
            execute(writer, "INSERT INTO outbox SELECT namespace,id,text FROM staging WHERE rowid=1046");
            long commit = System.nanoTime();
            execute(writer, "COMMIT");
            long done = System.nanoTime();
            for (int i = chunk + 1; i <= 1045; i += chunk) {
                execute(writer, "BEGIN IMMEDIATE");
                pull(writer, i, Math.min(1045, i + chunk - 1));
                execute(writer, "COMMIT");
            }
            report = pending.get();
            report.put("mode", new String[]{"original", "page", "split"}[mode]);
            report.put("send_queue_ms", (queue - start) / 1e6);
            report.put("commit_ms", (done - commit) / 1e6);
            report.put("send_ms", (done - start) / 1e6);
            report.put("sqlite", execute(writer, "SELECT sqlite_version()"));
            report.put("source_id", execute(writer, "SELECT sqlite_source_id()"));
            List<String> plan = new ArrayList<>();
            try (SQLiteStatement q = writer.prepare("EXPLAIN QUERY PLAN " + (mode == 0 ? OLD : PAGE))) {
                while (q.step()) plan.add(q.getText(3));
            }
            report.put("plan", String.join(" / ", plan));
        }
        try (SQLiteConnection db = connect(path)) {
            check(execute(db, "SELECT count(*) FROM messages WHERE namespace='a'").equals("11024"), "count");
            check(execute(db, "SELECT position FROM progress").equals("1045"), "progress");
            check(execute(db, "SELECT id FROM outbox").equals("m100010011"), "pending");
            check(read(db, true, System.nanoTime()).getBoolean("page_includes_send"), "reopen");
        }
        return report.put("verified", true);
    }

    public static void main(String[] args) throws Exception {
        Path folder = Paths.get(args[0]);
        Path seed = folder.resolve("seed.db");
        ExecutorService pool = Executors.newSingleThreadExecutor();
        try {
            for (int round = 0; round < 3; round++) {
                for (int step = 0; step < 3; step++) {
                    int mode = (step + round) % 3;
                    Path path = Files.createTempDirectory(folder, "sample-").resolve("case.db");
                    Files.copy(seed, path);
                    try {
                        System.out.println(run(path, mode, pool).put("round", round + 1));
                    } finally {
                        Files.deleteIfExists(path);
                        Files.deleteIfExists(path.getParent());
                    }
                }
            }
        } finally {
            pool.shutdownNow();
        }
    }
}
