import { useEffect, useRef, useState } from "react";
import { Mic, MicOff, PhoneOff, Video, VideoOff } from "lucide-react";
import { api, json } from "./api";
import "./VideoCall.css";

export type RTCRequest = <T>(path: string, method: "GET" | "POST", body?: unknown) => Promise<T>;

type Call = {
  id: string;
  conversationId: string;
  callerId: string;
  calleeId: string;
  direction: "incoming" | "outgoing";
  state: "ringing" | "accepted" | "connected" | "rejected" | "ended" | "expired";
  offer?: string;
  answer?: string;
};

type Status = "idle" | "preparing" | "incoming" | "outgoing" | "connecting" | "connected" | "interrupted" | "unavailable" | "mediaUnavailable" | "ended";

type View = {
  status: Status;
  peer?: string;
  local?: MediaStream;
  remote?: MediaStream;
  muted?: boolean;
  cameraOff?: boolean;
};

type Session = {
  id: string;
  identity: string;
  peer?: string;
  call?: Call;
  connection?: RTCPeerConnection;
  local?: MediaStream;
  remote?: MediaStream;
  pending: boolean;
  remoteDescriptionSet?: boolean;
  lastHeartbeat?: number;
  lastSignalAt?: number;
  interruption?: ReturnType<typeof setTimeout>;
  cancelSent?: boolean;
};

type Port = {
  identity: string;
  selected: string;
  enabled: boolean;
  active: boolean;
  request: RTCRequest;
};

const keys = ["title", "preparing", "incoming", "outgoing", "connecting", "connected", "interrupted", "unavailable", "mediaUnavailable", "ended", "accept", "reject", "hangup", "mute", "unmute", "cameraOff", "cameraOn", "dismiss"] as const;
type Key = typeof keys[number];

