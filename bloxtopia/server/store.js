// Простое надёжное хранилище на JSON-файле: пользователи, сессии, статистика.
import fs from 'node:fs';
import { demoBest } from './seed.js';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const DATA_DIR = process.env.BLOX_DATA_DIR || path.join(__dirname, '..', 'data');
const DB_FILE = path.join(DATA_DIR, 'db.json');

const emptyDb = { users: [], sessions: [], createdAt: new Date().toISOString() };

let db = structuredClone(emptyDb);
let saveTimer = null;
let dirty = false;

export const HATS = ['none', 'cap', 'tophat', 'crown', 'headphones', 'horns', 'halo'];
export const FACES = ['smile', 'grin', 'cool', 'wink', 'robot', 'angry'];
export const SKIN_TONES = ['#f5cd30', '#f6c89a', '#e8b07a', '#c98b57', '#a1663a', '#6f4526', '#d9d9d9', '#9dd9a5'];

export function load() {
  try {
    fs.mkdirSync(DATA_DIR, { recursive: true });
    db = JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));
    db.users ||= [];
    db.sessions ||= [];
  } catch {
    db = structuredClone(emptyDb);
  }
  return db;
}

export function save() {
  dirty = true;
  clearTimeout(saveTimer);
  saveTimer = setTimeout(flush, 400);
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
  db.sessions.push({ token, userId, createdAt: Date.now() });
  save();
  return token;
}

export function destroySession(token) {
  const before = db.sessions.length;
  db.sessions = db.sessions.filter((s) => s.token !== token);
  if (db.sessions.length !== before) save();
}

export function userByToken(token) {
  if (!token) return null;
  const session = db.sessions.find((s) => s.token === token);
  if (!session) return null;
  return db.users.find((u) => u.id === session.userId) || null;
}

export function randomAvatar() {
  const rand = (arr) => arr[Math.floor(Math.random() * arr.length)];
  return {
    skin: rand(SKIN_TONES),
    shirt: rand(['#0f9bd7', '#e2231a', '#3fa34d', '#8e44ad', '#f39c12', '#1f2a44', '#ffffff', '#ff6fa5']),
    pants: rand(['#2f3b52', '#1f2a44', '#4a4a4a', '#6b3fa0', '#2f7d4f', '#8b4513', '#ffffff']),
    hat: 'none',
    face: rand(['smile', 'grin', 'cool', 'wink'])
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
  save();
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
  const real = db.users
    .filter((u) => u.stats?.best?.[placeId])
    .map((u) => ({ name: u.name, ms: u.stats.best[placeId] }));
  return [...real, ...demoBest(placeId)].sort((a, b) => a.ms - b.ms).slice(0, 5);
}

export function getUserCount() {
  return db.users.length;
}
