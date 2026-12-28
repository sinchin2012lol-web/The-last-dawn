// Генератор уровней. Один и тот же код работает на сервере и в браузере,
// поэтому мир у всех игроков и у сервера абсолютно одинаковый.
import { PLACE_BY_ID, THEMES } from './places.js';
import { buildStudioLevel } from './studio.js';

export function mulberry32(a) {
  return function () {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const DIRS = [
  [1, 0],
  [0, 1],
  [-1, 0],
  [0, -1]
];

function rule(placeId, fn) {
  return fn(PLACE_BY_ID[placeId]);
}

function buildPath(place, rng) {
  const { palette } = THEMES[place.theme];
  const g = place.gen;
  const range = (a, b) => a + rng() * (b - a);
  const platforms = [];
  const coins = [];
  const checkpoints = [];
  const props = [];

  platforms.push({ x: 0, y: 0, z: 0, w: 11, h: 1, d: 11, color: palette[0], kind: 'start' });
  let px = 0;
  let pz = 0;
  let py = 0;
  let heading = Math.floor(rng() * 4);
  let prevW = 11;
  let prevD = 11;
  let colorIdx = 1;
  let coinNo = 0;

  for (let i = 1; i < g.length; i++) {
    // 35% — идём прямо, иначе поворот на 90°
    const straight = rng() < 0.35;
    if (!straight) heading = (heading + (rng() < 0.5 ? 1 : 3)) % 4;
    const [dx, dz] = DIRS[heading];

    const w = range(3.6, 6.2);
    const d = range(3.6, 6.2);
    const gap = range(g.gap[0], g.gap[1]);
    const prevHalf = dx !== 0 ? prevW / 2 : prevD / 2;
    const half = dx !== 0 ? w / 2 : d / 2;

    px += dx * (prevHalf + gap + half);
    pz += dz * (prevHalf + gap + half);
    py += rng() < 0.22 ? 0 : range(g.rise[0], g.rise[1]);

    const baseColor = palette[colorIdx % palette.length];
    colorIdx += rng() < 0.5 ? 1 : 2;

    const plate = { x: +px.toFixed(2), y: +py.toFixed(2), z: +pz.toFixed(2), w: +w.toFixed(2), h: 1, d: +d.toFixed(2), color: baseColor, kind: 'solid', i };
    platforms.push(plate);
    prevW = w;
    prevD = d;

    const top = plate.y + plate.h;

    // Чекпоинт
    if (i % g.checkpointsEvery === 0 && i < g.length - 1) {
      platforms.push({ x: plate.x, y: top, z: plate.z, w: 3.2, h: 0.3, d: 3.2, color: '#ffffff', kind: 'checkpoint', ci: checkpoints.length + 1 });
      checkpoints.push({ i: checkpoints.length + 1, x: plate.x, y: top + 0.3, z: plate.z });
    }

    // Ловушка
    if (rng() < (g.hazard || 0)) {
      const off = (rng() < 0.5 ? -1 : 1) * (Math.min(w, d) / 2 - 1.2);
      const hx = plate.x + (dx === 0 ? off : 0);
      const hz = plate.z + (dx === 0 ? 0 : off);
      platforms.push({ x: +hx.toFixed(2), y: top, z: +hz.toFixed(2), w: 1.9, h: 0.9, d: 1.9, color: '#ff3b1f', kind: 'hazard' });
    } else if (rng() < (g.bounce || 0)) {
      platforms.push({ x: plate.x, y: top, z: plate.z, w: 2.2, h: 0.35, d: 2.2, color: '#ff9f1c', kind: 'bounce' });
      coins.push({ id: 'c' + coinNo++, x: +plate.x.toFixed(2), y: +(top + 2.6).toFixed(2), z: +plate.z.toFixed(2) });
    } else if (rng() < 0.62) {
      coins.push({ id: 'c' + coinNo++, x: +plate.x.toFixed(2), y: +(top + 1.35).toFixed(2), z: +plate.z.toFixed(2) });
    }

    // Пара монет сбоку на широких плитах
    if (w > 5 && d > 5 && rng() < 0.4) {
      coins.push({ id: 'c' + coinNo++, x: +(plate.x + w * 0.28).toFixed(2), y: +(top + 1.35).toFixed(2), z: +(plate.z - d * 0.28).toFixed(2) });
    }
  }

  // Финиш
  const last = platforms[platforms.length - 1];
  const lastTop = last.y + last.h;
  platforms.push({ x: last.x, y: lastTop, z: last.z, w: 3.4, h: 0.35, d: 3.4, color: '#ffffff', kind: 'finish' });
  const finish = { x: last.x, y: lastTop + 0.35, z: last.z };
  for (let k = 0; k < 4; k++) {
    const a = (Math.PI / 2) * k;
    props.push({
      type: 'pillar',
      x: last.x + Math.cos(a) * 2.6,
      y: lastTop,
      z: last.z + Math.sin(a) * 2.6,
      color: '#ffe066',
      h: 4.6
    });
  }

  addAmbience(place, rng, props, platforms, py);

  return { platforms, coins, checkpoints, finish, props, spawn: { x: 0, y: 1.15, z: 0 } };
}

function buildBaseplate(place, rng) {
  const { palette } = THEMES[place.theme];
  const platforms = [];
  const coins = [];
  const checkpoints = [];
  const props = [];
  let coinNo = 0;

  platforms.push({ x: 0, y: -1, z: 0, w: 180, h: 1, d: 180, color: '#8bd450', kind: 'start' });

  // Винтовая башня из блоков в центре-сбоку
  const towerX = 24;
  const towerZ = -18;
  let h = 0;
  let heading = 0;
  let tx = towerX;
  let tz = towerZ;
  const levels = 16;
  for (let i = 0; i < levels; i++) {
    const w = 9 - i * 0.25;
    platforms.push({
      x: +tx.toFixed(2),
      y: +h.toFixed(2),
      z: +tz.toFixed(2),
      w: +w.toFixed(2),
      h: 1,
      d: +(w - 1).toFixed(2),
      color: palette[(i + 1) % palette.length],
      kind: 'solid',
      i
    });
    if (i % 4 === 2) {
      platforms.push({ x: tx, y: h + 1, z: tz, w: 3, h: 0.3, d: 3, color: '#fff', kind: 'checkpoint', ci: checkpoints.length + 1 });
      checkpoints.push({ i: checkpoints.length + 1, x: tx, y: h + 1.3, z: tz });
    }
    if (i % 2 === 0) coins.push({ id: 'c' + coinNo++, x: tx, y: h + 2.4, z: tz });
    if (i % 3 === 1 && i > 2) {
      platforms.push({ x: tx, y: h + 1, z: tz, w: 2.2, h: 0.35, d: 2.2, color: '#ff9f1c', kind: 'bounce' });
    }
    const step = 7.2;
    const [dx, dz] = DIRS[heading];
    tx += dx * step;
    tz += dz * step;
    if (i % 2 === 1) heading = (heading + 1) % 4;
    h += 1.55;
  }

  const last = platforms[platforms.length - 1];
  platforms.push({ x: last.x, y: last.y + 1, z: last.z, w: 3.4, h: 0.35, d: 3.4, color: '#fff', kind: 'finish' });
  const finish = { x: last.x, y: last.y + 1.35, z: last.z };
  for (let k = 0; k < 4; k++) {
    const a = (Math.PI / 2) * k;
    props.push({ type: 'pillar', x: finish.x + Math.cos(a) * 2.6, y: finish.y - 0.35, z: finish.z + Math.sin(a) * 2.6, color: '#ffe066', h: 4.2 });
  }

  // Разбросанные декоративные блоки на плите
  for (let i = 0; i < 26; i++) {
    const r = 16 + rng() * 62;
    const a = rng() * Math.PI * 2;
    const bh = 2 + rng() * 9;
    const bw = 3 + rng() * 7;
    props.push({
      type: 'block',
      x: +(Math.cos(a) * r).toFixed(1),
      y: 0,
      z: +(Math.sin(a) * r).toFixed(1),
      w: +bw.toFixed(1),
      h: +bh.toFixed(1),
      d: +(3 + rng() * 7).toFixed(1),
      color: palette[Math.floor(rng() * palette.length)]
    });
  }
  for (let i = 0; i < 8; i++) {
    coins.push({ id: 'c' + coinNo++, x: +(-40 + rng() * 80).toFixed(1), y: +(1.4 + rng() * 8).toFixed(1), z: +(-40 + rng() * 80).toFixed(1) });
  }
  // Вода вокруг островов — чтобы мир не выглядел одним зелёным полем.
  props.push({ type: 'water', y: -2.4 });

  addAmbience(place, rng, props, platforms, 20);
  return { platforms, coins, checkpoints, finish, props, spawn: { x: 0, y: 1.15, z: 0 } };
}

function addAmbience(place, rng, props, platforms, maxY) {
  const g = place.gen;
  const n = g.deco || 20;
  for (let i = 0; i < n; i++) {
    const p = platforms[Math.floor(rng() * platforms.length)];
    const a = rng() * Math.PI * 2;
    const r = 14 + rng() * 46;
    const isCloud = place.theme === 'plate' ? rng() < 0.6 : rng() < 0.62;
    const s = +(1.8 + rng() * 3.4).toFixed(1);
    // облака держим ниже пути, чтобы не заслонять прыжки
    const y = isCloud ? p.y - 3 - rng() * 16 : p.y + (rng() * 10 - 4);
    props.push({
      type: isCloud ? 'cloud' : 'cube',
      x: +(p.x + Math.cos(a) * r).toFixed(1),
      y: +y.toFixed(1),
      z: +(p.z + Math.sin(a) * r).toFixed(1),
      s
    });
  }

}


// ---------- Гонки ----------
// Кольцевая трасса: плиты по эллипсу, ворота-чекпоинты и стартовая арка.
function buildRaceTrack(place, rng) {
  const { palette } = THEMES[place.theme];
  const g = place.gen;
  const platforms = [];
  const coins = [];
  const checkpoints = [];
  const props = [];
  const segments = g.segments || 44;
  const rx = g.radiusX || 72;
  const rz = g.radiusZ || 46;
  const road = g.road || 13;
  const laps = g.laps || 3;
  let coinNo = 0;

  // Полотно трассы: перекрывающиеся плиты по эллипсу — стыков не видно.
  for (let i = 0; i < segments; i++) {
    const a = (i / segments) * Math.PI * 2;
    const x = Math.cos(a) * rx;
    const z = Math.sin(a) * rz;
    platforms.push({
      x: +x.toFixed(2),
      y: 0,
      z: +z.toFixed(2),
      w: road + 2,
      h: 1,
      d: road + 2,
      color: i % 6 === 0 ? palette[1] : palette[0],
      kind: 'road',
      i
    });
    // бортики по внешнему краю
    if (i % 3 === 0) {
      platforms.push({
        x: +(Math.cos(a) * (rx + road * 0.62)).toFixed(2),
        y: 1,
        z: +(Math.sin(a) * (rz + road * 0.62)).toFixed(2),
        w: 3.6,
        h: 1.2,
        d: 3.6,
        color: '#ffffff',
        kind: 'rail'
      });
    }
    if (i % 3 === 0) {
      coins.push({ id: 'c' + coinNo++, x: +x.toFixed(2), y: 2.2, z: +z.toFixed(2) });
    }
  }

  // Ворота: их надо проезжать по порядку, иначе круг не засчитается.
  const gates = g.checkpoints || 4;
  for (let k = 1; k <= gates; k++) {
    const a = (k / (gates + 1)) * Math.PI * 2 + 0.35;
    const x = Math.cos(a) * rx;
    const z = Math.sin(a) * rz;
    platforms.push({ x: +x.toFixed(2), y: 1.02, z: +z.toFixed(2), w: road, h: 0.08, d: 4.4, color: '#ffffff', kind: 'checkpoint', ci: k });
    checkpoints.push({ i: k, x: +x.toFixed(2), y: 1.3, z: +z.toFixed(2), gate: true });
    for (const side of [-1, 1]) {
      props.push({
        type: 'pillar',
        x: +(x + Math.cos(a) * side * (road / 2 + 1.8)).toFixed(2),
        y: 1,
        z: +(z + Math.sin(a) * side * (road / 2 + 1.8)).toFixed(2),
        color: '#38e08c',
        h: 5.2
      });
    }
  }

  // Старт/финиш: арка и линия прямо перед спавном.
  const startX = rx;
  const finish = { x: startX, y: 1.4, z: 0 };
  platforms.push({ x: startX, y: 1.02, z: 0, w: road, h: 0.2, d: 5, color: '#ffffff', kind: 'finish' });
  for (const side of [-1, 1]) {
    props.push({ type: 'pillar', x: startX + side * (road / 2 + 3.2), y: 1, z: 0, color: '#ffe066', h: 8 });
  }
  props.push({ type: 'beam', x: startX, y: 8.4, z: 0, w: road + 6.4, color: '#ffe066' });

  // Зрители/декор вокруг трассы.
  for (let i = 0; i < (g.deco || 28); i++) {
    const a = rng() * Math.PI * 2;
    const r = 1.25 + rng() * 0.35;
    const bh = 2 + rng() * 12;
    props.push({
      type: 'block',
      x: +(Math.cos(a) * rx * r).toFixed(1),
      y: 0,
      z: +(Math.sin(a) * rz * r).toFixed(1),
      w: +(3 + rng() * 6).toFixed(1),
      h: +bh.toFixed(1),
      d: +(3 + rng() * 6).toFixed(1),
      color: palette[Math.floor(rng() * palette.length)]
    });
  }

  return {
    platforms,
    coins,
    checkpoints,
    finish,
    props,
    laps,
    race: true,
    spawn: { x: startX, y: 1.15, z: -13 },
    spawnYaw: 0
  };
}

// ---------- Blox Fruits ----------
// Острова, фрукты на деревьях и враги: бандиты, громилы и босс.
function buildFruitsWorld(place, rng) {
  const { palette } = THEMES[place.theme];
  const g = place.gen;
  const platforms = [];
  const coins = [];
  const props = [];
  const fruits = [];
  const enemies = [];
  const islandCount = g.islands || 5;
  const colors = ['#ff4d6d', '#ffd166', '#8ce0c4', '#b18cff', '#4ea8ff', '#ff9f1c'];

  // Стартовый остров в центре, остальные — кольцом вокруг.
  const centers = [{ x: 0, z: 0, r: 26 }];
  for (let i = 1; i < islandCount; i++) {
    const a = ((i - 1) / (islandCount - 1)) * Math.PI * 2;
    const r = 62 + (i % 2 ? 14 : 0);
    centers.push({ x: +(Math.cos(a) * r).toFixed(1), z: +(Math.sin(a) * r).toFixed(1), r: 20 + rng() * 6 });
  }

  for (let i = 0; i < centers.length; i++) {
    const cx = centers[i].x;
    const cz = centers[i].z;

    // Остров — одна большая плита плюс пара «уступов» по краям для формы.
    const size = i === 0 ? 64 : 42;
    platforms.push({ x: +cx.toFixed(2), y: 0, z: +cz.toFixed(2), w: size, h: 1, d: size, color: '#8bd450', kind: 'island' });
    platforms.push({ x: +(cx + size * 0.42).toFixed(2), y: 0, z: +(cz - size * 0.28).toFixed(2), w: size * 0.4, h: 1, d: size * 0.4, color: '#7cc248', kind: 'island' });
    platforms.push({ x: +(cx - size * 0.36).toFixed(2), y: 0, z: +(cz + size * 0.32).toFixed(2), w: size * 0.34, h: 1, d: size * 0.34, color: '#7cc248', kind: 'island' });

    // Пальмы
    for (let k = 0; k < 3; k++) {
      props.push({
        type: 'palm',
        x: +(cx + (rng() - 0.5) * 26).toFixed(1),
        y: 1,
        z: +(cz + (rng() - 0.5) * 26).toFixed(1),
        h: +(4 + rng() * 3).toFixed(1)
      });
    }

    // Фрукты на острове
    const fruitsHere = Math.max(2, Math.round((g.fruits || 20) / centers.length));
    for (let k = 0; k < fruitsHere; k++) {
      fruits.push({
        id: 'f' + fruits.length,
        x: +(cx + (rng() - 0.5) * 30).toFixed(1),
        y: +(2.2 + rng() * 2.4).toFixed(1),
        z: +(cz + (rng() - 0.5) * 30).toFixed(1),
        color: colors[fruits.length % colors.length]
      });
    }

    // Враги острова: чем дальше, тем сильнее
    const enemiesHere = i === 0 ? 0 : Math.max(1, Math.round((g.enemies || 12) / (centers.length - 1)));
    for (let k = 0; k < enemiesHere; k++) {
      const lvl = 1 + Math.floor(i * 2.4 + rng() * 3);
      enemies.push({
        id: 'e' + enemies.length,
        kind: lvl >= 8 ? 'brute' : 'bandit',
        x: +(cx + (rng() - 0.5) * 24).toFixed(1),
        y: 1,
        z: +(cz + (rng() - 0.5) * 24).toFixed(1),
        level: lvl,
        hp: 30 + lvl * 12,
        maxHp: 30 + lvl * 12,
        boss: false
      });
    }

    coins.push({ id: 'c' + coins.length, x: +cx.toFixed(1), y: 2.4, z: +cz.toFixed(1) });
  }

  // Мостики: от стартового острова к кольцу и дальше по кольцу
  const links = [[centers[0], centers[1]]];
  for (let i = 1; i < centers.length - 1; i++) links.push([centers[i], centers[i + 1]]);
  if (centers.length > 2) links.push([centers[centers.length - 1], centers[1]]);
  for (const [a, b] of links) {
    const steps = Math.max(3, Math.round(Math.hypot(b.x - a.x, b.z - a.z) / 11));
    for (let k = 1; k < steps; k++) {
      const t = k / steps;
      platforms.push({
        x: +(a.x + (b.x - a.x) * t).toFixed(2),
        y: 0.03,
        z: +(a.z + (b.z - a.z) * t).toFixed(2),
        w: 7,
        h: 1,
        d: 7,
        color: '#b98a5a',
        kind: 'bridge'
      });
    }
  }

  // Босс на дальнем острове
  if (g.boss) {
    const far = centers.reduce((best, c) => (Math.hypot(c.x, c.z) > Math.hypot(best.x, best.z) ? c : best), centers[0]);
    enemies.push({
      id: 'boss',
      kind: 'boss',
      x: +far.x.toFixed(1),
      y: 1,
      z: +(far.z + 6).toFixed(1),
      level: 20,
      hp: 1200,
      maxHp: 1200,
      boss: true
    });
    props.push({ type: 'pillar', x: far.x, y: 1, z: far.z - 8, color: '#ff3366', h: 12 });
  }

  // Вода вокруг островов — чтобы мир не выглядел одним зелёным полем.
  props.push({ type: 'water', y: -2.4 });

  addAmbience(place, rng, props, platforms, 20);
  // В Blox Fruits облака поднимаем выше островов, чтобы не висели под ногами.
  for (const p of props) {
    if (p.type === 'cloud') p.y = Math.abs(p.y) + 26;
  }

  return {
    platforms,
    coins,
    checkpoints: [],
    finish: { x: 0, y: 2, z: 0 },
    props,
    fruits,
    enemies,
    fruitsMode: true,
    spawn: { x: 0, y: 1.15, z: 0 }
  };
}

const cache = new Map();

export function generateLevel(placeId) {
  if (cache.has(placeId)) return cache.get(placeId);
  const place = PLACE_BY_ID[placeId];
  if (!place) return null;
  const rng = mulberry32(place.seed);
  const data =
    place.mode === 'race'
      ? buildRaceTrack(place, rng)
      : place.mode === 'fruits'
        ? buildFruitsWorld(place, rng)
        : place.gen.baseplate
          ? buildBaseplate(place, rng)
          : buildPath(place, rng);

  let minX = Infinity;
  let maxX = -Infinity;
  let minZ = Infinity;
  let maxZ = -Infinity;
  let maxY = -Infinity;
  let minY = Infinity;
  for (const p of data.platforms) {
    minX = Math.min(minX, p.x - p.w / 2);
    maxX = Math.max(maxX, p.x + p.w / 2);
    minZ = Math.min(minZ, p.z - p.d / 2);
    maxZ = Math.max(maxZ, p.z + p.d / 2);
    maxY = Math.max(maxY, p.y + p.h);
    minY = Math.min(minY, p.y);
  }

  const level = {
    id: place.id,
    title: place.title,
    theme: THEMES[place.theme],
    themeKey: place.theme,
    difficulty: place.difficulty,
    genre: place.genre,
    mode: place.mode || 'obby',
    laps: data.laps || 0,
    desc: place.desc,
    creator: place.creator,
    ...data,
    bounds: {
      minX: Math.floor(minX - 25),
      maxX: Math.ceil(maxX + 25),
      minZ: Math.floor(minZ - 25),
      maxZ: Math.ceil(maxZ + 25),
      minY: Math.floor(minY - 80),
      maxY: Math.ceil(maxY + 60)
    },
    stats: {
      platforms: data.platforms.filter((p) => p.kind !== 'hazard' && p.kind !== 'checkpoint' && p.kind !== 'finish' && p.kind !== 'bounce').length,
      coins: data.coins.length,
      checkpoints: data.checkpoints.length,
      height: Math.round(maxY)
    }
  };
  cache.set(placeId, level);
  return level;
}

// Приблизительная высота стартовой площадки — нужна серверу для проверки координат.
export function levelCoins(placeId) {
  return generateLevel(placeId).coins;
}

// ---------- Пользовательские миры из BLOXTOPIA Studio ----------
const customCache = new Map();

/** Уровень для любого места: готового или собранного игроком в Студии. */
export function levelFromPlace(place) {
  if (!place) return null;
  if (Array.isArray(place.blocks)) {
    const key = `${place.id}:${place.updatedAt || 0}`;
    if (customCache.has(key)) return customCache.get(key);
    const theme = THEMES[place.theme] || THEMES.sky;
    const mode = place.mode === 'race' ? 'race' : 'obby';
    const level = {
      id: place.id,
      title: place.title,
      theme,
      themeKey: place.theme,
      difficulty: place.difficulty,
      genre: place.genre,
      mode,
      laps: mode === 'race' ? 3 : 0,
      desc: place.desc,
      creator: place.authorName || place.creator || 'Игрок BLOXTOPIA',
      custom: true,
      ...buildStudioLevel({ ...place, mode })
    };
    customCache.set(key, level);
    return level;
  }
  return generateLevel(place.id);
}
