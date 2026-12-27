import { useEffect, useRef, useState, type RefObject } from "react";
import { Mic, MicOff, PhoneOff, Video, VideoOff } from "lucide-react";
import { api, json } from "./api";
import { captureSimulatorMedia, type CaptureRequest } from "./SimulatorCapture";
import { VideoCallDevices } from "./VideoCallDevices";
import "./VideoCall.css";

export type RTCRequest = <T>(path: string, method: "GET" | "POST", body?: unknown) => Promise<T>;

type CallMode = "video" | "audio";

type Call = {
  id: string;
  mode?: CallMode;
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
  mode?: CallMode;
  peer?: string;
  local?: MediaStream;
  remote?: MediaStream;
  muted?: boolean;
  cameraOff?: boolean;
  browserConnection?: RTCPeerConnection;
};

type Session = {
  id: string;
  mode: CallMode;
  identity: string;
  peer?: string;
  call?: Call;
  connection?: RTCPeerConnection;
  capture?: AbortController;
  switching?: boolean;
  replacement?: MediaStreamTrack;
  local?: MediaStream;
  remote?: MediaStream;
  pending: boolean;
  connected?: boolean;
  remoteDescriptionSet?: boolean;
  lastHeartbeat?: number;
  lastSignalAt?: number;
  interruption?: ReturnType<typeof setTimeout>;
  inviteSent?: boolean;
  cancelSent?: boolean;
};

type Port = {
  identity: string;
  selected: string;
  enabled: boolean;
  audioEnabled: boolean;
  nativeMode?: CallMode;
  nativeIntent?: "incoming" | "outgoing";
  systemAnswerID?: string;
  backgroundAudio?: boolean;
  simulatorCapture?: CaptureRequest;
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

const audioKeys: readonly Key[] = ["title", "preparing", "incoming", "unavailable", "mediaUnavailable"];
const audioLabels: Record<string, readonly string[]> = {
  "zh-CN": ["语音通话", "正在准备麦克风", "收到语音来电", "语音通话暂不可用", "无法访问麦克风"],
  "zh-TW": ["語音通話", "正在準備麥克風", "收到語音來電", "語音通話暫時無法使用", "無法存取麥克風"],
  bo: ["སྒྲ་འབོད།", "སྒྲ་ལེན་ཆས་གྲ་སྒྲིག", "སྒྲ་འབོད་འབྱོར་བ།", "སྒྲ་འབོད་བྱེད་མི་ཐུབ།", "སྒྲ་ལེན་ཆས་བེད་སྤྱོད་མི་ཐུབ།"],
  en: ["Voice call", "Preparing microphone", "Incoming voice call", "Voice calling is unavailable", "Microphone unavailable"],
  fr: ["Appel vocal", "Préparation du micro", "Appel vocal entrant", "Appel vocal indisponible", "Micro indisponible"],
  de: ["Sprachanruf", "Mikrofon wird vorbereitet", "Eingehender Sprachanruf", "Sprachanruf nicht verfügbar", "Mikrofon nicht verfügbar"],
  es: ["Llamada de voz", "Preparando el micrófono", "Llamada de voz entrante", "Llamada de voz no disponible", "Micrófono no disponible"],
  ja: ["音声通話", "マイクを準備中", "音声通話の着信", "音声通話を利用できません", "マイクを利用できません"],
  ko: ["음성 통화", "마이크 준비 중", "음성 통화 수신", "음성 통화를 사용할 수 없습니다", "마이크를 사용할 수 없습니다"],
  ru: ["Голосовой звонок", "Подготовка микрофона", "Входящий голосовой звонок", "Голосовой звонок недоступен", "Микрофон недоступен"],
};

export function videoCallLabel(locale: string, key: Key = "title", mode: CallMode = "video") {
  const language = locale.replace(/^zh-Hans(?:-.*)?$/, "zh-CN").replace(/^zh-Hant(?:-.*)?$/, "zh-TW");
  const audioIndex = mode === "audio" ? audioKeys.indexOf(key) : -1;
  if (audioIndex >= 0) return (audioLabels[language] ?? audioLabels[language.split("-")[0]] ?? audioLabels.en)[audioIndex];
  return (labels[language] ?? labels[language.split("-")[0]] ?? labels.en)[keys.indexOf(key)];
}

export const requestRTC: RTCRequest = (path, method, body) => api(path, method === "GET" ? {} : json("POST", body ?? {}), 5500);

export function videoCallSupported(simulator = false) {
  return globalThis.isSecureContext && typeof globalThis.RTCPeerConnection === "function" &&
    (simulator || typeof globalThis.navigator?.mediaDevices?.getUserMedia === "function");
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

// Only the remote audio element may play sound. In particular the local camera
// preview never receives a microphone track, even if WebKit resets its mute flag.
export function useCallTrack(ref: RefObject<HTMLMediaElement | null>, track?: MediaStreamTrack, backgroundAudio = false) {
  useEffect(() => {
    const element = ref.current;
    if (!element || !track) return;
    if (track.kind === "video") element.defaultMuted = element.muted = true;
    element.srcObject = new MediaStream([track]);
    const resume = () => {
      if ((backgroundAudio || document.visibilityState === "visible") && element.paused && track.readyState === "live") {
        void element.play().catch(() => {});
      }
    };
    document.addEventListener("visibilitychange", resume);
    track.addEventListener("unmute", resume);
    return () => {
      document.removeEventListener("visibilitychange", resume);
      track.removeEventListener("unmute", resume);
      element.pause();
      element.srcObject = null;
    };
  }, [ref, track, backgroundAudio]);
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
      case "VIDEO_CALL_STATE_CHANGED":
        return 409;
    }
  }
  return undefined;
}

