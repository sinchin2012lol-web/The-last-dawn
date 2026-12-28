import { api } from '../api.js';
import { esc, fmtNum, fmtMs, gameCard, section, icons, diffClass, playersLabel } from '../ui.js';

export async function render({ id }) {
  const data = await api.place(id);
  const p = data.place;
  const t = data.trajectory;
  const best = data.bestTimes || [];
  const mode = p.mode || 'obby';
  const modeLabel = mode === 'race' ? 'Гонки' : mode === 'fruits' ? 'Blox Fruits' : 'Обби';
  const statLabels =
    mode === 'race'
      ? ['Платформы', 'Монеты', 'Ворота', 'Круги']
      : mode === 'fruits'
        ? ['Острова', 'Фрукты', 'Враги', 'Уровень']
        : ['Платформы', 'Монеты', 'Чекпоинты', 'Высота'];
  const statValues =
    mode === 'race'
      ? [fmtNum(t.platforms), fmtNum(t.coins), fmtNum(t.checkpoints), String(p.laps || 3)]
      : mode === 'fruits'
        ? [fmtNum(t.platforms), fmtNum(t.fruits || 0), fmtNum(t.enemies || 0), '20']
        : [fmtNum(t.platforms), fmtNum(t.coins), fmtNum(t.checkpoints), `${fmtNum(t.height)} м`];

  const controls =
    mode === 'race'
      ? `<div class="key-row"><kbd>W</kbd><span>газ</span></div>
         <div class="key-row"><kbd>S</kbd><span>тормоз и задний ход</span></div>
         <div class="key-row"><kbd>A</kbd><kbd>D</kbd><span>руль</span></div>
         <div class="key-row"><kbd>Enter</kbd><span>чат</span></div>
         <div class="key-row"><kbd>F11</kbd><span>игра на весь экран</span></div>
         <div class="key-row"><kbd>Esc</kbd><span>выйти из игры</span></div>`
      : mode === 'fruits'
        ? `<div class="key-row"><kbd>W</kbd><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd><span>бег</span></div>
           <div class="key-row"><kbd>ЛКМ</kbd><kbd>F</kbd><span>удар клинком</span></div>
           <div class="key-row"><kbd>E</kbd><span>съесть фрукт (сила на 12 с)</span></div>
           <div class="key-row"><kbd>Enter</kbd><span>чат</span></div>
           <div class="key-row"><kbd>F11</kbd><span>игра на весь экран</span></div>
           <div class="key-row"><kbd>Esc</kbd><span>выйти из игры</span></div>`
        : `<div class="key-row"><kbd>W</kbd><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd><span>движение</span></div>
           <div class="key-row"><kbd>Пробел</kbd><span>прыжок</span></div>
           <div class="key-row"><kbd>Мышь</kbd><span>камера (клик — захват мыши)</span></div>
           <div class="key-row"><kbd>Shift</kbd><span>бег</span></div>
           <div class="key-row"><kbd>Enter</kbd><span>чат</span></div>
           <div class="key-row"><kbd>F11</kbd><span>игра на весь экран</span></div>
           <div class="key-row"><kbd>Esc</kbd><span>выйти из игры</span></div>`;
  const rooms = data.rooms?.length ? data.rooms : [{ name: 'Сервер 1', players: 0, max: 12 }];

  const bestRows = best.length
    ? best
        .map(
          (b, i) => `<div class="best-row"><span class="place">${i + 1}</span><a class="name" href="#/profile/${encodeURIComponent(b.name)}">${esc(b.name)}</a><span class="time">${fmtMs(b.ms)}</span></div>`
        )
        .join('')
    : `<div style="font-size:13.5px;color:#6d7380;line-height:1.5">Рекордов пока нет. Пройди первым и оставь своё время в таблице.</div>`;

  return {
    title: p.title,
    html: `<div class="container page">
      <a href="#/discover" style="display:inline-flex;align-items:center;gap:6px;font-size:13.5px;font-weight:700;color:#6d7380;margin-bottom:14px">${icons.back} Весь каталог</a>
      <div class="game-hero">
        <img src="/api/thumb/${esc(p.id)}.svg?w=1600&h=620" alt="${esc(p.title)}">
        <div class="inner">
          <div>
            <h1>${esc(p.title)}</h1>
            <div class="by">от <b>${esc(p.creator)}</b> · ${esc(modeLabel)}${mode === 'obby' && p.genre !== modeLabel ? ` · ${esc(p.genre)}` : ''} · <span class="diff ${diffClass(p.difficulty)}" style="color:inherit;opacity:.9">${esc(p.difficulty)}</span></div>
          </div>
          <div class="hero-actions">
            <a class="btn lg light" href="#/play/${esc(p.id)}">${icons.play} Играть</a>
          </div>
        </div>
      </div>

      <div class="game-body">
        <div>
          <div class="panel">
            <h2>Об игре</h2>
            <p class="prose">${esc(p.desc)}</p>
            <div class="stat-grid">
              ${statLabels.map((k, i) => `<div class="stat-box"><div class="k">${esc(k)}</div><div class="v">${statValues[i]}</div></div>`).join('')}
            </div>
          </div>

          <div class="panel" style="margin-top:18px">
            <h2>Управление · ${esc(modeLabel)}</h2>
            <div class="keys">${controls}</div>
          </div>

          <section class="section" style="margin-top:26px">
            ${section('Похожие миры', '#/discover', 'Все игры')}
            <div class="rail">${data.related.map(gameCard).join('')}</div>
          </section>
        </div>

        <aside class="play-panel">
          <div class="panel">
            <button class="btn dark lg" data-play="${esc(p.id)}" style="width:100%">${icons.play} Играть</button>
            <div class="online-line" style="margin-top:12px"><span class="live-dot"></span><span>${p.online > 0 ? `${playersLabel(p.online)} сейчас в игре` : 'Сейчас никого — заходи первым'}</span></div>
            <div class="online-line" style="margin-top:6px;color:#8a909c"><span>Визитов: ${fmtNum(p.visits || 0)}</span></div>
            <h2 style="margin:18px 0 10px">Серверы</h2>
            <div class="server-list">
              ${rooms
                .map(
                  (r) => `<div class="server-item"><span><b>${esc(r.name)}</b></span><span style="display:flex;align-items:center;gap:10px;color:#6d7380">${r.players}/${r.max}<a class="btn sm dark" href="#/play/${esc(p.id)}">Играть</a></span></div>`
                )
                .join('')}
            </div>
            <div style="font-size:12px;color:#8a909c;margin-top:10px">Сервер выбирается автоматически: заходишь туда, где есть свободные места.</div>
          </div>

          <div class="panel">
            <h2>Лучшее время</h2>
            <div class="best">${bestRows}</div>
            <div style="font-size:12px;color:#8a909c;margin-top:8px">${mode === 'race' ? 'Время — за все круги.' : mode === 'fruits' ? 'В Blox Fruits таблица времени не ведётся: качай уровень и бей босса.' : 'Лучшее время прохождения мира.'}</div>
          </div>
        </aside>
      </div>
    </div>`,
    mount(root) {
      root.querySelectorAll('[data-play]').forEach((btn) => btn.addEventListener('click', () => (location.hash = `#/play/${p.id}`)));
    }
  };
}
