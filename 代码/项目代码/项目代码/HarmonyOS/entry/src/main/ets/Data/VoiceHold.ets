// VoiceHold.ets
// JobsIM
// Created by Jobs on 2026年11月29日，星期日.

import abilityAccessCtrl, { Permissions } from '@ohos.abilityAccessCtrl';
import common from '@ohos.app.ability.common';
import fs from '@ohos.file.fs';
import media from '@ohos.multimedia.media';
import util from '@ohos.util';

export async function audioDuration(path: string): Promise<number> {
  const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
  try {
    const extractor = await media.createAVMetadataExtractor();
    try {
      extractor.fdSrc = { fd: file.fd, offset: 0, length: fs.statSync(file.fd).size };
      const duration = Number((await extractor.fetchMetadata()).duration);
      return Number.isFinite(duration) && duration > 0 ? Math.max(1, Math.round(duration / 1000)) : 0;
    } finally { await extractor.release(); }
  } finally { fs.closeSync(file); }
}

export class VoiceHold {
  readonly path: string;
  private recorder?: media.AVRecorder;
  private file?: fs.File;
  private started: boolean = false;

  constructor(cacheDir: string) {
    this.path = cacheDir + '/voice-' + util.generateRandomUUID(true) + '.m4a';
  }

  async start(context: common.UIAbilityContext, current: () => boolean, failure: () => void): Promise<boolean> {
    const permissions: Permissions[] = ['ohos.permission.MICROPHONE'];
    const granted = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context, permissions);
    if (!current() || granted.authResults[0] !== 0) { return false; }
    this.recorder = await media.createAVRecorder();
    if (!current()) { return false; }
    this.recorder.on('error', () => { if (current()) { failure(); } });
    this.file = fs.openSync(this.path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
    const profile: media.AVRecorderProfile = {
      audioBitrate: 48000,
      audioChannels: 1,
      audioCodec: media.CodecMimeType.AUDIO_AAC,
      audioSampleRate: 48000,
      fileFormat: media.ContainerFormatType.CFT_MPEG_4A
    };
    await this.recorder.prepare({
      audioSourceType: media.AudioSourceType.AUDIO_SOURCE_TYPE_MIC,
      profile: profile,
      url: 'fd://' + this.file.fd
    });
    if (!current()) { return false; }
    await this.recorder.start();
    this.started = true;
    return current();
  }

  async amplitude(): Promise<number> {
    if (!this.started || !this.recorder) { return 0; }
    return Math.min(1, (await this.recorder.getAudioCapturerMaxAmplitude()) / 32768);
  }

  async finish(keep: boolean): Promise<void> {
    const recorder = this.recorder;
    const file = this.file;
    this.recorder = undefined;
    this.file = undefined;
    try {
      if (recorder && this.started && keep) { await recorder.stop(); }
    } finally {
      this.started = false;
      if (recorder) { await recorder.release().catch(() => {}); }
      if (file) { fs.closeSync(file); }
      if (!keep) { this.removeFile(); }
    }
  }

  removeFile(): void {
    try { fs.unlinkSync(this.path); } catch (_) {}
  }
}
