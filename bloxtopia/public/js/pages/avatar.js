import { api } from '../api.js';
import { esc, toast } from '../ui.js';
import { createAvatarPreview, drawFace } from '../avatar3d.js';
import { currentAvatar, saveGuest } from '../main.js';

const SKINS = ['#f5cd30', '#ffd9a0', '#f6c89a', '#e8b07a', '#c98b57', '#a1663a', '#6f4526', '#4a2f1c', '#d9d9d9', '#9dd9a5', '#8fd4c1', '#c9a7ff'];
const SHIRTS = ['#0f9bd7', '#e2231a', '#3fa34d', '#8e44ad', '#f39c12', '#1f2a44', '#ffffff', '#ff6fa5', '#00b8a9', '#ff8a5c', '#2d3436', '#6c5ce7', '#22d3ee', '#fde047', '#84cc16', '#fb7185'];
const PANTS = ['#2f3b52', '#1f2a44', '#4a4a4a', '#6b3fa0', '#2f7d4f', '#8b4513', '#ffffff', '#0f9bd7', '#e2231a', '#3d3d3d', '#c98b57', '#00b8a9', '#f39c12', '#5b21b6'];
const HAT_ICONS = {
  none: '<path d="M5 12h14"/>',
  cap: '<path d="M4 14a8 8 0 0 1 16 0"/><path d="M4 14h16"/><path d="M16 14v3h5"/>',
  tophat: '<path d="M7 11h10l-1-7H8z"/><path d="M4 11h16"/>',
  crown: '<path d="M3 18h18l-1-9-4.5 3L12 5 8.5 12 4 9z"/>',
  headphones: '<path d="M4 13a8 8 0 0 1 16 0"/><rect x="2.5" y="13" width="4" height="6" rx="2"/><rect x="17.5" y="13" width="4" height="6" rx="2"/>',
  horns: '<path d="M6 2c0 4 2 7 5 9"/><path d="M18 2c0 4-2 7-5 9"/>',
  halo: '<ellipse cx="12" cy="6" rx="7" ry="3"/>',
  beanie: '<path d="M5 14a7 7 0 0 1 14 0v3H5z"/><path d="M5 17h14"/><circle cx="12" cy="4" r="1.6"/>',
  wizard: '<path d="M12 2 8 16h8z"/><path d="M4 17h16"/><path d="M12 8v1M10 12h1"/>',
  bucket: '<path d="M8 9h8l1 7H7z"/><ellipse cx="12" cy="17" rx="8" ry="2"/>',
  propeller: '<path d="M5 15a7 7 0 0 1 14 0"/><path d="M12 8V5M7 5l10 2M17 5 7 7"/>',
  bunny: '<path d="M9 14V4c0-2-3-2-3 0v10"/><path d="M18 14V4c0-2-3-2-3 0v10"/><path d="M5 15h14"/>',
  antenna: '<path d="M12 16V7"/><circle cx="12" cy="5" r="2"/><path d="M8 17h8"/>',
  viking: '<path d="M5 14a8 8 0 0 1 14 0"/><path d="M4 13c-2-1-3-3-2-5 2 1 3 2 4 3"/><path d="M20 13c2-1 3-3 2-5-2 1-3 2-4 3"/><path d="M12 12v5"/>',
  pirate: '<path d="M4 12a8 8 0 0 1 16 0"/><path d="M18 12l3-2-2 5"/><path d="M6 15h12"/>'
};

const HATS = [
  ['none', 'Без шляпы'],
  ['cap', 'Кепка'],
  ['beanie', 'Шапка'],
  ['tophat', 'Цилиндр'],
  ['crown', 'Корона'],
  ['wizard', 'Колпак'],
  ['bucket', 'Панама'],
  ['propeller', 'Пропеллер'],
  ['headphones', 'Наушники'],
  ['bunny', 'Зайчик'],
  ['horns', 'Рожки'],
  ['viking', 'Шлем'],
  ['pirate', 'Бандана'],
  ['halo', 'Нимб'],
  ['antenna', 'Антенна']
];
const FACES = [
  ['smile', 'Улыбка'],
  ['grin', 'Ухмылка'],
  ['cool', 'Очки'],
  ['wink', 'Подмигивание'],
  ['robot', 'Робот'],
  ['angry', 'Злой'],
  ['surprised', 'Удивление'],
  ['tongue', 'Язык'],
  ['sleepy', 'Сонный'],
  ['love', 'Влюблённый'],
  ['cat', 'Котик'],
  ['skull', 'Череп'],
  ['ninja', 'Ниндзя']
];

const swatches = (list, key, active) =>
  list.map((c) => `<button class="swatch ${active === c ? 'active' : ''}" data-key="${key}" data-value="${c}" style="background:${c}" title="${c}"></button>`).join('');

