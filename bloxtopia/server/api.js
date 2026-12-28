// HTTP API: аккаунты, профиль, аватар, каталог мест, лидерборды.
import * as store from './store.js';
import { levelFromPlace } from '../shared/level.js';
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
  const level = levelFromPlace(place);
  const custom = Array.isArray(place.blocks);
  const live = hub.onlineCount(place.id);
  return {
    id: place.id,
    title: place.title,
    genre: place.genre,
    difficulty: place.difficulty,
    tagline: custom ? (place.desc || 'Мир, собранный игроком').split('.')[0] : place.tagline,
    desc: place.desc || '',
    creator: custom ? place.authorName : place.creator,
    author: custom ? place.authorName : place.creator,
    authorId: place.authorId || null,
    custom,
    theme: place.theme,
    mode: place.mode || 'obby',
    laps: (place.mode === 'race' ? 3 : 0),
    // Настоящее число игроков: сколько людей прямо сейчас в комнатах этого мира.
    online: live,
    live,
    visits: store.visitsFor(place.id),
    thumb: `/api/thumb/${place.id}.svg`,
    stats: level?.stats || { platforms: 0, coins: 0, checkpoints: 0, height: 0 }
  };
}

function myPlace(place) {
  return {
    ...placeSummary(place, { onlineCount: () => 0 }),
    blocks: place.blocks
  };
}