class MediaUnavailable extends Error {}

const microphone = { echoCancellation: true, noiseSuppression: true, autoGainControl: false, channelCount: 1 };
const camera = { width: { ideal: 960 }, height: { ideal: 540 } };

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
      saved.connection.oniceconnectionstatechange = null;
      saved.connection.close();
    }
    saved?.capture?.abort();
    saved?.replacement?.stop();
    saved?.local?.getTracks().forEach((track) => track.stop());
    // A cancelled outgoing request may still commit. start waits for its result
    // and sends a second close for that ID if the first close raced the invite.
    setView({ status, mode: saved?.mode });
    if (saved && (saved.call || saved.inviteSent) && operation && saved.identity === currentPort.current.identity) {
      saved.cancelSent = true;
      // Until /accept succeeds the callee has no device bound to this call.
      if (saved.pending && saved.call?.direction === "incoming" && saved.call.state === "ringing") operation = "reject";
      void currentPort.current.request("/calls/" + saved.id + "/" + operation, "POST").catch(() => {});
    }
  }

  function show(active: Session, status: Status) {
    if (session.current !== active) return;
    if (status === "connected") active.connected = true;
    setView({
      status,
      mode: active.mode,
      peer: active.peer,
      local: active.local,
      remote: active.remote,
      muted: active.local?.getAudioTracks().every((track) => !track.enabled),
      cameraOff: active.local?.getVideoTracks().every((track) => !track.enabled),
      browserConnection: active.connected && !currentPort.current.nativeMode ? active.connection : undefined,
    });
  }

  function check(active: Session) {
    if (session.current !== active) throw new DOMException("Video call closed", "AbortError");
  }

  function nativeBackground(active: Session) {
    return currentPort.current.backgroundAudio && active.mode === "audio" && active.connected &&
      document.visibilityState === "hidden";
  }

  function watchInterruption(active: Session) {
    const connection = active.connection;
    if (!connection || session.current !== active) return;
    const states: string[] = [connection.connectionState, connection.iceConnectionState];
    if (states.includes("failed") || states.includes("closed")) {
      finish(active.connected ? "ended" : "unavailable", "hangup");
      return;
    }
    if (!states.includes("disconnected") || nativeBackground(active)) {
      clearTimeout(active.interruption);
      active.interruption = undefined;
      if (connection.connectionState === "connected") show(active, "connected");
      return;
    }
    // A force-quit peer cannot signal hangup. ICE and DTLS can report the same
    // loss at different times. Start one grace period, without extending it.
    if (active.interruption) return;
    show(active, "interrupted");
    active.interruption = setTimeout(() => {
      active.interruption = undefined;
      if (session.current !== active || nativeBackground(active)) return;
      if (connection.connectionState === "disconnected" || connection.iceConnectionState === "disconnected") {
        finish(active.connected ? "ended" : "unavailable", "hangup");
      }
    }, active.connected ? 4500 : 15000);
  }

  function watchTrack(active: Session, track: MediaStreamTrack) {
    track.addEventListener("ended", () => {
      if (session.current === active && active.local?.getTracks().includes(track)) finish("mediaUnavailable", "hangup");
    }, { once: true });
  }

  async function switchInput(kind: "audio" | "video", deviceId: string) {
    const active = session.current;
    const stream = active?.local;
    const connection = active?.connection;
    const previous = stream?.getTracks().find(track => track.kind === kind);
    const sender = connection?.getSenders().find(item => item.track === previous);
    if (!active?.connected || active.switching || !deviceId || !stream || !previous || !sender ||
        currentPort.current.nativeMode || connection?.connectionState !== "connected") {
      throw new MediaUnavailable();
    }
    active.switching = true;
    let capture: MediaStream | undefined;
    try {
      const exact = { exact: deviceId };
      capture = await navigator.mediaDevices.getUserMedia({
        audio: kind === "audio" ? { ...microphone, deviceId: exact } : false,
        video: kind === "video" ? { ...camera, deviceId: exact } : false,
      });
      check(active);
      const next = capture.getTracks().find(track => track.kind === kind);
      if (!next || next.readyState !== "live" || connection.connectionState !== "connected") throw new MediaUnavailable();
      // A mute or camera toggle can land while the sender is replacing the track.
      next.enabled = false;
      active.replacement = next;
      await sender.replaceTrack(next);
      check(active);
      if (next.readyState !== "live") {
        try {
          await sender.replaceTrack(previous);
        } catch {
          if (session.current === active) finish("mediaUnavailable", "hangup");
        }
        throw new MediaUnavailable();
      }
      next.enabled = previous.enabled;
      stream.removeTrack(previous);
      stream.addTrack(next);
      watchTrack(active, next);
      previous.stop();
      show(active, active.interruption ? "interrupted" : "connected");
    } finally {
      capture?.getTracks().forEach(track => {
        if (!stream.getTracks().includes(track)) track.stop();
      });
      active.switching = false;
      active.replacement = undefined;
    }
  }

  async function prepare(active: Session, conversationId: string) {
    const { iceServers } = await currentPort.current.request<{ iceServers: RTCIceServer[] }>(
      "/calls/ice?conversationId=" + encodeURIComponent(conversationId), "GET");
    check(active);
    let stream: MediaStream;
    try {
      const capture = currentPort.current.simulatorCapture;
      if (capture) {
        active.capture = new AbortController();
        stream = await captureSimulatorMedia(capture, active.mode === "video", active.capture.signal, () => {
          if (session.current === active) finish("mediaUnavailable", "hangup");
        }, () => !!nativeBackground(active));
      } else {
        stream = await navigator.mediaDevices.getUserMedia({
          audio: microphone,
          video: active.mode === "audio" ? false : { facingMode: "user", ...camera },
        });
      }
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
      watchTrack(active, track);
    }
    connection.ontrack = (event) => {
      const other = active.remote?.getTracks().filter(track => track.kind !== event.track.kind) ?? [];
      active.remote = new MediaStream([...other, event.track]);
      show(active, connection.connectionState === "connected" ? "connected" : "connecting");
    };
    connection.onconnectionstatechange = connection.oniceconnectionstatechange = () => watchInterruption(active);
    return connection;
  }

  async function start(conversationId: string, peer?: string, mode: CallMode = "video") {
    if (session.current || !currentPort.current.enabled || !currentPort.current.active) return;
    if (!videoCallSupported(!!currentPort.current.simulatorCapture) || (mode === "audio" && !currentPort.current.audioEnabled)) {
      setView({ status: "unavailable", mode });
      return;
    }
    const request = currentPort.current.request;
    const originalIdentity = currentPort.current.identity;
    const active: Session = { id: crypto.randomUUID(), mode, pending: true, peer, identity: originalIdentity };
    session.current = active;
    show(active, "preparing");
    try {
      const connection = await prepare(active, conversationId);
      const offer = await gather(connection, await connection.createOffer());
      check(active);
      const body = { id: active.id, conversationId, offer, ...(mode === "audio" && { mode }) };
      active.inviteSent = true;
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
      if ((active.call.mode ?? "video") !== mode) throw new Error("Unexpected call mode");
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
      active.call = accepted;
      if ((accepted.mode ?? "video") !== active.mode || !accepted.offer) throw new Error("Invalid WebRTC offer");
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
    if (!port.enabled || !port.identity || !port.active || !videoCallSupported(!!port.simulatorCapture)) return;
    let stopped = false;
    let initiated = false;
    let polling = false;
    let timer: ReturnType<typeof setTimeout>;
    const tick = async () => {
      if (stopped || polling) return;
      const before = session.current;
      if (before && nativeBackground(before)) return;
      polling = true;
      // The caller may cancel while macOS still shows a device permission dialog.
      const canPoll = () => !before?.pending || (!!port.simulatorCapture && !before.local && before.call?.direction === "incoming");
      try {
        const request = currentPort.current.request;
        if (!before) {
          if (port.nativeIntent && initiated) return;
          initiated = true;
          if (port.nativeIntent === "outgoing") {
            await start(port.selected, undefined, port.nativeMode);
            return;
          }
          const path = port.audioEnabled ? "/calls/active?audio=1" : "/calls/active";
          const { call } = await request<{ call: Call | null }>(path, "GET");
          if (stopped || session.current) return;
          const mode = call?.mode ?? "video";
          if (call?.direction !== "incoming" || call.state !== "ringing" ||
              (mode !== "video" && !(mode === "audio" && port.audioEnabled)) ||
              (port.nativeMode && (mode !== port.nativeMode || call.conversationId !== port.selected))) {
            if (port.nativeIntent) finish("ended");
            return;
          }
          const incoming: Session = { id: call.id, mode, call, peer: call.callerId, pending: false,
            identity: port.identity, lastSignalAt: Date.now() };
          session.current = incoming;
          // Only the native host can attest an explicit system answer for this invitation.
          if (port.nativeIntent === "incoming" && port.systemAnswerID === incoming.id) {
            await accept();
          } else {
            show(incoming, "incoming");
          }
        } else if (canPoll()) {
          const call = await request<Call>("/calls/" + before.id, "GET");
          if (stopped || session.current !== before || call.id !== before.id) return;
          // A terminal reply must win even if the page was hidden during GET.
          if (call.state === "rejected" || call.state === "ended" || call.state === "expired") {
            finish("ended");
            return;
          }
          if (!canPoll() || nativeBackground(before)) return;
          if (before.pending && call.state !== "ringing") {
            finish("ended");
            return;
          }
          if ((call.mode ?? "video") !== before.mode) {
            finish("unavailable", "hangup");
            return;
          }
          before.call = call;
          before.lastSignalAt = Date.now();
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
        if (!stopped && port.nativeIntent && !before && !session.current) finish("unavailable");
        if (stopped || !before || session.current !== before) return;
        const status = responseStatus(error);
        if (status === 401 || status === 403 || status === 404 || status === 409) {
          finish("ended");
        } else if (canPoll() && !nativeBackground(before) && before.lastSignalAt && Date.now() - before.lastSignalAt > 20000) {
          finish(before.connected ? "ended" : "unavailable", "hangup");
        }
      } finally {
        polling = false;
        if (!stopped && (!port.nativeIntent || session.current)) timer = setTimeout(tick, session.current ? 1000 : 2200);
      }
    };
    // The iOS bridge owns the connected voice heartbeat while WKWebView timers are suspended.
    const visibility = () => {
      const active = session.current;
      if (!active?.connected || active.mode !== "audio") return;
      clearTimeout(timer);
      watchInterruption(active);
      if (nativeBackground(active)) return;
      active.lastSignalAt = Date.now();
      active.lastHeartbeat = undefined;
      void tick();
    };
    if (port.backgroundAudio) document.addEventListener("visibilitychange", visibility);
    // Defer the native call until mount settles. A native page owns exactly one invitation.
    if (port.nativeIntent) timer = setTimeout(tick, 0);
    else void tick();
    return () => {
      stopped = true;
      clearTimeout(timer);
      document.removeEventListener("visibilitychange", visibility);
      if (session.current) finish("idle", "hangup");
    };
  }, [port.identity, port.enabled, port.active, port.audioEnabled, port.nativeMode, port.nativeIntent, port.backgroundAudio]);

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

  return { view, start, accept, switchInput, reject: () => finish("idle", "reject"),
    hangup: () => finish("idle", "hangup"), dismiss: () => finish("idle"), toggle };
}

