// Created by Jobs on 2026年12月12日，星期六.
import { useEffect, useRef, useState } from "react";
import { api, ApiError, json } from "./api";
import { loadIntent, saveIntent } from "./storage";
import type { Message } from "./types";

const intentKey = "chat-album-videos";
const transportPath = "/media/video-uploads";
const chunkBytes = 2 * 1024 * 1024;
const uuid = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

type Descriptor = {
  requestId: string;
  familyId: string;
  message: Message;
  size: number;
  replyContentVersion?: string;
  poster?: Blob;
};
type Upload = Descriptor & {
  scope: string;
  received: number;
  state: "uploading" | "paused" | "failed" | "queued";
};
type Status = {
  requestId: string;
  state: "prepared" | "committed";
  size: string;
  name: string;
  received: string;
  id?: string;
  contentType?: string;
};

async function videoStatus(path: string, row: Descriptor, options: RequestInit): Promise<Status> {
  const value = await api<Status>(path, options, 20000);
  if (value?.requestId !== row.requestId || value.size !== String(row.size) ||
      value.name !== row.message.text || !/^(0|[1-9]\d*)$/.test(value.received) ||
      Number(value.received) > row.size ||
      (value.state !== "prepared" && (value.state !== "committed" ||
        value.received !== value.size || !uuid.test(value.id ?? "") ||
        !value.contentType?.startsWith("video/")))) {
    throw Error("VIDEO_UPLOAD_BINDING_INVALID");
  }
  return value;
}

async function localVideoPoster(file: File, signal: AbortSignal): Promise<Blob | undefined> {
  const url = URL.createObjectURL(file), video = document.createElement("video");
  video.muted = video.playsInline = true;
  video.preload = "auto";
  const ready = AbortSignal.any([signal, AbortSignal.timeout(10000)]);
  try {
    await new Promise<void>((resolve, reject) => {
      if (ready.aborted) { reject(ready.reason); return; }
      const abort = () => reject(ready.reason);
      const loaded = () => {
        ready.removeEventListener("abort", abort);
        resolve();
      };
      ready.addEventListener("abort", abort, { once: true });
      video.addEventListener("loadeddata", loaded, { once: true });
      video.addEventListener("error", () => {
        ready.removeEventListener("abort", abort);
        reject(Error("VIDEO_POSTER_UNAVAILABLE"));
      }, { once: true });
      video.src = url;
    });
    const scale = Math.min(1, 480 / Math.max(video.videoWidth, video.videoHeight));
    const canvas = document.createElement("canvas");
    canvas.width = Math.max(1, Math.round(video.videoWidth * scale));
    canvas.height = Math.max(1, Math.round(video.videoHeight * scale));
    canvas.getContext("2d")?.drawImage(video, 0, 0, canvas.width, canvas.height);
    const poster = await new Promise<Blob | null>(resolve => canvas.toBlob(resolve, "image/jpeg", 0.82));
    signal.throwIfAborted();
    return poster?.size && poster.size <= 512 * 1024 ? poster : undefined;
  } catch (error) {
    signal.throwIfAborted();
    return undefined;
  } finally {
    video.removeAttribute("src");
    video.load();
    URL.revokeObjectURL(url);
  }
}

function waitToRetry(delay: number, signal: AbortSignal): Promise<void> {
  return new Promise((resolve, reject) => {
    if (signal.aborted) { reject(signal.reason); return; }
    const abort = () => {
      window.clearTimeout(timer);
      reject(signal.reason);
    };
    const timer = window.setTimeout(() => {
      signal.removeEventListener("abort", abort);
      resolve();
    }, delay);
    signal.addEventListener("abort", abort, { once: true });
  });
}

function transient(error: unknown) {
  return error instanceof ApiError
    ? [408, 425, 429, 500, 502, 503, 504].includes(error.status) || error.code === "VIDEO_UPLOAD_OFFSET_MISMATCH"
    : error instanceof TypeError || error instanceof DOMException && error.name === "TimeoutError";
}

