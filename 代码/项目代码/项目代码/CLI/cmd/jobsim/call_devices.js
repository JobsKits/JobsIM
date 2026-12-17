// JobsIM CLI · Created by Jobs on 2026年12月17日，星期四.
(async () => {
  const panel = document.querySelector("#devices");
  const status = panel.querySelector("[role=status]");
  const check = panel.querySelector("#check");
  const cancel = panel.querySelector("#cancel");
  let key = location.hash.slice(1);
  history.replaceState(null, "", location.pathname);
  let english = navigator.language.startsWith("en");
  const t = (zh, en) => english ? en : zh;
  let closed = false;
  let pulse;
  const send = async (path, body = {}) => {
    const response = await fetch(path, {
      method: "POST", credentials: "omit", keepalive: path === "/close",
      headers: { "Content-Type": "application/json", "X-JobsIM-Call": key },
      body: JSON.stringify(body),
    });
    if (!response.ok) throw Object.assign(new Error(), { status: response.status });
    return response.json();
  };
  function finish(reason, failed = false, notify = true) {
    if (closed) return;
    closed = true;
    clearInterval(pulse);
    check.hidden = cancel.hidden = true;
    document.querySelector("#root").replaceChildren();
    document.body.prepend(panel);
    status.textContent = reason;
    if (notify) void send(failed ? "/failed" : "/close").catch(() => {});
    // Unload the peer connection even when the terminal has already disconnected.
    if (pulse) location.replace("about:blank");
  }
  const done = () => finish(t("通话页已关闭，可以返回终端。", "Call page closed. Return to the terminal."));
  const ended = () => finish(t("通话已结束。", "Call ended."), false, false);
  let config;
  try {
    config = await send("/begin");
    key = config.key;
  } catch {
    status.textContent = t("本次入口已失效，请从终端重新打开。", "This link expired. Open a new call from the terminal.");
    return;
  }
  english = config.locale === "en";
  document.documentElement.lang = config.locale;
  const video = config.mode === "video";
  panel.querySelector("h1").textContent = video ? t("视频通话", "Video call") : t("语音通话", "Voice call");
  status.textContent = video
    ? t("先检测麦克风、音频输出和摄像头。检测通过后，在通话页确认。", "Test the microphone, audio output and camera, then confirm on the call page.")
    : t("先检测麦克风和音频输出。检测通过后，在通话页确认。", "Test the microphone and audio output, then confirm on the call page.");
  check.textContent = t("检测设备", "Check devices");
  cancel.textContent = t("取消", "Cancel");
  check.hidden = cancel.hidden = false;
  cancel.onclick = done;
  window.addEventListener("pagehide", done, { once: true });
  const deadline = setTimeout(() => finish(t("检测超时，请重新发起。", "Device check timed out."), true), 70000);
  check.onclick = async () => {
    check.disabled = true;
    let stream, context;
    try {
      if (!window.isSecureContext || !window.RTCPeerConnection || !navigator.mediaDevices?.enumerateDevices ||
          !navigator.mediaDevices.getUserMedia || !crypto.randomUUID || /HeadlessChrome/i.test(navigator.userAgent)) {
        throw new Error();
      }
      context = new AudioContext();
      await context.resume();
      stream = await navigator.mediaDevices.getUserMedia({ audio: true, video });
      const devices = await navigator.mediaDevices.enumerateDevices();
      const live = track => track.readyState === "live" && track.enabled;
      const microphone = stream.getAudioTracks().some(live);
      const camera = stream.getVideoTracks().some(live);
      const speaker = context.state === "running" && context.destination.maxChannelCount > 0 &&
        devices.some(d => d.kind === "audiooutput");
      if (!microphone || !speaker || camera !== video || closed) throw new Error();
    } catch {
      finish(t("检测失败。请检查浏览器支持、设备连接和权限，返回终端后重试。",
        "Check browser support, device connections and permissions. Retry from the terminal."), true);
      return;
    } finally {
      stream?.getTracks().forEach(track => track.stop());
      await context?.close().catch(() => {});
    }
    if (closed) return;
    try {
      const page = await send("/ready", { microphone: true, camera: video, speaker: true });
      if (closed) return;
      const params = new URLSearchParams({ conversationId: page.conversationId, mode: config.mode, locale: config.locale });
      if (config.incoming) params.set("incoming", "1");
      history.replaceState(null, "", location.pathname + "?" + params);
      window.JobsIMCallBridge = {
        audio: true,
        request: async (path, method, body) => {
          const result = await send("/signal", { path, method, body });
          if (["rejected", "ended", "expired"].includes(result.state) ||
              (config.incoming && path === "/calls/active?audio=1" && !result.call)) ended();
          return result;
        },
        close: done,
      };
      const css = document.createElement("link");
      css.rel = "stylesheet";
      css.href = page.style;
      document.head.append(css);
      await import(page.script);
      if (closed) return;
      panel.remove();
      clearTimeout(deadline);
      pulse = setInterval(() => send("/pulse").catch(ended), 3000);
    } catch {
      finish(t("未能加载通话页，请检查服务器版本和连接。", "Unable to load the call page. Check the server version and connection."), true);
    }
  };
})();
