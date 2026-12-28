// BLOXTOPIA Studio: формат пользовательских миров и сборка уровня из блоков.
// Один и тот же код используют сервер (проверка + комната) и браузер (превью).
import { THEMES } from './places.js';

export const CELL = 6; // расстояние между центрами клеток
export const LAYER = 1.2; // высота одного слоя постройки
export const BLOCK_W = 5.8; // размер блока в клетке
export const LIMIT = 26; // клеток от центра в каждую сторону
export const MAX_LAYER = 15;
export const MAX_BLOCKS = 500;
export const MAX_COINS = 120;

export const STUDIO_KINDS = ['solid', 'bounce', 'hazard', 'coin', 'checkpoint', 'finish', 'start'];

export const STUDIO_TOOLS = [
  { kind: 'solid', label: 'Плита', hint: 'Обычная платформа, по ней бегают' },
  { kind: 'bounce', label: 'Батут', hint: 'Подбрасывает вверх' },
  { kind: 'hazard', label: 'Лава', hint: 'Убивает при касании' },
  { kind: 'checkpoint', label: 'Чекпоинт', hint: 'Точка возрождения' },
  { kind: 'coin', label: 'Монета', hint: 'Даёт 1 блоксбакс' },
  { kind: 'finish', label: 'Финиш', hint: 'Конец уровня (один)' },
  { kind: 'start', label: 'Старт', hint: 'Где появляются игроки' }
];

export const STUDIO_GENRES = ['Обби', 'Паркур', 'Спидран', 'Гонки', 'Приключение', 'Песочница'];
// Режимы, которые игрок может собрать сам: обычное обби и гонка по кольцу.
export const STUDIO_MODES = [
  { id: 'obby', label: 'Обби', hint: 'Прыжки по плитам до финиша' },
  { id: 'race', label: 'Гонки', hint: 'Круг по трассе: чекпоинты-ворота и финиш, 3 круга' }
];
export const STUDIO_DIFFICULTY = ['Легко', 'Средне', 'Сложно'];

const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const int = (v) => Math.round(Number(v) || 0);

/** Проверяет и нормализует данные мира из Студии. Бросает Error с понятным текстом. */
export function normalizePlaceData(raw) {
  const title = String(raw?.title || '').trim().replace(/\s+/g, ' ');
  if (title.length < 3) throw new Error('Название должно быть от 3 символов');
  if (title.length > 42) throw new Error('Название не длиннее 42 символов');

  const desc = String(raw?.desc || '').trim().slice(0, 280);
  const mode = raw?.mode === 'race' ? 'race' : 'obby';
  const genre = STUDIO_GENRES.includes(raw?.genre) ? raw.genre : mode === 'race' ? 'Гонки' : 'Обби';
  const difficulty = STUDIO_DIFFICULTY.includes(raw?.difficulty) ? raw.difficulty : 'Легко';
  const theme = THEMES[raw?.theme] ? raw.theme : 'sky';

  const list = Array.isArray(raw?.blocks) ? raw.blocks : [];
  if (list.length > MAX_BLOCKS) throw new Error(`Слишком много блоков (максимум ${MAX_BLOCKS})`);

  const seen = new Set();
  const blocks = [];
  for (const b of list) {
    if (!b || !STUDIO_KINDS.includes(b.kind)) continue;
    const x = clamp(int(b.x), -LIMIT, LIMIT);
    const y = clamp(int(b.y), 0, MAX_LAYER);
    const z = clamp(int(b.z), -LIMIT, LIMIT);
    // В одной клетке может лежать плита и, например, финиш поверх неё
    const key = `${x}:${y}:${z}:${b.kind}`;
    if (seen.has(key)) continue;
    seen.add(key);
    blocks.push({ x, y, z, kind: b.kind });
  }

  const count = (kind) => blocks.filter((b) => b.kind === kind).length;
  if (count('solid') < 3) throw new Error('Нужно минимум 3 обычные плиты');
  if (count('finish') !== 1) throw new Error('Поставь ровно один финиш');
  if (count('coin') > MAX_COINS) throw new Error(`Монет максимум ${MAX_COINS}`);
  if (count('start') > 1) throw new Error('Старт может быть только один');
  if (mode === 'race') {
    if (count('checkpoint') < 2) throw new Error('Для гонки нужно минимум 2 чекпоинта-ворота');
    if (count('hazard') > 0) throw new Error('На гоночной трассе не нужна лава — убери её');
  }
  const bad = blocks.find((b) => b.kind !== 'coin' && b.kind !== 'finish' && false);
  if (bad) throw new Error('Некорректный блок');

  return { title, desc, genre, difficulty, theme, mode, blocks };
}

