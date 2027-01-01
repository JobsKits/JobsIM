import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { Mic, MicOff, Phone, Video, VideoOff, X } from "lucide-react";
import type { CaptureRequest } from "./SimulatorCapture";
import { CallVideoGestures } from "./CallVideoGestures";
import { VideoCallDialog, useCallTrack, useVideoCall, useVideoCallForeground, videoCallLabel, videoCallSupported, type RTCRequest, type VideoCallController } from "./VideoCall";

declare global {
  interface Window {
    jobsIMSimulatorCaptureSupported?: boolean;
    jobsIMSetSystemMute?: (muted: boolean) => boolean;
    JobsIMCallBridge?: {
      systemAnswerID?: string;
      audio?: boolean;
      backgroundAudio?: boolean;
      callState?(status: string): void | Promise<unknown>;
      fullscreen?: boolean;
      simulatorCapture?: boolean;
      capture?: CaptureRequest;
      peerName?: string;
      peerAvatar?: string;
      request(path: string, method: "GET" | "POST", body?: unknown): Promise<unknown>;
      close?(): void;
    };
  }
}

const bridgeRequest: RTCRequest = async <T,>(path: string, method: "GET" | "POST", body?: unknown) => {
  if (!window.JobsIMCallBridge) throw new Error("JobsIM video call bridge unavailable");
  return await window.JobsIMCallBridge.request(path, method, body) as T;
};

const captureRequest: CaptureRequest = async command => {
  const bridge = window.JobsIMCallBridge;
  if (!bridge?.capture || (command !== "stop" &&
      (bridge.simulatorCapture !== true || window.jobsIMSimulatorCaptureSupported !== true))) {
    throw new Error("Mac capture bridge unavailable");
  }
  return bridge.capture(command);
};

export default function NativeVideoCall() {
  const params = new URLSearchParams(location.search);
  const conversationId = params.get("conversationId") ?? "";
  const locale = params.get("locale") || navigator.language;
  const incoming = params.get("incoming") === "1";
  const mode = params.get("mode") ?? "video";
  const audioEnabled = window.JobsIMCallBridge?.audio === true;
  const fullscreen = window.JobsIMCallBridge?.fullscreen === true;
  const [simulator] = useState(() => window.JobsIMCallBridge?.simulatorCapture === true);
  const nativeMode = mode === "audio" ? "audio" : "video";
  const label = videoCallLabel(locale, "title", nativeMode);
  const foreground = useVideoCallForeground();
  const enabled = !!window.JobsIMCallBridge && videoCallSupported(simulator) && !!conversationId &&
    (mode === "video" || (mode === "audio" && audioEnabled));
  const call = useVideoCall({
    identity: "native",
    selected: conversationId,
    // iOS owns background policy. A system permission prompt can temporarily obscure the page.
    active: fullscreen || foreground,
    backgroundAudio: fullscreen && nativeMode === "audio" && window.JobsIMCallBridge?.backgroundAudio === true,
    enabled,
    audioEnabled,
    nativeMode,
    systemAnswerID: fullscreen && incoming ? window.JobsIMCallBridge?.systemAnswerID : undefined,
    nativeIntent: fullscreen ? (incoming ? "incoming" : "outgoing") : undefined,
    simulatorCapture: simulator ? captureRequest : undefined,
    request: bridgeRequest,
  });
  if (fullscreen) return <CallScreen call={call} locale={locale} mode={nativeMode} enabled={enabled} />;
  return (
    <main className="native-video-call">
      <h1>{label}</h1>
      {enabled && conversationId && !incoming && <button type="button" className="video-call-primary"
        onClick={() => void call.start(conversationId, undefined, nativeMode)}>
        {nativeMode === "audio" ? <Phone size={20} /> : <Video size={20} />}{label}
      </button>}
      {!enabled && <p role="status">{videoCallLabel(locale, "unavailable", nativeMode)}</p>}
      <button type="button" onClick={() => { call.hangup(); window.JobsIMCallBridge?.close?.(); }}>
        {videoCallLabel(locale, "dismiss")}
      </button>
      <VideoCallDialog call={call} locale={locale} />
    </main>
  );
}

