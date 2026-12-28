// BLOXTOPIA — сервер: статика, HTTP API, WebSocket мультиплеер.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { WebSocketServer } from 'ws';
import * as store from './store.js';
import { Hub } from './rooms.js';
import { handleApi } from './api.js';
import { assetRoot, dataDir, isPackaged } from './runtime.js';
import { openAppWindow } from './desktop.js';

const ROOT = assetRoot();
const PUBLIC = path.join(ROOT, 'public');
const SHARED = path.join(ROOT, 'shared');
const PORT = Number(process.env.PORT || 3000);
const HOST = '0.0.0.0';

// Если что-то сломалось при запуске, окно консоли не должно молча закрыться.
function fatal(err) {
  const text = `BLOXTOPIA не смогла запуститься.\n\n${(err && (err.stack || err.message)) || err}\n`;
  console.error(text);
  try {
    fs.writeFileSync(path.join(dataDir(), 'BLOXTOPIA-ошибка.txt'), text);
  } catch {}
  console.error('Нажми Enter, чтобы закрыть это окно (или закрой его крестиком).');
  try {
    process.stdin.resume();
    process.stdin.once('data', () => process.exit(1));
    setTimeout(() => process.exit(1), 300000);
  } catch {
    process.exit(1);
  }
}
process.on('uncaughtException', (err) => {
  try {
    store.flush();
  } catch {}
  fatal(err);
});
process.on('unhandledRejection', (err) => {
  try {
    store.flush();
  } catch {}
  fatal(err);
});

store.load();
store.pruneSessions();
const hub = new Hub();

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
  '.txt': 'text/plain; charset=utf-8'
};

function cookieValue(req, name) {
  const raw = req.headers.cookie || '';
  for (const part of raw.split(';')) {
    const idx = part.indexOf('=');
    if (idx === -1) continue;
    if (part.slice(0, idx).trim() === name) return decodeURIComponent(part.slice(idx + 1).trim());
  }
  return null;
}

function firstHeader(req, name) {
  const raw = req.headers[name];
  return String(Array.isArray(raw) ? raw[0] : raw || '')
    .split(',')[0]
    .trim()
    .toLowerCase();
}

function requestHost(req) {
  return firstHeader(req, 'x-forwarded-host') || firstHeader(req, 'host');
}

/**
 * Проверка источника для POST и WebSocket.
 * За прокси (превью, туннели) Host может отличаться от Origin, поэтому
 * смотрим ещё и x-forwarded-host и разрешаем локальные/превью-домены.
 */
function isAllowedOrigin(req) {
  const origin = req.headers.origin;
  if (!origin) return true;
  // iframe с sandbox присылает Origin: null — cookie там всё равно нет
  if (origin === 'null') return true;
  let parsed;
  try {
    parsed = new URL(origin);
  } catch {
    return false;
  }
  const host = requestHost(req);
  if (parsed.host.toLowerCase() === host) return true;
  const fwd = firstHeader(req, 'x-forwarded-host');
  if (fwd && parsed.host.toLowerCase() === fwd) return true;
  const name = parsed.hostname.toLowerCase();
  if (name === 'localhost' || name === '127.0.0.1' || name === '::1' || name === '[::1]') return true;
  if (name.endsWith('.e2b.app') || name.endsWith('.arena.ai') || name.endsWith('.arena.dev')) return true;
  return false;
}

function send(res, status, body, headers = {}) {
  res.writeHead(status, {
    'X-Content-Type-Options': 'nosniff',
    'Referrer-Policy': 'same-origin',
    ...headers
  });
  res.end(body);
}