const labels: Record<string, readonly string[]> = {
  "zh-CN": ["视频通话", "正在准备摄像头和麦克风", "收到视频来电", "正在呼叫", "正在建立通话", "通话中", "正在恢复连接", "视频通话暂不可用", "无法访问摄像头或麦克风", "通话已结束", "接听", "拒绝", "挂断", "关闭麦克风", "打开麦克风", "关闭摄像头", "打开摄像头", "关闭"],
  "zh-TW": ["視訊通話", "正在準備相機和麥克風", "收到視訊來電", "正在撥號", "正在連線", "通話中", "正在恢復連線", "視訊通話暫時無法使用", "無法存取相機或麥克風", "通話已結束", "接聽", "拒絕", "掛斷", "關閉麥克風", "開啟麥克風", "關閉相機", "開啟相機", "關閉"],
  bo: ["བརྙན་འབོད།", "པར་ཆས་གྲ་སྒྲིག", "བརྙན་འབོད་འབྱོར་བ།", "འབོད་བཞིན་པ།", "མཐུད་བཞིན་པ།", "ཁ་པར་གཏོང་བཞིན་པ།", "བསྐྱར་དུ་མཐུད་བཞིན་པ།", "བརྙན་འབོད་བྱེད་མི་ཐུབ།", "པར་ཆས་སམ་སྒྲ་ལེན་ཆས་བེད་སྤྱོད་མི་ཐུབ།", "ཁ་པར་རྫོགས་པ།", "ཁ་པར་ལེན།", "དང་ལེན་མི་བྱེད།", "ཁ་པར་བཞག", "སྒྲ་ལེན་ཆས་སྒོ་རྒྱག", "སྒྲ་ལེན་ཆས་སྒོ་ཕྱེ།", "པར་ཆས་སྒོ་རྒྱག", "པར་ཆས་སྒོ་ཕྱེ།", "སྒོ་རྒྱག"],
  en: ["Video call", "Preparing camera and microphone", "Incoming video call", "Calling", "Connecting", "In call", "Reconnecting", "Video calling is unavailable", "Camera or microphone unavailable", "Call ended", "Answer", "Decline", "Hang up", "Mute microphone", "Unmute microphone", "Turn camera off", "Turn camera on", "Close"],
  fr: ["Appel vidéo", "Préparation de la caméra et du micro", "Appel vidéo entrant", "Appel en cours", "Connexion", "En communication", "Reconnexion", "Appel vidéo indisponible", "Caméra ou micro indisponible", "Appel terminé", "Répondre", "Refuser", "Raccrocher", "Couper le micro", "Activer le micro", "Couper la caméra", "Activer la caméra", "Fermer"],
  de: ["Videoanruf", "Kamera und Mikrofon werden vorbereitet", "Eingehender Videoanruf", "Anruf wird aufgebaut", "Verbindung wird aufgebaut", "Im Gespräch", "Verbindung wird wiederhergestellt", "Videoanruf nicht verfügbar", "Kamera oder Mikrofon nicht verfügbar", "Anruf beendet", "Annehmen", "Ablehnen", "Auflegen", "Mikrofon stummschalten", "Mikrofon einschalten", "Kamera ausschalten", "Kamera einschalten", "Schließen"],
  es: ["Videollamada", "Preparando cámara y micrófono", "Videollamada entrante", "Llamando", "Conectando", "En llamada", "Reconectando", "Videollamada no disponible", "Cámara o micrófono no disponible", "Llamada finalizada", "Contestar", "Rechazar", "Colgar", "Silenciar micrófono", "Activar micrófono", "Apagar cámara", "Encender cámara", "Cerrar"],
  ja: ["ビデオ通話", "カメラとマイクを準備中", "ビデオ通話の着信", "発信中", "接続中", "通話中", "再接続中", "ビデオ通話を利用できません", "カメラまたはマイクを利用できません", "通話が終了しました", "応答", "拒否", "通話を終了", "マイクをオフ", "マイクをオン", "カメラをオフ", "カメラをオン", "閉じる"],
  ko: ["영상 통화", "카메라와 마이크 준비 중", "영상 통화 수신", "통화 요청 중", "연결 중", "통화 중", "다시 연결 중", "영상 통화를 사용할 수 없습니다", "카메라 또는 마이크를 사용할 수 없습니다", "통화가 종료되었습니다", "받기", "거절", "통화 종료", "마이크 끄기", "마이크 켜기", "카메라 끄기", "카메라 켜기", "닫기"],
  ru: ["Видеозвонок", "Подготовка камеры и микрофона", "Входящий видеозвонок", "Вызов", "Подключение", "Идёт разговор", "Повторное подключение", "Видеозвонок недоступен", "Камера или микрофон недоступны", "Звонок завершён", "Ответить", "Отклонить", "Завершить", "Выключить микрофон", "Включить микрофон", "Выключить камеру", "Включить камеру", "Закрыть"],
};

export function videoCallLabel(locale: string, key: Key = "title") {
  const language = locale.replace(/^zh-Hans(?:-.*)?$/, "zh-CN").replace(/^zh-Hant(?:-.*)?$/, "zh-TW");
  return (labels[language] ?? labels[language.split("-")[0]] ?? labels.en)[keys.indexOf(key)];
}

export const requestRTC: RTCRequest = (path, method, body) => api(path, method === "GET" ? {} : json("POST", body ?? {}), 5500);

export function videoCallSupported() {
  return globalThis.isSecureContext && typeof globalThis.RTCPeerConnection === "function" &&
    typeof globalThis.navigator?.mediaDevices?.getUserMedia === "function";
}

export function useVideoCallForeground() {
  const [visible, setVisible] = useState(document.visibilityState === "visible");
  useEffect(() => {
    const update = () => setVisible(document.visibilityState === "visible");
    document.addEventListener("visibilitychange", update);
    return () => document.removeEventListener("visibilitychange", update);
  }, []);
  return visible;
}

function responseStatus(error: unknown) {
  if (typeof error !== "object" || error === null) return undefined;
  if ("status" in error && typeof error.status === "number") return error.status;
  // Some native script bridges can only return a string error code.
  if ("message" in error) {
    switch (error.message) {
      case "AUTH_REQUIRED":
      case "AUTH_CONTEXT_CHANGED":
      case "AUTH_REQUEST_ABORTED":
        return 401;
      case "VIDEO_CALL_FORBIDDEN":
      case "NOT_A_MEMBER":
      case "CALL_SCOPE_MISMATCH":
        return 403;
      case "VIDEO_CALL_NOT_FOUND":
        return 404;
    }
  }
  return undefined;
}

