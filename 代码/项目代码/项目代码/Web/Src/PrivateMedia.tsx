// Created by Jobs on 2026年11月15日，星期日.
import { useEffect, useRef, useState } from "react";
import { Download, FileText, Play, RefreshCw } from "lucide-react";
import { apiBytes, ApiError } from "./api";
import { authSnapshot, authSnapshotCurrent } from "./AuthSession";
import MessagePlayback, { type MessagePlaybackIdentity } from "./MessagePlayback";

export default function PrivateMedia({
  path,
  type,
  name,
  version,
  t,
  playback,
  initialPoster,
}: {
  path: string;
  type: string;
  name: string;
  version: string;
  t: (key: string) => string;
  playback?: MessagePlaybackIdentity;
  initialPoster?: Blob;
}) {
  const [url, setURL] = useState("");
  const [digest, setDigest] = useState("");
  const [failed, setFailed] = useState(false);
  const [busy, setBusy] = useState(false);
  const [attempt, setAttempt] = useState(0);
  const [videoPoster, setVideoPoster] = useState<{ key: string; url: string }>();
  const [localVideoPoster, setLocalVideoPoster] = useState<{ key: string; url: string }>();
  const [posterChecked, setPosterChecked] = useState("");
  const [playRequested, setPlayRequested] = useState("");
  const [posterUnavailable, setPosterUnavailable] = useState("");
  const posterPath = type === "video" && !playback?.forwarded &&
    /^\/api\/media\/[0-9a-f-]{36}$/i.test(path) ? path.substring(4) + "/poster" : "";
  const posterKey = posterPath ? JSON.stringify([posterPath, version, playback?.namespace, playback?.familyId]) : "";
  const poster = videoPoster?.key === posterKey ? videoPoster.url :
    localVideoPoster?.key === posterKey ? localVideoPoster.url : "";
  const initialPosterRef = useRef(initialPoster);
  initialPosterRef.current = initialPoster;
  const waitForVideo = !!posterKey && (posterChecked !== posterKey ||
    !!poster && playRequested !== posterKey || posterUnavailable === posterKey);
  const downloadContext = useRef<AbortController | null>(null);
  const ownedURL = useRef("");
  useEffect(() => {
    const controller = new AbortController();
    downloadContext.current = controller;
    setBusy(false);
    return () => { controller.abort(); };
  }, [path, type, version, playback?.namespace, playback?.familyId]);
  useEffect(() => {
    if (!posterPath) return;
    const controller = new AbortController(), snapshot = authSnapshot();
    let objectURL = "";
    const current = () => !controller.signal.aborted && (!playback?.familyId || authSnapshotCurrent(snapshot));
    const authChanged = () => {
      if (current()) return;
      if (objectURL) URL.revokeObjectURL(objectURL);
      setVideoPoster(undefined);
      setPosterUnavailable(posterKey);
    };
    window.addEventListener("jobsim-auth-required", authChanged);
    void apiBytes(posterPath, { signal: controller.signal })
      .then(blob => {
        if (!current() || blob.type !== "image/jpeg" || !blob.size) return;
        objectURL = URL.createObjectURL(blob);
        setVideoPoster({ key: posterKey, url: objectURL });
      })
      .catch(error => {
        if (current() && error instanceof ApiError && [401, 403, 410].includes(error.status)) {
          setPosterUnavailable(posterKey);
        }
      })
      .finally(() => { if (current()) setPosterChecked(posterKey); });
    return () => {
      controller.abort();
      window.removeEventListener("jobsim-auth-required", authChanged);
      if (objectURL) URL.revokeObjectURL(objectURL);
    };
  }, [posterPath, posterKey, playback?.familyId]);
  useEffect(() => {
    if (!posterKey || !initialPosterRef.current) return;
    const snapshot = authSnapshot();
    const url = URL.createObjectURL(initialPosterRef.current);
    setLocalVideoPoster({ key: posterKey, url });
    const clear = () => {
      if (authSnapshotCurrent(snapshot)) return;
      URL.revokeObjectURL(url);
      setLocalVideoPoster(undefined);
    };
    window.addEventListener("jobsim-auth-required", clear);
    return () => {
      window.removeEventListener("jobsim-auth-required", clear);
      URL.revokeObjectURL(url);
    };
  }, [posterKey]);
  useEffect(() => {
    const controller = new AbortController(), snapshot = authSnapshot();
    let active = true,
      objectURL = "";
    setURL("");
    setDigest("");
    setFailed(false);
    if (waitForVideo) return () => controller.abort();
    if (type === "file") return () => controller.abort();
    if (path.startsWith("blob:")) {
      setURL(path);
      return () => controller.abort();
    }
    setBusy(true);
    void apiBytes(path.substring(4), { signal: controller.signal })
      .then((blob) => {
        return (async () => {
          const mediaDigest = type === "audio" || type === "video"
            ? [...new Uint8Array(await crypto.subtle.digest("SHA-256", await blob.arrayBuffer()))].map(value => value.toString(16).padStart(2, "0")).join("") : "";
          if (!active || playback?.familyId && !authSnapshotCurrent(snapshot)) return;
          objectURL = URL.createObjectURL(blob); ownedURL.current = objectURL;
          setDigest(mediaDigest); setURL(objectURL);
        })();
      })
      .catch(error => {
        if (!active) return;
        if (posterKey && error instanceof ApiError && [401, 403, 410].includes(error.status)) {
          setVideoPoster(undefined);
          setPosterUnavailable(posterKey);
        }
        setFailed(true);
      })
      .finally(() => {
        if (active) setBusy(false);
      });
    return () => {
      active = false;
      controller.abort();
      if (objectURL) URL.revokeObjectURL(objectURL);
      if (ownedURL.current === objectURL) ownedURL.current = "";
    };
  }, [path, type, version, attempt, playback?.namespace, playback?.familyId, playback?.contentVersion, waitForVideo, posterKey]);
  const download = async () => {
    if (busy) return;
    const controller = downloadContext.current;
    if (!controller || controller.signal.aborted) return;
    const isCurrent = () => !controller.signal.aborted && downloadContext.current === controller;
    setBusy(true);
    setFailed(false);
    let downloadURL = "";
    try {
      const blob = path.startsWith("blob:") ? undefined : await apiBytes(path.substring(4), { signal: controller.signal });
      if (!isCurrent()) return;
      downloadURL = blob ? URL.createObjectURL(blob) : path;
      const anchor = document.createElement("a");
      anchor.href = downloadURL;
      anchor.download = name;
      anchor.click();
    } catch {
      if (isCurrent()) setFailed(true);
    } finally {
      if (downloadURL && downloadURL !== path)
        setTimeout(() => URL.revokeObjectURL(downloadURL), 1000);
      if (isCurrent()) setBusy(false);
    }
  };
  if (type === "file")
    return (
      <button
        className="attachment-card"
        disabled={busy}
        onClick={() => void download()}
      >
        <FileText size={24} />
        <span>{failed ? t("contentUnavailable") : name}</span>
        <Download size={17} aria-label={t("download")} />
      </button>
    );
  if (url && !failed)
    return type === "image" ? (
      <img
        className="message-image"
        src={url}
        alt={name}
        onError={() => setFailed(true)}
      />
    ) : (
      <MessagePlayback url={url} path={path} kind={type === "audio" ? "audio" : "video"} name={name} version={version} digest={digest} identity={playback ?? {}} poster={poster}
        playOnLoad={!!poster && playRequested === posterKey}
        onUnavailable={() => {
          if (ownedURL.current) URL.revokeObjectURL(ownedURL.current);
          ownedURL.current = "";
          setVideoPoster(undefined);
          if (posterKey) setPosterUnavailable(posterKey);
          setURL("");
          setFailed(true);
        }} />
    );
  if (poster && posterUnavailable !== posterKey)
    return (
      <button className="video-poster" type="button" aria-label={name} disabled={busy && playRequested === posterKey}
        onClick={() => {
          if (playRequested === posterKey && failed) setAttempt(previous => previous + 1);
          else setPlayRequested(posterKey);
        }}>
        <img src={poster} alt={name} onError={() => setVideoPoster(undefined)} />
        <span>{playRequested === posterKey && busy ? t("working") : <Play size={22} fill="currentColor" />}</span>
      </button>
    );
  return (
    <div className="private-media-placeholder" role="status">
      <FileText size={24} />
      <span>{t(busy || posterKey && posterChecked !== posterKey ? "working" : "contentUnavailable")}</span>
      {failed && (
        <button
          className="secondary"
          onClick={() => setAttempt((value) => value + 1)}
        >
          <RefreshCw size={15} />
          {t("reload")}
        </button>
      )}
    </div>
  );
}
