// Created by Jobs on 2026年11月18日，星期三.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {spawnSync} from 'node:child_process';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../../../..');
const go=process.env.JOBS_IM_GO;
if(!go)throw Error('Set JOBS_IM_GO to an existing Go executable');
const work=fs.mkdtempSync(path.join(os.tmpdir(),'JobsIM-QR-'));
function exec(file,args,env={}){const r=spawnSync(file,args,{encoding:'utf8',timeout:60000,env:{...process.env,...env}});if(r.error||r.status!==0)throw Error(`${file}: ${r.status}\n${r.stderr}`);return r.stdout;}
import { extractAssets } from '../../内嵌资源.mjs';
extractAssets(root, work);
const binary=path.join(work,process.platform==='win32'?'deployqr.exe':'deployqr');
exec(go,['-C',path.join(work,'地址二维码'),'build','-mod=readonly','-trimpath','-o',binary,'.'],{GOPROXY:'off',GOTOOLCHAIN:'local'});
const qrRoot=path.join(work,'地址二维码');
fs.copyFileSync(path.join(root,'.测试/部署/二维码/authenticator_test.go'), path.join(qrRoot,'authenticator_test.go'));
exec(go,['-C',qrRoot,'test','-mod=readonly','.'],{GOPROXY:'off',GOTOOLCHAIN:'local'});
const out = path.join(work, '中文 空格二维码');
const publicOrigin = 'https://powder-surge-winston-script.trycloudflare.com';
const maxHostname = ['a'.repeat(63), 'b'.repeat(63), 'c'.repeat(63), 'd'.repeat(61)].join('.');
const imageEntries = [
  ['项目官网', publicOrigin + '/website/'],
  ['后端管理', publicOrigin + '/admin/'],
  ['用户端', publicOrigin + '/'],
  ['仅本机', 'https://127.0.0.1:19443/'],
  ['最长域名', 'https://' + maxHostname + '/website/'],
  ['超长路径', 'https://example.com/' + 'a'.repeat(1550)],
];
exec(binary, ['--output-dir', out, '--title', 'JobsIM访问入口',
  ...imageEntries.flatMap(([label, url]) => ['--entry', label + '|' + url])]);
const html = fs.readFileSync(path.join(out, 'index.html'), 'utf8');
const logo = fs.readFileSync(path.join(work, '地址二维码/Logo.png')).toString('base64');
const imageFilenames = imageEntries.map((_, index) => String(index + 1).padStart(2, '0'));
for (const [index, name] of imageFilenames.entries()) {
  const svg = fs.readFileSync(path.join(out, name + '.svg'), 'utf8');
  const branded = svg.includes('data-logo="JobsIM"') && svg.includes('data:image/png;base64,' + logo);
  assert.equal(branded, index < imageEntries.length - 1);
  assert(!svg.includes('#801818') && !svg.includes('#ffd4d4'));
  assert(html.includes(svg));
}
const urls = imageEntries.map(([, url]) => url);
if(process.platform==='darwin'){
 const text=exec('/usr/bin/osascript',['-l','JavaScript','-e',`ObjC.import('AppKit');ObjC.import('CoreImage');function run(argv){var d=$.CIDetector.detectorOfTypeContextOptions($.CIDetectorTypeQRCode,$.CIContext.contextWithOptions($.NSDictionary.dictionary),$({CIDetectorAccuracy:'CIDetectorAccuracyHigh'}));var a=[];for(var n of argv.slice(1)){var image=$.CIImage.imageWithContentsOfURL($.NSURL.fileURLWithPath(argv[0]+'/'+n));var r=d.featuresInImage(image);if(Number(r.count)!==1)throw Error('QR cannot decode');a.push(ObjC.unwrap(r.objectAtIndex(0).messageString));}return JSON.stringify(a);}`,out,...imageFilenames.map(name => name + '.png')]);
 assert.deepEqual(JSON.parse(text),urls);
}
for(const url of ['https://user:password@example.com/','https://example.com/?token=secret']){
 const r=spawnSync(binary,['--output-dir',path.join(work,'bad'),'--entry','拒绝|'+url],{encoding:'utf8'});assert.notEqual(r.status,0);
}
const origin='https://fixture.example.net:19443';
const entries=[['用户端',origin+'/'],['后端管理',origin+'/admin/'],['项目官网',origin+'/website/']];
const summary=['--output-dir',path.join(work,'summary'),'--matrix-only',
  ...entries.flatMap(([label,url])=>['--entry',label+'|'+url])];
const narrow=exec(binary,[...summary,'--terminal-width','28','--terminal-height','20'],{NO_COLOR:''});
for(const [label,url] of entries){
  assert(narrow.includes(label+'\n'+url+'\n显示二维码至少需要'));
}
assert(!narrow.includes('\u001b')&&!narrow.includes('部署结果'));
const redirected=exec(binary,summary);
assert(redirected.includes('本地二维码备份：')&&!redirected.includes(origin));
const cardDirectory=path.join(work,'独立终端图案');
const perCard=['--output-dir',cardDirectory,'--terminal-card-files',
  ...entries.flatMap(([label,url])=>['--entry',label+'|'+url])];
const grouped=exec(binary,[...perCard,'--terminal-width','80','--terminal-height','50'],{NO_COLOR:''});
assert(grouped.includes('本地二维码备份：')&&!grouped.includes(origin));
for(const [index,[label,url]] of entries.entries()){
  const matrix=fs.readFileSync(path.join(cardDirectory,String(index+1).padStart(2,'0')+'-terminal.txt'),'utf8');
  assert(matrix.includes('终端二维码（')&&!matrix.includes(label)&&!matrix.includes(url));
}
const portablyRedirected=exec(binary,perCard);
assert(!portablyRedirected.includes(origin));
assert.equal(fs.statSync(path.join(cardDirectory,'01-terminal.txt')).size,0);
console.log(JSON.stringify({build:'passed',output:'HTML/SVG/PNG',pngDecoded:process.platform==='darwin'?urls.length:0,credentialURLsRejected:2,outputDirectory:out}));
