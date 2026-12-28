// BLOXTOPIA — сервер: статика, HTTP API, WebSocket мультиплеер.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { WebSocketServer } from 'ws';
import * as store from './store.js';
import { Hub } from './rooms.js';
import { handleApi } from './api.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.join(__dirname, '..');
const PUBLIC = path.join(ROOT, 'public');
const SHARED = path.join(ROOT, 'shared');
const PORT = Number(process.env.PORT || 3000);
const HOST = '0.0.0.0';

store.load();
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
        reject(new Error('Слишком большой запрос'));
        req.destroy();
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

  // Защита от межсайтовых POST
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    const origin = req.headers.origin;
    if (origin) {
      try {
        if (new URL(origin).host !== req.headers.host) return sendJson(res, 403, { error: 'Чужой origin' });
      } catch {
        return sendJson(res, 403, { error: 'Чужой origin' });
      }
    }
  }

  if (p.startsWith('/api/')) {
    const token = cookieValue(req, 'blox_session');
    const user = store.userByToken(token);
    let body = null;
    if (req.method === 'POST') {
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
  const origin = req.headers.origin;
  if (origin) {
    try {
      if (new URL(origin).host !== req.headers.host) return socket.destroy();
    } catch {
      return socket.destroy();
    }
  }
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

server.listen(PORT, HOST, () => {
  console.log(`BLOXTOPIA запущена: http://localhost:${PORT}`);
});

process.on('SIGINT', () => {
  store.flush();
  process.exit(0);
});
process.on('SIGTERM', () => {
  store.flush();
  process.exit(0);
});
