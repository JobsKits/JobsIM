import { Video } from "lucide-react";
import { VideoCallDialog, useVideoCall, useVideoCallForeground, videoCallLabel, videoCallSupported, type RTCRequest } from "./VideoCall";

declare global {
  interface Window {
    JobsIMCallBridge?: {
      request(path: string, method: "GET" | "POST", body?: unknown): Promise<unknown>;
      close?(): void;
    };
  }
}

const bridgeRequest: RTCRequest = async <T,>(path: string, method: "GET" | "POST", body?: unknown) => {
  if (!window.JobsIMCallBridge) throw new Error("JobsIM video call bridge unavailable");
  return await window.JobsIMCallBridge.request(path, method, body) as T;
};

export default function NativeVideoCall() {
  const params = new URLSearchParams(location.search);
  const conversationId = params.get("conversationId") ?? "";
  const locale = params.get("locale") || navigator.language;
  const incoming = params.get("incoming") === "1";
  const label = videoCallLabel(locale);
  const foreground = useVideoCallForeground();
  const enabled = !!window.JobsIMCallBridge && videoCallSupported();
  const call = useVideoCall({
    identity: "native",
    selected: conversationId,
    active: foreground,
    enabled,
    request: bridgeRequest,
  });
  return (
    <main className="native-video-call">
      <h1>{label}</h1>
      {enabled && conversationId && !incoming && <button type="button" className="video-call-primary"
        onClick={() => void call.start(conversationId)}><Video size={20} />{label}</button>}
      {!enabled && <p role="status">{videoCallLabel(locale, "unavailable")}</p>}
      <button type="button" onClick={() => { call.hangup(); window.JobsIMCallBridge?.close?.(); }}>
        {videoCallLabel(locale, "dismiss")}
      </button>
      <VideoCallDialog call={call} locale={locale} />
    </main>
  );
}
