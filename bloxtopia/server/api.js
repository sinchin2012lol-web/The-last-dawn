// HTTP API: аккаунты, профиль, аватар, каталог мест, лидерборды.
import * as store from './store.js';
import { PLACES, PLACE_BY_ID } from '../shared/places.js';
import { generateLevel } from '../shared/level.js';
import { thumbnail } from './thumbs.js';

const attempts = new Map();

function limiting(ip, key, max, windowMs) {
  const now = Date.now();
  const k = `${ip}:${key}`;
  const list = (attempts.get(k) || []).filter((t) => now - t < windowMs);
  list.push(now);
  attempts.set(k, list);
  return list.length > max;
}

function setCookie(res, token) {
  const maxAge = 60 * 60 * 24 * 30;
  res.setHeader('Set-Cookie', `blox_session=${token}; Path=/; HttpOnly; SameSite=Lax; Max-Age=${maxAge}`);
}

function clearCookie(res) {
  res.setHeader('Set-Cookie', 'blox_session=; Path=/; HttpOnly; SameSite=Lax; Max-Age=0');
}

function placeSummary(place, hub) {
  const level = generateLevel(place.id);
  return {
    id: place.id,
    title: place.title,
    genre: place.genre,
    difficulty: place.difficulty,
    tagline: place.tagline,
    desc: place.desc,
    creator: place.creator,
    theme: place.theme,
    basePlayers: place.basePlayers,
    online: place.basePlayers + hub.onlineCount(place.id),
    live: hub.onlineCount(place.id),
    thumb: `/api/thumb/${place.id}.svg`,
    stats: level.stats
  };
}

export async function handleApi(req, res, url, body, user, token, hub) {
  const ip = req.socket.remoteAddress || 'x';
  const p = url.pathname;

  if (req.method === 'GET' && p === '/api/health') {
    return { status: 200, json: { ok: true, online: hub.totalOnline(), uptime: Math.round(process.uptime()) } };
  }

  if (req.method === 'GET' && p === '/api/places') {
    return {
      status: 200,
      json: {
        places: PLACES.map((place) => placeSummary(place, hub)),
        totalOnline: PLACES.reduce((s, pl) => s + pl.basePlayers, 0) + hub.totalOnline(),
        accounts: store.getUserCount()
      }
    };
  }

  if (req.method === 'POST' && p === '/api/signup') {
    if (limiting(ip, 'signup', 10, 60_000)) return { status: 429, json: { error: 'Слишком много попыток. Подожди минуту.' } };
    try {
      const u = store.createUser(body?.name, body?.password);
      const token = store.createSession(u.id);
      setCookie(res, token);
      return { status: 200, json: { user: store.publicUser(u) } };
    } catch (err) {
      return { status: 400, json: { error: err.message } };
    }
  }

  if (req.method === 'POST' && p === '/api/login') {
    if (limiting(ip, 'login', 20, 60_000)) return { status: 429, json: { error: 'Слишком много попыток. Подожди минуту.' } };
    const u = store.findUser(body?.name);
    if (!u || !store.checkPassword(u, body?.password)) {
      return { status: 400, json: { error: 'Неверное имя или пароль' } };
    }
    const token = store.createSession(u.id);
    setCookie(res, token);
    return { status: 200, json: { user: store.publicUser(u) } };
  }

  if (req.method === 'POST' && p === '/api/logout') {
    if (token) store.destroySession(token);
    clearCookie(res);
    return { status: 200, json: { ok: true } };
  }

  if (req.method === 'GET' && p === '/api/me') {
    return {
      status: 200,
      json: {
        user: user ? store.publicUser(user) : null,
        online: hub.totalOnline(),
        accounts: store.getUserCount()
      }
    };
  }

  if (p === '/api/avatar' && req.method === 'POST') {
    if (!user) return { status: 401, json: { error: 'Нужен аккаунт, чтобы сохранить аватар' } };
    const avatar = store.updateAvatar(user, body?.avatar);
    return { status: 200, json: { avatar, user: store.publicUser(user) } };
  }

  if (req.method === 'GET' && p === '/api/leaderboard') {
    return { status: 200, json: { players: store.leaderboard() } };
  }

  const placeMatch = p.match(/^\/api\/places\/([\w-]+)$/);
  if (req.method === 'GET' && placeMatch) {
    const place = PLACE_BY_ID[placeMatch[1]];
    if (!place) return { status: 404, json: { error: 'Место не найдено' } };
    const level = generateLevel(place.id);
    return {
      status: 200,
      json: {
        place: placeSummary(place, hub),
        trajectory: {
          platforms: level.stats.platforms,
          coins: level.stats.coins,
          checkpoints: level.stats.checkpoints,
          height: level.stats.height
        },
        rooms: hub.roomInfo(place.id),
        bestTimes: store.bestTimes(place.id),
        related: PLACES.filter((x) => x.id !== place.id && x.genre === place.genre)
          .concat(PLACES.filter((x) => x.id !== place.id && x.genre !== place.genre))
          .slice(0, 4)
          .map((x) => placeSummary(x, hub))
      }
    };
  }

  const profileMatch = p.match(/^\/api\/profile\/([^/]+)$/);
  if (req.method === 'GET' && profileMatch) {
    const u = store.findUser(decodeURIComponent(profileMatch[1]));
    if (!u) return { status: 404, json: { error: 'Игрок не найден' } };
    const best = Object.entries(u.stats?.best || {})
      .map(([placeId, ms]) => ({ placeId, title: PLACE_BY_ID[placeId]?.title || placeId, ms }))
      .sort((a, b) => a.ms - b.ms);
    return { status: 200, json: { player: { ...store.publicUser(u), best } } };
  }

  const thumbMatch = p.match(/^\/api\/thumb\/([\w-]+)\.svg$/);
  if (req.method === 'GET' && thumbMatch) {
    const w = Number(url.searchParams.get('w')) || 960;
    const h = Number(url.searchParams.get('h')) || 540;
    const svg = thumbnail(thumbMatch[1], w, h);
    if (!svg) return { status: 404, json: { error: 'Нет превью' } };
    return { status: 200, raw: svg, type: 'image/svg+xml; charset=utf-8', cache: 'public, max-age=3600' };
  }

  return { status: 404, json: { error: 'Неизвестный запрос API' } };
}
