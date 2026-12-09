import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const url = 'https://registry.npmjs.org/@zxing/library/-/library-0.23.0.tgz';
const expected = '6fkkoFwP8CHxl6ugnPsj74PLJgX2iRv5zczGAyt5OBzQgxFhuhF0NCEc4t4OvSr8xAv2MRLlI0Iu9ZGDZQ2urA==';
const response = await fetch(url, { redirect: 'error' });
if (!response.ok) throw new Error('Could not download the pinned ZXing bundle');
const archive = Buffer.from(await response.arrayBuffer());
if (createHash('sha512').update(archive).digest('base64') !== expected) {
  throw new Error('ZXing bundle integrity check failed');
}

const temporary = mkdtempSync(join(tmpdir(), 'bitanon-web-'));
try {
  const packageFile = join(temporary, 'zxing.tgz');
  writeFileSync(packageFile, archive);
  const extract = (path) => execFileSync('tar', ['-xOzf', packageFile, path]);
  writeFileSync('web/zxing.js', extract('package/umd/index.min.js'));
  writeFileSync('web/zxing.LICENSE', extract('package/LICENSE'));
} finally {
  rmSync(temporary, { recursive: true, force: true });
}
