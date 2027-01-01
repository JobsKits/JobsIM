// AvatarMP4.ets
// JobsIM
// Created by Jobs on 2026年12月12日，星期六.

// Rebuild a non-fragmented ISO BMFF with only the video samples, including when audio and video share an mdat.
interface Box { kind: string; start: number; data: number; end: number; }

function invalid(): never { throw new Error('AVATAR_FORMAT'); }
function boxes(view: DataView, start: number, end: number): Box[] {
  const found: Box[] = [];
  while (start < end) {
    if (end - start < 8) { invalid(); }
    let size = view.getUint32(start), header = 8;
    const kind = view.getUint32(start + 4);
    if (size === 1) {
      if (end - start < 16 || view.getUint32(start + 8) !== 0) { invalid(); }
      size = view.getUint32(start + 12); header = 16;
    } else if (size === 0) { size = end - start; }
    if (size < header || size > end - start || found.length > 65536) { invalid(); }
    found.push({ kind: String.fromCharCode(kind >>> 24, (kind >>> 16) & 255, (kind >>> 8) & 255, kind & 255),
      start: start, data: start + header, end: start + size });
    start += size;
  }
  return found;
}
function one(items: Box[], kind: string): Box {
  const matches = items.filter((box: Box) => box.kind === kind);
  if (matches.length !== 1) { invalid(); }
  return matches[0];
}
function sub(view: DataView, parent: Box, kind: string): Box {
  return one(boxes(view, parent.data, parent.end), kind);
}
function table(view: DataView, box: Box, width: number): number {
  if (box.end - box.data < 8) { invalid(); }
  const count = view.getUint32(box.data + 4);
  if (!count || count > 1000000 || box.end - box.data !== count * width + 8) { invalid(); }
  return count;
}
function header(target: DataView, offset: number, size: number, name: string): void {
  target.setUint32(offset, size);
  for (let i = 0; i < 4; i++) { target.setUint8(offset + 4 + i, name.charCodeAt(i)); }
}
interface Chunk { offset: number; size: number; }

export function silentAvatarMP4(input: ArrayBuffer): ArrayBuffer {
  const view = new DataView(input);
  const source = new Uint8Array(input);
  const root = boxes(view, 0, input.byteLength);
  if (root.some((box: Box) => box.kind === 'moof')) { invalid(); }
  const ftyp = one(root, 'ftyp'), moov = one(root, 'moov');
  const media = root.filter((box: Box) => box.kind === 'mdat');
  const children = boxes(view, moov.data, moov.end);
  const mvhd = one(children, 'mvhd');
  const videos = children.filter((box: Box) => {
    if (box.kind !== 'trak') { return false; }
    const handler = sub(view, sub(view, box, 'mdia'), 'hdlr');
    return handler.end - handler.data >= 12 && view.getUint32(handler.data + 8) === 0x76696465;
  });
  if (videos.length !== 1) { invalid(); }
  const trak = videos[0];
  const stbl = sub(view, sub(view, sub(view, trak, 'mdia'), 'minf'), 'stbl');
  const sample = boxes(view, stbl.data, stbl.end);
  const offsets = sample.filter((box: Box) => box.kind === 'stco' || box.kind === 'co64');
  if (offsets.length !== 1) { invalid(); }
  const index = offsets[0], step = index.kind === 'stco' ? 4 : 8;
  const nchunks = table(view, index, step);
  const layout = one(sample, 'stsc'), nruns = table(view, layout, 12);
  const lengths = one(sample, 'stsz');
  if (lengths.end - lengths.data < 12) { invalid(); }
  const fixed = view.getUint32(lengths.data + 4), nsamples = view.getUint32(lengths.data + 8);
  if (!nsamples || nsamples > 1000000 || lengths.end - lengths.data !== 12 + (fixed ? 0 : 4 * nsamples) ||
      view.getUint32(layout.data + 8) !== 1) { invalid(); }
  const chunks: Chunk[] = [];
  let run = 0, used = 0, payload = 0;
  for (let i = 0; i < nchunks; i++) {
    const number = i + 1;
    if (run + 1 < nruns && view.getUint32(layout.data + 8 + (run + 1) * 12) === number) { run++; }
    const count = view.getUint32(layout.data + 12 + run * 12);
    if (count < 1 || count > nsamples - used) { invalid(); }
    let size = fixed * count;
    if (!fixed) {
      for (let j = 0; j < count; j++) { size += view.getUint32(lengths.data + 12 + (used + j) * 4); }
    }
    used += count;
    const position = index.data + 8 + i * step;
    if (step === 8 && view.getUint32(position) !== 0) { invalid(); }
    const offset = view.getUint32(position + step - 4);
    if (!size || !media.some((box: Box) => offset >= box.data && offset + size <= box.end)) { invalid(); }
    payload += size;
    if (payload > input.byteLength) { invalid(); }
    chunks.push({ offset: offset, size: size });
  }
  if (used !== nsamples || run !== nruns - 1) { invalid(); }
  const fsize = ftyp.end - ftyp.start, vsize = trak.end - trak.start, hsize = mvhd.end - mvhd.start;
  const mdat = fsize, moovStart = mdat + 8 + payload, trackStart = moovStart + 8 + hsize;
  const result = new Uint8Array(trackStart + vsize);
  const target = new DataView(result.buffer);
  result.set(source.subarray(ftyp.start, ftyp.end), 0);
  header(target, mdat, 8 + payload, 'mdat');
  header(target, moovStart, 8 + hsize + vsize, 'moov');
  result.set(source.subarray(mvhd.start, mvhd.end), moovStart + 8);
  result.set(source.subarray(trak.start, trak.end), trackStart);
  let dest = mdat + 8;
  for (let i = 0; i < chunks.length; i++) {
    const chunk = chunks[i];
    result.set(source.subarray(chunk.offset, chunk.offset + chunk.size), dest);
    target.setUint32(trackStart + (index.data - trak.start) + 8 + i * step + step - 4, dest);
    dest += chunk.size;
  }
  return result.buffer;
}
