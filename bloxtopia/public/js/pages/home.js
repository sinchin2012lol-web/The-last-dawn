import { esc, fmtNum, gameCard, section, icons, playersLabel } from '../ui.js';

export async function render({ app, state }) {
  const data = await app.getPlaces();
  const places = data.places;
  const featured = places.find((p) => p.id === 'obby-tower') || places[0];
  const popular = [...places].sort((a, b) => b.online - a.online);
  const online = data.totalOnline;

  const hero = `
  <section class="hero">
    <div class="hero-main">
      <img src="/api/thumb/${esc(featured.id)}.svg?w=1400&h=650" alt="${esc(featured.title)}">
      <a class="hero-cover" href="#/games/${esc(featured.id)}" aria-label="${esc(featured.title)}"></a>
      <div class="hero-content">
        <div>
          <div class="hero-badge"><span class="live-dot"></span>${featured.online > 0 ? `${playersLabel(featured.online)} прямо сейчас` : 'Никого онлайн — заходи первым'}</div>
          <h1>${esc(featured.title)}</h1>
          <p>${esc(featured.tagline)}. ${esc(featured.desc.split('.')[0])}.</p>
        </div>
        <div class="hero-actions">
          <a class="btn lg light" href="#/play/${esc(featured.id)}">${icons.play} Играть</a>
          <a class="btn lg" href="#/games/${esc(featured.id)}" style="background:rgba(255,255,255,.16);color:#fff;backdrop-filter:blur(6px)">Подробнее</a>
        </div>
      </div>
    </div>
    <aside class="hero-side">
      <div class="label">Сейчас в BLOXTOPIA</div>
      <div style="display:flex;align-items:center;gap:12px">
        <span class="live-dot"></span>
        <div class="big-number">${fmtNum(online)}</div>
      </div>
      <div class="divider"></div>
      <div class="stat-row"><span>Миров</span><b>${places.length}</b></div>
      <div class="stat-row"><span>Максимум на сервере</span><b>12</b></div>
      <div class="hint">Настоящие игроки: число обновляется каждые пару секунд. Заходи на любой сервер, прыгай по блокам и собирай монеты.</div>
      ${state.user ? `<a class="btn dark" href="#/discover">Выбрать игру</a>` : `<a class="btn dark" href="#/signup">Создать аккаунт</a>`}
    </aside>
  </section>`;

  const studioPromo = `
  <section class="section">
    <div class="studio-cta">
      <div>
        <div class="studio-kicker">Новое</div>
        <h2>BLOXTOPIA Studio — собери свой мир</h2>
        <p>Ставь плиты, батуты, лаву и монеты на сетку, настраивай тему и публикуй. Твой мир появится в каталоге, и в него смогут зайти другие игроки.</p>
        <a class="btn dark" href="#/studio">Открыть Студию</a>
      </div>
      <div class="studio-cta-blocks" aria-hidden="true">
        <span></span><span></span><span></span><span></span><span></span><span></span><span></span><span></span><span></span>
      </div>
    </div>
  </section>`;

  const features = `
  <section class="section">
    <div class="grid" style="grid-template-columns:repeat(auto-fit,minmax(240px,1fr))">
      <div class="panel" style="display:flex;gap:14px;align-items:flex-start">
        <div style="width:38px;height:38px;border-radius:11px;background:#eaf4ff;color:#0f7bd7;display:grid;place-items:center;flex-shrink:0">${icons.users}</div>
        <div><h2 style="margin:0 0 4px">Живые серверы</h2><div style="font-size:13.5px;color:#6d7380;line-height:1.5">Заходи в комнату и видь других игроков: чат, прыжки и гонка до финиша.</div></div>
      </div>
      <div class="panel" style="display:flex;gap:14px;align-items:flex-start">
        <div style="width:38px;height:38px;border-radius:11px;background:#fff6e5;color:#c47f00;display:grid;place-items:center;flex-shrink:0">${icons.star}</div>
        <div><h2 style="margin:0 0 4px">Свой аватар</h2><div style="font-size:13.5px;color:#6d7380;line-height:1.5">Цвета, лицо и шляпа — собери блочного персонажа и покажи его другим.</div></div>
      </div>
      <div class="panel" style="display:flex;gap:14px;align-items:flex-start">
        <div style="width:38px;height:38px;border-radius:11px;background:#eafaf1;color:#0f9d58;display:grid;place-items:center;flex-shrink:0">${icons.bolt}</div>
        <div><h2 style="margin:0 0 4px">Монеты и рекорды</h2><div style="font-size:13.5px;color:#6d7380;line-height:1.5">Собирай монеты, забирай блоксбаксы за финиш и бей рекорды времени.</div></div>
      </div>
    </div>
  </section>`;

  return {
    title: 'Главная',
    html: `<div class="container page">
      ${hero}
      <section class="section">
        ${section('Популярное сейчас', '#/discover', 'Весь каталог')}
        <div class="rail">${popular.slice(0, 6).map(gameCard).join('')}</div>
      </section>
      <section class="section">
        ${section('Все миры', '#/discover', 'Открыть каталог')}
        <div class="grid">${places.map(gameCard).join('')}</div>
      </section>
      ${studioPromo}
      ${features}
    </div>`
  };
}
