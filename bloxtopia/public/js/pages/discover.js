import { esc, fmtNum, gameCard, icons, playersLabel } from '../ui.js';

export async function render({ app, query }) {
  const data = await app.getPlaces();
  const places = data.places;
  const genres = ['Все', ...new Set(places.map((p) => p.genre))];
  const initialQ = query.get('q') || '';

  return {
    title: 'Обзор',
    html: `<div class="container page">
      <div class="page-head">
        <div>
          <h1>Обзор</h1>
          <p>Все миры BLOXTOPIA · <span class="live-dot" style="display:inline-block;vertical-align:middle;margin:0 4px"></span>${playersLabel(data.totalOnline)} сейчас в игре${data.customCount ? ` · ${fmtNum(data.customCount)} миров от игроков` : ''}</p>
        </div>
        <div style="display:flex;gap:8px;align-items:center;flex-wrap:wrap">
          <div class="search" style="max-width:250px;flex:none">
            ${icons.search}
            <input id="discover-search" type="search" placeholder="Название игры" value="${esc(initialQ)}">
          </div>
          <select id="discover-sort" class="chip" style="height:40px;padding:0 12px;font-weight:700;cursor:pointer">
            <option value="online">Популярные</option>
            <option value="new">Новые</option>
            <option value="hard">Посложнее</option>
            <option value="easy">Полегче</option>
          </select>
        </div>
      </div>
      <div class="chips" id="genre-chips">
        ${genres.map((g) => `<button class="chip ${g === 'Все' ? 'active' : ''}" data-genre="${esc(g)}">${esc(g)}</button>`).join('')}
      </div>
      <div class="grid" id="places-grid"></div>
      <div class="cta-panel" style="margin-top:26px">
        <div>
          <h2>Твой аватар — твой стиль</h2>
          <p>Цвета, лицо и шляпа настраиваются за минуту. Аватар виден другим игрокам в любом мире.</p>
        </div>
        <a class="btn light" href="#/avatar">Открыть редактор</a>
      </div>
    </div>`,
    mount(root) {
      const grid = root.querySelector('#places-grid');
      const search = root.querySelector('#discover-search');
      const sort = root.querySelector('#discover-sort');
      const chips = [...root.querySelectorAll('#genre-chips .chip')];
      let genre = 'Все';

      const draw = () => {
        const q = search.value.trim().toLowerCase();
        let list = places.filter((p) => (genre === 'Все' || p.genre === genre) && (!q || p.title.toLowerCase().includes(q) || p.genre.toLowerCase().includes(q) || p.creator.toLowerCase().includes(q)));
        if (sort.value === 'online') list = list.sort((a, b) => b.online - a.online);
        if (sort.value === 'new') list = list.slice().reverse();
        if (sort.value === 'hard') list = list.slice().sort((a, b) => ['Легко', 'Средне', 'Сложно'].indexOf(b.difficulty) - ['Легко', 'Средне', 'Сложно'].indexOf(a.difficulty));
        if (sort.value === 'easy') list = list.slice().sort((a, b) => ['Легко', 'Средне', 'Сложно'].indexOf(a.difficulty) - ['Легко', 'Средне', 'Сложно'].indexOf(b.difficulty));
        grid.innerHTML = list.length
          ? list.map(gameCard).join('')
          : `<div class="empty" style="grid-column:1/-1"><h3 style="margin:0 0 6px">Ничего не нашлось</h3><p style="margin:0">Попробуй другое название или жанр.</p></div>`;
      };

      search.addEventListener('input', draw);
      sort.addEventListener('change', draw);
      chips.forEach((chip) =>
        chip.addEventListener('click', () => {
          chips.forEach((c) => c.classList.remove('active'));
          chip.classList.add('active');
          genre = chip.dataset.genre;
          draw();
        })
      );
      draw();
    }
  };
}