export function useChatVideoUploads(scope: string, familyId: string) {
  const [rows, setRows] = useState<Upload[]>([]);
  const active = useRef(new Map<string, { controller?: AbortController; resume: () => void }>());
  const owner = useRef({ scope, familyId });
  owner.current = { scope, familyId };
  const current = () => !!scope && !!familyId && owner.current.scope === scope && owner.current.familyId === familyId;
  const put = (row: Upload) => {
    if (!current()) return;
    const update = { ...row };
    setRows(values => values.some(value => value.requestId === update.requestId)
      ? values.map(value => value.requestId === update.requestId ? update : value)
      : [...values, update]);
  };
  const persist = async (row: Descriptor, remove = false) => {
    if (!navigator.locks) throw Error("VIDEO_UPLOAD_STORAGE_UNAVAILABLE");
    await navigator.locks.request("jobsim-chat-video|" + scope, async () => {
      if (!current()) return;
      const values = await loadIntent<Descriptor[]>(scope, intentKey) ?? [];
      if (!current()) return;
      const next = values.filter(value => value.requestId !== row.requestId);
      if (!remove) {
        next.push({
          requestId: row.requestId, familyId: row.familyId, message: row.message,
          size: row.size, replyContentVersion: row.replyContentVersion, poster: row.poster,
        });
      }
      await saveIntent(scope, intentKey, next);
    });
  };
  useEffect(() => {
    let stopped = false;
    if (scope && familyId) {
      void loadIntent<Descriptor[]>(scope, intentKey).then(saved => {
        if (stopped || !current()) return;
        setRows(values => [...values, ...(saved ?? [])
          .filter(row => row.familyId === familyId && !values.some(value => value.requestId === row.requestId))
          .map(row => ({ ...row, scope, received: 0, state: "failed" as const }))]);
      }).catch(() => {});
    }
    return () => {
      stopped = true;
      for (const upload of active.current.values()) upload.controller?.abort();
      active.current.clear();
      setRows(values => values.filter(row => row.scope !== scope || row.familyId !== familyId));
    };
  }, [scope, familyId]);

  const begin = async (
    file: File,
    message: Message,
    publish: (message: Message) => Promise<void>,
    replyContentVersion?: string,
  ) => {
    if (!current() || !file.size || !Number.isSafeInteger(file.size)) return false;
    const row: Upload = {
      requestId: crypto.randomUUID(), familyId, scope, message, size: file.size,
      replyContentVersion, received: 0, state: "uploading",
    };
    const path = transportPath + "/" + row.requestId;
    const task = { controller: undefined as AbortController | undefined, paused: false, resume: () => {} };
    const run = async () => {
      const controller = new AbortController(), { signal } = controller;
      task.controller = controller;
      task.paused = false;
      const guard = () => {
        signal.throwIfAborted();
        if (!current() || task.controller !== controller) throw new DOMException("Context changed", "AbortError");
      };
      row.state = "uploading";
      put(row);
      try {
        if (!row.poster) {
          row.poster = await localVideoPoster(file, signal);
          guard();
          if (row.poster) { await persist(row); guard(); put(row); }
        }
        for (let attempt = 0; ; attempt++) {
          try {
            let status: Status;
            try { status = await videoStatus(path, row, { signal }); }
            catch (error) {
              if (!(error instanceof ApiError) || error.status !== 404) throw error;
              status = await videoStatus(transportPath, row, {
                ...json("POST", { requestId: row.requestId, name: message.text, size: String(row.size), conversationId: message.conversationId }),
                signal,
              });
            }
            guard();
            row.received = Number(status.received);
            put(row);
            if (status.state !== "committed") {
              if (row.poster) {
                await videoStatus(path + "/poster", row, { method: "POST", body: row.poster, headers: { "Content-Type": "image/jpeg" }, signal });
                guard();
              }
              while (row.received < row.size) {
                const offset = row.received, end = Math.min(offset + chunkBytes, row.size);
                status = await videoStatus(path + "?offset=" + offset, row, {
                  method: "PUT", body: file.slice(offset, end), headers: { "Content-Type": "application/octet-stream" }, signal,
                });
                guard();
                const received = Number(status.received);
                if (received < end) throw Error("VIDEO_UPLOAD_OFFSET_INVALID");
                row.received = received;
                put(row);
              }
              status = await videoStatus(path + "/finish", row, { method: "POST", signal });
              guard();
            }
            if (status.state !== "committed" || !status.id) throw Error("VIDEO_UPLOAD_COMMIT_REQUIRED");
            if (message.replyToId) {
              const source = await api<Message>("/messages/" + message.replyToId, { signal });
              guard();
              if (source.id !== message.replyToId || source.conversationId !== message.conversationId ||
                  source.deleted || source.contentUnavailable || source.forwardUnavailable ||
                  (source.contentVersion ?? source.version) !== row.replyContentVersion) throw Error("VIDEO_UPLOAD_REPLY_CHANGED");
            }
            row.state = "queued";
            put(row);
            await publish({ ...message, attachmentId: status.id });
            break;
          } catch (error) {
            guard();
            if (attempt >= 2 || row.state === "queued" || !transient(error)) throw error;
            await waitToRetry(400 * 2 ** attempt, signal);
          }
        }
      } catch {
        if (!signal.aborted && current() && task.controller === controller) {
          row.state = "failed";
          put(row);
        }
      } finally {
        if (task.controller === controller && !task.paused) active.current.delete(row.requestId);
        if (task.controller === controller) task.controller = undefined;
      }
    };
    task.resume = () => {
      if (!current()) return;
      if (row.state === "paused") void run();
      else if (row.state === "uploading") {
        task.paused = true;
        row.state = "paused";
        task.controller?.abort();
        put(row);
      }
    };
    await persist(row);
    if (!current()) return false;
    active.current.set(row.requestId, task);
    void run();
    return true;
  };
  const forget = async (row: Upload) => {
    await persist(row, true);
    if (current()) setRows(values => values.filter(value => value.requestId !== row.requestId));
  };
  return {
    rows: rows.filter(row => row.scope === scope && row.familyId === familyId), begin, forget,
    toggle: (row: Upload) => active.current.get(row.requestId)?.resume(),
  };
}