/** Собирает уровень для комнаты/движка из блоков Студии. */
export function buildStudioLevel(place) {
  const theme = THEMES[place.theme] || THEMES.sky;
  const palette = theme.palette;
  const blocks = place.blocks || [];
  const solids = blocks.filter((b) => b.kind === 'solid');
  const solidCells = new Set(solids.map((b) => `${b.x}:${b.y}:${b.z}`));
  // Оверлеи (монета, финиш, чекпоинт, батут, лава) встают на плиту, если она в той же клетке
  const lift = (b) => (b.kind !== 'solid' && b.kind !== 'start' && solidCells.has(`${b.x}:${b.y}:${b.z}`) ? 1 : 0);
  const startBlock = blocks.find((b) => b.kind === 'start');
  const first = startBlock || solids[0];
  const spawn = {
    x: (first?.x || 0) * CELL,
    y: (first?.y || 0) * LAYER + 1.35,
    z: (first?.z || 0) * CELL
  };

  const platforms = [];
  const coins = [];
  const checkpoints = [];
  const props = [];
  let solidNo = 0;
  let coinNo = 0;

  for (const b of blocks) {
    const x = b.x * CELL;
    const y = b.y * LAYER;
    const z = b.z * CELL;
    const top = y + lift(b) * 1;
    if (b.kind === 'coin') {
      coins.push({ id: 'c' + coinNo++, x, y: top + 1.6, z });
      continue;
    }
    if (b.kind === 'solid') {
      platforms.push({ x, y, z, w: BLOCK_W, h: 1, d: BLOCK_W, color: palette[solidNo % palette.length], kind: 'solid' });
      solidNo += 1;
    } else if (b.kind === 'start') {
      platforms.push({ x, y, z, w: BLOCK_W, h: 1, d: BLOCK_W, color: '#ffffff', kind: 'start' });
    } else if (b.kind === 'bounce') {
      platforms.push({ x, y: top, z, w: 3.4, h: 0.35, d: 3.4, color: theme.bounce, kind: 'bounce' });
    } else if (b.kind === 'hazard') {
      platforms.push({ x, y: top + 0.02, z, w: 4.4, h: 0.9, d: 4.4, color: theme.hazard, kind: 'hazard' });
    } else if (b.kind === 'checkpoint') {
      platforms.push({ x, y: top + 0.02, z, w: 3.2, h: 0.3, d: 3.2, color: '#ffffff', kind: 'checkpoint' });
      checkpoints.push({ x, y: top + 0.35, z });
    } else if (b.kind === 'finish') {
      platforms.push({ x, y: top + 0.02, z, w: 4, h: 0.35, d: 4, color: '#ffffff', kind: 'finish' });
      props.push({ type: 'beam', x, y: top + 0.4, z, color: '#ffe066' });
      for (let k = 0; k < 4; k++) {
        const a = (Math.PI / 2) * k;
        props.push({
          type: 'pillar',
          x: x + Math.cos(a) * 3,
          y: top + 0.4,
          z: z + Math.sin(a) * 3,
          color: '#ffe066',
          h: 4.6
        });
      }
    }
  }

  // Чекпоинты нумеруем от старта. В гонке — по кругу вокруг центра трассы,
  // иначе порядок ворот зависел бы от расстояния и круг не сходился.
  if ((place.mode || 'obby') === 'race') {
    const base = Math.atan2(spawn.z, spawn.x);
    const angle = (c) => {
      let a = Math.atan2(c.z, c.x) - base;
      while (a < 0) a += Math.PI * 2;
      return a;
    };
    checkpoints.sort((a, b) => angle(a) - angle(b));
  } else {
    checkpoints.sort((a, b) => {
      const da = (a.x - spawn.x) ** 2 + (a.z - spawn.z) ** 2;
      const db = (b.x - spawn.x) ** 2 + (b.z - spawn.z) ** 2;
      return da - db;
    });
  }
  checkpoints.forEach((c, i) => {
    c.i = i + 1;
  });
  for (const p of platforms) {
    if (p.kind === 'checkpoint') {
      const cp = checkpoints.find((c) => Math.abs(c.x - p.x) < 0.01 && Math.abs(c.z - p.z) < 0.01);
      p.ci = cp?.i || 1;
    }
  }

  const finishBlock = blocks.find((b) => b.kind === 'finish');
  const finish = finishBlock
    ? { x: finishBlock.x * CELL, y: finishBlock.y * LAYER + lift(finishBlock) * 1 + 0.4, z: finishBlock.z * CELL }
    : { x: spawn.x, y: spawn.y, z: spawn.z };

  // Немного облаков для атмосферы, чтобы мир не выглядел пустым
  const rng = mulberry(buildSeed(place.id));
  for (let i = 0; i < 16; i++) {
    const a = rng() * Math.PI * 2;
    const r = 40 + rng() * 70;
    props.push({
      type: rng() < 0.7 ? 'cloud' : 'cube',
      x: +(spawn.x + Math.cos(a) * r).toFixed(1),
      y: +(spawn.y - 8 - rng() * 18).toFixed(1),
      z: +(spawn.z + Math.sin(a) * r).toFixed(1),
      s: +(2 + rng() * 3).toFixed(1)
    });
  }

  let minX = Infinity;
  let maxX = -Infinity;
  let minZ = Infinity;
  let maxZ = -Infinity;
  let maxY = -Infinity;
  let minY = Infinity;
  for (const p of platforms) {
    minX = Math.min(minX, p.x - p.w / 2);
    maxX = Math.max(maxX, p.x + p.w / 2);
    minZ = Math.min(minZ, p.z - p.d / 2);
    maxZ = Math.max(maxZ, p.z + p.d / 2);
    maxY = Math.max(maxY, p.y + p.h);
    minY = Math.min(minY, p.y);
  }
  if (!platforms.length) {
    minX = minZ = -20;
    maxX = maxZ = 20;
    maxY = 10;
    minY = 0;
  }

  platforms.forEach((p, i) => {
    p.i = i;
  });

  return {
    platforms,
    coins,
    checkpoints,
    finish,
    props,
    spawn,
    bounds: {
      minX: Math.floor(minX - 30),
      maxX: Math.ceil(maxX + 30),
      minZ: Math.floor(minZ - 30),
      maxZ: Math.ceil(maxZ + 30),
      minY: Math.floor(minY - 70),
      maxY: Math.ceil(maxY + 50)
    },
    stats: {
      platforms: solids.length,
      coins: coins.length,
      checkpoints: checkpoints.length,
      height: Math.round((Math.max(...blocks.map((b) => b.y), 0) + 1) * LAYER)
    }
  };
}

function buildSeed(id) {
  let h = 2166136261;
  for (let i = 0; i < id.length; i++) {
    h ^= id.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

function mulberry(a) {
  return function () {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