class MediaUnavailable extends Error {}

async function gather(connection: RTCPeerConnection, description: RTCSessionDescriptionInit) {
  await connection.setLocalDescription(description);
  if (connection.iceGatheringState !== "complete") {
    await new Promise<void>((resolve) => {
      const finish = () => {
        connection.removeEventListener("icegatheringstatechange", changed);
        clearTimeout(timeout);
        resolve();
      };
      const changed = () => {
        if (connection.iceGatheringState === "complete") finish();
      };
      const timeout = setTimeout(finish, 8000);
      connection.addEventListener("icegatheringstatechange", changed);
      changed();
    });
  }
  const sdp = connection.localDescription?.sdp;
  if (!sdp || !sdp.includes("\na=candidate:")) throw new Error("No WebRTC ICE candidate");
  return sdp;
}

export function useVideoCall(port: Port) {
  const [view, setView] = useState<View>({ status: "idle" });
  const currentPort = useRef(port);
  currentPort.current = port;
  const session = useRef<Session | undefined>(undefined);

  function finish(status: Status, operation?: "reject" | "hangup") {
    const saved = session.current;
    session.current = undefined;
    if (saved?.interruption) clearTimeout(saved.interruption);
    if (saved?.connection) {
      saved.connection.ontrack = null;
      saved.connection.onconnectionstatechange = null;
      saved.connection.close();
    }
    saved?.local?.getTracks().forEach((track) => track.stop());
    // A cancelled outgoing request may still commit. start waits for its result
    // and sends a second close for that ID if the first close raced the invite.
    if (saved && operation && saved.identity === currentPort.current.identity) {
      saved.cancelSent = true;
      void currentPort.current.request("/calls/" + saved.id + "/" + operation, "POST").catch(() => {});
    }
    setView({ status });
  }

  function show(active: Session, status: Status) {
    if (session.current !== active) return;
    setView({
      status,
      peer: active.peer,
      local: active.local,
      remote: active.remote,
      muted: active.local?.getAudioTracks().every((track) => !track.enabled),
      cameraOff: active.local?.getVideoTracks().every((track) => !track.enabled),
    });
  }

  function check(active: Session) {
    if (session.current !== active) throw new DOMException("Video call closed", "AbortError");
  }

  async function prepare(active: Session, conversationId: string) {
    const { iceServers } = await currentPort.current.request<{ iceServers: RTCIceServer[] }>(
      "/calls/ice?conversationId=" + encodeURIComponent(conversationId), "GET");
    check(active);
    let stream: MediaStream;
    try {
      stream = await navigator.mediaDevices.getUserMedia({ audio: true, video: { facingMode: "user", width: { ideal: 960 }, height: { ideal: 540 } } });
    } catch {
      throw new MediaUnavailable();
    }
    if (session.current !== active) stream.getTracks().forEach((track) => track.stop());
    check(active);
    active.local = stream;
    const connection = new RTCPeerConnection({ iceServers });
    active.connection = connection;
    for (const track of stream.getTracks()) {
      connection.addTrack(track, stream);
      track.addEventListener("ended", () => {
        if (session.current === active) finish("mediaUnavailable", "hangup");
      });
    }
    connection.ontrack = (event) => {
      const stream = event.streams[0] ?? active.remote ?? new MediaStream();
      if (!event.streams[0] && !stream.getTracks().includes(event.track)) stream.addTrack(event.track);
      active.remote = stream;
      show(active, connection.connectionState === "connected" ? "connected" : "connecting");
    };
    connection.onconnectionstatechange = () => {
      if (session.current !== active) return;
      if (connection.connectionState === "connected") {
        if (active.interruption) clearTimeout(active.interruption);
        active.interruption = undefined;
        show(active, "connected");
      } else if (connection.connectionState === "disconnected") {
        show(active, "interrupted");
        active.interruption ??= setTimeout(() => {
          if (session.current === active) finish("unavailable", "hangup");
        }, 15000);
      } else if (connection.connectionState === "failed") {
        finish("unavailable", "hangup");
      }
    };
    return connection;
  }

  async function start(conversationId: string, peer?: string) {
    if (session.current || !currentPort.current.enabled || !currentPort.current.active) return;
    if (!videoCallSupported()) {
      setView({ status: "unavailable" });
      return;
    }
    const request = currentPort.current.request;
    const originalIdentity = currentPort.current.identity;
    const active: Session = { id: crypto.randomUUID(), pending: true, peer, identity: originalIdentity };
    session.current = active;
    show(active, "preparing");
    try {
      const connection = await prepare(active, conversationId);
      const offer = await gather(connection, await connection.createOffer());
      check(active);
      const body = { id: active.id, conversationId, offer };
      try {
        active.call = await request<Call>("/calls", "POST", body);
      } catch (error) {
        // A dropped response can be reconciled by replaying this exact SDP and ID.
        check(active);
        const status = responseStatus(error);
        if (!navigator.onLine || typeof status === "number" && status >= 400 && status < 500) throw error;
        active.call = await request<Call>("/calls", "POST", body);
      }
      if (session.current !== active) {
        if (active.cancelSent && currentPort.current.identity === originalIdentity) {
          void request("/calls/" + active.id + "/hangup", "POST").catch(() => {});
        }
        return;
      }
      active.lastSignalAt = Date.now();
      show(active, "outgoing");
    } catch (error) {
      if (session.current === active) finish(error instanceof MediaUnavailable ? "mediaUnavailable" : "unavailable", "hangup");
    } finally {
      active.pending = false;
    }
  }

  async function accept() {
    const active = session.current;
    if (!active?.call || active.call.state !== "ringing" || active.pending) return;
    active.pending = true;
    show(active, "preparing");
    const request = currentPort.current.request;
    try {
      const connection = await prepare(active, active.call.conversationId);
      const accepted = await request<Call>("/calls/" + active.id + "/accept", "POST");
      if (session.current !== active) {
        if (active.cancelSent && active.identity === currentPort.current.identity) {
          void request("/calls/" + active.id + "/hangup", "POST").catch(() => {});
        }
        return;
      }
      if (!accepted.offer) throw new Error("Missing WebRTC offer");
      active.call = accepted;
      await connection.setRemoteDescription({ type: "offer", sdp: accepted.offer });
      const answer = await gather(connection, await connection.createAnswer());
      check(active);
      active.call = await request<Call>("/calls/" + active.id + "/answer", "POST", { answer });
      active.lastSignalAt = Date.now();
      if (session.current === active) show(active, connection.connectionState === "connected" ? "connected" : "connecting");
    } catch (error) {
      if (session.current === active) finish(error instanceof MediaUnavailable ? "mediaUnavailable" : "unavailable", active.call?.state === "ringing" ? "reject" : "hangup");
    } finally {
      active.pending = false;
    }
  }

  useEffect(() => {
    if (!port.enabled || !port.identity || !port.active || !videoCallSupported()) return;
    let stopped = false;
    let timer: ReturnType<typeof setTimeout>;
    const tick = async () => {
      const before = session.current;
      try {
        const request = currentPort.current.request;
        if (!before) {
          const { call } = await request<{ call: Call | null }>("/calls/active", "GET");
          if (!stopped && !session.current && call?.direction === "incoming" && call.state === "ringing") {
            const incoming: Session = { id: call.id, call, peer: call.callerId, pending: false,
              identity: port.identity, lastSignalAt: Date.now() };
            session.current = incoming;
            show(incoming, "incoming");
          }
        } else if (!before.pending) {
          const call = await request<Call>("/calls/" + before.id, "GET");
          if (stopped || session.current !== before || before.pending) return;
          before.call = call;
          before.lastSignalAt = Date.now();
          if (call.state === "rejected" || call.state === "ended" || call.state === "expired") {
            finish("ended");
            return;
          }
          if (call.state === "connected" && call.direction === "outgoing" && !before.remoteDescriptionSet) {
            if (!call.answer || !before.connection) throw new Error("Missing remote WebRTC answer");
            await before.connection.setRemoteDescription({ type: "answer", sdp: call.answer });
            before.remoteDescriptionSet = true;
            if (before.connection.connectionState !== "connected") show(before, "connecting");
          }
          if (call.state === "connected" && Date.now() - (before.lastHeartbeat ?? 0) >= 10000 &&
              !stopped && session.current === before) {
            await request("/calls/" + before.id + "/heartbeat", "POST");
            before.lastHeartbeat = Date.now();
          }
        }
      } catch (error) {
        if (stopped || !before || session.current !== before || before.pending) return;
        const status = responseStatus(error);
        if (status === 401 || status === 403 || status === 404) {
          finish("ended");
        } else if (before.lastSignalAt && Date.now() - before.lastSignalAt > 20000) {
          finish("unavailable", "hangup");
        }
      } finally {
        if (!stopped) timer = setTimeout(tick, session.current ? 1000 : 2200);
      }
    };
    void tick();
    return () => {
      stopped = true;
      clearTimeout(timer);
      if (session.current) finish("idle", "hangup");
    };
  }, [port.identity, port.enabled, port.active]);

  useEffect(() => {
    if (session.current) finish("idle", "hangup");
  }, [port.selected]);

  function toggle(kind: "audio" | "video") {
    const active = session.current;
    if (!active?.local) return;
    const tracks = active.local.getTracks().filter((track) => track.kind === kind);
    const enable = tracks.every((track) => !track.enabled);
    tracks.forEach((track) => { track.enabled = enable; });
    show(active, view.status);
  }

  return { view, start, accept, reject: () => finish("idle", "reject"),
    hangup: () => finish("idle", "hangup"), dismiss: () => finish("idle"), toggle };
}

