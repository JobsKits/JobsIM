// Created by Jobs on 2026年11月17日，星期二.
import { useEffect, useRef, useState } from "react";
import { api, ApiError } from "./api";
import { authSnapshot, authSnapshotCurrent } from "./AuthSession";
import { attachmentPath } from "./forward";
import { playbackScope, validPlaybackBinding, validPlaybackNamespace, type PlaybackBinding } from "./PlaybackCheckpointProtocol";
import { forgetPlaybackCheckpoint, loadPlaybackCheckpoint, savePlaybackCheckpoint } from "./PlaybackCheckpointStore";
import { refreshMessageFacts, subscribeGlobalMessages } from "./MessageFacts";
import { audioLabel } from "./AudioMessageLabels";
import { recordingMaximumBytes } from "./AudioRecorderController";
import type { Message } from "./types";
import "./AudioMedia.css";

export type MessagePlaybackIdentity = { namespace?: string; messageId?: string; conversationId?: string; contentVersion?: string; familyId?: string; forwarded?: boolean; locale?: string };
const clock = (seconds: number) => Math.floor(seconds / 60) + ":" + String(Math.floor(seconds % 60)).padStart(2, "0");
export default function MessagePlayback({ url, path, kind, name, version, digest, identity, poster, playOnLoad, onUnavailable }: {
  url: string; path: string; kind: "audio" | "video"; name: string; version: string; digest: string; identity: MessagePlaybackIdentity; poster?: string; playOnLoad?: boolean; onUnavailable: () => void;
}) {
  const player = useRef<HTMLMediaElement | null>(null), owner = useRef<AbortController | undefined>(undefined), allowed = useRef(false), valid = useRef(false), checking = useRef(false), heardRef = useRef(false), checkpointBusy = useRef(false), lastSaved = useRef(0);
  const [heard, setHeard] = useState(false), [resume, setResume] = useState(0), [speed, setSpeed] = useState(1), [warning, setWarning] = useState("");
  const playedRequestedURL = useRef("");
  const durationRef = useRef(0);
  const [duration, setDuration] = useState(0);
  const live = useRef({ identity, digest, path, contentVersion: identity.contentVersion ?? version, kind }); live.current = { identity, digest, path, contentVersion: identity.contentVersion ?? version, kind };
  const label = (key: string) => audioLabel(identity.locale ?? "en", key);
  const binding: PlaybackBinding = { namespace: identity.namespace ?? "", messageId: identity.messageId ?? "", conversationId: identity.conversationId ?? "", contentVersion: identity.contentVersion ?? version, mediaDigest: digest, kind };
  const persistent = !identity.forwarded && !path.startsWith("blob:") && validPlaybackBinding(binding);
  const context = useRef<{ binding: PlaybackBinding; persistent: boolean; isCurrent: () => boolean; canForget: () => boolean }>({ binding, persistent, isCurrent: () => false, canForget: () => false });
  const persist = async (finished = false) => {
    const source = context.current, element = player.current;
    const seconds = element && Number.isFinite(element.duration) ? element.duration : durationRef.current;
    if (!source.persistent || !valid.current || !source.isCurrent() || !element || seconds <= 0 || checkpointBusy.current) return;
    checkpointBusy.current = true;
    try {
      const saved = await savePlaybackCheckpoint(source.binding, finished ? seconds : Math.min(element.currentTime, seconds), seconds, heardRef.current, source.isCurrent);
      if (source.isCurrent() && !saved) unavailable();
    }
    catch { if (source.isCurrent()) setWarning("progressFailed"); }
    finally { checkpointBusy.current = false; }
  };
  const unavailable = () => {
    valid.current = false; allowed.current = false; player.current?.pause();
    const source = context.current;
    if (source.persistent) void forgetPlaybackCheckpoint(source.binding, source.canForget).catch(() => {});
    onUnavailable();
  };
  useEffect(() => {
    const controller = new AbortController(), snapshot = authSnapshot(), original = { namespace: identity.namespace, familyId: identity.familyId, messageId: identity.messageId, contentVersion: binding.contentVersion, kind, digest, path };
    const canForget = () => live.current.identity.namespace === original.namespace && live.current.identity.familyId === original.familyId && live.current.identity.messageId === original.messageId && live.current.contentVersion === original.contentVersion && live.current.kind === original.kind && live.current.digest === original.digest && live.current.path === original.path && (!original.familyId || authSnapshotCurrent(snapshot));
    const isCurrent = () => !controller.signal.aborted && canForget();
    owner.current = controller; context.current = { binding, persistent, isCurrent, canForget }; valid.current = true; allowed.current = false; checking.current = false; heardRef.current = false;
    durationRef.current = 0; setDuration(0);
    setHeard(false); setResume(0); setWarning("");
    const unsubscribe = subscribeGlobalMessages(notice => {
      if (isCurrent() && validPlaybackNamespace(binding.namespace) && notice.scope === playbackScope(binding.namespace) && (identity.forwarded || notice.ids.includes(binding.messageId))) unavailable();
    });
    const interrupt = () => {
      if (player.current && !player.current.paused) { player.current.pause(); if (isCurrent()) setWarning("playbackInterrupted"); }
      allowed.current = false; void persist();
    };
    const visibility = () => { if (document.visibilityState !== "visible") interrupt(); };
    const authChanged = () => { if (!isCurrent()) unavailable(); };
    document.addEventListener("visibilitychange", visibility); window.addEventListener("pagehide", interrupt); window.addEventListener("jobsim-auth-required", authChanged); navigator.mediaDevices?.addEventListener("devicechange", interrupt);
    return () => {
      // Only a still-owned namespace can save; auth changes cannot write as the new user.
      void persist(); valid.current = false; allowed.current = false; player.current?.pause(); controller.abort(); unsubscribe();
      document.removeEventListener("visibilitychange", visibility); window.removeEventListener("pagehide", interrupt); window.removeEventListener("jobsim-auth-required", authChanged); navigator.mediaDevices?.removeEventListener("devicechange", interrupt);
    };
  }, [url, path, kind, version, digest, identity.namespace, identity.familyId, identity.messageId, identity.contentVersion, identity.forwarded]);
  const storeDuration = (seconds: number) => {
    if (seconds <= 0 || !Number.isFinite(seconds)) return;
    durationRef.current = seconds;
    setDuration(seconds);
  };
  const metadata = async () => {
    const source = context.current, element = player.current, controller = owner.current;
    if (!element || !controller) return;
    element.playbackRate = speed;
    let seconds = element.duration;
    // MediaRecorder WebM may omit a duration. Decode the authorized local blob in an offline context.
    if (kind === "audio" && (!Number.isFinite(seconds) || seconds <= 0) && url.startsWith("blob:") &&
      typeof OfflineAudioContext === "function") {
      try {
        const blob = await fetch(url, { signal: controller.signal }).then(response => response.blob());
        if (source.isCurrent() && blob.size <= recordingMaximumBytes) {
          const offline = new OfflineAudioContext(1, 1, 16000);
          seconds = (await offline.decodeAudioData(await blob.arrayBuffer())).duration;
        }
      } catch {
        // A browser may only provide duration after opening its playback decoder.
      }
    }
    if (!source.isCurrent() || !valid.current || player.current !== element) return;
    storeDuration(seconds);
    if (!source.persistent || !durationRef.current) return;
    try {
      const row = await loadPlaybackCheckpoint(source.binding, source.isCurrent);
      if (!source.isCurrent() || !valid.current || !row || player.current !== element) return;
      heardRef.current = row.heard; setHeard(row.heard);
      if (row.position > 0 && row.position < durationRef.current - 0.25) {
        element.currentTime = row.position;
        setResume(row.position);
      }
    } catch { if (source.isCurrent()) setWarning("progressFailed"); }
  };
  const authorize = async () => {
    const source = context.current, element = player.current, controller = owner.current;
    if (!element || !controller || checking.current || !valid.current || !source.isCurrent() || document.visibilityState !== "visible") return;
    checking.current = true; setWarning("");
    try {
      if (!path.startsWith("blob:")) {
        if (!identity.messageId || !identity.conversationId) throw Error("MEDIA_IDENTITY_REQUIRED");
        const message = await api<Message>("/messages/" + identity.messageId, { signal: controller.signal });
        if (!source.isCurrent()) return;
        if (message.id !== identity.messageId || message.conversationId !== identity.conversationId || message.deleted || message.contentUnavailable || message.forwardUnavailable || (message.contentVersion ?? message.version) !== source.binding.contentVersion || attachmentPath(message) !== path || message.type !== kind) { unavailable(); return; }
        if (source.persistent && (await refreshMessageFacts(source.binding.namespace, source.isCurrent)).has(source.binding.messageId)) { unavailable(); return; }
      }
      if (!source.isCurrent() || !valid.current || document.visibilityState !== "visible") return;
      allowed.current = true;
      await element.play();
      if (!source.isCurrent() || !valid.current) element.pause();
    } catch (error) {
      allowed.current = false; element.pause();
      if (source.isCurrent()) {
        if (error instanceof ApiError && [403, 404, 410].includes(error.status)) unavailable();
        else setWarning("playbackCheckFailed");
      }
    } finally { if (source === context.current) checking.current = false; }
  };
  const onPlay = () => {
    if (!valid.current || !context.current.isCurrent() || !allowed.current) { player.current?.pause(); void authorize(); }
  };
  const onPlaying = () => {
    if (!allowed.current || !valid.current || !context.current.isCurrent()) { player.current?.pause(); return; }
    heardRef.current = true; setHeard(true); setResume(0); void persist();
  };
  const props = {
    controls: true, preload: "metadata", src: url, "aria-label": name,
    onLoadedMetadata: () => {
      void metadata().then(() => {
        if (playOnLoad && playedRequestedURL.current !== url) {
          playedRequestedURL.current = url;
          void authorize();
        }
      });
    }, onDurationChange: () => {
      if (player.current && context.current.isCurrent()) storeDuration(player.current.duration);
    }, onPlay, onPlaying,
    onPause: () => { if (player.current?.paused) { allowed.current = false; void persist(); } },
    onEnded: () => { allowed.current = false; setResume(0); void persist(true); },
    onTimeUpdate: () => {
      if (!context.current.isCurrent()) { unavailable(); return; }
      if (Date.now() - lastSaved.current >= 2000) { lastSaved.current = Date.now(); void persist(); }
    },
    onError: unavailable,
  };
  return <div className="message-playback">
    {kind === "audio" ? <audio ref={element => { player.current = element; }} {...props} /> : <video ref={element => { player.current = element; }} {...props} poster={poster || undefined} preload={poster ? "metadata" : "auto"} />}
    <div className="message-playback-tools">
      {kind === "audio" && duration > 0 && <time className="audio-total-duration">{clock(Math.max(1, Math.round(duration)))}</time>}
      <span>{label(heard ? "heard" : "unheard")}</span>
      <label>{label("speed")} <select value={speed} onChange={event => { const value = Number(event.target.value); setSpeed(value); if (player.current) player.current.playbackRate = value; }}>{[0.75, 1, 1.25, 1.5, 2].map(value => <option value={value} key={value}>{value}×</option>)}</select></label>
      {resume > 0 && <button type="button" className="secondary" onClick={() => void authorize()}>{label("resume")} · {clock(resume)}</button>}
    </div>
    {warning && <div className="message-playback-warning" role="status"><span>{label(warning)}</span><button type="button" className="secondary" onClick={() => { if (warning === "progressFailed") { setWarning(""); void persist(); } else void authorize(); }}>{label("resume")}</button></div>}
  </div>;
}
