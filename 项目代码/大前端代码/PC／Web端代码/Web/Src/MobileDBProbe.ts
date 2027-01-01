import { openDatabase } from "@jobs/mobile-db";

// A fixed, synthetic operation in an isolated OPFS database. No account or chat data.
export async function checkLocalReceipt() {
  const open = () => openDatabase({
    path: "jobsim-probe.db",
    scope: "JobsIMProbe",
    migrations: [["CREATE TABLE outbox(id TEXT PRIMARY KEY, body TEXT NOT NULL)"]],
    statements: {
      enqueue: { sql: "INSERT INTO outbox VALUES(?,?)", args: "tt", cols: "" },
      pending: { sql: "SELECT body FROM outbox ORDER BY id", args: "", cols: "t" },
    },
  }, "/");
  const id = "jobsim-probe-1";
  const steps = [{ stmt: "enqueue", values: [id, "offline"], changes: 1 }];
  const first = await open();
  try {
    await first.write(id, steps);
  } finally {
    await first.close();
  }
  const next = await open();
  try {
    const receipt = await next.resolve(id);
    const retry = await next.write(id, steps);
    const { rows } = await next.read("pending");
    if (!receipt.found || !retry.replay || rows.length !== 1 || rows[0][0] !== "offline") {
      throw new Error("JobsIM receipt mismatch");
    }
    return { version: next.version, count: rows.length, replay: retry.replay };
  } finally {
    await next.close();
  }
}
