// JobsIM · Execute the shipped ArkTS envelope code against the Web implementation.
// Node supplies the native primitive and storage interfaces only. Device tests
// must separately exercise cryptoFramework DER formats, AssetStore and RDB.
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const clt = process.env.JOBS_IM_HARMONY_CLT_HOME || join(homedir(), 'Library/Application Support/JobsIM/Toolchains/HarmonyMirror/ArkTS-6.1.1.280/command-line-tools');
const ts = createRequire(import.meta.url)(join(clt,'sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript'));
const root = fileURLToPath(new URL('../../../../项目代码/大前端代码/', import.meta.url));
const vault = new Map(), db = new Map();
class SecureSession {
  async load(id) { return vault.get(id) || ''; }
  async save(id, value) { assert.ok(value.length < 1024); vault.set(id,value); }
}
const storage = {
  value: (scope, key) => db.get(scope+key),
  setValue: (scope, key, value) => db.set(scope+key, value),
};
const blob = data => ({data: Uint8Array.from(data)});
const keyOf = (key,type) => ({ key, getEncoded: () => blob(key.export({ type, format:'der' })) });
const pair = (pub,priv) => ({ pubKey:keyOf(pub,'spki'), priKey:keyOf(priv,'pkcs8') });
function rsaSigner() {
  return {
    init(key) { this.key=key.key; },
    sign(input) { return blob(crypto.sign('sha256',input.data,this.key)); },
    verify(input,sig) { return crypto.verify('sha256',input.data,this.key,sig.data); },
  };
}
const native = {
  createAsyKeyGenerator: () => ({
    generateKeyPair() {
      const keys=crypto.generateKeyPairSync('rsa',{modulusLength:2048});
      return pair(keys.publicKey,keys.privateKey);
    },
    convertKey(pub,priv) {
      return pair(crypto.createPublicKey({key:pub.data,type:'spki',format:'der'}),
        priv && crypto.createPrivateKey({key:priv.data,type:'pkcs8',format:'der'}));
    },
  }),
  createMd: () => {
    const h=crypto.createHash('sha256');
    return {update: b=>h.update(b.data),digest:()=>blob(h.digest())};
  },
  createSign:rsaSigner, createVerify:rsaSigner,
  createRandom:()=>({generateRandom:n=>blob(crypto.randomBytes(n))}),
  createSymKeyGenerator:()=>({convertKey:key=>({key:key.data,clearMem(){this.key.fill(0);}})}),
  CryptoMode:{ENCRYPT_MODE:1,DECRYPT_MODE:2},
  createCipher:alg=>({
    init(mode,key,params) { this.encrypt=mode===1; this.key=key.key; this.params=params; },
    doFinal(input) {
      if (alg==='RSA2048|PKCS1_OAEP|SHA256|MGF1_SHA256') {
        const op=this.encrypt?crypto.publicEncrypt:crypto.privateDecrypt;
        return blob(op({key:this.key,oaepHash:'sha256',padding:crypto.constants.RSA_PKCS1_OAEP_PADDING},input.data));
      }
      assert.equal(alg,'AES256|GCM|NoPadding');
      const p=this.params;
      const cipher=(this.encrypt?crypto.createCipheriv:crypto.createDecipheriv)('aes-256-gcm',this.key,p.iv.data);
      cipher.setAAD(p.aad.data);
      if(!this.encrypt) cipher.setAuthTag(p.authTag.data);
      const data=[cipher.update(input.data),cipher.final()];
      if(this.encrypt) data.push(cipher.getAuthTag());
      return blob(Buffer.concat(data));
    },
  }),
};
const util={
  generateRandomUUID:()=>crypto.randomUUID(),
  TextEncoder:class { encodeInto(s) {return new TextEncoder().encode(s);} },
  TextDecoder:{create:(encoding,opts)=>({decodeToString:b=>new TextDecoder(encoding,opts).decode(b)})},
  Base64Helper:class {
    encodeToStringSync(b) {return Buffer.from(b).toString('base64');}
    decodeSync(s) {return Uint8Array.from(Buffer.from(s,'base64'));}
  },
};
function load(file) {
  const output={};
  const dependencies={'@ohos.util':{default:util},'@ohos.security.cryptoFramework':{default:native},
    '@ohos.file.fs':{default:{}},'./NativeServices':{SecureSession}};
  const code=ts.transpileModule(readFileSync(join(root,file),'utf8'),{
    fileName:'protocol.ts',compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}
  });
  Function('exports','require',code.outputText)(output,id=>{assert.ok(dependencies[id],id);return dependencies[id];});
  return output;
}
const {ChatEncryption}=load('移动端代码/HarmonyOS/entry/src/main/ets/Data/ChatEncryption.ets');
const web=load('PC／Web端代码/Web/Src/E2EEProtocol.ts');
test('ArkTS ↔ Web Crypto, persisted device, group roster, original retry and tamper rejection', async()=>{
  const uid=crypto.randomUUID(), scope='fixture:'+uid;
  const phone=new ChatEncryption(scope,uid,storage);
  const peer=await web.createKeys(crypto.randomUUID());
  const third=await web.createKeys(crypto.randomUUID());
  const room={id:crypto.randomUUID(),memberIds:[uid,peer.userId]};
  let devices=[];
  const api={ async request(path,method,body) {
    if(path==='/e2ee/devices') {
      const d=JSON.parse(body);
      return {...d,userId:uid,status:'active',kid:crypto.createHash('sha256').update(Buffer.from(d.signingKey,'base64url')).digest('base64url')};
    }
    if(path.endsWith('/e2ee')) return {items:devices,missing:[]};
    return devices.find(d=>path==='/e2ee/keys/'+d.kid);
  }};
  const first=await phone.register(api);
  devices=[first,{...peer,status:'active'}];
  const reopened=new ChatEncryption(scope,uid,storage);
  assert.equal((await reopened.register(api)).kid,first.kid);
  const binding={senderId:uid,conversationId:room.id,clientMsgId:crypto.randomUUID()};
  const text='两期互通 🔒';
  const wire=await reopened.seal(api,room,binding.clientMsgId,text);
  const body=JSON.stringify({...binding,type:'text',text:wire});
  assert.ok(!wire.includes(text));
  await reopened.verifyOriginal(body,room.id,binding.clientMsgId);
  await assert.rejects(reopened.verifyOriginal(body,crypto.randomUUID(),binding.clientMsgId));
  await assert.rejects(reopened.verifyOriginal(body.replace('JIM1.','JIM1.a'),room.id,binding.clientMsgId));
  await assert.rejects(reopened.verifyOriginal(JSON.stringify({...binding,type:'text',text}),room.id,binding.clientMsgId));
  const signer=await web.verifyDevice(first);
  assert.equal((await web.openEnvelope(peer,binding,wire,async()=>signer)).text,text);
  devices.push({...third,status:'active'});
  room.memberIds.push(third.userId);
  await assert.rejects(phone.seal(api,room,crypto.randomUUID(),text),/E2EE_VERIFY_DEVICES/);
  await phone.pin(room,await phone.directory(api,room),true);
  const group={...binding,senderId:peer.userId,clientMsgId:crypto.randomUUID()};
  const file={name:'群聊.bin',mime:'application/octet-stream',data:crypto.randomBytes(256*1024).toString('base64url'),caption:'完整文件'};
  const targets=await Promise.all(devices.map(web.verifyDevice));
  const incoming=await web.seal(peer,targets,group,'',file);
  const raw=await reopened.open(api,{...group,text:incoming});
  assert.deepEqual(ChatEncryption.attachment(raw),file);
  await assert.rejects(reopened.open(api,{...group,senderId:third.userId,text:incoming}));
  await assert.rejects(reopened.open(api,{...group,text:incoming.slice(0,-3)+'!'}));
  const sent=await phone.seal(api,room,binding.clientMsgId,raw);
  assert.deepEqual((await web.openEnvelope(third,binding,sent,async()=>signer)).file,file);
});
