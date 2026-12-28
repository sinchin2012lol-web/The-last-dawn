/**
 * Собирает одиночный исполняемый файл через Node SEA (Single Executable Application).
 *
 * Примеры:
 *   node scripts/build-exe.mjs --node /path/to/node.exe --out dist/BLOXTOPIA.exe
 *   node scripts/build-exe.mjs --node /path/to/node --gen /path/to/node --out dist/bloxtopia-linux
 *
 * --node  бинарник Node, который станет основой .exe (та же версия, что и в --gen)
 * --gen   Node для генерации SEA-блоба (по умолчанию совпадает с --node)
 */
import { spawnSync } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const args = process.argv.slice(2);
const arg = (name, fallback) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 ? args[i + 1] : fallback;
};

const nodeBin = arg('node', process.env.SEA_NODE_BIN);
const genBin = arg('gen', process.env.SEA_GEN_NODE || nodeBin);
const outFile = path.resolve(root, arg('out', 'dist/BLOXTOPIA.exe'));
if (!nodeBin) {
  console.error('Укажи бинарник Node: --node /path/to/node(.exe)');
  process.exit(1);
}

const buildDir = path.join(root, 'build');
fs.mkdirSync(buildDir, { recursive: true });
fs.mkdirSync(path.dirname(outFile), { recursive: true });

// 1. Сервер одним CommonJS-файлом
console.log('· собираю сервер (esbuild)');
const esbuild = await import('esbuild');
await esbuild.build({
  entryPoints: [path.join(root, 'server/index.js')],
  outfile: path.join(buildDir, 'server.cjs'),
  bundle: true,
  platform: 'node',
  format: 'cjs',
  target: 'node20',
  external: ['bufferutil', 'utf-8-validate'],
  logLevel: 'warning'
});
fs.writeFileSync(path.join(buildDir, 'package.json'), JSON.stringify({ type: 'commonjs' }) + '\n');

// 2. Ассеты внутрь блоба
console.log('· собираю ассеты');
const assetDirs = ['public', 'shared'];
const assetFiles = ['node_modules/three/build/three.module.js'];
const walk = (rel) => {
  const full = path.join(root, rel);
  if (!fs.existsSync(full)) return;
  const stat = fs.statSync(full);
  if (stat.isDirectory()) {
    for (const name of fs.readdirSync(full)) walk(path.join(rel, name));
  } else {
    assetFiles.push(rel);
  }
};
for (const dir of assetDirs) walk(dir);

const hash = crypto.createHash('sha1');
const files = {};
for (const rel of assetFiles) {
  const data = fs.readFileSync(path.join(root, rel));
  hash.update(rel).update(data);
  files[rel.split(path.sep).join('/')] = data.toString('base64');
}
const manifest = { version: hash.digest('hex').slice(0, 16), files };
fs.writeFileSync(path.join(buildDir, 'sea-assets.json'), JSON.stringify(manifest));

const seaConfig = {
  main: path.join(buildDir, 'server.cjs'),
  output: path.join(buildDir, 'sea-prep.blob'),
  disableExperimentalSEAWarning: true,
  assets: { 'assets.json': path.join(buildDir, 'sea-assets.json') }
};
fs.writeFileSync(path.join(buildDir, 'sea-config.json'), JSON.stringify(seaConfig, null, 2));

// 3. SEA-блоб той же версией Node
console.log('· генерирую SEA-блоб');
const blob = spawnSync(genBin, ['--experimental-sea-config', path.join(buildDir, 'sea-config.json')], { stdio: 'inherit' });
if (blob.status !== 0) process.exit(blob.status ?? 1);

// 4. Копия Node + снятие подписи PE + инъекция
console.log('· собираю исполняемый файл');
fs.copyFileSync(nodeBin, outFile);
const isWindows = /\.exe$/i.test(outFile) || fs.readFileSync(outFile).subarray(0, 2).toString() === 'MZ';
if (isWindows) stripPeSignature(outFile);

const postject = path.join(root, 'node_modules', '.bin', process.platform === 'win32' ? 'postject.cmd' : 'postject');
const inject = spawnSync(
  fs.existsSync(postject) ? postject : 'npx',
  fs.existsSync(postject)
    ? [outFile, 'NODE_SEA_BLOB', path.join(buildDir, 'sea-prep.blob'), '--sentinel-fuse', 'NODE_SEA_FUSE_fce680ab2cc467b6e072b8b5df1996b2']
    : ['postject', outFile, 'NODE_SEA_BLOB', path.join(buildDir, 'sea-prep.blob'), '--sentinel-fuse', 'NODE_SEA_FUSE_fce680ab2cc467b6e072b8b5df1996b2'],
  { stdio: 'inherit', cwd: root }
);
if (inject.status !== 0) process.exit(inject.status ?? 1);
if (!isWindows) fs.chmodSync(outFile, 0o755);

const size = fs.statSync(outFile).size;
console.log(`Готово: ${path.relative(root, outFile)} (${(size / 1024 / 1024).toFixed(1)} МБ)`);

/** Убирает подпись Authenticode: правим каталог сертификатов в PE-заголовке. */
function stripPeSignature(file) {
  const buf = fs.readFileSync(file);
  if (buf.subarray(0, 2).toString() !== 'MZ') return;
  const peOff = buf.readUInt32LE(0x3c);
  if (buf.readUInt32LE(peOff) !== 0x00004550) return;
  const optOff = peOff + 24;
  const magic = buf.readUInt16LE(optOff);
  const dirOff = optOff + (magic === 0x20b ? 112 : 96);
  const certEntry = dirOff + 8 * 4;
  buf.writeUInt32LE(0, certEntry);
  buf.writeUInt32LE(0, certEntry + 4);
  buf.writeUInt32LE(0, optOff + 64); // checksum
  fs.writeFileSync(file, buf);
}
