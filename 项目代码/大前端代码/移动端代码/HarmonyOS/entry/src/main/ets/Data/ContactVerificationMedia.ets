import fs from '@ohos.file.fs';

export interface VerificationFormat { extension: string; mime: string; }

export function verificationFormat(uri: string): VerificationFormat {
  const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
  const buffer = new ArrayBuffer(16);
  try {
    if (fs.readSync(file.fd, buffer) < 12) { throw new Error('CONTACT_VERIFICATION_INVALID'); }
  } finally {
    fs.closeSync(file);
  }
  const bytes = new Uint8Array(buffer);
  if (bytes[0] === 255 && bytes[1] === 216) { return { extension: 'jpg', mime: 'image/jpeg' }; }
  if (bytes[0] === 137 && bytes[1] === 80 && bytes[2] === 78 && bytes[3] === 71) {
    return { extension: 'png', mime: 'image/png' };
  }
  const leading = String.fromCharCode(bytes[0], bytes[1], bytes[2], bytes[3]);
  if (leading === 'GIF8') { return { extension: 'gif', mime: 'image/gif' }; }
  const box = String.fromCharCode(bytes[4], bytes[5], bytes[6], bytes[7]);
  if (box === 'ftyp') {
    const brand = String.fromCharCode(bytes[8], bytes[9], bytes[10], bytes[11]);
    if (brand === 'qt  ') { return { extension: 'mov', mime: 'video/quicktime' }; }
    if (['heic', 'heix', 'mif1', 'msf1', 'hevc'].includes(brand)) {
      return { extension: 'heic', mime: 'image/heic' };
    }
    return { extension: 'mp4', mime: 'video/mp4' };
  }
  throw new Error('CONTACT_VERIFICATION_INVALID');
}
