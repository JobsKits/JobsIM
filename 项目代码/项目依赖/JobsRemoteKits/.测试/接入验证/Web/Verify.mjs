import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { checkConsent } from './Consent.mjs';

const bytes = await readFile(new URL('../../../项目代码/Core/Dist/remote.wasm', import.meta.url));
for (const approved of [false, true]) {
  assert.equal(await checkConsent(bytes, approved), true);
}
console.log('JobsRemoteKits Web consent OK');
