/**
 * Архив с исходниками: dist/bloxtopia-<version>-source.zip
 * Внутри папка bloxtopia-<version>/, скрипты запуска и инструкция.
 */
import { ZipArchive } from 'archiver';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const pkg = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8'));
const dist = path.join(root, 'dist');
fs.mkdirSync(dist, { recursive: true });

const out = path.join(dist, `bloxtopia-${pkg.version}-source.zip`);
if (fs.existsSync(out)) fs.rmSync(out);

const prefix = `bloxtopia-${pkg.version}`;
const skipDirs = new Set(['node_modules', 'data', 'dist', 'build', '.git', '.github', '.vscode']);
const skipFiles = new Set(['.DS_Store']);
const skipExt = new Set(['.exe', '.log']);

const archive = new ZipArchive({ zlib: { level: 9 } });
const stream = fs.createWriteStream(out);
const done = new Promise((resolve, reject) => {
  stream.on('close', resolve);
  archive.on('error', reject);
});
archive.pipe(stream);

function walk(rel) {
  for (const entry of fs.readdirSync(path.join(root, rel), { withFileTypes: true })) {
    if (entry.name.startsWith('.') && entry.name !== '.gitignore') continue;
    const relPath = path.join(rel, entry.name);
    if (entry.isDirectory()) {
      if (skipDirs.has(entry.name)) continue;
      walk(relPath);
    } else {
      if (skipFiles.has(entry.name) || skipExt.has(path.extname(entry.name).toLowerCase())) continue;
      archive.file(path.join(root, relPath), { name: path.posix.join(prefix, relPath.split(path.sep).join('/')) });
    }
  }
}
walk('.');

archive.file(path.join(root, 'packaging/windows/README-SOURCE.txt'), { name: `${prefix}/КАК-ЗАПУСТИТЬ.txt` });
archive.file(path.join(root, 'packaging/windows/PLAY-node.bat'), { name: `${prefix}/PLAY.bat` });
archive.file(path.join(root, 'packaging/windows/PLAY-node.bat'), { name: `${prefix}/ИГРАТЬ.bat` });

await archive.finalize();
await done;
const size = fs.statSync(out).size;
console.log(`Готово: ${path.relative(root, out)} (${(size / 1024 / 1024).toFixed(2)} МБ)`);
