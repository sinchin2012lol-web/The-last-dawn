// Простое надёжное хранилище на JSON-файле: пользователи, сессии, статистика.
import fs from 'node:fs';
import { PLACES, PLACE_BY_ID } from '../shared/places.js';
import { normalizePlaceData } from '../shared/studio.js';
import path from 'node:path';
import crypto from 'node:crypto';
import { dataDir } from './runtime.js';

// В обычном запуске — папка проекта, в собранном .exe — папка рядом с бинарником.
const DATA_DIR = dataDir();
const DB_FILE = path.join(DATA_DIR, 'db.json');

const emptyDb = { users: [], sessions: [], friendships: [], friendRequests: [], places: [], placeVisits: {}, createdAt: new Date().toISOString() };

let db = structuredClone(emptyDb);
let saveTimer = null;
let dirty = false;

export const HATS = [
  'none', 'cap', 'tophat', 'crown', 'headphones', 'horns', 'halo',
  'beanie', 'wizard', 'bucket', 'propeller', 'bunny', 'antenna', 'viking', 'pirate'
];
export const FACES = [
  'smile', 'grin', 'cool', 'wink', 'robot', 'angry',
  'surprised', 'tongue', 'sleepy', 'love', 'cat', 'skull', 'ninja'
];
export const SKIN_TONES = [
  '#f5cd30', '#ffd9a0', '#f6c89a', '#e8b07a', '#c98b57', '#a1663a',
  '#6f4526', '#4a2f1c', '#d9d9d9', '#9dd9a5', '#8fd4c1', '#c9a7ff'
];
export const SHIRT_COLORS = [
  '#0f9bd7', '#e2231a', '#3fa34d', '#8e44ad', '#f39c12', '#1f2a44',
  '#ffffff', '#ff6fa5', '#00b8a9', '#ff8a5c', '#2d3436', '#6c5ce7',
  '#22d3ee', '#fde047', '#84cc16', '#fb7185'
];
export const PANTS_COLORS = [
  '#2f3b52', '#1f2a44', '#4a4a4a', '#6b3fa0', '#2f7d4f', '#8b4513',
  '#ffffff', '#0f9bd7', '#e2231a', '#3d3d3d', '#c98b57', '#00b8a9',
  '#f39c12', '#5b21b6'
];

export function load() {
  try {
    fs.mkdirSync(DATA_DIR, { recursive: true });
    db = JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));
    db.users ||= [];
    db.sessions ||= [];
    db.friendships ||= [];
    db.friendRequests ||= [];
  } catch {
    db = structuredClone(emptyDb);
  }
  return db;
}

// Аккаунты и сессии сохраняем на диск сразу, без задержки: даже если игру
// закрыть крестиком или выключить компьютер, логин и прогресс уже на диске.
export function save() {
  dirty = true;
  flush();
}

// Для частых мелочей (монеты, визиты) — с небольшой задержкой, чтобы не писать файл на каждый шаг.
export function saveSoon(delay = 500) {
  dirty = true;
  clearTimeout(saveTimer);
  saveTimer = setTimeout(flush, delay);
}

export function flush() {
  if (!dirty) return;
  dirty = false;
  try {
    fs.mkdirSync(DATA_DIR, { recursive: true });
    const tmp = DB_FILE + '.tmp';
    fs.writeFileSync(tmp, JSON.stringify(db, null, 1));
    fs.renameSync(tmp, DB_FILE);
  } catch (err) {
    console.error('[store] не удалось сохранить базу:', err.message);
  }
}

const hash = (password, salt) => crypto.scryptSync(password, salt, 64).toString('hex');

export function normalizeName(name) {
  return String(name || '').trim().replace(/\s+/g, ' ').slice(0, 16);
}