const videoLabels: Record<string, readonly [string, string, string, string]> = {
  "zh-CN": ["暂停上传", "继续上传", "上传中断", "相册视频"],
  "zh-TW": ["暫停上傳", "繼續上傳", "上傳中斷", "相簿影片"],
  en: ["Pause upload", "Resume upload", "Upload interrupted", "Album video"],
  ja: ["アップロードを一時停止", "アップロードを再開", "アップロードが中断されました", "アルバムの動画"],
  ko: ["업로드 일시중지", "업로드 계속", "업로드 중단", "앨범 동영상"],
  de: ["Upload pausieren", "Upload fortsetzen", "Upload unterbrochen", "Albumvideo"],
  fr: ["Suspendre l’envoi", "Reprendre l’envoi", "Envoi interrompu", "Vidéo de l’album"],
  es: ["Pausar subida", "Reanudar subida", "Subida interrumpida", "Vídeo del álbum"],
  ru: ["Приостановить загрузку", "Продолжить загрузку", "Загрузка прервана", "Видео из альбома"],
  bo: ["ཡར་འཇུག་མཚམས་འཇོག", "ཡར་འཇུག་མུ་མཐུད", "ཡར་འཇུག་ཆད་པ", "བརྙན་ཐུང་།"],
};

export const albumVideoLabel = (locale: string) => (videoLabels[locale] ?? videoLabels.en)[3];

export function ChatVideoUploadPreview({ row, locale, toggle }: { row: Upload; locale: string; toggle: () => void }) {
  const [preview, setPreview] = useState("");
  useEffect(() => {
    if (!row.poster) return;
    const url = URL.createObjectURL(row.poster);
    setPreview(url);
    return () => URL.revokeObjectURL(url);
  }, [row.poster]);
  const labels = videoLabels[locale] ?? videoLabels.en;
  const percent = Math.floor(100 * row.received / row.size);
  return <div className="chat-video-upload">
    {preview && <img src={preview} alt={row.message.text} />}
    {(row.state === "uploading" || row.state === "paused") &&
      <button type="button" className="chat-video-progress" aria-label={labels[row.state === "paused" ? 1 : 0] + " " + percent + "%"} onClick={toggle}>
        <svg viewBox="0 0 56 56" width="56" height="56" aria-hidden="true">
          <circle cx="28" cy="28" r="25" />
          <circle cx="28" cy="28" r="25" pathLength="100" strokeDasharray={percent + " " + (100 - percent)} />
        </svg>
        <span>{percent}%</span>
      </button>}
    {row.state === "failed" && <span className="chat-video-failed" role="img" aria-label={labels[2]}>!</span>}
  </div>;
}
