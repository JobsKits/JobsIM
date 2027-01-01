// Created by Jobs on 2026年12月12日，星期六.
const MiB = 1024 * 1024;

// The avatar endpoint accepts a bounded MP4 and its JPEG poster in a JIMV1 envelope.
export async function prepareAvatarFile(file: File, signal: AbortSignal): Promise<File> {
  signal.throwIfAborted();
  if (file.type !== "video/mp4" && !/\.mp4$/i.test(file.name)) {
    if (file.size > 2 * MiB) throw new RangeError("avatarLimit");
    return file;
  }
  if (file.size >= 64 * MiB) throw new RangeError("avatarVideoFormat");
  const video = document.createElement("video");
  video.muted = true;
  video.playsInline = true;
  const url = URL.createObjectURL(file);
  const reading = AbortSignal.any([signal, AbortSignal.timeout(20000)]);
  try {
    await new Promise<void>((resolve, reject) => {
      const abort = () => reject(reading.reason);
      reading.addEventListener("abort", abort, { once: true });
      const done = (action: () => void) => {
        reading.removeEventListener("abort", abort);
        action();
      };
      video.onloadeddata = () => done(resolve);
      video.onerror = () => done(() => reject(new RangeError("avatarVideoFormat")));
      video.preload = "auto";
      video.src = url;
    });
    if (!Number.isFinite(video.duration) || video.duration <= 0 || video.duration > 60 ||
        !video.videoWidth || !video.videoHeight || Math.max(video.videoWidth, video.videoHeight) > 720) {
      throw new RangeError("avatarVideoFormat");
    }
    const canvas = document.createElement("canvas");
    const side = Math.min(video.videoWidth, video.videoHeight);
    canvas.width = canvas.height = Math.min(side, 512);
    const drawing = canvas.getContext("2d");
    if (!drawing) throw new RangeError("avatarVideoFormat");
    drawing.drawImage(video, (video.videoWidth - side) / 2, (video.videoHeight - side) / 2,
      side, side, 0, 0, canvas.width, canvas.height);
    const poster = await new Promise<Blob>((resolve, reject) =>
      canvas.toBlob(blob => blob ? resolve(blob) : reject(new RangeError("avatarVideoFormat")), "image/jpeg", 0.8));
    signal.throwIfAborted();
    if (poster.size > 256 * 1024 || file.size + poster.size + 9 > 64 * MiB) throw new RangeError("avatarVideoFormat");
    const length = new DataView(new ArrayBuffer(4));
    length.setUint32(0, poster.size);
    return new File(["JIMV1", length.buffer, poster, file], file.name, { type: "application/octet-stream" });
  } finally {
    video.onloadeddata = video.onerror = null;
    video.removeAttribute("src");
    video.load();
    URL.revokeObjectURL(url);
  }
}