export function createUser(name, password) {
  const clean = normalizeName(name);
  if (clean.length < 3) throw new Error('Имя должно быть от 3 до 16 символов');
  if (!/^[\p{L}\p{N}_ .-]+$/u.test(clean)) throw new Error('В имени допустимы буквы, цифры, пробел, точка, дефис и _');
  if (findUser(clean)) throw new Error('Такое имя уже занято');
  if (String(password).length < 4) throw new Error('Пароль должен быть не короче 4 символов');

  const salt = crypto.randomBytes(16).toString('hex');
  const user = {
    id: 'u_' + crypto.randomBytes(6).toString('hex'),
    name: clean,
    nameLower: clean.toLowerCase(),
    salt,
    passHash: hash(password, salt),
    createdAt: Date.now(),
    avatar: randomAvatar(),
    stats: { coins: 0, bloxbux: 120, visits: 0, finishes: 0, best: {} }
  };
  db.users.push(user);
  save();
  return user;
}

export function findUser(name) {
  const n = String(name || '').trim().toLowerCase();
  return db.users.find((u) => u.nameLower === n || u.id === name) || null;
}

export function checkPassword(user, password) {
  if (!user || !user.passHash) return false;
  try {
    const a = Buffer.from(hash(password, user.salt), 'hex');
    const b = Buffer.from(user.passHash, 'hex');
    return a.length === b.length && crypto.timingSafeEqual(a, b);
  } catch {
    return false;
  }
}

export function createSession(userId) {
  const token = crypto.randomBytes(24).toString('hex');
  db.sessions = db.sessions.filter((s) => Date.now() - s.createdAt < 1000 * 60 * 60 * 24 * 30);
  db.sessions.push({ token, userId, createdAt: Date.now(), touchedAt: Date.now() });
  save();
  return token;
}

export function destroySession(token) {
  const before = db.sessions.length;
  db.sessions = db.sessions.filter((s) => s.token !== token);
  if (db.sessions.length !== before) save();
}

const SESSION_TTL = 1000 * 60 * 60 * 24 * 30;

export function userByToken(token) {
  if (!token) return null;
  const session = db.sessions.find((s) => s.token === token);
  if (!session) return null;
  if (Date.now() - session.createdAt > SESSION_TTL) {
    db.sessions = db.sessions.filter((s) => s !== session);
    save();
    return null;
  }
  // Активный игрок не разлогинивается: сессия продлевается при каждом заходе.
  if (Date.now() - (session.touchedAt || session.createdAt) > 1000 * 60 * 60 * 12) {
    session.touchedAt = Date.now();
    saveSoon();
  }
  return db.users.find((u) => u.id === session.userId) || null;
}

/** Чистит просроченные сессии при старте и раз в сутки. */
export function pruneSessions() {
  const before = db.sessions.length;
  const now = Date.now();
  db.sessions = db.sessions.filter((s) => now - s.createdAt < SESSION_TTL);
  if (db.sessions.length !== before) save();
  return before - db.sessions.length;
}

export function randomAvatar() {
  const rand = (arr) => arr[Math.floor(Math.random() * arr.length)];
  return {
    skin: rand(SKIN_TONES),
    shirt: rand(SHIRT_COLORS),
    pants: rand(PANTS_COLORS),
    hat: 'none',
    face: rand(FACES)
  };
}

export function sanitizeAvatar(a) {
  const isColor = (v) => typeof v === 'string' && /^#[0-9a-f]{6}$/i.test(v);
  const src = a && typeof a === 'object' ? a : {};
  return {
    skin: isColor(src.skin) ? src.skin.toLowerCase() : '#f5cd30',
    shirt: isColor(src.shirt) ? src.shirt.toLowerCase() : '#0f9bd7',
    pants: isColor(src.pants) ? src.pants.toLowerCase() : '#2f3b52',
    hat: HATS.includes(src.hat) ? src.hat : 'none',
    face: FACES.includes(src.face) ? src.face : 'smile'
  };
}

export function updateAvatar(user, avatar) {
  user.avatar = sanitizeAvatar(avatar);
  save();
  return user.avatar;
}

export function publicUser(user) {
  if (!user) return null;
  return {
    id: user.id,
    name: user.name,
    avatar: user.avatar,
    createdAt: user.createdAt,
    stats: {
      coins: user.stats?.coins || 0,
      bloxbux: user.stats?.bloxbux || 0,
      visits: user.stats?.visits || 0,
      finishes: user.stats?.finishes || 0,
      best: user.stats?.best || {}
    }
  };
}

