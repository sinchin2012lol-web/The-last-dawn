// Мультиплеер: комнаты (серверы) на каждое место, тик 15 Гц, авторитетные монеты,
// чекпоинты и финиш. Клиент только присылает своё положение — всё остальное решает сервер.
import { WebSocket } from 'ws';
import { levelFromPlace } from '../shared/level.js';
import * as store from './store.js';

const MAX_PER_ROOM = 12;
const TICK_MS = 66;
const COIN_RADIUS = 2.3;
const CHECKPOINT_RADIUS = 2.6;
const FINISH_RADIUS = 3.2;
const COIN_RESPAWN = 30_000;

const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const dist2 = (a, b) => {
  const dx = a.x - b.x;
  const dy = (a.y + 1.3) - b.y;
  const dz = a.z - b.z;
  return dx * dx + dy * dy + dz * dz;
};

let guestNo = 1000 + Math.floor(Math.random() * 8000);

class Room {
  constructor(place, index) {
    this.place = place;
    this.placeId = place.id;
    this.id = `${place.id}#${index}`;
    this.index = index;
    this.name = `Сервер ${index}`;
    this.level = levelFromPlace(place);
    this.players = new Map();
    this.coins = new Map(this.level.coins.map((c) => [c.id, 0]));
    this.coinById = new Map(this.level.coins.map((c) => [c.id, c]));
    this.chat = [];
    this.chatSeq = 0;
    this.finishedBy = new Map();
  }

  get size() {
    return this.players.size;
  }

  add(player) {
    this.players.set(player.id, player);
    const list = [...this.players.values()].map(publicPlayer);
    player.ws.send(
      JSON.stringify({
        t: 'welcome',
        you: { id: player.id, name: player.name, avatar: player.avatar, coins: player.coins, stage: player.stage },
        room: { id: this.id, name: this.name, players: list },
        level: this.level,
        coins: [...this.coins.entries()].filter(([, at]) => !at).map(([id]) => id),
        chat: this.chat.slice(-20),
        serverTime: Date.now()
      })
    );
    this.broadcast({ t: 'join', player: publicPlayer(player) }, player);
    this.system(`${player.name} зашёл на сервер`);
  }

  remove(player) {
    if (!this.players.delete(player.id)) return;
    this.broadcast({ t: 'leave', id: player.id });
    this.system(`${player.name} покинул сервер`);
  }

  system(text) {
    this.pushChat({ id: 'sys', name: '', color: '', text, system: true });
  }

  pushChat(msg) {
    const full = { ...msg, ts: Date.now(), seq: ++this.chatSeq };
    this.chat.push(full);
    if (this.chat.length > 40) this.chat.shift();
    this.broadcast({ t: 'chat', ...full });
  }

  broadcast(msg, except) {
    const data = JSON.stringify(msg);
    for (const p of this.players.values()) {
      if (p === except) continue;
      if (p.ws.readyState === WebSocket.OPEN) p.ws.send(data);
    }
  }
}

function publicPlayer(p) {
  return {
    id: p.id,
    name: p.name,
    avatar: p.avatar,
    coins: p.coins,
    stage: p.stage,
    x: p.pos.x,
    y: p.pos.y,
    z: p.pos.z,
    yaw: p.yaw,
    anim: p.anim
  };
}

export class Hub {
  constructor() {
    this.rooms = new Map();
    this.timer = setInterval(() => this.tick(), TICK_MS);
    this.cleanup = setInterval(() => this.heartbeat(), 25_000);
    this.timer.unref?.();
    this.cleanup.unref?.();
  }

  roomsFor(placeId) {
    return [...this.rooms.values()].filter((r) => r.placeId === placeId);
  }

  /** Карта userId → { placeId, room } для игроков, которые сейчас в мире. */
  onlineUsers() {
    const map = new Map();
    for (const room of this.rooms.values()) {
      for (const player of room.players.values()) {
        if (player.user) map.set(player.user.id, { placeId: room.placeId, room: room.name });
      }
    }
    return map;
  }

