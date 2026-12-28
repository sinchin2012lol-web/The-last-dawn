/**
 * Собирает архив с исходниками для GitHub Releases: dist/bloxtopia-<version>-source.zip
 * Требует системный zip (есть в Linux/macOS и Git Bash на Windows).
 */
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const pkg = JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8'));
const out = path.join(root, 'dist', `bloxtopia-${pkg.version}-source.zip`);
fs.mkdirSync(path.dirname(out), { recursive: true });
if (fs.existsSync(out)) fs.rmSync(out);

const res = spawnSync('zip', ['-r', '-q', out, '.', '-x', 'node_modules/*', 'data/*', 'dist/*', 'build/*', '.git/*'], {
  cwd: root,
  stdio: 'inherit'
});
if (res.error) {
  console.error('Не найден zip. Поставь его (apt install zip) или собери архив вручную.');
  process.exit(1);
}
if (res.status !== 0) process.exit(res.status ?? 1);
console.log(`Готово: ${path.relative(root, out)} (${(fs.statSync(out).size / 1024 / 1024).toFixed(2)} МБ)`);