export function addStats(user, patch) {
  if (!user) return;
  user.stats ||= { coins: 0, bloxbux: 0, visits: 0, finishes: 0, best: {} };
  const s = user.stats;
  s.coins = (s.coins || 0) + (patch.coins || 0);
  s.bloxbux = Math.max(0, (s.bloxbux || 0) + (patch.bloxbux || 0));
  s.visits = (s.visits || 0) + (patch.visits || 0);
  s.finishes = (s.finishes || 0) + (patch.finishes || 0);
  saveSoon();
}

export function recordFinish(user, placeId, ms) {
  if (!user) return;
  user.stats.best ||= {};
  const prev = user.stats.best[placeId];
  if (!prev || ms < prev) user.stats.best[placeId] = ms;
  addStats(user, { finishes: 1, bloxbux: 25 });
  save();
}

export function leaderboard() {
  return [...db.users]
    .map((u) => ({ name: u.name, coins: u.stats?.coins || 0, finishes: u.stats?.finishes || 0 }))
    .sort((a, b) => b.coins - a.coins || b.finishes - a.finishes)
    .slice(0, 10);
}

export function bestTimes(placeId) {
  return db.users
    .filter((u) => u.stats?.best?.[placeId])
    .map((u) => ({ name: u.name, ms: u.stats.best[placeId] }))
    .sort((a, b) => a.ms - b.ms)
    .slice(0, 5);
}

// ---------- друзья ----------

function userById(id) {
  return db.users.find((u) => u.id === id) || null;
}

function friendshipBetween(aId, bId) {
  return db.friendships.find(
    (f) => (f.a === aId && f.b === bId) || (f.a === bId && f.b === aId)
  );
}

export function friendList(user) {
  if (!user) return [];
  return db.friendships
    .filter((f) => f.a === user.id || f.b === user.id)
    .map((f) => userById(f.a === user.id ? f.b : f.a))
    .filter(Boolean)
    .map(publicUser);
}

export function friendRequestsFor(user) {
  if (!user) return { incoming: [], outgoing: [] };
  const wrap = (other, at) => {
    const u = userById(other);
    return u ? { ...publicUser(u), at } : null;
  };
  return {
    incoming: db.friendRequests
      .filter((r) => r.to === user.id)
      .map((r) => wrap(r.from, r.at))
      .filter(Boolean),
    outgoing: db.friendRequests
      .filter((r) => r.from === user.id)
      .map((r) => wrap(r.to, r.at))
      .filter(Boolean)
  };
}

export function friendState(a, b) {
  if (!a || !b) return 'none';
  if (a.id === b.id) return 'self';
  if (friendshipBetween(a.id, b.id)) return 'friends';
  if (db.friendRequests.some((r) => r.from === a.id && r.to === b.id)) return 'sent';
  if (db.friendRequests.some((r) => r.from === b.id && r.to === a.id)) return 'incoming';
  return 'none';
}

export function sendFriendRequest(user, name) {
  if (!user) throw new Error('Нужен аккаунт');
  const other = findUser(name);
  if (!other) throw new Error('Игрок с таким ником не найден');
  if (other.id === user.id) throw new Error('Себя добавить нельзя');
  const state = friendState(user, other);
  if (state === 'friends') throw new Error('Этот игрок уже у тебя в друзьях');
  if (state === 'sent') throw new Error('Заявка уже отправлена');
  if (state === 'incoming') throw new Error('У тебя уже есть заявка от этого игрока — прими её');
  if (db.friendRequests.filter((r) => r.from === user.id).length >= 50) throw new Error('Слишком много отправленных заявок');
  if (friendList(user).length >= 200) throw new Error('Достигнут лимит друзей (200)');
  db.friendRequests.push({ from: user.id, to: other.id, at: Date.now() });
  save();
  return { name: other.name, avatar: other.avatar };
}

