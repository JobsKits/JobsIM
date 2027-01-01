// Created by Jobs on 2026年12月31日，星期四.
// JIM1 uses a compact JWS over a general JWE. The private keys never leave WebCrypto.
import type { Message } from "./types";

const encoder = new TextEncoder();
const utf8 = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
const sign = "RSASSA-PKCS1-v1_5";
const wrap = "RSA-OAEP";
const digest = "SHA-256";
const rsa = { modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: digest };
const deviceID = /^[\w-]{43}$/;
const accountID = /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/;
export const wireLimit = 900 * 1024;
export const fileLimit = 256 * 1024;
const fileMagic = "\0JIMFILE1.";
export type Device = {
  userId: string; kid: string; encryptionKey: string; signingKey: string;
  proof: string; status: "pending" | "active" | "revoked";
};
export type LocalKeys = Omit<Device, "status"> & { decrypt: CryptoKey; sign: CryptoKey };
export type ChatFile = { name: string; mime: string; data: string; caption: string };
type Header = { alg: "RS256"; typ: "JIM1"; kid: string; cid: string; uid: string; mid: string };
type Recipient = { header: { kid: string }; encrypted_key: string };
type JWE = { protected: string; recipients: Recipient[]; iv: string; ciphertext: string; tag: string };
type Context = Pick<Message, "senderId" | "conversationId" | "clientMsgId">;