function sendJson(res, status, obj) {
  send(res, status, JSON.stringify(obj), { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
}

function readBody(req, limit = 64 * 1024) {
  return new Promise((resolve, reject) => {
    let size = 0;
    const chunks = [];
    req.on('data', (c) => {
      size += c.length;
      if (size > limit) {
        chunks.length = 0;
        req.pause();
        reject(new Error('Слишком большой запрос'));
        return;
      }
      chunks.push(c);
    });
    req.on('end', () => {
      if (!chunks.length) return resolve(null);
      try {
        resolve(JSON.parse(Buffer.concat(chunks).toString('utf8')));
      } catch {
        resolve(null);
      }
    });
    req.on('error', reject);
  });
}

function safeJoin(base, target) {
  const full = path.normalize(path.join(base, target));
  if (!full.startsWith(base + path.sep) && full !== base) return null;
  return full;
}

function serveFile(res, file, cache = 'no-cache') {
  fs.readFile(file, (err, data) => {
    if (err) return send(res, 404, 'Не найдено', { 'Content-Type': 'text/plain; charset=utf-8' });
    send(res, 200, data, {
      'Content-Type': MIME[path.extname(file).toLowerCase()] || 'application/octet-stream',
      'Cache-Control': cache
    });
  });
}

const server = http.createServer(async (req, res) => {
  let url;
  try {
    url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  } catch {
    return send(res, 400, 'Bad request');
  }
  const p = decodeURIComponent(url.pathname);

  // CORS: приложение обычно живёт на том же хосте, но за превью-прокси
  // источник может отличаться — разрешаем проверенным источникам с cookie.
  if (req.headers.origin && isAllowedOrigin(req)) {
    res.setHeader('Access-Control-Allow-Origin', req.headers.origin);
    res.setHeader('Access-Control-Allow-Credentials', 'true');
    res.setHeader('Vary', 'Origin');
  }
  if (req.method === 'OPTIONS') {
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
    res.setHeader('Access-Control-Max-Age', '86400');
    return send(res, 204, '');
  }

  // Защита от межсайтовых POST
  if (req.method !== 'GET' && req.method !== 'HEAD' && !isAllowedOrigin(req)) {
    return sendJson(res, 403, { error: 'Запрос с чужого сайта отклонён' });
  }

  if (p === '/api/health') {
    return sendJson(res, 200, { ok: true, online: hub.totalOnline(), uptime: Math.round(process.uptime()) });
  }

  if (p.startsWith('/api/')) {
    const token = cookieValue(req, 'blox_session');
    const user = store.userByToken(token);
    let body = null;
    if (req.method === 'POST' || req.method === 'PUT' || req.method === 'PATCH') {
      try {
        body = await readBody(req);
      } catch {
        return sendJson(res, 413, { error: 'Слишком большой запрос' });
      }
    }
    try {
      const result = await handleApi(req, res, url, body, user, token, hub);
      if (result.raw !== undefined) {
        return send(res, result.status, result.raw, {
          'Content-Type': result.type || 'text/plain; charset=utf-8',
          'Cache-Control': result.cache || 'no-store'
        });
      }
      return sendJson(res, result.status, result.json);
    } catch (err) {
      console.error('[api]', err);
      return sendJson(res, 500, { error: 'Внутренняя ошибка сервера' });
    }
  }

  if (p === '/vendor/three.module.js') {
    return serveFile(res, path.join(ROOT, 'node_modules', 'three', 'build', 'three.module.js'), 'public, max-age=86400');
  }

  if (p.startsWith('/vendor/')) {
    const file = safeJoin(path.join(ROOT, 'public'), p.slice(1));
    if (!file) return send(res, 403, 'Нет доступа');
    return serveFile(res, file, 'public, max-age=86400');
  }

  if (p.startsWith('/shared/')) {
    const file = safeJoin(SHARED, p.slice('/shared/'.length));
    if (!file) return send(res, 403, 'Нет доступа');
    return serveFile(res, file);
  }

  if (p === '/' || p === '/index.html') {
    return serveFile(res, path.join(PUBLIC, 'index.html'));
  }

  if (path.extname(p)) {
    const file = safeJoin(PUBLIC, p.slice(1));
    if (!file) return send(res, 403, 'Нет доступа');
    return serveFile(res, file, p.startsWith('/assets/') ? 'public, max-age=3600' : 'no-cache');
  }

  // SPA-фолбэк
  return serveFile(res, path.join(PUBLIC, 'index.html'));
});

const wss = new WebSocketServer({ noServer: true });
const HELLO_TIMEOUT = 12_000;

server.on('upgrade', (req, socket, head) => {
  let url;
  try {
    url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  } catch {
    return socket.destroy();
  }
  if (url.pathname !== '/ws') return socket.destroy();
  if (!isAllowedOrigin(req)) return socket.destroy();
  const token = cookieValue(req, 'blox_session');
  const user = store.userByToken(token);
  req.bloxUser = user;
  wss.handleUpgrade(req, socket, head, (ws) => wss.emit('connection', ws, req));
});

wss.on('connection', (ws, req) => {
  const user = req.bloxUser || null;
  let joined = false;
  const timer = setTimeout(() => {
    if (!joined) {
      try {
        ws.send(JSON.stringify({ t: 'error', message: 'Не пришло приветствие' }));
      } catch {}
      ws.close();
    }
  }, HELLO_TIMEOUT);

  const hello = (raw) => {
    if (joined) return;
    let msg;
    try {
      msg = JSON.parse(raw);
    } catch {
      return;
    }
    if (!msg || msg.t !== 'hello') return;
    joined = true;
    clearTimeout(timer);
    ws.off('message', hello);
    hub.join(ws, String(msg.placeId || ''), user, msg.name, msg.avatar);
  };

  ws.on('message', hello);
  ws.on('close', () => clearTimeout(timer));
});

let portAttempts = 0;
server.on('error', (err) => {
  // Порт занят (например, уже запущен второй экземпляр) — пробуем следующие.
  if (err.code === 'EADDRINUSE' && !process.env.PORT && portAttempts < 5) {
    portAttempts += 1;
    server.listen(PORT + portAttempts, HOST);
    return;
  }
  console.error('Не удалось запустить сервер:', err.message);
  process.exit(1);
});

// Второй запуск .exe не поднимает ещё один сервер, а просто открывает окно игры.
async function findRunning() {
  for (let p = PORT; p <= PORT + 5; p += 1) {
    try {
      const res = await fetch(`http://127.0.0.1:${p}/api/health`, { signal: AbortSignal.timeout(400) });
      if (!res.ok) continue;
      const info = await res.json();
      if (info && info.ok) return `http://localhost:${p}`;
    } catch {}
  }
  return null;
}

async function start() {
  if (isPackaged && process.env.BLOX_NO_BROWSER !== '1') {
    const running = await findRunning();
    if (running) {
      console.log(`BLOXTOPIA уже запущена: ${running}`);
      console.log('Открываю окно игры. Это окно консоли можно закрыть.');
      openAppWindow(running);
      setTimeout(() => process.exit(0), 800);
      return;
    }
  }

  server.listen(PORT, HOST, () => {
  const url = `http://localhost:${server.address().port}`;
  console.log('');
  console.log('  BLOXTOPIA запущена!');
  console.log(`  Адрес: ${url}`);
  console.log('');
  console.log('  Не закрывай это окно, пока играешь: в нём работает сервер.');
  console.log('  Окно игры откроется автоматически (если нет — открой адрес выше в браузере).');
  console.log('');
    if (isPackaged || process.env.BLOX_OPEN === '1') openAppWindow(url);
  });
}

start();

// Сохраняем базу при любом способе выхода, чтобы аккаунты не терялись.
process.on('SIGINT', () => {
  store.flush();
  process.exit(0);
});
process.on('SIGTERM', () => {
  store.flush();
  process.exit(0);
});
process.on('exit', () => {
  try {
    store.flush();
  } catch {}
});
process.on('SIGHUP', () => {
  store.flush();
  process.exit(0);
});
setInterval(() => store.flush(), 2000).unref?.();
