// Created by Jobs on 2026年12月12日，星期六.
import { guardCompletedErasure } from "./AccountDeletionCleanup";
import { storageDatabase } from "./StorageDatabase";

export type AvatarCancellation = { namespace: string; requestId: string; restoreEpoch: string };
export const cancellationPurpose = (id: string) => "avatar-cancel-" + id;

// A confirmed cancellation replaces the retryable file in one transaction.
export async function rememberAvatarCancellation(record: AvatarCancellation) {
  const db = await storageDatabase;
  return new Promise<void>((resolve, reject) => {
    const tx = db.transaction("spaces", "readwrite", {durability:"strict"});
    const store = tx.objectStore("spaces"), prefix = "operation|" + record.namespace + "|";
    guardCompletedErasure(store, record.namespace);
    store.put(record, prefix + cancellationPurpose(record.requestId));
    const upload = store.get(prefix + "avatar");
    upload.onsuccess = () => {
      if (upload.result?.requestId === record.requestId) store.delete(prefix + "avatar");
    };
    tx.oncomplete = () => resolve();
    tx.onabort = tx.onerror = () => reject(tx.error);
  });
}

export async function pendingAvatarCancellations(namespace: string, epoch: string) {
  const db = await storageDatabase;
  // A new sign-in may use a new device ID. The principal, deployment, source and epoch must still match.
  const prefix = "operation|" + namespace.split("|").slice(0, 4).join("|") + "|";
  return new Promise<AvatarCancellation[]>((resolve, reject) => {
    const tx = db.transaction("spaces"), store = tx.objectStore("spaces");
    const list: AvatarCancellation[] = [];
    const keys = store.getAllKeys(IDBKeyRange.bound(prefix, prefix + "\uffff"));
    keys.onsuccess = () => {
      for (const key of keys.result) {
        if (typeof key !== "string" || !key.slice(key.lastIndexOf("|") + 1).startsWith("avatar-cancel-")) continue;
        const read = store.get(key);
        read.onsuccess = () => {
          const row = read.result as AvatarCancellation;
          if (row?.restoreEpoch === epoch && key === "operation|" + row.namespace + "|" + cancellationPurpose(row.requestId)) list.push(row);
        };
      }
    };
    tx.oncomplete = () => resolve(list);
    tx.onabort = tx.onerror = () => reject(tx.error);
  });
}
