import { execFileSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readdirSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(fileURLToPath(import.meta.url));
const core = resolve(root, '../../Core');
const env = process.env;
const sdk = env.ANDROID_HOME || env.ANDROID_SDK_ROOT;
if (!sdk) throw Error('Set ANDROID_HOME to an Android SDK with platform 36 and NDK 28.2.');
const ndk = env.ANDROID_NDK_HOME || join(sdk, 'ndk', '28.2.13676358');
const prebuilt = join(ndk, 'toolchains/llvm/prebuilt');
const bin = join(prebuilt, readdirSync(prebuilt).find(name => name.startsWith(process.platform)) || '', 'bin');
const jar = join(sdk, 'platforms/android-36/android.jar');
const archive = join(core, 'Dist/aarch64-linux-android/libJobsRemoteKits.a');
const scratch = mkdtempSync(join(tmpdir(), 'jobsremote-android-'));
const staging = join(scratch, 'aar');
const library = join(staging, 'jni/arm64-v8a/libjobsremote_jni.so');
const aar = join(root, 'JobsRemoteKits.aar');
const cp = (items) => items.join(process.platform === 'win32' ? ';' : ':');
const run = (file, ...args) => execFileSync(file, args, {cwd:root, stdio:'inherit'});
const output = (file, ...args) => execFileSync(file, args, {cwd:root, encoding:'utf8'}).trim();

function build() {
  if (!existsSync(archive)) throw Error('Run node 代码/项目代码/Core/Build.mjs aarch64-linux-android first');
  mkdirSync(dirname(library), {recursive:true});
  run(join(bin, 'aarch64-linux-android24-clang++'), '-std=c++17', '-shared', '-fPIC', '-O2',
    '-fno-exceptions', '-fno-rtti', '-nostdlib++', '-Wl,-z,defs', '-Wl,-z,max-page-size=16384',
    '-Wl,-soname,libjobsremote_jni.so', '-I', join(core, 'Include'), 'Bridge.cpp', archive, '-o', library);
  const symbols = output(join(bin,'llvm-nm'), '-D', '--defined-only', library);
  const count = prefix => symbols.split('\n').filter(line => line.includes(' '+prefix)).length;
  console.log('JNI exports', count('Java_com_jobskits_remote_'), 'C exports', count('jr_'));
  if (count('jr_') !== 12 || count('Java_com_jobskits_remote_') !== 11) throw Error('JNI exports missing');
  const classes=join(scratch,'classes');
  run('javac','-Xlint:-options', '--release', '8', '-cp', jar, '-d', classes, 'Session.java');
  run('jar','--create','--date=2026-12-20T00:00:00Z','--file',join(staging,'classes.jar'), '-C',classes,'.');
  for (const name of ['AndroidManifest.xml','proguard.txt']) copyFileSync(name, join(staging,name));
  run('jar','--create','--date=2026-12-20T00:00:00Z','--file',aar,'-C',staging,'.');
  console.log(aar);
}

function verify(serial) {
  const dex = join(scratch,'dex');
  const testClasses = join(scratch,'checks');
  const api = join(staging,'classes.jar');
  const d8 = join(sdk,'build-tools',env.ANDROID_BUILD_TOOLS || '36.1.0','d8');
  const adb = join(sdk,'platform-tools','adb');
  const device = (...args) => output(adb, '-s', serial, ...args);
  if (device('shell','getprop','ro.product.cpu.abi') !== 'arm64-v8a') throw Error('Expected arm64-v8a');
  mkdirSync(dex);
  run(env.KOTLINC || 'kotlinc','-language-version','2.2','-jvm-target','1.8','-classpath',api,'Smoke.kt','-d',testClasses);
  run('javac','-Xlint:-options','--release','8','-classpath',cp([api,testClasses]),'-d',testClasses,'Smoke.java');
  run('jar','cf',join(scratch,'checks.jar'),'-C',testClasses,'.');
  run(d8,'--min-api','24','--lib',jar,'--output',dex,api,join(scratch,'checks.jar'));
  const dest = device('shell','mktemp','-d','/data/local/tmp/jobsremote.XXXXXXXX');
  if (!/^\/data\/local\/tmp\/jobsremote\.[a-zA-Z0-9]+$/.test(dest)) throw Error('Invalid temporary path');
  try {
    device('push',join(dex,'classes.dex'),library,dest+'/');
    device('shell','chmod','444',dest+'/classes.dex');
    const result=device('shell','CLASSPATH='+dest+'/classes.dex','app_process',
      '-Djava.library.path='+dest,'/system/bin','com.jobskits.remote.Smoke');
    console.log(result);
    if (!result.includes('Android JNI OK')) throw Error('Missing successful ART result');
  } finally {
    device('shell','rm',dest+'/classes.dex',dest+'/libjobsremote_jni.so');
    device('shell','rmdir',dest);
  }
}
try {
  build();
  if (process.argv[2]) verify(process.argv[2]);
} finally {
  rmSync(scratch,{recursive:true,force:true});
}
