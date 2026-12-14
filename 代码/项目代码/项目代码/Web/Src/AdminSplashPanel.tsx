// Created by Jobs on 2026年11月29日，星期日.
import { useEffect, useId, useRef, useState, type ChangeEvent } from "react";
import { Image, RefreshCw, Trash2, Upload } from "lucide-react";
import { api, ApiError, json } from "./api";
import { authSnapshot, authSnapshotCurrent } from "./AuthSession";
import "./AdminSplashPanel.css";

const maxImageBytes = 3 * 1024 * 1024;
const pngSignature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
type ImageType = "image/jpeg" | "image/png";
type SplashImage = { contentType: ImageType; data: string };
type Draft = SplashImage & { name: string };

function imageURL(image: SplashImage): string {
  return "data:" + image.contentType + ";base64," + image.data;
}

function publishedImage(value: unknown): SplashImage | null {
  if (value === null) return null;
  if (value && typeof value === "object" && "contentType" in value && "data" in value &&
      (value.contentType === "image/jpeg" || value.contentType === "image/png") &&
      typeof value.data === "string" && value.data.length > 0 &&
      value.data.length <= Math.ceil(maxImageBytes / 3) * 4 &&
      /^[A-Za-z0-9+/]+={0,2}$/.test(value.data)) {
    return { contentType: value.contentType, data: value.data };
  }
  throw new Error("Invalid splash response");
}

async function readDraft(file: File): Promise<Draft> {
  if (!file.size || file.size > maxImageBytes) throw new Error("Image size");
  const header = new Uint8Array(await file.slice(0, 8).arrayBuffer());
  const contentType = pngSignature.every((byte, position) => header[position] === byte)
    ? "image/png"
    : header[0] === 0xff && header[1] === 0xd8 && header[2] === 0xff ? "image/jpeg" : null;
  if (!contentType) throw new Error("Image type");
  const data = await new Promise<string>((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result === "string") resolve(reader.result.slice(reader.result.indexOf(",") + 1));
      else reject(new Error("Image unavailable"));
    };
    reader.onerror = () => reject(reader.error);
    reader.onabort = () => reject(new Error("Image read cancelled"));
    reader.readAsDataURL(file.slice(0, file.size, contentType));
  });
  return { contentType, data, name: file.name };
}

