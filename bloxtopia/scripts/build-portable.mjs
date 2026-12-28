/**
 * Портативный архив для Windows: внутри сам BLOXTOPIA.exe, ИГРАТЬ.bat и инструкция.
 * Собирается после build:exe, поэтому .exe должен уже лежать в dist/.
 */
import { ZipArchive } from 'archiver';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const pkg = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8'));
const dist = path.join(root, 'dist');
const exeName = process.env.EXE_NAME || 'BLOXTOPIA-Windows.exe';
const exe = path.join(dist, exeName);
if (!fs.existsSync(exe)) {
  console.error(`Нет ${path.relative(root, exe)} — сначала собери .exe (npm run build:exe).`);
  process.exit(1);
}

const out = path.join(dist, process.env.ZIP_NAME || 'BLOXTOPIA-Windows.zip');
if (fs.existsSync(out)) fs.rmSync(out);

const archive = new ZipArchive({ zlib: { level: 9 } });
const stream = fs.createWriteStream(out);
const done = new Promise((resolve, reject) => {
  stream.on('close', resolve);
  archive.on('error', reject);
});
archive.pipe(stream);
archive.file(exe, { name: 'BLOXTOPIA.exe' });
archive.file(path.join(root, 'packaging/windows/PLAY.bat'), { name: 'PLAY.bat' });
archive.file(path.join(root, 'packaging/windows/PLAY.bat'), { name: 'ИГРАТЬ.bat' });
archive.file(path.join(root, 'packaging/windows/README-PORTABLE.txt'), { name: 'КАК-ЗАПУСТИТЬ.txt' });
await archive.finalize();
await done;
const size = fs.statSync(out).size;
console.log(`Готово: ${path.relative(root, out)} (${(size / 1024 / 1024).toFixed(1)} МБ)`);
