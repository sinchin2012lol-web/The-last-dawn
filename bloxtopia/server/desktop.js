// Запуск игры как отдельного окна-приложения (без вкладок и адресной строки).
// На Windows используем Chromium-браузеры в режиме --app, иначе — обычный браузер.
import { existsSync } from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';

function candidates() {
  const pf = process.env['PROGRAMFILES'] || 'C:\\Program Files';
  const pf86 = process.env['PROGRAMFILES(X86)'] || 'C:\\Program Files (x86)';
  const local = process.env['LOCALAPPDATA'] || '';
  return [
    path.join(pf86, 'Microsoft', 'Edge', 'Application', 'msedge.exe'),
    path.join(pf, 'Microsoft', 'Edge', 'Application', 'msedge.exe'),
    path.join(pf, 'Google', 'Chrome', 'Application', 'chrome.exe'),
    path.join(pf86, 'Google', 'Chrome', 'Application', 'chrome.exe'),
    path.join(local, 'Google', 'Chrome', 'Application', 'chrome.exe'),
    path.join(pf, 'BraveSoftware', 'Brave-Browser', 'Application', 'brave.exe'),
    path.join(local, 'Yandex', 'YandexBrowser', 'Application', 'browser.exe'),
    path.join(local, 'Programs', 'Opera', 'opera.exe'),
  ];
}

function openDefault(url) {
  const [cmd, args] =
    process.platform === 'win32'
      ? ['cmd', ['/c', 'start', '', url]]
      : process.platform === 'darwin'
        ? ['open', [url]]
        : ['xdg-open', [url]];
  try {
    const child = spawn(cmd, args, { detached: true, stdio: 'ignore', windowsHide: true });
    child.on('error', () => {});
    child.unref();
  } catch {}
}

/** Открывает BLOXTOPIA отдельным окном приложения. */
export function openAppWindow(url) {
  if (process.env.BLOX_NO_BROWSER === '1') return;
  if (process.env.BLOX_BROWSER === '1') return openDefault(url);
  if (process.platform !== 'win32') return openDefault(url);
  const exe = candidates().find((p) => p && existsSync(p));
  if (!exe) return openDefault(url);
  const args = [
    `--app=${url}`,
    '--start-maximized',
    '--window-size=1440,900',
    '--no-first-run',
    '--no-default-browser-check',
  ];
  try {
    const child = spawn(exe, args, { detached: true, stdio: 'ignore', windowsHide: false });
    child.on('error', () => openDefault(url));
    child.unref();
  } catch {
    openDefault(url);
  }
}
