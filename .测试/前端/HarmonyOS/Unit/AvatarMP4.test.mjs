// Created by Jobs on 2026年12月12日，星期六.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { createRequire } from 'node:module';
import { execFileSync, spawnSync } from 'node:child_process';

const require = createRequire(import.meta.url);
const sdk = process.env.JOBS_IM_HARMONY_CLT_HOME || path.join(os.homedir(),
  'Library/Application Support/JobsIM/Toolchains/HarmonyMirror/ArkTS-6.1.1.280/command-line-tools');
const ts = require(path.join(sdk, 'sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript'));
const source = new URL('../../../../项目代码/大前端代码/移动端代码/HarmonyOS/entry/src/main/ets/Data/AvatarMP4.ets', import.meta.url);
const { outputText } = ts.transpileModule(fs.readFileSync(source, 'utf8'),
  { compilerOptions: { target: ts.ScriptTarget.ES2020, module: ts.ModuleKind.CommonJS } });
const compiled = {};
new Function('exports', outputText)(compiled);

for (const fastStart of [false, true]) {
  test('rebuilds interleaved AAC/video as video-only MP4 with identical decoded frames, faststart=' + fastStart,
    { skip: spawnSync('ffmpeg', ['-version']).error || spawnSync('ffprobe', ['-version']).error ? 'ffmpeg/ffprobe unavailable' : false }, () => {
      const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'jobsim-harmony-avatar-'));
      try {
        const input = path.join(dir, 'capture.mp4'), output = path.join(dir, 'avatar.mp4');
        execFileSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-f', 'lavfi', '-i', 'testsrc2=s=160x144:r=10',
          '-f', 'lavfi', '-i', 'sine=f=777', '-t', '1', '-c:v', 'mpeg4', '-c:a', 'aac',
          ...(fastStart ? ['-movflags', '+faststart'] : []), input]);
        const original = Uint8Array.from(fs.readFileSync(input));
        fs.writeFileSync(output, new Uint8Array(compiled.silentAvatarMP4(original.buffer)));
        const tracks = file => JSON.parse(execFileSync('ffprobe', ['-v', 'error', '-of', 'json',
          '-show_entries', 'stream=codec_type', file])).streams.map(s => s.codec_type);
        assert.deepEqual(tracks(input), ['video', 'audio']);
        assert.deepEqual(tracks(output), ['video']);
        const frames = file => execFileSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-i', file,
          '-map', '0:v:0', '-f', 'framemd5', '-']).toString();
        assert.equal(frames(input), frames(output));
        assert.throws(() => compiled.silentAvatarMP4(original.slice(0, original.length / 2).buffer), /AVATAR_FORMAT/);
      } finally { fs.rmSync(dir, { recursive: true, force: true }); }
    });
}
