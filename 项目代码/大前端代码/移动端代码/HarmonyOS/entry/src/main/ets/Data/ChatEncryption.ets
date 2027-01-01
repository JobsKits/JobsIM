// ChatEncryption.ets
// JobsIM
// Created by Jobs on 2026年12月31日，星期四.

import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import fs from '@ohos.file.fs';
import { Conversation, Message } from './Models';
import { Api } from './Api';
import { SecureSession } from './NativeServices';
import { LocalStore } from './Store';

export interface DeviceKey {
  userId: string; kid: string; encryptionKey: string; signingKey: string; proof: string; status: string;
}
interface Directory { items: DeviceKey[]; missing: string[]; }
interface RecipientID { kid: string; }
interface Recipient { header: RecipientID; encrypted_key: string; }
interface SignedContext { alg: string; typ: string; kid: string; cid: string; uid: string; mid: string; }
interface Encrypted { protected: string; iv: string; ciphertext: string; tag: string; recipients: Recipient[]; }
interface KeySlot { publicPart: string; chunks: string[]; }
interface FilePayload { name: string; mime: string; data: string; caption: string; }
const protectedHeader = '{"alg":"RSA-OAEP-256","enc":"A256GCM"}';
const fileHeader = '\u0000JIMFILE1.';
const oaep = 'RSA2048|PKCS1_OAEP|SHA256|MGF1_SHA256';
const rs256 = 'RSA2048|PKCS1|SHA256';
function bytes(s: string): Uint8Array { return new util.TextEncoder().encodeInto(s); }
function decode(b: Uint8Array): string { return util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(b); }
function b64(b: Uint8Array): string {
  return new util.Base64Helper().encodeToStringSync(b).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}