export default function AdminSplashPanel({
  actorId,
  canWrite,
  t,
  showHeading = true,
}: {
  actorId: string;
  canWrite: boolean;
  t: (key: string) => string;
  showHeading?: boolean;
}) {
  const title = useId();
  const lifetime = useRef<AbortController | null>(null);
  const selection = useRef(0);
  const working = useRef(false);
  const [busy, setBusy] = useState(false);
  const [current, setCurrent] = useState<SplashImage | null | undefined>();
  const [draft, setDraft] = useState<Draft | null>(null);
  const [draftReady, setDraftReady] = useState(false);
  const [removeOpen, setRemoveOpen] = useState(false);
  const [notice, setNotice] = useState("");

  const refresh = async (signal: AbortSignal) => {
    const owner = authSnapshot();
    const data = await api<{ deploymentId: string; image: unknown }>("/splash", { signal, cache: "no-store", redirect: "error" });
    signal.throwIfAborted();
    if (!authSnapshotCurrent(owner) || (owner.auth && owner.auth.deploymentId !== data.deploymentId)) {
      throw new Error("Splash deployment changed");
    }
    setCurrent(publishedImage(data.image));
  };

  useEffect(() => {
    const next = new AbortController();
    lifetime.current = next;
    working.current = true;
    setBusy(true);
    setCurrent(undefined);
    setDraft(null);
    setDraftReady(false);
    setRemoveOpen(false);
    setNotice("");
    refresh(next.signal).catch(() => {
      if (!next.signal.aborted) setNotice("splashUnavailable");
    }).finally(() => {
      if (!next.signal.aborted) {
        working.current = false;
        setBusy(false);
      }
    });
    return () => {
      next.abort();
      selection.current++;
    };
  }, [actorId]);

  const choose = async (event: ChangeEvent<HTMLInputElement>) => {
    const file = event.currentTarget.files?.[0];
    event.currentTarget.value = "";
    if (!file || !canWrite || working.current) return;
    const owner = authSnapshot();
    const revision = ++selection.current;
    setNotice("");
    setDraft(null);
    setDraftReady(false);
    try {
      const candidate = await readDraft(file);
      if (selection.current === revision && authSnapshotCurrent(owner)) setDraft(candidate);
    } catch {
      if (selection.current === revision && authSnapshotCurrent(owner)) setNotice("splashFileInvalid");
    }
  };

  const perform = async (action: "load" | "publish" | "remove") => {
    const signal = lifetime.current?.signal;
    if (!signal || signal.aborted || working.current || (action !== "load" && !canWrite) ||
        (action === "publish" && (!draft || !draftReady)) || (action === "remove" && !current)) return;
    const owner = authSnapshot();
    working.current = true;
    setBusy(true);
    setNotice("");
    try {
      if (action === "publish" && draft) {
        await api("/admin/splash", { ...json("PUT", { contentType: draft.contentType, data: draft.data }), signal }, 30_000);
        signal.throwIfAborted();
        selection.current++;
        setDraft(null);
        setDraftReady(false);
      } else if (action === "remove") {
        await api("/admin/splash", { method: "DELETE", signal }, 30_000);
        signal.throwIfAborted();
        setRemoveOpen(false);
      }
      await refresh(signal);
      if (action !== "load" && authSnapshotCurrent(owner)) setNotice("saved");
    } catch (error) {
      if (signal.aborted || !authSnapshotCurrent(owner)) return;
      if (error instanceof ApiError && (error.status === 400 || error.status === 413) && action === "publish") {
        setNotice("splashFileInvalid");
      } else if (action === "load") {
        setCurrent(undefined);
        setNotice("splashUnavailable");
      } else {
        setNotice("splashResultUnverified");
      }
    } finally {
      if (!signal.aborted) {
        working.current = false;
        setBusy(false);
      }
    }
  };

  return (
    <section className="admin-splash" aria-labelledby={showHeading ? title : undefined}>
      {showHeading && <h3 id={title}><Image size={17} aria-hidden="true" /> {t("splashTitle")}</h3>}
      <div className="admin-splash-previews">
        {current && <figure><img src={imageURL(current)} alt={t("splashPublished")} /><figcaption>{t("splashPublished")}</figcaption></figure>}
        {draft && <figure>
          <img src={imageURL(draft)} alt={t("splashDraft")} onLoad={() => setDraftReady(true)} onError={() => {
            setDraft(null);
            setDraftReady(false);
            setNotice("splashFileInvalid");
          }} />
          <figcaption>{t("splashDraft")} · {draft.name}</figcaption>
        </figure>}
      </div>
      {current === null && <p>{t("splashDefault")}</p>}
      {canWrite && <p>{t("splashFileHelp")}</p>}
      <div className="admin-splash-actions">
        {canWrite && <label className="secondary admin-splash-file">
          <Upload size={16} aria-hidden="true" /> {t("splashChoose")}
          <input type="file" accept="image/jpeg,image/png" aria-label={t("splashChoose")} disabled={busy || removeOpen} onChange={event => void choose(event)} />
        </label>}
        {draft && canWrite && <button type="button" className="primary" disabled={busy || !draftReady || removeOpen} onClick={() => void perform("publish")}>{t("splashPublish")}</button>}
        {current && canWrite && <button type="button" className="secondary text-danger" disabled={busy || removeOpen} onClick={() => setRemoveOpen(true)}><Trash2 size={16} aria-hidden="true" /> {t("splashRemove")}</button>}
        <button type="button" className="secondary" disabled={busy || removeOpen} onClick={() => void perform("load")}><RefreshCw size={16} aria-hidden="true" /> {t("reload")}</button>
      </div>
      {removeOpen && canWrite && <div className="admin-splash-confirm">
        <p>{t("splashRemoveConfirm")}</p>
        <div className="admin-splash-actions">
          <button className="secondary" type="button" disabled={busy} onClick={() => setRemoveOpen(false)}>{t("cancel")}</button>
          <button className="secondary text-danger" type="button" disabled={busy} onClick={() => void perform("remove")}>{t("splashRemove")}</button>
        </div>
      </div>}
      {(busy || notice) && <p role="status">{t(busy ? "working" : notice)}</p>}
    </section>
  );
}