export async function render({ app, state }) {
  const avatar = { ...currentAvatar() };
  const isGuest = !state.user;

  return {
    title: 'Аватар',
    html: `<div class="container page">
      <div class="page-head">
        <div>
          <h1>Редактор аватара</h1>
          <p>${isGuest ? 'Ты играешь как гость: аватар сохранится только в этом браузере.' : 'Собери персонажа и сохрани — его увидят другие игроки.'}</p>
        </div>
      </div>
      <div class="avatar-layout">
        <div class="preview-stage">
          <canvas id="avatar-canvas"></canvas>
          <div class="preview-actions">
            <button class="btn sm" id="random-avatar">Случайно</button>
            <button class="btn sm" id="reset-avatar">По умолчанию</button>
          </div>
          <div class="stage-hint">Потяни мышкой, чтобы повернуть</div>
        </div>
        <div class="panel avatar-panel">
          <div class="group">
            <h3>Цвет кожи</h3>
            <div class="swatches" id="skins">${swatches(SKINS, 'skin', avatar.skin)}</div>
          </div>
          <div class="group">
            <h3>Рубашка</h3>
            <div class="swatches" id="shirts">${swatches(SHIRTS, 'shirt', avatar.shirt)}</div>
          </div>
          <div class="group">
            <h3>Штаны</h3>
            <div class="swatches" id="pants">${swatches(PANTS, 'pants', avatar.pants)}</div>
          </div>
          <div class="group">
            <h3>Лицо</h3>
            <div class="option-row" id="faces">
              ${FACES.map(([id, label]) => `<button class="option ${avatar.face === id ? 'active' : ''}" data-key="face" data-value="${id}"><canvas width="80" height="80" data-face="${id}" style="background:${avatar.skin};border-radius:8px"></canvas><span>${label}</span></button>`).join('')}
            </div>
          </div>
          <div class="group">
            <h3>Шляпа</h3>
            <div class="option-row" id="hats">
              ${HATS.map(([id, label]) => `<button class="option ${avatar.hat === id ? 'active' : ''}" data-key="hat" data-value="${id}"><svg viewBox="0 0 24 24" width="34" height="34" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" style="height:40px">${HAT_ICONS[id]}</svg><span>${label}</span></button>`).join('')}
            </div>
          </div>
          <div class="avatar-actions">
            <button class="btn dark lg" id="save-avatar">Сохранить аватар</button>
          </div>
          <div class="save-note" id="save-note">${isGuest ? '<a href="#/signup" style="color:#0f7bd7;font-weight:700">Создай аккаунт</a>, чтобы аватар и прогресс сохранились навсегда.' : 'Аватар сохраняется автоматически и виден другим игрокам в игре.'}</div>
        </div>
      </div>
    </div>`,
    mount(root) {
      const canvas = root.querySelector('#avatar-canvas');
      const preview = createAvatarPreview(canvas, avatar, { autoRotate: true, yaw: 0.45 });

      const refreshActive = () => {
        root.querySelectorAll('.swatch').forEach((b) => b.classList.toggle('active', avatar[b.dataset.key] === b.dataset.value));
        root.querySelectorAll('.option').forEach((b) => b.classList.toggle('active', avatar[b.dataset.key] === b.dataset.value));
      };

      // Аватар сохраняется сам: не нужно помнить про кнопку.
      let saveTimer = null;
      const saveNote = root.querySelector('#save-note');
      const persist = () => {
        clearTimeout(saveTimer);
        saveTimer = setTimeout(async () => {
          if (isGuest) {
            saveGuest({ avatar: { ...avatar } });
            return;
          }
          try {
            await api.saveAvatar(avatar);
            await app.refreshMe();
            if (saveNote) saveNote.textContent = 'Сохранено автоматически';
          } catch {
            if (saveNote) saveNote.textContent = 'Не удалось сохранить — проверь соединение';
          }
        }, 700);
      };

      const apply = () => {
        preview.setAvatar(avatar);
        refreshActive();
        if (isGuest) saveGuest({ avatar: { ...avatar } });
        persist();
      };

      root.querySelectorAll('.swatch, .option').forEach((btn) =>
        btn.addEventListener('click', () => {
          avatar[btn.dataset.key] = btn.dataset.value;
          apply();
        })
      );

      // Иконки лиц
      root.querySelectorAll('canvas[data-face]').forEach((cv) => {
        drawFace(cv.getContext('2d'), cv.dataset.face, 80);
      });

      root.querySelector('#random-avatar').addEventListener('click', () => {
        const pick = (arr) => arr[Math.floor(Math.random() * arr.length)];
        avatar.skin = pick(SKINS);
        avatar.shirt = pick(SHIRTS);
        avatar.pants = pick(PANTS);
        avatar.face = pick(FACES)[0];
        avatar.hat = pick(HATS)[0];
        apply();
      });

      root.querySelector('#reset-avatar').addEventListener('click', () => {
        avatar.skin = '#f5cd30';
        avatar.shirt = '#0f9bd7';
        avatar.pants = '#2f3b52';
        avatar.face = 'smile';
        avatar.hat = 'none';
        apply();
      });

      root.querySelector('#save-avatar').addEventListener('click', async () => {
        if (isGuest) {
          saveGuest({ avatar: { ...avatar } });
          toast('Аватар сохранён в этом браузере. Создай аккаунт, чтобы сохранить навсегда.');
          return;
        }
        try {
          await api.saveAvatar(avatar);
          await app.refreshMe();
          toast('Аватар сохранён');
        } catch (err) {
          toast(err.message, 'err');
        }
      });

      return () => {
        clearTimeout(saveTimer);
        preview.dispose();
      };
    }
  };
}