function unpack(s: string): Uint8Array {
  if (!/^[A-Za-z0-9_-]+$/.test(s)) { throw new Error('E2EE_FORMAT'); }
  const data = new util.Base64Helper().decodeSync(s.replace(/-/g, '+').replace(/_/g, '/') + '='.repeat((4 - s.length%4)%4));
  if (b64(data) !== s) { throw new Error('E2EE_FORMAT'); }
  return data;
}
async function hash(b: Uint8Array): Promise<string> {
  const md = crypto.createMd('SHA256');
  await md.update({ data: b });
  return b64((await md.digest()).data);
}
async function verify(key: string, input: string, signature: string): Promise<void> {
  const verifier = crypto.createVerify(rs256);
  const pair = await crypto.createAsyKeyGenerator('RSA2048').convertKey({ data: unpack(key) }, null);
  await verifier.init(pair.pubKey);
  if (!await verifier.verify({ data: bytes(input) }, { data: unpack(signature) })) { throw new Error('E2EE_SIGNATURE'); }
}
async function validate(d: DeviceKey): Promise<void> {
  if (await hash(unpack(d.signingKey)) !== d.kid || d.signingKey === d.encryptionKey) { throw new Error('E2EE_KEY'); }
  await verify(d.signingKey, 'JobsIM-device-v1\n'+d.userId+'\n'+d.encryptionKey+'\n'+d.signingKey, d.proof);
}
// AssetStore caps a secret at 1024 bytes. Publish the manifest last. Unique
// chunk names ensure an interrupted first launch cannot mix two generations.
async function privatePair(alias: string): Promise<crypto.KeyPair> {
  const vault = new SecureSession();
  const generator = crypto.createAsyKeyGenerator('RSA2048');
  const raw = await vault.load(alias);
  if (raw.length > 0) {
    const record = JSON.parse(raw) as KeySlot;
    let secret = '';
    for (const slot of record.chunks) {
      const part = await vault.load(slot);
      if (!part) { throw new Error('E2EE_KEY_MISSING'); }
      secret += part;
    }
    const keyBytes = unpack(secret);
    try { return await generator.convertKey({ data: unpack(record.publicPart) }, { data: keyBytes }); }
    finally { keyBytes.fill(0); }
  }
  const pair = await generator.generateKeyPair();
  const record: KeySlot = { publicPart: b64(pair.pubKey.getEncoded().data), chunks: [] };
  const data = pair.priKey.getEncoded().data;
  try {
    const text = b64(data);
    for (let i = 0; i < text.length; i += 896) {
      const slot = 'jim1.' + util.generateRandomUUID(true);
      await vault.save(slot, text.slice(i, i + 896));
      record.chunks.push(slot);
    }
    await vault.save(alias, JSON.stringify(record));
  } finally { data.fill(0); }
  return pair;
}
export class ChatEncryption {
  readonly owner: string;
  readonly scope: string;
  readonly store: LocalStore;
  private ready?: Promise<void>;
  private signPair?: crypto.KeyPair;
  private boxPair?: crypto.KeyPair;
  private identity?: DeviceKey;
  private senders: Map<string, DeviceKey> = new Map();
  constructor(scope: string, owner: string, store: LocalStore) {
    this.scope = scope;
    this.owner = owner;
    this.store = store;
  }
  private async sign(data: string): Promise<string> {
    if (!this.signPair) { throw new Error('E2EE_KEY'); }
    const signer = crypto.createSign(rs256);
    await signer.init(this.signPair.priKey);
    return b64((await signer.sign({ data: bytes(data) })).data);
  }
  private async loadKeys(): Promise<void> {
    const slot = 'jim1.' + await hash(bytes(this.scope));
    const box = await privatePair(slot+'.enc');
    const sign = await privatePair(slot+'.sig');
    this.signPair = sign;
    this.boxPair = box;
    const enc = b64(box.pubKey.getEncoded().data);
    const pub = sign.pubKey.getEncoded().data;
    const proof = await this.sign('JobsIM-device-v1\n'+this.owner+'\n'+enc+'\n'+b64(pub));
    this.identity = { userId: this.owner, kid: await hash(pub), encryptionKey: enc, signingKey: b64(pub), proof: proof, status: '' };
  }
  private async local(): Promise<DeviceKey> {
    if (!this.ready) { this.ready = this.loadKeys(); }
    try { await this.ready; } catch (error) { this.ready = undefined; throw error as Error; }
    if (!this.identity) { throw new Error('E2EE_KEY'); }
    return this.identity;
  }
  async register(api: Api): Promise<DeviceKey> {
    const d = await this.local();
    const result = await api.request<DeviceKey>('/e2ee/devices', 'POST',
      JSON.stringify({ encryptionKey: d.encryptionKey, signingKey: d.signingKey, proof: d.proof }));
    if (result.userId !== d.userId || result.kid !== d.kid || result.encryptionKey !== d.encryptionKey) { throw new Error('E2EE_OWNER'); }
    await validate(result);
    this.senders.set(d.kid, result);
    return result;
  }
  async devices(api: Api): Promise<DeviceKey[]> {
    const rows = (await api.request<Directory>('/e2ee/devices')).items;
    for (const d of rows) {
      if (d.userId !== this.owner) { throw new Error('E2EE_OWNER'); }
      await validate(d);
    }
    return rows;
  }
  async authorize(api: Api, d: DeviceKey, action: string): Promise<void> {
    const me = await this.local();
    if (me.kid === d.kid || d.userId !== this.owner) { throw new Error('E2EE_OWNER'); }
    await validate(d);
    const proof = await this.sign(['JobsIM-authorize-v1',this.owner,me.kid,d.kid,action,d.encryptionKey].join('\n'));
    await api.request<Object>('/e2ee/authorize', 'POST', JSON.stringify({ kid:me.kid, target:d.kid, action:action, proof:proof }));
  }
  async directory(api: Api, room: Conversation): Promise<DeviceKey[]> {
    const roster = await api.request<Directory>('/conversations/'+encodeURIComponent(room.id)+'/e2ee');
    const members = new Set<string>();
    const ids = new Set<string>();
    for (const d of roster.items) {
      if (d.status !== 'active' || !room.memberIds.includes(d.userId) || ids.has(d.kid)) { throw new Error('E2EE_UNTRUSTED'); }
      await validate(d);
      members.add(d.userId); ids.add(d.kid);
    }
    if (roster.missing.length || !members.has(this.owner) || members.size !== room.memberIds.length) { throw new Error('E2EE_KEYS_MISSING'); }
    return roster.items;
  }
  async pin(room: Conversation, devices: DeviceKey[], confirmed: boolean): Promise<void> {
    const code = await hash(bytes(devices.map((d:DeviceKey) => d.userId+'='+d.kid).sort().join('\n')));
    const key = 'jim1.members.'+room.id;
    const old = await this.store.value(this.scope, key);
    if (old && old !== code && !confirmed) { throw new Error('E2EE_VERIFY_DEVICES'); }
    await this.store.setValue(this.scope,key,code);
    for (const d of devices) { this.senders.set(d.kid,d); }
  }
  async seal(api: Api, room: Conversation, mid: string, plain: string): Promise<string> {
    const me = await this.register(api);
    if (me.status !== 'active') { throw new Error('E2EE_DEVICE_'+me.status); }
    const devices = await this.directory(api, room);
    if (!devices.some((d:DeviceKey) => d.kid === me.kid)) { throw new Error('E2EE_UNTRUSTED'); }
    await this.pin(room,devices,false);
    const message = bytes(plain);
    if (message.length === 0 || message.length > (plain.startsWith(fileHeader) ? 384*1024 : 16384)) { throw new Error('E2EE_SIZE'); }
    const rng = crypto.createRandom();
    const key = await rng.generateRandom(32);
    const iv = await rng.generateRandom(12);
    const secret = await crypto.createSymKeyGenerator('AES256').convertKey(key);
    try {
      const aad = b64(bytes(protectedHeader));
      const params: crypto.GcmParamsSpec = { algName:'GcmParamsSpec', iv: iv, aad: { data:bytes(aad) }, authTag: { data:new Uint8Array(16) } };
      const cipher = crypto.createCipher('AES256|GCM|NoPadding');
      await cipher.init(crypto.CryptoMode.ENCRYPT_MODE,secret,params);
      const sealed = (await cipher.doFinal({ data:message })).data;
      if (sealed.length !== message.length + 16) { throw new Error('E2EE_TAG'); }
      const body: Encrypted = { protected:aad, iv:b64(iv.data), tag:b64(sealed.slice(-16)), ciphertext:b64(sealed.slice(0,-16)), recipients:[] };
      for (const d of devices) {
        const rsa = crypto.createCipher(oaep);
        const dest = await crypto.createAsyKeyGenerator('RSA2048').convertKey({data:unpack(d.encryptionKey)},null);
        await rsa.init(crypto.CryptoMode.ENCRYPT_MODE,dest.pubKey,null);
        const wrapped = await rsa.doFinal(key);
        body.recipients.push({header:{kid:d.kid},encrypted_key:b64(wrapped.data)});
      }
      const header: SignedContext = {alg:'RS256',typ:'JIM1',kid:me.kid,cid:room.id,uid:this.owner,mid:mid};
      const input = b64(bytes(JSON.stringify(header)))+'.'+b64(bytes(JSON.stringify(body)));
      const wire = 'JIM1.'+input+'.'+await this.sign(input);
      if (wire.length>900*1024) { throw new Error('E2EE_SIZE'); }
      return wire;
    } finally { secret.clearMem(); key.data.fill(0); message.fill(0); }
  }
  async verifyOriginal(body: string, conversation: string, mid: string): Promise<void> {
    const me = await this.local();
    const row = JSON.parse(body) as Message;
    if (row.type !== 'text' || row.attachmentId || row.clientMsgId !== mid || !row.text ||
        row.text.length > 900*1024) { throw new Error('E2EE_REQUIRED'); }
    const parts = row.text.split('.');
    if (parts.length !== 4 || parts[0] !== 'JIM1') { throw new Error('E2EE_REQUIRED'); }
    const h = JSON.parse(decode(unpack(parts[1]))) as SignedContext;
    if (h.alg !== 'RS256' || h.typ !== 'JIM1' || h.kid !== me.kid || h.uid !== this.owner ||
        h.mid !== mid || h.cid !== conversation) { throw new Error('E2EE_SIGNATURE'); }
    await verify(me.signingKey,parts[1]+'.'+parts[2],parts[3]);
  }
  async open(api: Api, row: Message): Promise<string> {
    const me = await this.local();
    const parts = row.text.split('.');
    if (!this.boxPair || row.text.length>900*1024 || parts.length!==4 || parts[0]!=='JIM1') { throw new Error('E2EE_FORMAT'); }
    const h = JSON.parse(decode(unpack(parts[1]))) as SignedContext;
    if (h.alg!=='RS256'||h.typ!=='JIM1'||h.mid!==row.clientMsgId||h.cid!==row.conversationId||h.uid!==row.senderId||unpack(h.kid).length!==32) {
      throw new Error('E2EE_SIGNATURE');
    }
    let from = this.senders.get(h.kid);
    const alias = 'jim1.pub.'+h.kid;
    if (!from) {
      const cached = await this.store.value(this.scope,alias);
      from = cached ? JSON.parse(cached) as DeviceKey : await api.request<DeviceKey>('/e2ee/keys/'+h.kid);
      if (from.kid!==h.kid) { throw new Error('E2EE_KEY'); }
      await validate(from);
      this.senders.set(h.kid,from);
      if (!cached) { await this.store.setValue(this.scope,alias,JSON.stringify(from)); }
    }
    if (from.userId!==h.uid) { throw new Error('E2EE_OWNER'); }
    await verify(from.signingKey,parts[1]+'.'+parts[2],parts[3]);
    const body = JSON.parse(decode(unpack(parts[2]))) as Encrypted;
    const envelope = body.recipients.find((r:Recipient) => r.header.kid===me.kid);
    const kids = new Set<string>();
    for (const recipient of body.recipients) {
      if (kids.has(recipient.header.kid) || unpack(recipient.header.kid).length !== 32 ||
          unpack(recipient.encrypted_key).length !== 256) { throw new Error('E2EE_FORMAT'); }
      kids.add(recipient.header.kid);
    }
    const iv = unpack(body.iv);
    const tag = unpack(body.tag);
    if (!envelope||!kids.has(h.kid)||body.protected!==b64(bytes(protectedHeader))||iv.length!==12||tag.length!==16) { throw new Error('E2EE_FORMAT'); }
    const rsa = crypto.createCipher(oaep);
    await rsa.init(crypto.CryptoMode.DECRYPT_MODE,this.boxPair.priKey,null);
    const key = await rsa.doFinal({data:unpack(envelope.encrypted_key)});
    if (key.data.length!==32) { throw new Error('E2EE_KEY'); }
    const secret = await crypto.createSymKeyGenerator('AES256').convertKey(key);
    try {
      const cipher = crypto.createCipher('AES256|GCM|NoPadding');
      const params: crypto.GcmParamsSpec = {algName:'GcmParamsSpec', iv:{data:iv}, aad:{data:bytes(body.protected)}, authTag:{data:tag}};
      await cipher.init(crypto.CryptoMode.DECRYPT_MODE,secret,params);
      const data = (await cipher.doFinal({data:unpack(body.ciphertext)})).data;
      try {
        const plain = decode(data);
        if (data.length > 384*1024 || (!plain.startsWith(fileHeader) && (data.length>16384 || plain.startsWith('\u0000')))) {
          throw new Error('E2EE_FORMAT');
        }
        return plain;
      } finally { data.fill(0); }
    } finally { secret.clearMem(); key.data.fill(0); }
  }
  static file(uri: string, name: string, mime: string): string {
    const file = fs.openSync(uri,fs.OpenMode.READ_ONLY);
    try {
      const size=fs.statSync(file.fd).size;
      if (size<=0||size>256*1024) { throw new Error('E2EE_FILE_LIMIT_256_KiB'); }
      const data=new ArrayBuffer(size);
      if (fs.readSync(file.fd,data)!==size) { throw new Error('E2EE_FILE_READ'); }
      const payload: FilePayload = {name:name||file.name, mime:mime, data:b64(new Uint8Array(data)), caption:''};
      return fileHeader+JSON.stringify(payload);
    } finally { fs.closeSync(file); }
  }
  static attachment(plain: string): FilePayload | undefined {
    if (!plain.startsWith(fileHeader)) { return undefined; }
    const payload = JSON.parse(plain.slice(fileHeader.length)) as FilePayload;
    if (unpack(payload.data).length>256*1024 || typeof payload.name!=='string') { throw new Error('E2EE_FILE'); }
    return payload;
  }
}
