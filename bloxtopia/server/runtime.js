// Определение окружения: обычный запуск, pkg-бинарник или Node SEA (.exe).
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const isPkg = typeof process.pkg !== 'undefined';

export const sea = (() => {
  try {
    const mod = typeof process.getBuiltinModule === 'function' ? process.getBuiltinModule('node:sea') : null;
    return mod && mod.isSea && mod.isSea() ? mod : null;
  } catch {
    return null;
  }
})();

export const isPackaged = isPkg || Boolean(sea);

function moduleDir() {
  if (typeof __dirname === 'string') return __dirname;
  try {
    return path.dirname(fileURLToPath(import.meta.url));
  } catch {
    return process.cwd();
  }
}

export const BASE_DIR = moduleDir();

export function dataDir() {
  if (process.env.BLOX_DATA_DIR) return process.env.BLOX_DATA_DIR;
  if (isPackaged) return path.join(path.dirname(process.execPath), 'bloxtopia-data');
  return path.join(BASE_DIR, '..', 'data');
}

let cachedRoot = null;

/** Папка с public/shared/node_modules для отдачи статики. */
export function assetRoot() {
  if (cachedRoot) return cachedRoot;
  cachedRoot = sea ? extractSeaAssets() : path.join(BASE_DIR, '..');
  return cachedRoot;
}

function extractSeaAssets() {
  const manifest = JSON.parse(sea.getAsset('assets.json', 'utf8'));
  const dir = path.join(os.tmpdir(), `bloxtopia-${manifest.version}`);
  const ready = path.join(dir, '.ready');
  if (!fs.existsSync(ready)) {
    fs.rmSync(dir, { recursive: true, force: true });
    for (const [rel, b64] of Object.entries(manifest.files)) {
      const full = path.join(dir, rel);
      fs.mkdirSync(path.dirname(full), { recursive: true });
      fs.writeFileSync(full, Buffer.from(b64, 'base64'));
    }
    fs.writeFileSync(ready, new Date().toISOString());
  }
  return dir;
}