  onlineCount(placeId) {
    return this.roomsFor(placeId).reduce((sum, r) => sum + r.size, 0);
  }

  onlineByPlace() {
    const out = {};
    for (const p of store.allPlaces()) out[p.id] = this.onlineCount(p.id);
    return out;
  }

  totalOnline() {
    return [...this.rooms.values()].reduce((s, r) => s + r.size, 0);
  }

  pickRoom(place) {
    const rooms = this.roomsFor(place.id);
    const open = rooms.filter((r) => r.size < MAX_PER_ROOM).sort((a, b) => a.index - b.index);
    if (open.length) return open[0];
    const index = rooms.length + 1;
    const room = new Room(place, index);
    this.rooms.set(room.id, room);
    return room;
  }

  join(ws, placeId, user, guestName, guestAvatar) {
    const place = store.getPlace(placeId);
    if (!place) {
      ws.send(JSON.stringify({ t: 'error', message: 'Такого места нет' }));
      ws.close();
      return;
    }
    const room = this.pickRoom(place);
    const name = user ? user.name : (store.normalizeName(guestName) || `Гость${guestNo++}`);
    const avatar = user ? store.sanitizeAvatar(user.avatar || store.randomAvatar()) : store.sanitizeAvatar(guestAvatar || store.randomAvatar());

    const player = {
      id: 'p_' + Math.random().toString(36).slice(2, 9),
      ws,
      user,
      name,
      avatar,
      room,
      pos: { x: room.level.spawn.x, y: room.level.spawn.y, z: room.level.spawn.z },
      yaw: 0,
      anim: 'idle',
      coins: 0,
      stage: 0,
      finished: false,
      startedAt: Date.now(),
      lastPosAt: Date.now(),
      lastChatAt: 0,
      lastCoinAt: 0
    };

    ws.player = player;
    room.add(player);
    if (user) store.addStats(user, { visits: 1 });
    store.bumpPlaceVisits(place.id);

    ws.on('message', (raw) => this.onMessage(player, raw));
    ws.on('close', () => this.leave(player));
    ws.on('error', () => this.leave(player));
    ws.on('pong', () => {
      player.alive = true;
    });
    player.alive = true;

    return room;
  }

  leave(player) {
    if (player.left) return;
    player.left = true;
    player.room.remove(player);
    if (this.rooms.get(player.room.id)?.size === 0) this.rooms.delete(player.room.id);
  }

  onMessage(player, raw) {
    let msg;
    try {
      msg = JSON.parse(raw);
    } catch {
      return;
    }
    if (!msg || typeof msg !== 'object') return;

    if (msg.t === 'p') {
      this.applyPosition(player, msg);
    } else if (msg.t === 'restart') {
      player.finished = false;
      player.stage = 0;
      player.coins = 0;
      player.startedAt = Date.now();
      player.pos = { x: player.room.level.spawn.x, y: player.room.level.spawn.y, z: player.room.level.spawn.z };
      player.room.broadcast({ t: 'player', id: player.id, coins: 0, stage: 0 });
      player.room.broadcast({ t: 'system', text: `${player.name} начал новый забег` });
    } else if (msg.t === 'chat') {
      const now = Date.now();
      if (now - player.lastChatAt < 700) return;
      player.lastChatAt = now;
      const text = String(msg.text || '').replace(/[\u0000-\u001f]/g, '').trim().slice(0, 140);
      if (!text) return;
      const user = player.user;
      const color = user ? '#0f7bd7' : '#6b7280';
      player.room.pushChat({ id: player.id, name: player.name, color, text });
    } else if (msg.t === 'ping') {
      player.ws.send(JSON.stringify({ t: 'pong', c: msg.c }));
    }
  }