function callAvatar(value: unknown) {
  return typeof value === "string" && /^data:image\/(?:jpeg|png|webp);base64,/i.test(value) ? value : undefined;
}

const macPermissionHelp: Record<string, [string, string]> = {
  "zh-CN": ["请检查 Mac 的麦克风权限", "请检查 Mac 的摄像头和麦克风权限"],
  "zh-TW": ["請檢查 Mac 的麥克風權限", "請檢查 Mac 的相機和麥克風權限"],
  en: ["Check microphone access on your Mac", "Check camera and microphone access on your Mac"],
  ja: ["Mac のマイクの許可を確認してください", "Mac のカメラとマイクの許可を確認してください"],
  fr: ["Vérifiez l’accès au micro sur le Mac", "Vérifiez l’accès à la caméra et au micro sur le Mac"],
  es: ["Comprueba el permiso del micrófono en el Mac", "Comprueba los permisos de la cámara y del micrófono en el Mac"],
  de: ["Mikrofonzugriff am Mac prüfen", "Kamera- und Mikrofonzugriff am Mac prüfen"],
  ko: ["Mac의 마이크 권한을 확인하세요", "Mac의 카메라 및 마이크 권한을 확인하세요"],
  ru: ["Проверьте доступ к микрофону на Mac", "Проверьте доступ к камере и микрофону на Mac"],
  bo: ["Mac གི་སྒྲ་ལེན་ཆས་ཀྱི་དབང་ཆ་ཞིབ་བཤེར་གནང་།", "Mac གི་པར་ཆས་དང་སྒྲ་ལེན་ཆས་ཀྱི་དབང་ཆ་ཞིབ་བཤེར་གནང་།"],
};

function CallDuration() {
  const [started] = useState(() => performance.now());
  const [seconds, setSeconds] = useState(0);
  useEffect(() => {
    const timer = setInterval(() => setSeconds(Math.floor((performance.now() - started) / 1000)), 1000);
    return () => clearInterval(timer);
  }, [started]);
  const units = [Math.floor(seconds / 60) % 60, seconds % 60];
  if (seconds >= 3600) units.unshift(Math.floor(seconds / 3600));
  return <time className="call-duration" dateTime={`PT${seconds}S`}>{units.map(n => String(n).padStart(2, "0")).join(":")}</time>;
}

