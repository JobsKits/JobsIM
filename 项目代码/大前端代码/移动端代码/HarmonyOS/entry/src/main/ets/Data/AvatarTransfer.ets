// Created by Jobs on 2026年12月12日，星期六.
import fs from '@ohos.file.fs';
import image from '@ohos.multimedia.image';
import media from '@ohos.multimedia.media';
import { silentAvatarMP4 } from './AvatarMP4';
import { AvatarPending } from './Models';

export class AvatarTransfer {
  scope: string;
  private current: () => boolean;
  cancelled: boolean = false;
  discarded: boolean = false;
  submitted: boolean = false;
  discardWork?: Promise<void>;
  pending?: AvatarPending;
  stagedPath: string = '';
  abort?: () => void;

  constructor(scope: string, current: () => boolean) { this.scope = scope; this.current = current; }

  stop(discard: boolean): void {
    this.cancelled = true;
    this.discarded = this.discarded || discard;
    this.abort?.();
  }

  check(): void {
    if (this.cancelled || !this.current()) { throw new Error('AVATAR_STOPPED'); }
  }
}

async function metadata(uri: string, size: number): Promise<media.AVMetadata> {
  const source = fs.openSync(uri, fs.OpenMode.READ_ONLY);
  try {
    const reader = await media.createAVMetadataExtractor();
    try {
      reader.fdSrc = { fd: source.fd, offset: 0, length: size };
      return await reader.fetchMetadata();
    } finally { await reader.release(); }
  } finally { fs.closeSync(source); }
}

async function videoFrame(uri: string, size: number, width: number, height: number, maximumEdge: number): Promise<ArrayBuffer> {
  const video = fs.openSync(uri, fs.OpenMode.READ_ONLY);
  try {
    const reader = await media.createAVImageGenerator();
    try {
      reader.fdSrc = { fd: video.fd, offset: 0, length: size };
      const scale = Math.min(1, maximumEdge / Math.max(width, height));
      const frame = await reader.fetchFrameByTime(0, media.AVImageQueryOptions.AV_IMAGE_QUERY_CLOSEST_SYNC,
        { width: Math.max(1, Math.floor(width * scale)), height: Math.max(1, Math.floor(height * scale)) });
      try {
        const packer = image.createImagePacker();
        try {
          return await packer.packing(frame, { format: 'image/jpeg', quality: 75 });
        } finally { await packer.release(); }
      } finally { await frame.release(); }
    } finally { await reader.release(); }
  } finally { fs.closeSync(video); }
}

export async function chatVideoPoster(uri: string, size: number): Promise<ArrayBuffer> {
  const details = await metadata(uri, size);
  const width = Number(details.videoWidth);
  const height = Number(details.videoHeight);
  if (!Number.isFinite(width) || !Number.isFinite(height) || width < 1 || height < 1) {
    throw new Error('VIDEO_FORMAT_UNAVAILABLE');
  }
  return videoFrame(uri, size, width, height, 480);
}

async function transcodeAvatar(uri: string, path: string, size: number, width: number, height: number,
  job: AvatarTransfer): Promise<void> {
  const source = fs.openSync(uri, fs.OpenMode.READ_ONLY);
  try {
    const target = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
    try {
      const encoder = await media.createAVTranscoder();
      try {
        job.check();
        encoder.fdSrc = { fd: source.fd, offset: 0, length: size };
        encoder.fdDst = target.fd;
        const scale = Math.min(1, 720 / Math.max(width, height));
        const config: media.AVTranscoderConfig = { fileFormat: media.ContainerFormatType.CFT_MPEG_4,
          videoCodec: media.CodecMimeType.VIDEO_AVC, videoBitrate: 1500000,
          videoFrameWidth: Math.max(240, 2 * Math.floor(scale * width / 2)),
          videoFrameHeight: Math.max(240, 2 * Math.floor(scale * height / 2)) };
        await encoder.prepare(config);
        job.check();
        await new Promise<void>((resolve, reject) => {
          encoder.on('complete', () => resolve());
          encoder.on('error', () => reject(new Error('AVATAR_FORMAT')));
          job.abort = () => { encoder.cancel().catch(() => {}); reject(new Error('AVATAR_STOPPED')); };
          encoder.start().catch((error: Error) => reject(error));
        });
      } finally { job.abort = undefined; await encoder.release(); }
    } finally { fs.closeSync(target); }
  } finally { fs.closeSync(source); }
}

async function readAvatar(path: string, limit: number, job: AvatarTransfer): Promise<ArrayBuffer> {
  const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
  try {
    const size = fs.statSync(file.fd).size;
    if (!size || size > limit) { throw new Error('AVATAR_FORMAT'); }
    const bytes = new Uint8Array(size), chunk = new ArrayBuffer(256 * 1024);
    let offset = 0;
    while (offset < size) {
      job.check();
      const read = await fs.read(file.fd, chunk, { length: Math.min(chunk.byteLength, size - offset) });
      if (!read) { throw new Error('AVATAR_FORMAT'); }
      bytes.set(new Uint8Array(chunk, 0, read), offset); offset += read;
    }
    return bytes.buffer;
  } finally { fs.closeSync(file); }
}

export async function stageAvatar(uri: string, path: string, job: AvatarTransfer): Promise<void> {
  const source = fs.openSync(uri, fs.OpenMode.READ_ONLY);
  const prefix = new Uint8Array(12);
  let size = 0;
  try {
    size = fs.statSync(source.fd).size;
    await fs.read(source.fd, prefix.buffer);
  } finally { fs.closeSync(source); }
  const mp4 = String.fromCharCode(...prefix.slice(4, 8)) === 'ftyp';
  const converted = path + '.mp4';
  let poster: ArrayBuffer | undefined, body: ArrayBuffer;
  try {
    if (mp4) {
      const info = await metadata(uri, size); job.check();
      const width = Number(info.videoWidth), height = Number(info.videoHeight), duration = Number(info.duration);
      if (!(width > 0 && height > 0 && duration > 0 && duration <= 60000)) { throw new Error('AVATAR_FORMAT'); }
      poster = await videoFrame(uri, size, width, height, 256); job.check();
      if (!poster.byteLength || poster.byteLength > 256 * 1024) { throw new Error('AVATAR_FORMAT'); }
      const convert = Math.max(width, height) > 720 || size > 24 * 1024 * 1024;
      if (convert) { await transcodeAvatar(uri, converted, size, width, height, job); job.check(); }
      const video = await readAvatar(convert ? converted : uri, 64 * 1024 * 1024, job);
      job.check();
      body = silentAvatarMP4(video);
      if (body.byteLength + poster.byteLength + 9 > 64 * 1024 * 1024) { throw new Error('AVATAR_FORMAT'); }
    } else {
      body = await readAvatar(uri, 2 * 1024 * 1024, job);
    }
    job.check();
    const target = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      if (poster) {
        const header = new Uint8Array([74,73,77,86,49,0,0,0,0]);
        new DataView(header.buffer).setUint32(5, poster.byteLength);
        if (await fs.write(target.fd, header.buffer) !== header.byteLength ||
            await fs.write(target.fd, poster) !== poster.byteLength) { throw new Error('AVATAR_FORMAT'); }
      }
      job.check();
      if (await fs.write(target.fd, body) !== body.byteLength) { throw new Error('AVATAR_FORMAT'); }
    } finally { fs.closeSync(target); }
  } finally { try { fs.unlinkSync(converted); } catch (_) {} }
}
