// Prepares the files the web build serves but the repository doesn't hold:
// the pinned ZXing scanner and offline copies of the fallback fonts the
// Flutter web engine would otherwise fetch from Google.
//
// Run it from the project root before `flutter build web`:
//   node tool/prepare_web.mjs
// After a Flutter upgrade changes the font list, record the new fonts with:
//   node tool/prepare_web.mjs --update-fonts
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { gunzipSync } from 'node:zlib';

const sha512 = (bytes) => createHash('sha512').update(bytes).digest('base64');
const sha256 = (bytes) => createHash('sha256').update(bytes).digest('hex');

async function download(url) {
  const response = await fetch(url, { redirect: 'error' });
  if (!response.ok) throw new Error(`Could not download ${url}`);
  return Buffer.from(await response.arrayBuffer());
}

/// The files in a gzipped tar archive, by path.
function untar(gzipped) {
  const tar = gunzipSync(gzipped);
  const files = new Map();
  for (let at = 0; at + 512 <= tar.length; ) {
    const header = tar.subarray(at, at + 512);
    if (header.every((byte) => byte === 0)) break;
    const text = (from, to) => header.toString('utf8', from, to).replace(/\0.*$/s, '');
    const prefix = text(345, 500);
    const name = prefix ? `${prefix}/${text(0, 100)}` : text(0, 100);
    const size = parseInt(text(124, 136).trim() || '0', 8);
    files.set(name, tar.subarray(at + 512, at + 512 + size));
    at += 512 + Math.ceil(size / 512) * 512;
  }
  return files;
}

async function prepareScanner() {
  const url = 'https://registry.npmjs.org/@zxing/library/-/library-0.23.0.tgz';
  const expected =
    '6fkkoFwP8CHxl6ugnPsj74PLJgX2iRv5zczGAyt5OBzQgxFhuhF0NCEc4t4OvSr8xAv2MRLlI0Iu9ZGDZQ2urA==';
  const archive = await download(url);
  if (sha512(archive) !== expected) throw new Error('ZXing bundle integrity check failed');
  const files = untar(archive);
  writeFileSync('web/zxing.js', files.get('package/umd/index.min.js'));
  writeFileSync('web/zxing.LICENSE', files.get('package/LICENSE'));
}

/// The font paths the installed Flutter web engine asks for: its default
/// font and the fallback fonts.
function engineFonts() {
  let root = process.env.FLUTTER_ROOT;
  if (!root) {
    const out = execFileSync('flutter', ['--version', '--machine'], { shell: true }).toString();
    root = JSON.parse(out.slice(out.indexOf('{'))).flutterRoot;
  }
  const engine = join(root, 'bin/cache/flutter_web_sdk/lib/_engine/engine');
  const source = ['font_fallback_data.dart', 'canvaskit/fonts.dart']
    .map((file) => readFileSync(join(engine, file), 'utf8'))
    .join('\n');
  const paths = [...source.matchAll(/['}]([a-z0-9]+\/v\d+\/[^']+\.(?:ttf|woff2?|otf))'/g)];
  return [...new Set(paths.map((match) => match[1]))].sort();
}

async function prepareFonts(update) {
  const lockFile = 'tool/web_fonts.lock';
  const lock = new Map();
  for (const line of readFileSync(lockFile, 'utf8').split('\n')) {
    const [hash, path] = line.trim().split(/\s+/);
    if (hash && path && !hash.startsWith('#')) lock.set(path, hash);
  }
  const wanted = engineFonts();
  const unknown = wanted.filter((path) => !lock.has(path));
  if (unknown.length && !update) {
    throw new Error(
      `${unknown.length} fallback fonts are not in ${lockFile}. ` +
        'Run node tool/prepare_web.mjs --update-fonts after a Flutter upgrade.',
    );
  }
  const next = new Map();
  let bytes = 0;
  const queue = [...wanted];
  const worker = async () => {
    for (let path; (path = queue.shift()); ) {
      const file = join('web/fallback-fonts', path);
      let data = existsSync(file) ? readFileSync(file) : null;
      if (!data || sha256(data) !== lock.get(path)) {
        data = await download(`https://fonts.gstatic.com/s/${path}`);
        mkdirSync(dirname(file), { recursive: true });
      }
      const hash = sha256(data);
      if (lock.has(path) && hash !== lock.get(path)) {
        throw new Error(`Fallback font ${path} failed its integrity check`);
      }
      writeFileSync(file, data);
      next.set(path, hash);
      bytes += data.length;
    }
  };
  await Promise.all(Array.from({ length: 12 }, worker));
  if (update) {
    const lines = [...next].sort(([a], [b]) => a.localeCompare(b)).map(([p, h]) => `${h} ${p}`);
    writeFileSync(
      lockFile,
      '# SHA-256 of each fallback font the web build serves. ' +
        'Written by node tool/prepare_web.mjs --update-fonts.\n' +
        lines.join('\n') +
        '\n',
    );
  }
  console.log(`Fallback fonts: ${next.size} files, ${(bytes / 1048576).toFixed(1)} MiB`);
}

await prepareScanner();
await prepareFonts(process.argv.includes('--update-fonts'));
