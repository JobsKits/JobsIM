// Created by Jobs on 2026年12月12日，星期六.
import common from '@ohos.app.ability.common';
import audio from '@ohos.multimedia.audio';
import media from '@ohos.multimedia.media';

export async function playTabTick(context: common.UIAbilityContext): Promise<void> {
  const sound = 'contact-index-tick.wav';
  const pool = await media.createSoundPool(1, { usage: audio.StreamUsage.STREAM_USAGE_NOTIFICATION,
    rendererFlags: 0 });
  try {
    const descriptor = await context.resourceManager.getRawFd(sound);
    try {
      await new Promise<void>((resolve, reject) => {
        const timeout = setTimeout(() => resolve(), 3000);
        pool.on('error', (error) => { clearTimeout(timeout); reject(error); });
        pool.on('playFinished', () => { clearTimeout(timeout); resolve(); });
        pool.on('loadComplete', (id: number) => {
          pool.play(id).catch((error: Error) => { clearTimeout(timeout); reject(error); });
        });
        pool.load(descriptor.fd, descriptor.offset, descriptor.length)
          .catch((error: Error) => { clearTimeout(timeout); reject(error); });
      });
    } finally { await context.resourceManager.closeRawFd(sound); }
  } finally { await pool.release(); }
}