export type VideoCallController = ReturnType<typeof useVideoCall>;

export function VideoCallDialog({ call, locale, peerName }: { call: VideoCallController; locale: string; peerName?: string }) {
  const dialog = useRef<HTMLDialogElement>(null);
  const local = useRef<HTMLVideoElement>(null);
  const remote = useRef<HTMLVideoElement>(null);
  const audio = useRef<HTMLAudioElement>(null);
  const { view } = call;
  const text = (key: Key) => videoCallLabel(locale, key, view.mode);
  const visible = view.status !== "idle";
  const localVideo = view.local?.getVideoTracks()[0];
  useEffect(() => {
    const element = dialog.current;
    if (visible && element && !element.open) element.showModal();
    return () => { if (element?.open) element.close(); };
  }, [visible]);
  useCallTrack(local, localVideo);
  useCallTrack(remote, view.remote?.getVideoTracks()[0]);
  useCallTrack(audio, view.remote?.getAudioTracks()[0]);
  if (view.status === "idle") return null;
  const done = view.status === "ended" || view.status === "unavailable" || view.status === "mediaUnavailable";
  return (
    <dialog ref={dialog} className="video-call" aria-label={text("title")} onCancel={(event) => {
      event.preventDefault();
      const devices = dialog.current?.querySelector<HTMLDetailsElement>(".video-call-devices details[open]");
      if (devices) {
        devices.open = false;
        devices.querySelector("summary")?.focus();
        return;
      }
      if (view.status === "incoming") call.reject();
      else if (done) call.dismiss();
      else call.hangup();
    }}>
      <header>
        <h2>{peerName || text("title")}</h2>
        <p role="status">{text(view.status)}</p>
      </header>
      {view.local && <audio ref={audio} autoPlay />}
      {view.local && view.mode !== "audio" && <div className="video-call-media">
        <video ref={remote} autoPlay muted playsInline className="video-call-remote" />
        <video ref={local} autoPlay muted playsInline className="video-call-local"
          data-facing={view.browserConnection && localVideo?.getSettings().facingMode} />
      </div>}
      {view.local && view.browserConnection &&
        <VideoCallDevices locale={locale} stream={view.local} connection={view.browserConnection}
          audio={audio} switchInput={call.switchInput} connected={view.status === "connected"} />}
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
              {view.mode === "video" && <button type="button" aria-label={text(view.cameraOff ? "cameraOn" : "cameraOff")} onClick={() => call.toggle("video")}>
                {view.cameraOff ? <VideoOff size={20} /> : <Video size={20} />}
              </button>}
            </>}
            <button type="button" className="video-call-danger" onClick={call.hangup}><PhoneOff size={20} />{text("hangup")}</button>
          </>}
      </div>
    </dialog>
  );
}