export async function handleApi(req, res, url, body, user, token, hub) {
  const ip = req.socket.remoteAddress || 'x';
  const p = url.pathname;

  if (req.method === 'GET' && p === '/api/health') {
    return { status: 200, json: { ok: true, online: hub.totalOnline(), uptime: Math.round(process.uptime()) } };
  }

  if (req.method === 'GET' && p === '/api/places') {
    const places = store.allPlaces();
    return {
      status: 200,
      json: {
        places: places.map((place) => placeSummary(place, hub)),
        totalOnline: hub.totalOnline(),
        accounts: store.getUserCount(),
        customCount: places.filter((x) => Array.isArray(x.blocks)).length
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
    const fr = user ? store.friendRequestsFor(user) : { incoming: [], outgoing: [] };
    // Продлеваем cookie активному игроку: аккаунт не «выпадает» через месяц.
    if (user && token) setCookie(res, token);
    return {
      status: 200,
      json: {
        user: user ? store.publicUser(user) : null,
        online: hub.totalOnline(),
        accounts: store.getUserCount(),
        friends: user ? store.friendList(user).length : 0,
        friendRequests: fr.incoming.length
      }
    };
  }

  // ---------- друзья ----------
  if (p === '/api/friends' || p.startsWith('/api/friends/')) {
    if (!user) return { status: 401, json: { error: 'Войди в аккаунт, чтобы добавлять друзей' } };
    if (limiting(ip, 'friends', 90, 60_000)) {
      return { status: 429, json: { error: 'Слишком много запросов, подожди минуту' } };
    }
    const online = hub.onlineUsers();
    const decorate = (u) => {
      const where = online.get(u.id);
      return {
        ...u,
        online: Boolean(where),
        placeId: where?.placeId || null,
        placeTitle: where ? store.getPlace(where.placeId)?.title || null : null
      };
    };

    if (req.method === 'GET' && p === '/api/friends') {
      const reqs = store.friendRequestsFor(user);
      return {
        status: 200,
        json: {
          friends: store
            .friendList(user)
            .map(decorate)
            .sort((a, b) => Number(b.online) - Number(a.online) || a.name.localeCompare(b.name, 'ru')),
          incoming: reqs.incoming.map(decorate),
          outgoing: reqs.outgoing.map(decorate)
        }
      };
    }

    const action = p.match(/^\/api\/friends\/(request|accept|decline|remove)$/);
    if (req.method === 'POST' && action) {
      try {
        const name = String(body?.name || '').trim();
        if (!name) return { status: 400, json: { error: 'Укажи ник игрока' } };
        let result = { ok: true };
        if (action[1] === 'request') result = store.sendFriendRequest(user, name);
        if (action[1] === 'accept') result = store.acceptFriendRequest(user, name);
        if (action[1] === 'decline') result = store.declineFriendRequest(user, name);
        if (action[1] === 'remove') result = store.removeFriend(user, name);
        return { status: 200, json: result };
      } catch (err) {
        return { status: 400, json: { error: err.message } };
      }
    }
    return { status: 404, json: { error: 'Неизвестный запрос API' } };
  }

  // ---------- BLOXTOPIA Studio: миры игроков ----------
  if (p === '/api/my-places' && req.method === 'GET') {
    if (!user) return { status: 401, json: { error: 'Войди в аккаунт, чтобы создавать миры' } };
    return { status: 200, json: { places: store.placesByAuthor(user.id).map(myPlace) } };
  }

  if (p === '/api/studio/places' && req.method === 'POST') {
    if (!user) return { status: 401, json: { error: 'Войди в аккаунт, чтобы публиковать миры' } };
    if (limiting(ip, 'studio', 30, 60_000)) return { status: 429, json: { error: 'Слишком часто. Подожди минуту.' } };
    try {
      const place = store.createCustomPlace(user, body);
      return { status: 200, json: { place: myPlace(place) } };
    } catch (err) {
      return { status: 400, json: { error: err.message } };
    }
  }

  const studioMatch = p.match(/^\/api\/studio\/places\/([\w-]+)$/);
  if (studioMatch) {
    if (!user) return { status: 401, json: { error: 'Войди в аккаунт' } };
    const id = studioMatch[1];
    if (req.method === 'GET') {
      const place = store.getCustomPlace(id);
      if (!place) return { status: 404, json: { error: 'Мир не найден' } };
      if (place.authorId !== user.id) return { status: 403, json: { error: 'Это не твой мир' } };
      return { status: 200, json: { place: myPlace(place) } };
    }
    if (req.method === 'PUT') {
      if (limiting(ip, 'studio', 60, 60_000)) return { status: 429, json: { error: 'Слишком часто. Подожди минуту.' } };
      try {
        const place = store.updateCustomPlace(user, id, body);
        return { status: 200, json: { place: myPlace(place) } };
      } catch (err) {
        return { status: 400, json: { error: err.message } };
      }
    }
    if (req.method === 'DELETE') {
      try {
        store.deleteCustomPlace(user, id);
        return { status: 200, json: { ok: true } };
      } catch (err) {
        return { status: 400, json: { error: err.message } };
      }
    }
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
    const place = store.getPlace(placeMatch[1]);
    if (!place) return { status: 404, json: { error: 'Место не найдено' } };
    const level = levelFromPlace(place);
    const all = store.allPlaces();
    return {
      status: 200,
      json: {
        place: placeSummary(place, hub),
        trajectory: {
          platforms: level.stats.platforms,
          coins: level.stats.coins,
          checkpoints: level.stats.checkpoints,
          height: level.stats.height,
          fruits: (level.fruits || []).length,
          enemies: (level.enemies || []).length
        },
        rooms: hub.roomInfo(place.id),
        bestTimes: store.bestTimes(place.id),
        canEdit: Boolean(user && place.authorId && place.authorId === user.id),
        related: all
          .filter((x) => x.id !== place.id && x.genre === place.genre)
          .concat(all.filter((x) => x.id !== place.id && x.genre !== place.genre))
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
      .map(([placeId, ms]) => ({ placeId, title: store.getPlace(placeId)?.title || placeId, ms }))
      .sort((a, b) => a.ms - b.ms);
    const where = hub.onlineUsers().get(u.id);
    return {
      status: 200,
      json: {
        player: {
          ...store.publicUser(u),
          best,
          friends: store.friendList(u).length,
          friend: store.friendState(user, u),
          online: where ? { placeId: where.placeId, placeTitle: store.getPlace(where.placeId)?.title || null } : null
        }
      }
    };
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
