// Created by Jobs on 2026年12月17日，星期四.
export type CaptureRequest = (command: "start" | "read" | "stop") => Promise<{
  ok?: boolean;
  audio?: string;
  video?: string;
}>;

const sampleRate = 24000;
const staleAfter = 5000;

// The simulator's default capture devices produce test patterns. Only the host
// bridge can supply tracks here, and no invitation leaves before the first samples.
export function captureSimulatorMedia(
  request: CaptureRequest, video: boolean, signal: AbortSignal, lost: () => void, inBackground: () => boolean,
) {
  return new Promise<MediaStream>((resolve, reject) => {
    if (signal.aborted) return reject(new DOMException("Capture cancelled", "AbortError"));
    const stream = new MediaStream();
    const canvas = video ? document.createElement("canvas") : undefined;
    const surface = canvas?.getContext("2d", { alpha: false });
    let audio: AudioContext | undefined;
    let ready = false, stopped = false;
    let lastAudio = 0, lastVideo = 0;
    let pendingFrame: string | undefined;
    let decoding = false;
    let deadline = performance.now() + 45000;
    const watch = setInterval(() => {
      if (ready && inBackground()) return;
      const now = performance.now();
      if (now > deadline || (ready && (now - lastAudio > staleAfter || video && now - lastVideo > staleAfter))) fail();
    }, 500);

    // WKWebView may suspend its audio graph and timers together. Give fresh
    // input one watchdog period after returning to a connected voice call.
    function resumeAudio() {
      if (!ready || video || !audio || document.visibilityState !== "visible") return;
      lastAudio = performance.now();
      if (audio.state !== "running") void audio.resume().catch(fail);
    }

    function stop() {
      if (stopped) return;
      stopped = true;
      clearInterval(watch);
      signal.removeEventListener("abort", stop);
      document.removeEventListener("visibilitychange", resumeAudio);
      window.removeEventListener("pagehide", fail);
      stream.getTracks().forEach(track => track.stop());
      pendingFrame = undefined;
      void audio?.close().catch(() => {});
      void request("stop").catch(() => {});
      if (!ready) reject(new Error("Mac capture unavailable"));
    }
    function fail() {
      if (stopped) return;
      stop();
      if (ready) lost();
    }
    function checkReady() {
      if (!ready && lastAudio && (!video || lastVideo)) {
        ready = true;
        deadline = Infinity;
        resolve(stream);
      }
    }
    async function drawFrames() {
      if (decoding || !surface || !canvas) return;
      decoding = true;
      // Keep at most one pending JPEG while the decoder is busy. Audio never waits for it.
      while (pendingFrame && !stopped) {
        const frame = new Image();
        frame.src = "data:image/jpeg;base64," + pendingFrame;
        pendingFrame = undefined;
        await frame.decode();
        if (stopped) return;
        if (!lastVideo) {
          canvas.width = frame.naturalWidth;
          canvas.height = frame.naturalHeight;
          const [track] = canvas.captureStream(30).getVideoTracks();
          stream.addTrack(track);
        }
        surface.drawImage(frame, 0, 0, canvas.width, canvas.height);
        lastVideo = performance.now();
        checkReady();
      }
      decoding = false;
    }
    async function pump() {
      if ((await request("start")).ok !== true || stopped) return fail();
      deadline = performance.now() + staleAfter;
      if (video && (!surface || !canvas?.captureStream)) return fail();
      const context = audio = new AudioContext({ latencyHint: "interactive" });
      const destination = context.createMediaStreamDestination();
      const [mic] = destination.stream.getAudioTracks();
      stream.addTrack(mic);
      await context.resume();
      let next = 0;
      while (!stopped) {
        const packet = await request("read");
        if (stopped) return;
        if (packet.ok === false || context.state === "closed" || !stream.active ||
            stream.getTracks().some(track => track.readyState !== "live")) return fail();
        if (context.state !== "running") {
          if (!ready || video) return fail();
          await context.resume();
          continue;
        }
        if (packet.audio) {
          const bytes = atob(packet.audio);
          if (!bytes.length || bytes.length % 2) return fail();
          // Bound queued audio and retain the newest 120 ms of a late PCM batch.
          const now = context.currentTime;
          if (mic.enabled && next - now < .12) {
            const count = Math.min(bytes.length / 2, sampleRate * .12);
            const buffer = context.createBuffer(1, count, sampleRate);
            const samples = buffer.getChannelData(0);
            for (let i = 0, j = bytes.length - count * 2; i < count; i++, j += 2) {
              const pcm = bytes.charCodeAt(j) | (bytes.charCodeAt(j + 1) << 8);
              samples[i] = (pcm >= 32768 ? pcm - 65536 : pcm) / 32768;
            }
            const source = context.createBufferSource();
            source.buffer = buffer;
            source.connect(destination);
            // Absorb one or two late packets without inserting gaps between consecutive buffers.
            if (next < now + .003) next = now + .05;
            source.start(next);
            next += buffer.duration;
          }
          lastAudio = performance.now();
          checkReady();
        }
        if (video && packet.video) {
          pendingFrame = packet.video;
          void drawFrames().catch(fail);
        }
        if (!packet.audio && !packet.video) await new Promise(resolve => setTimeout(resolve, 10));
      }
    }
    signal.addEventListener("abort", stop, { once: true });
    document.addEventListener("visibilitychange", resumeAudio);
    window.addEventListener("pagehide", fail, { once: true });
    void pump().catch(fail);
  });
}
