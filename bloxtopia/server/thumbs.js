// Изометрические превью мест: SVG генерируется прямо из геометрии уровня,
// поэтому каждая карточка в каталоге — настоящая миниатюра мира.
import { THEMES } from '../shared/places.js';
import { levelFromPlace, mulberry32 } from '../shared/level.js';
import * as store from './store.js';

const COS = Math.cos(Math.PI / 6);
const SIN = 0.5;

function shade(hex, k) {
  const n = parseInt(hex.slice(1), 16);
  const r = Math.round(((n >> 16) & 255) * k);
  const g = Math.round(((n >> 8) & 255) * k);
  const b = Math.round((n & 255) * k);
  return `rgb(${r},${g},${b})`;
}

function poly(points, fill, extra = '') {
  return `<polygon points="${points.map((p) => p.map((v) => v.toFixed(1)).join(',')).join(' ')}" fill="${fill}" ${extra}/>`;
}

const cache = new Map();

export function thumbnail(placeId, width = 960, height = 540) {
  const W = Math.max(320, Math.min(2400, Math.round(width)));
  const H = Math.max(200, Math.min(1400, Math.round(height)));
  const place = store.getPlace(placeId);
  if (!place) return null;
  const key = `${placeId}:${place.updatedAt || 0}:${W}x${H}`;
  if (cache.has(key)) return cache.get(key);
  const level = levelFromPlace(place);
  const theme = THEMES[place.theme] || THEMES.sky;

  const boxes = [];
  for (const p of level.platforms) {
    if (p.kind === 'hazard') continue;
    boxes.push({
      x1: p.x - p.w / 2,
      x2: p.x + p.w / 2,
      z1: p.z - p.d / 2,
      z2: p.z + p.d / 2,
      y1: p.y,
      y2: p.y + p.h,
      color: p.kind === 'start' ? theme.palette[0] : p.color,
      kind: p.kind,
      huge: p.w * p.d > 5000
    });
  }
  for (const pr of level.props) {
    if (pr.type === 'block' || pr.type === 'pillar') {
      const w = pr.w || 0.7;
      const d = pr.d || 0.7;
      boxes.push({ x1: pr.x - w / 2, x2: pr.x + w / 2, z1: pr.z - d / 2, z2: pr.z + d / 2, y1: pr.y, y2: pr.y + (pr.h || 2), color: pr.color || '#ffffff', kind: 'deco' });
    }
  }

  // Проекция
  const proj = (x, y, z) => [(x - z) * COS, (x + z) * SIN - y];
  let minX = Infinity;
  let maxX = -Infinity;
  let minY = Infinity;
  let maxY = -Infinity;
  const fit = boxes.filter((b) => !b.huge).length ? boxes.filter((b) => !b.huge) : boxes;
  for (const b of fit) {
    for (const x of [b.x1, b.x2]) {
      for (const z of [b.z1, b.z2]) {
        for (const y of [b.y1, b.y2]) {
          const [sx, sy] = proj(x, y, z);
          minX = Math.min(minX, sx);
          maxX = Math.max(maxX, sx);
          minY = Math.min(minY, sy);
          maxY = Math.max(maxY, sy);
        }
      }
    }
  }
  const padX = Math.round(W * 0.07);
  const padTop = Math.round(H * 0.1);
  const padBottom = Math.round(H * 0.14);
  const scale = Math.min((W - padX * 2) / (maxX - minX || 1), (H - padTop - padBottom) / (maxY - minY || 1)) * 0.94;
  const ox = padX + ((W - padX * 2) - (maxX - minX) * scale) / 2 - minX * scale;
  const oy = padTop + ((H - padTop - padBottom) - (maxY - minY) * scale) / 2 - minY * scale;
  const map = ([sx, sy]) => [sx * scale + ox, sy * scale + oy];

  boxes.sort((a, b) => (a.x1 + a.x2 + a.z1 + a.z2) - (b.x1 + b.x2 + b.z1 + b.z2) || a.y1 - b.y1);

  let shapes = '';
  for (const b of boxes) {
    const top = [map(proj(b.x1, b.y2, b.z1)), map(proj(b.x2, b.y2, b.z1)), map(proj(b.x2, b.y2, b.z2)), map(proj(b.x1, b.y2, b.z2))];
    const right = [map(proj(b.x2, b.y1, b.z1)), map(proj(b.x2, b.y2, b.z1)), map(proj(b.x2, b.y2, b.z2)), map(proj(b.x2, b.y1, b.z2))];
    const left = [map(proj(b.x1, b.y1, b.z2)), map(proj(b.x2, b.y1, b.z2)), map(proj(b.x2, b.y2, b.z2)), map(proj(b.x1, b.y2, b.z2))];
    let topColor = b.color;
    if (b.kind === 'checkpoint') topColor = theme.checkpoint;
    if (b.kind === 'finish') topColor = theme.finish;
    if (b.kind === 'bounce') topColor = theme.bounce;
    const edge = 'stroke="rgba(16,24,38,0.12)" stroke-width="1" stroke-linejoin="round"';
    shapes += poly(left, shade(topColor, 0.66), edge) + poly(right, shade(topColor, 0.82), edge) + poly(top, shade(topColor, 1), edge) + poly(top, 'rgba(255,255,255,0.14)');
  }

  // Монетки и флажки
  let extras = '';
  const coinR = Math.max(2.2, Math.min(5.5, 0.62 * scale));
  for (const c of level.coins) {
    const [cx, cy] = map(proj(c.x, c.y, c.z));
    extras += `<circle cx="${cx.toFixed(1)}" cy="${cy.toFixed(1)}" r="${coinR.toFixed(1)}" fill="${theme.coin}" stroke="rgba(120,80,0,0.35)" stroke-width="0.8"/>`;
  }
  // Фрукты (Blox Fruits) — яркие точки вместо флажка финиша
  const fruitR = Math.max(2.4, Math.min(6, 0.5 * scale));
  for (const fr of level.fruits || []) {
    const [ix, iy] = map(proj(fr.x, fr.y, fr.z));
    extras += `<circle cx="${ix.toFixed(1)}" cy="${iy.toFixed(1)}" r="${fruitR.toFixed(1)}" fill="${fr.color}" stroke="rgba(0,0,0,0.18)" stroke-width="0.8"/><circle cx="${(ix - fruitR * 0.3).toFixed(1)}" cy="${(iy - fruitR * 0.35).toFixed(1)}" r="${(fruitR * 0.28).toFixed(1)}" fill="rgba(255,255,255,0.65)"/>`;
  }

  if (place.mode !== 'fruits') {
    const [fx, fy] = map(proj(level.finish.x, level.finish.y + 7, level.finish.z));
    // Флажок финиша: держим древко и полотнище внутри кадра, чтобы не было обрезанных белых полос
    const poleH = Math.max(8, Math.min(Math.max(14, 22 * scale), fy - 24));
    const flagW = Math.max(10, Math.min(Math.max(10, 15 * scale), W - fx - 8));
    const flagH = Math.max(4, Math.min(Math.max(4, 5 * scale), 12));
    extras += `<g><line x1="${fx}" y1="${fy}" x2="${fx}" y2="${fy - poleH}" stroke="#8894a3" stroke-width="2" stroke-linecap="round"/><path d="M${fx} ${fy - poleH} l${flagW} ${flagH} l-${flagW} ${flagH} z" fill="${theme.finish}"/></g>`;
  }

  // Облака на фоне
  const rng = mulberry32(place.seed + 7);
  let clouds = '';
  const dark = ['neon', 'lava'].includes(place.theme);
  for (let i = 0; i < 7; i++) {
    const cx = rng() * W;
    const cy = 40 + rng() * 250;
    const s = 0.6 + rng() * 1.3;
    clouds += `<g opacity="${(dark ? 0.06 + rng() * 0.1 : 0.16 + rng() * 0.3).toFixed(2)}" fill="${theme.cloud}"><ellipse cx="${cx}" cy="${cy}" rx="${55 * s}" ry="${20 * s}"/><ellipse cx="${cx + 38 * s}" cy="${cy - 10 * s}" rx="${40 * s}" ry="${17 * s}"/><ellipse cx="${cx - 42 * s}" cy="${cy + 4 * s}" rx="${36 * s}" ry="${14 * s}"/></g>`;
  }

  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">
<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${theme.skyTop}"/><stop offset="0.72" stop-color="${theme.skyBottom}"/><stop offset="1" stop-color="${shade(theme.skyBottom, 0.93)}"/></linearGradient>
<radialGradient id="glow" cx="0.78" cy="0.2" r="0.5"><stop offset="0" stop-color="${theme.sun}" stop-opacity="0.95"/><stop offset="0.4" stop-color="${theme.sun}" stop-opacity="0.35"/><stop offset="1" stop-color="${theme.sun}" stop-opacity="0"/></radialGradient>
<linearGradient id="vig" x1="0" y1="0" x2="0" y2="1"><stop offset="0.55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.28"/></linearGradient>
</defs>
<rect width="${W}" height="${H}" fill="url(#sky)"/>
<rect width="${W}" height="${H}" fill="url(#glow)"/>
${clouds}
<g>${shapes}</g>
${extras}
<rect width="${W}" height="${H}" fill="url(#vig)"/>
</svg>`;
  cache.set(key, svg);
  return svg;
}