function CallScreen({ call, locale, mode, enabled }: {
  call: VideoCallController;
  locale: string;
  mode: "audio" | "video";
  enabled: boolean;
}) {
  const { view } = call;
  const text = (key: Parameters<typeof videoCallLabel>[1]) => videoCallLabel(locale, key, mode);
  const bridge = window.JobsIMCallBridge;
  const name = bridge?.peerName?.trim() || text("title");
  const [avatar, setAvatar] = useState(() => callAvatar(bridge?.peerAvatar));
  const [closing, setClosing] = useState(false);
  const [playing, setPlaying] = useState(false);
  const remoteVideo = useRef<HTMLVideoElement>(null);
  const remoteAudio = useRef<HTMLAudioElement>(null);
  const localVideo = useRef<HTMLVideoElement>(null);
  const video = mode === "video";
  const status = closing ? "ended" : !enabled ? "unavailable" : view.status === "idle" ? "preparing" : view.status;
  const failed = status === "unavailable" || status === "mediaUnavailable";
  const connected = status === "connected" || status === "interrupted";
  const liveVideo = video && playing && !!view.remote;
  const [localMain, setLocalMain] = useState(false);
  const canSwap = liveVideo && !view.cameraOff;
  useEffect(() => {
    if (!canSwap) setLocalMain(false);
  }, [canSwap]);
  const language = locale.replace(/^zh-Hans(?:-.*)?$/, "zh-CN").replace(/^zh-Hant(?:-.*)?$/, "zh-TW");
  const statusText = status === "mediaUnavailable" && bridge?.simulatorCapture === true
    ? (macPermissionHelp[language] ?? macPermissionHelp[language.split("-")[0]] ?? macPermissionHelp.en)[video ? 1 : 0]
    : text(status);
  useLayoutEffect(() => {
    window.jobsIMSimulatorCaptureSupported = true;
    return () => { delete window.jobsIMSimulatorCaptureSupported; };
  }, []);
  useEffect(() => {
    const update = (event: Event) => setAvatar(callAvatar((event as CustomEvent).detail));
    window.addEventListener("jobsIMPeerAvatar", update);
    return () => window.removeEventListener("jobsIMPeerAvatar", update);
  }, []);
  useLayoutEffect(() => {
    if (!bridge?.systemAnswerID) return;
    window.jobsIMSetSystemMute = muted => {
      const tracks = view.local?.getAudioTracks().filter(track => track.readyState === "live");
      if (!tracks?.length) return false;
      if (tracks.some(track => track.enabled === muted)) call.toggle("audio");
      return tracks.every(track => track.enabled !== muted);
    };
    return () => { delete window.jobsIMSetSystemMute; };
  }, [bridge, call, view.local]);
  useCallTrack(localVideo, view.local?.getVideoTracks()[0]);
  useCallTrack(remoteVideo, view.remote?.getVideoTracks()[0]);
  useCallTrack(remoteAudio, view.remote?.getAudioTracks()[0], !video && bridge?.backgroundAudio === true);
  useEffect(() => {
    void Promise.resolve(bridge?.callState?.(status)).catch(() => {});
  }, [bridge, status]);
  useEffect(() => {
    if (status !== "ended") return;
    const timer = setTimeout(() => bridge?.close?.(), closing ? 180 : 650);
    return () => clearTimeout(timer);
  }, [status, closing, bridge]);
  function leave() {
    if (closing) return;
    setClosing(true);
    if (status === "incoming") void call.reject();
    else if (!failed) void call.hangup();
  }
  const action = (id: string, label: string, icon: React.ReactNode, onClick: () => void, pressed?: boolean) => (
    <button type="button" key={id} data-action={id} aria-label={label} aria-pressed={pressed}
      onClick={onClick} disabled={closing || ((id === "mute" || id === "camera") && !view.local)}>
      <span className="call-control">{icon}</span>
      <span className="call-label">{label}</span>
    </button>
  );
  return (
    <main className="call-screen" data-mode={mode} data-status={status} data-live={liveVideo}
      data-main={canSwap && localMain ? "local" : "remote"} aria-label={text("title")}>
      {avatar && !liveVideo && <img className="call-backdrop" src={avatar} alt="" />}
      <audio ref={remoteAudio} autoPlay />
      {video && <video className="call-remote" ref={remoteVideo} autoPlay muted playsInline
        onPlaying={() => setPlaying(true)} />}
      <div className="call-kind">{video ? <Video /> : <Phone />}{text("title")}</div>
      <section className="call-identity">
        <div className="call-avatar" aria-hidden="true">
          {avatar ? <img src={avatar} alt="" onError={() => setAvatar(undefined)} /> : Array.from(name)[0].toLocaleUpperCase()}
        </div>
        <div className="call-peer-name" dir="auto">{name}</div>
        <div className="call-status" role="status">{statusText}</div>
        {connected && <CallDuration />}
      </section>
      {video && view.local && <div className="call-preview">
        <video ref={localVideo} autoPlay muted playsInline hidden={view.cameraOff} />
        {view.cameraOff && <VideoOff aria-label={text("cameraOn")} />}
      </div>}
      {video && view.local && <CallVideoGestures locale={language} live={canSwap}
        swap={() => setLocalMain(value => !value)} />}
      <div className="call-controls">
        {failed ? action("dismiss", text("dismiss"), <X />, leave) :
          status === "incoming" ? <>
            {action("reject", text("reject"), <Phone />, leave)}
            {action("accept", text("accept"), video ? <Video /> : <Phone />, () => void call.accept())}
          </> : status !== "ended" && <>
            {action("mute", text(view.muted ? "unmute" : "mute"), view.muted ? <MicOff /> : <Mic />, () => call.toggle("audio"), view.muted)}
            {action("hangup", text("hangup"), <Phone />, leave)}
            {video && action("camera", text(view.cameraOff ? "cameraOn" : "cameraOff"), view.cameraOff ? <VideoOff /> : <Video />,
              () => call.toggle("video"), view.cameraOff)}
          </>}
      </div>
    </main>
  );
}
