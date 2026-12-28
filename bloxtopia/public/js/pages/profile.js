import { api } from '../api.js';
import { esc, fmtNum, fmtMs, fmtDate, toast } from '../ui.js';
import { createAvatarPreview } from '../avatar3d.js';

export async function render({ state, name }) {
  if (!name && !state.user) {
    return {
      title: 'Профиль',
      html: `<div class="container page"><div class="empty" style="max-width:520px;margin:40px auto">
        <h2 style="margin:0 0 8px">Нужен аккаунт</h2>
        <p style="margin:0 0 18px">Войди или зарегистрируйся, чтобы видеть профиль, рекорды и монеты.</p>
        <div style="display:flex;gap:10px;justify-content:center"><a class="btn dark" href="#/login">Войти</a><a class="btn ghost" href="#/signup">Регистрация</a></div>
      </div></div>`
    };
  }

  const target = name || state.user.name;
  const [{ player }, lb] = await Promise.all([api.profile(target), api.leaderboard()]);
  const isMe = state.user && state.user.name === player.name;
  const best = player.best || [];

  const achievements = [
    { id: 'visit', title: 'Первый визит', desc: 'Зайди в любой мир', done: player.stats.visits >= 1, color: '#0f7bd7', icon: 'M8 5.5v13l11-6.5z' },
    { id: 'finish', title: 'Первый финиш', desc: 'Доберись до вершины', done: player.stats.finishes >= 1, color: '#0f9d58', icon: 'm12 3 2.6 5.5 6 .9-4.3 4.2 1 6-5.3-2.9-5.3 2.9 1-6L3.4 9.4l6-.9z' },
    { id: 'coins50', title: 'Коллекционер', desc: 'Собери 50 монет', done: player.stats.coins >= 50, color: '#c47f00', icon: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zm1 4v1.2c1.6.3 2.6 1.3 2.6 2.7h-2c0-.5-.5-.8-1.5-.8s-1.4.3-1.4.7.4.6 1.7.9c2 .4 3.4 1 3.4 2.9 0 1.5-1.1 2.5-2.8 2.8V19h-2v-1.2c-1.7-.3-2.8-1.4-2.8-2.9h2c0 .6.6 1 1.7 1 1 0 1.5-.3 1.5-.8s-.5-.7-1.8-1c-2-.4-3.3-1-3.3-2.8 0-1.5 1.1-2.4 2.7-2.7V7z' },
    { id: 'rich', title: 'Блокс-богач', desc: 'Накопи 500 блоксбаксов', done: player.stats.bloxbux >= 500, color: '#8e44ad', icon: 'M12 2 3 7v10l9 5 9-5V7zm0 4.6 5 2.8v5.2l-5 2.8-5-2.8V9.4z' },
    { id: 'regular', title: 'Постоянный игрок', desc: '10 заходов в миры', done: player.stats.visits >= 10, color: '#e2231a', icon: 'M13 2 4 14h6l-1 8 9-12h-6z' },
    { id: 'record', title: 'Рекордсмен', desc: 'Сохрани личное время на финише', done: best.length >= 1, color: '#0f9d58', icon: 'M6 3h12v6a6 6 0 0 1-12 0zm-2 2h2v3H4zm14 0h2v3h-2zM11 15h2v4h3v2H8v-2h3z' }
  ];

  const bestTable = best.length
    ? `<table class="table"><thead><tr><th>Мир</th><th>Лучшее время</th></tr></thead><tbody>
        ${best.map((b) => `<tr><td><a href="#/games/${esc(b.placeId)}" style="font-weight:600">${esc(b.title)}</a></td><td style="font-variant-numeric:tabular-nums;font-weight:700">${fmtMs(b.ms)}</td></tr>`).join('')}
      </tbody></table>`
    : `<div class="empty" style="padding:34px 16px">Пока нет финишей. <a href="#/discover" style="color:#0f7bd7;font-weight:700">Выбери мир</a> и доберись до вершины.</div>`;

  return {
    title: player.name,
    html: `<div class="container page">
      <div class="profile-head">
        <div class="profile-avatar"><canvas id="profile-avatar-canvas"></canvas></div>
        <div style="flex:1;min-width:200px">
          <h1>${esc(player.name)}</h1>
          <div class="joined">Играет с ${fmtDate(player.createdAt)}${isMe ? ' · это ты' : ''}</div>
          <div style="display:flex;gap:8px;margin-top:14px;flex-wrap:wrap">
            ${isMe ? `<a class="btn dark sm" href="#/avatar">Изменить аватар</a>` : `<a class="btn dark sm" href="#/discover">Играть вместе</a>`}
            <a class="btn sm" href="#/discover">Все игры</a>
          </div>
        </div>
      </div>

      <div class="cols">
        <div>
          <div class="profile-grid">
            <div class="big-stat"><div class="k">Блоксбаксы</div><div class="v">${fmtNum(player.stats.bloxbux)}</div></div>
            <div class="big-stat"><div class="k">Монеты</div><div class="v">${fmtNum(player.stats.coins)}</div></div>
            <div class="big-stat"><div class="k">Визиты</div><div class="v">${fmtNum(player.stats.visits)}</div></div>
            <div class="big-stat"><div class="k">Финиши</div><div class="v">${fmtNum(player.stats.finishes)}</div></div>
          </div>
          <div class="panel" style="margin-top:20px">
            <h2>Достижения</h2>
            <div class="ach-grid">
              ${achievements
                .map(
                  (a) => `<div class="ach ${a.done ? '' : 'locked'}">
                    <span class="ic" style="background:${a.color}1f;color:${a.color}"><svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor"><path d="${a.icon}"/></svg></span>
                    <span><b>${esc(a.title)}</b><small>${esc(a.desc)}</small></span>
                  </div>`
                )
                .join('')}
            </div>
          </div>
          <div class="panel" style="margin-top:20px">
            <h2>Личные рекорды</h2>
            ${bestTable}
          </div>
        </div>
        <aside class="panel">
          <h2>Топ игроков</h2>
          <div class="best">
            ${lb.players
              .map(
                (p, i) => `<div class="best-row"><span class="place">${i + 1}</span><a class="name" href="#/profile/${encodeURIComponent(p.name)}" style="${p.name === player.name ? 'color:#0f7bd7' : ''}">${esc(p.name)}</a><span class="time">${fmtNum(p.coins)}</span></div>`
              )
              .join('') || '<div style="color:#6d7380;font-size:13.5px">Пока пусто</div>'}
          </div>
          <div style="font-size:12px;color:#8a909c;margin-top:12px">Сортировка по собранным монетам за всё время.</div>
        </aside>
      </div>
    </div>`,
    mount(root) {
      const canvas = root.querySelector('#profile-avatar-canvas');
      const preview = createAvatarPreview(canvas, player.avatar, { autoRotate: true, yaw: 0.4 });
      return () => preview.dispose();
    }
  };
}