  applyPosition(player, msg) {
    const now = Date.now();
    const dt = Math.max(0.02, Math.min(1, (now - player.lastPosAt) / 1000));
    if (now - player.lastPosAt < 25) return;

    const p = msg.p;
    if (!Array.isArray(p) || p.length !== 3 || !p.every((n) => Number.isFinite(n))) return;
    const b = player.room.level.bounds;
    const x = clamp(p[0], b.minX, b.maxX);
    const y = clamp(p[1], b.minY, b.maxY);
    const z = clamp(p[2], b.minZ, b.maxZ);

    const dx = x - player.pos.x;
    const dy = y - player.pos.y;
    const dz = z - player.pos.z;
    const speed = Math.sqrt(dx * dx + dy * dy + dz * dz) / dt;
    // Античит по скорости: 40 м/с с запасом на лаги. Телепорты на респавн разрешены.
    if (speed > 42 && !msg.r) return;

    player.pos = { x, y, z };
    player.yaw = Number.isFinite(msg.y) ? msg.y : player.yaw;
    player.anim = ['idle', 'walk', 'run', 'jump'].includes(msg.a) ? msg.a : 'idle';
    player.lastPosAt = now;
  }

  tick() {
    const now = Date.now();
    for (const room of this.rooms.values()) {
      // Монеты: подбираем, если рядом; возвращаем через 30 секунд
      for (const [id, takenAt] of room.coins) {
        if (takenAt && now - takenAt > COIN_RESPAWN) {
          room.coins.set(id, 0);
          room.broadcast({ t: 'coin', id, back: 1 });
        }
      }
      for (const player of room.players.values()) {
        if (player.left) continue;

        if (!player.finished) {
          for (const [id, takenAt] of room.coins) {
            if (takenAt) continue;
            const coin = room.coinById.get(id);
            if (!coin) continue;
            if (dist2(player.pos, coin) < COIN_RADIUS * COIN_RADIUS) {
              room.coins.set(id, now);
              player.coins++;
              if (player.user) store.addStats(player.user, { coins: 1, bloxbux: 1 });
              room.broadcast({ t: 'coin', id, by: player.id, name: player.name });
              room.broadcast({ t: 'player', id: player.id, coins: player.coins, stage: player.stage });
              break;
            }
          }

          for (const cp of room.level.checkpoints) {
            if (cp.i <= player.stage) continue;
            if (dist2(player.pos, cp) < CHECKPOINT_RADIUS * CHECKPOINT_RADIUS) {
              player.stage = cp.i;
              room.broadcast({ t: 'player', id: player.id, coins: player.coins, stage: player.stage });
              this.send(player, { t: 'checkpoint', stage: cp.i });
            }
          }

          if (dist2(player.pos, room.level.finish) < FINISH_RADIUS * FINISH_RADIUS) {
            player.finished = true;
            const ms = now - player.startedAt;
            room.finishedBy.set(player.id, ms);
            if (player.user) store.recordFinish(player.user, room.placeId, ms);
            room.broadcast({ t: 'finish', id: player.id, name: player.name, ms, coins: player.coins, bloxbux: 25 });
            this.send(player, { t: 'finished', ms, coins: player.coins, bloxbux: 25, best: player.user?.stats?.best?.[room.placeId] || ms });
          }
        }
      }

      const snapshot = [...room.players.values()].map((p) => [
        p.id,
        Math.round(p.pos.x * 50) / 50,
        Math.round(p.pos.y * 50) / 50,
        Math.round(p.pos.z * 50) / 50,
        Math.round(p.yaw * 50) / 50,
        p.anim
      ]);
      room.broadcast({ t: 'snap', ts: now, players: snapshot });
    }
  }

  send(player, msg) {
    if (player.ws.readyState === WebSocket.OPEN) player.ws.send(JSON.stringify(msg));
  }

  heartbeat() {
    for (const room of this.rooms.values()) {
      for (const p of room.players.values()) {
        if (p.alive === false) {
          try {
            p.ws.terminate();
          } catch {}
          this.leave(p);
          continue;
        }
        p.alive = false;
        try {
          p.ws.ping();
        } catch {}
      }
    }
  }

  roomInfo(placeId) {
    return this.roomsFor(placeId).map((r) => ({ name: r.name, players: r.size, max: MAX_PER_ROOM }));
  }
}