export type VideoCallController = ReturnType<typeof useVideoCall>;

export function VideoCallDialog({ call, locale, peerName }: { call: VideoCallController; locale: string; peerName?: string }) {
  const dialog = useRef<HTMLDialogElement>(null);
  const local = useRef<HTMLVideoElement>(null);
  const remote = useRef<HTMLVideoElement>(null);
  const { view } = call;
  const text = (key: Key) => videoCallLabel(locale, key);
  const visible = view.status !== "idle";
  useEffect(() => {
    const element = dialog.current;
    if (visible && element && !element.open) element.showModal();
    return () => { if (element?.open) element.close(); };
  }, [visible]);
  useEffect(() => {
    if (local.current) local.current.srcObject = view.local ?? null;
    if (remote.current) remote.current.srcObject = view.remote ?? null;
  }, [view.local, view.remote]);
  if (view.status === "idle") return null;
  const done = view.status === "ended" || view.status === "unavailable" || view.status === "mediaUnavailable";
  return (
    <dialog ref={dialog} className="video-call" aria-label={text("title")} onCancel={(event) => {
      event.preventDefault();
      if (view.status === "incoming") call.reject();
      else if (done) call.dismiss();
      else call.hangup();
    }}>
      <header>
        <h2>{peerName || text("title")}</h2>
        <p role="status">{text(view.status)}</p>
      </header>
      {view.local && <div className="video-call-media">
        <video ref={remote} autoPlay playsInline className="video-call-remote" />
        <video ref={local} autoPlay muted playsInline className="video-call-local" />
      </div>}
      <div className="video-call-actions">
        {done ? <button type="button" onClick={call.dismiss}>{text("dismiss")}</button> :
          view.status === "incoming" ? <>
            <button type="button" className="video-call-danger" onClick={call.reject}>{text("reject")}</button>
            <button type="button" className="video-call-primary" onClick={() => void call.accept()}>{text("accept")}</button>
          </> : <>
            {view.local && <>
              <button type="button" aria-label={text(view.muted ? "unmute" : "mute")} onClick={() => call.toggle("audio")}>
                {view.muted ? <MicOff size={20} /> : <Mic size={20} />}
              </button>
              <button type="button" aria-label={text(view.cameraOff ? "cameraOn" : "cameraOff")} onClick={() => call.toggle("video")}>
                {view.cameraOff ? <VideoOff size={20} /> : <Video size={20} />}
              </button>
            </>}
            <button type="button" className="video-call-danger" onClick={call.hangup}><PhoneOff size={20} />{text("hangup")}</button>
          </>}
      </div>
    </dialog>
  );
}