export function acceptFriendRequest(user, name) {
  if (!user) throw new Error('Нужен аккаунт');
  const other = findUser(name);
  if (!other) throw new Error('Игрок не найден');
  const idx = db.friendRequests.findIndex((r) => r.from === other.id && r.to === user.id);
  if (idx === -1) throw new Error('Заявки от этого игрока нет');
  db.friendRequests.splice(idx, 1);
  if (!friendshipBetween(user.id, other.id)) {
    const [a, b] = [user.id, other.id].sort();
    db.friendships.push({ a, b, at: Date.now() });
  }
  save();
  return { name: other.name };
}

export function declineFriendRequest(user, name) {
  if (!user) throw new Error('Нужен аккаунт');
  const other = findUser(name);
  if (!other) throw new Error('Игрок не найден');
  const before = db.friendRequests.length;
  db.friendRequests = db.friendRequests.filter(
    (r) => !((r.from === other.id && r.to === user.id) || (r.from === user.id && r.to === other.id))
  );
  if (db.friendRequests.length === before) throw new Error('Заявки нет');
  save();
  return { ok: true };
}

export function removeFriend(user, name) {
  if (!user) throw new Error('Нужен аккаунт');
  const other = findUser(name);
  if (!other) throw new Error('Игрок не найден');
  const before = db.friendships.length;
  db.friendships = db.friendships.filter(
    (f) => !((f.a === user.id && f.b === other.id) || (f.a === other.id && f.b === user.id))
  );
  if (db.friendships.length === before) throw new Error('Этого игрока нет в друзьях');
  save();
  return { ok: true };
}

export function getUserCount() {
  return db.users.length;
}

// ---------- миры игроков (BLOXTOPIA Studio) ----------

export function getCustomPlace(id) {
  return db.places.find((p) => p.id === id) || null;
}

/** Готовое место или мир игрока. */
export function getPlace(id) {
  return PLACE_BY_ID[id] || getCustomPlace(id) || null;
}

/** Все миры: сначала готовые, потом миры игроков (свежие сверху). */
export function allPlaces() {
  return [...PLACES, ...db.places.slice().sort((a, b) => b.updatedAt - a.updatedAt)];
}

export function placesByAuthor(userId) {
  return db.places.filter((p) => p.authorId === userId).sort((a, b) => b.updatedAt - a.updatedAt);
}

function placeId() {
  let id;
  do {
    id = 'u-' + crypto.randomBytes(4).toString('hex');
  } while (getCustomPlace(id));
  return id;
}

export function createCustomPlace(user, data) {
  if (!user) throw new Error('Войди в аккаунт, чтобы публиковать миры');
  const clean = normalizePlaceData(data);
  if (placesByAuthor(user.id).length >= 20) throw new Error('Можно опубликовать не больше 20 миров');
  if (db.places.length >= 500) throw new Error('На сервере уже слишком много миров');
  const place = {
    id: placeId(),
    authorId: user.id,
    authorName: user.name,
    title: clean.title,
    desc: clean.desc,
    genre: clean.genre,
    difficulty: clean.difficulty,
    theme: clean.theme,
    mode: clean.mode || 'obby',
    blocks: clean.blocks,
    createdAt: Date.now(),
    updatedAt: Date.now()
  };
  db.places.push(place);
  save();
  return place;
}

export function updateCustomPlace(user, id, data) {
  const place = getCustomPlace(id);
  if (!place) throw new Error('Мир не найден');
  if (!user || place.authorId !== user.id) throw new Error('Это не твой мир');
  const clean = normalizePlaceData(data);
  Object.assign(place, clean, { updatedAt: Date.now() });
  save();
  return place;
}

export function deleteCustomPlace(user, id) {
  const place = getCustomPlace(id);
  if (!place) throw new Error('Мир не найден');
  if (!user || place.authorId !== user.id) throw new Error('Это не твой мир');
  db.places = db.places.filter((p) => p.id !== id);
  save();
  return { ok: true };
}

export function bumpPlaceVisits(id) {
  db.placeVisits[id] = (db.placeVisits[id] || 0) + 1;
  saveSoon();
}

export function visitsFor(id) {
  return db.placeVisits[id] || 0;
}
