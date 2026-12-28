// Мелкие UI-помощники и общие кусочки разметки.
export const esc = (s) =>
  String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

export const fmtNum = (n) => new Intl.NumberFormat('ru-RU').format(Math.round(n || 0));

// «1 игрок», «2 игрока», «5 игроков» — чтобы живые счётчики читались по-русски
export function playersLabel(n) {
  const num = Math.round(Number(n) || 0);
  const mod10 = num % 10;
  const mod100 = num % 100;
  if (mod10 === 1 && mod100 !== 11) return `${num} игрок`;
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return `${num} игрока`;
  return `${num} игроков`;
}

export function fmtMs(ms) {
  if (!ms && ms !== 0) return '—';
  const total = ms / 1000;
  const m = Math.floor(total / 60);
  const s = total - m * 60;
  return m > 0 ? `${m}:${s.toFixed(1).padStart(4, '0')}` : `${s.toFixed(1)} с`;
}

export function fmtDate(ts) {
  try {
    return new Date(ts).toLocaleDateString('ru-RU', { day: 'numeric', month: 'long', year: 'numeric' });
  } catch {
    return '—';
  }
}

export const diffClass = (d) => ({ Легко: 'easy', Средне: 'medium', Сложно: 'hard' }[d] || '');

export function toast(text, type = '') {
  const root = document.getElementById('toast-root');
  if (!root) return;
  const node = document.createElement('div');
  node.className = 'toast ' + type;
  node.textContent = text;
  root.appendChild(node);
  setTimeout(() => {
    node.style.transition = 'opacity .25s, transform .25s';
    node.style.opacity = '0';
    node.style.transform = 'translateY(8px)';
    setTimeout(() => node.remove(), 260);
  }, 2600);
}

export function avatarBadge(avatar) {
  const skin = avatar?.skin || '#f5cd30';
  const shirt = avatar?.shirt || '#0f9bd7';
  return `<div class="mini-avatar" style="background:${esc(shirt)}">
    <div style="position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);width:60%;height:62%;background:${esc(skin)};border-radius:24%">
      <div style="position:absolute;left:20%;top:34%;width:17%;height:22%;background:#191b1f;border-radius:50%"></div>
      <div style="position:absolute;right:20%;top:34%;width:17%;height:22%;background:#191b1f;border-radius:50%"></div>
      <div style="position:absolute;left:30%;bottom:20%;width:40%;height:12%;border-bottom:2px solid #191b1f;border-radius:0 0 999px 999px"></div>
    </div>
  </div>`;
}

export function gameCard(p) {
  const live = Math.max(0, Math.round(p.online || 0));
  return `<a class="card" href="#/games/${esc(p.id)}">
    <div class="thumb">
      <img src="${esc(p.thumb)}" alt="${esc(p.title)}" loading="lazy">
      <div class="badge-live ${live ? '' : 'is-zero'}" title="${live ? `Сейчас играют: ${live}` : 'Сейчас никого — заходи первым'}"><span class="dot"></span>${fmtNum(live)}</div>
      ${p.custom ? `<div class="badge-author">мир игрока</div>` : ''}
      <div class="play-hover"><span>Играть</span></div>
    </div>
    <h3>${esc(p.title)}</h3>
    <p class="meta">${p.mode === 'race' ? 'Гонки' : p.mode === 'fruits' ? 'Blox Fruits' : esc(p.genre)}<span class="sep"></span><span class="diff ${diffClass(p.difficulty)}">${esc(p.difficulty)}</span>${p.custom ? `<span class="sep"></span><span class="by">${esc(p.author || 'игрок')}</span>` : ''}</p>
  </a>`;
}

export function section(title, moreHref, moreText = 'Смотреть все') {
  return `<div class="section-head"><h2>${esc(title)}</h2>${moreHref ? `<a class="more" href="${moreHref}">${esc(moreText)}</a>` : ''}</div>`;
}

export const icons = {
  search: `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><circle cx="11" cy="11" r="7"></circle><path d="m20 20-3.5-3.5"></path></svg>`,
  play: `<svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor"><path d="M8 5.5v13l11-6.5z"></path></svg>`,
  back: `<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M15 5l-7 7 7 7"></path></svg>`,
  users: `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M16 20v-1.5a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4V20"></path><circle cx="9" cy="7" r="3.4"></circle><path d="M17 4.2a3.4 3.4 0 0 1 0 6.6M22 20v-1.5a4 4 0 0 0-3-3.8"></path></svg>`,
  star: `<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><path d="m12 3 2.6 5.5 6 .9-4.3 4.2 1 6-5.3-2.9-5.3 2.9 1-6L3.4 9.4l6-.9z"></path></svg>`,
  bolt: `<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><path d="M13 2 4 14h6l-1 8 9-12h-6z"></path></svg>`
};