export function requireValid(value: unknown, reason = "E2EE_INVALID"): asserts value {
  if (!value) throw Error(reason);
}
function encode(bytes: Uint8Array) {
  let str = "";
  for (let i = 0; i < bytes.length; i += 8192) str += String.fromCharCode(...bytes.subarray(i, i + 8192));
  return btoa(str).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
function decode(value: string, length?: number) {
  requireValid(typeof value === "string" && /^[\w-]+$/.test(value));
  const bytes = Uint8Array.from(atob(value.replace(/-/g, "+").replace(/_/g, "/")), c => c.charCodeAt(0));
  requireValid((length === undefined || bytes.length === length) && encode(bytes) === value);
  return bytes;
}
const pack = (value: unknown) => encode(encoder.encode(JSON.stringify(value)));
const protectedHeader = pack({ alg: "RSA-OAEP-256", enc: "A256GCM" });
async function fingerprint(spki: string) {
  return encode(new Uint8Array(await crypto.subtle.digest(digest, decode(spki))));
}
async function signString(privateKey: CryptoKey, text: string) {
  return encode(new Uint8Array(await crypto.subtle.sign(sign, privateKey, encoder.encode(text))));
}
const proofData = (userId: string, encryptionKey: string, signingKey: string) =>
  ["JobsIM-device-v1", userId, encryptionKey, signingKey].join("\n");

export async function createKeys(userId: string): Promise<LocalKeys> {
  requireValid(accountID.test(userId) && globalThis.crypto?.subtle, "E2EE_UNSUPPORTED");
  const [a, b] = await Promise.all([
    crypto.subtle.generateKey({ ...rsa, name: wrap }, false, ["encrypt", "decrypt"]),
    crypto.subtle.generateKey({ ...rsa, name: sign }, false, ["sign", "verify"]),
  ]);
  const exportPublic = async (key: CryptoKey) => encode(new Uint8Array(await crypto.subtle.exportKey("spki", key)));
  const encryptionKey = await exportPublic(a.publicKey), signingKey = await exportPublic(b.publicKey);
  const proof = await signString(b.privateKey, proofData(userId, encryptionKey, signingKey));
  return { userId, encryptionKey, signingKey, proof, kid: await fingerprint(signingKey), decrypt: a.privateKey, sign: b.privateKey };
}

export async function verifyDevice(device: Device) {
  const { kid, userId, signingKey, encryptionKey, proof, status } = device;
  requireValid(accountID.test(userId) && deviceID.test(kid) && signingKey !== encryptionKey &&
    ["active", "pending", "revoked"].includes(status) && signingKey.length < 512 && encryptionKey.length < 512 &&
    await fingerprint(signingKey) === kid);
  const check = async (spki: string, name: string, usage: KeyUsage) => {
    const key = await crypto.subtle.importKey("spki", decode(spki), { name, hash: digest }, false, [usage]);
    const algorithm = key.algorithm as RsaHashedKeyAlgorithm;
    requireValid(algorithm.modulusLength === rsa.modulusLength && encode(algorithm.publicExponent) === "AQAB");
    return key;
  };
  const verify = await check(signingKey, sign, "verify");
  requireValid(await crypto.subtle.verify(sign, verify, decode(proof, 256),
    encoder.encode(proofData(userId, encryptionKey, signingKey))));
  return { device, verify, encrypt: await check(encryptionKey, wrap, "encrypt") };
}

export async function authorization(local: LocalKeys, device: Device, action: "approve" | "revoke") {
  await verifyDevice(device);
  requireValid(device.userId === local.userId && device.kid !== local.kid);
  const kid = local.kid, target = device.kid;
  const value = ["JobsIM-authorize-v1", local.userId, kid, target, action, device.encryptionKey].join("\n");
  return { kid, target, action, proof: await signString(local.sign, value) };
}

export function fileData(file: ChatFile) {
  requireValid(file && typeof file.name === "string" && file.name.length <= 255 && file.name.length > 0 &&
    !/[\x00-\x1f\x7f/\\\u202a-\u202e\u2066-\u2069]/.test(file.name) &&
    typeof file.caption === "string" && typeof file.mime === "string" && file.mime.length <= 200);
  const bytes = decode(file.data);
  requireValid(bytes.length <= fileLimit, "E2EE_FILE_LIMIT");
  return bytes;
}
export async function fileContent(file: File): Promise<ChatFile> {
  requireValid(file.size > 0 && file.size <= fileLimit, "E2EE_FILE_LIMIT");
  const content = { name: file.name.normalize("NFC"), mime: file.type, caption: "", data: encode(new Uint8Array(await file.arrayBuffer())) };
  fileData(content);
  return content;
}
export type VerifiedDevice = Awaited<ReturnType<typeof verifyDevice>>;
export async function seal(local: LocalKeys, targets: VerifiedDevice[], binding: Context, text: string, attachment?: ChatFile) {
  requireValid(binding.senderId === local.userId && targets.every(t => t.device.status === "active") &&
    targets.some(t => t.device.kid === local.kid && t.device.encryptionKey === local.encryptionKey) &&
    new Set(targets.map(t => t.device.kid)).size === targets.length);
  requireValid(!text.startsWith("\0"));
  if (attachment) fileData(attachment);
  const bytes = encoder.encode(attachment ? fileMagic + JSON.stringify(attachment) : text);
  requireValid(bytes.length > 0 && bytes.length <= (attachment ? 384 * 1024 : 16384), attachment ? "E2EE_FILE_LIMIT" : "E2EE_TEXT_LIMIT");

  const raw = crypto.getRandomValues(new Uint8Array(32)), iv = crypto.getRandomValues(new Uint8Array(12));
  try {
    const key = await crypto.subtle.importKey("raw", raw, "AES-GCM", false, ["encrypt"]);
    const encrypted = new Uint8Array(await crypto.subtle.encrypt({
      name: "AES-GCM", iv, additionalData: encoder.encode(protectedHeader), tagLength: 128,
    }, key, bytes));
    const recipients = await Promise.all(targets.map(async t => ({
      header: { kid: t.device.kid },
      encrypted_key: encode(new Uint8Array(await crypto.subtle.encrypt(wrap, t.encrypt, raw))),
    })));
    const head = pack({ alg: "RS256", typ: "JIM1", kid: local.kid, cid: binding.conversationId, uid: binding.senderId, mid: binding.clientMsgId });
    const payload = pack({ protected: protectedHeader, recipients, iv: encode(iv), ciphertext: encode(encrypted.subarray(0, -16)), tag: encode(encrypted.subarray(-16)) });
    const content = head + "." + payload;
    const wire = "JIM1." + content + "." + await signString(local.sign, content);
    requireValid(wire.length <= wireLimit, "E2EE_TEXT_LIMIT");
    return wire;
  } finally {
    raw.fill(0);
    bytes.fill(0);
  }
}

export async function openEnvelope(local: LocalKeys, binding: Context, wire: string, resolve: (kid: string) => Promise<VerifiedDevice>) {
  requireValid(wire.length <= wireLimit);
  const [marker, head, payload, signature, extra] = wire.split(".");
  requireValid(marker === "JIM1" && !extra && wire.split(".").length === 4 && head?.length < 2048);
  const header: Header = JSON.parse(utf8.decode(decode(head)));
  requireValid(header?.alg === "RS256" && header.typ === "JIM1" && Object.keys(header).length === 6 &&
    header.cid === binding.conversationId && header.uid === binding.senderId && header.mid === binding.clientMsgId && deviceID.test(header.kid));
  const signer = await resolve(header.kid);
  requireValid(signer.device.userId === header.uid && signer.device.kid === header.kid &&
    await crypto.subtle.verify(sign, signer.verify, decode(signature, 256), encoder.encode(head + "." + payload)));

  const jwe: JWE = JSON.parse(utf8.decode(decode(payload)));
  requireValid(jwe?.protected === protectedHeader && Object.keys(jwe).length === 5 && Array.isArray(jwe.recipients));
  const recipients = new Map<string, string>();
  for (const recipient of jwe.recipients) {
    const kid = recipient?.header?.kid;
    requireValid(deviceID.test(kid) && !recipients.has(kid) && recipient.encrypted_key?.length === 342);
    recipients.set(kid, recipient.encrypted_key);
  }
  requireValid(recipients.has(header.kid) && recipients.has(local.kid));
  const raw = new Uint8Array(await crypto.subtle.decrypt(wrap, local.decrypt, decode(recipients.get(local.kid)!, 256)));
  try {
    requireValid(raw.length === 32);
    const key = await crypto.subtle.importKey("raw", raw, "AES-GCM", false, ["decrypt"]);
    const data = decode(jwe.ciphertext), encrypted = new Uint8Array(data.length + 16);
    requireValid(data.length <= 384 * 1024);
    encrypted.set(data);
    encrypted.set(decode(jwe.tag, 16), data.length);
    const bytes = new Uint8Array(await crypto.subtle.decrypt({
      name: "AES-GCM", iv: decode(jwe.iv, 12), additionalData: encoder.encode(protectedHeader), tagLength: 128,
    }, key, encrypted));
    try {
      const text = utf8.decode(bytes);
      if (text.startsWith(fileMagic)) {
        const file: ChatFile = JSON.parse(text.slice(fileMagic.length));
        fileData(file);
        return { text: file.caption || file.name, file };
      }
      requireValid(!text.startsWith("\0") && bytes.length <= 16384);
      return { text };
    } finally { bytes.fill(0); }
  } finally { raw.fill(0); }
}
