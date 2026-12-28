// Меню друзей в духе Roblox: заявки по нику, список друзей и статус «в игре».
import { api } from './api.js';
import { esc, toast, avatarBadge, icons } from './ui.js';

let app = null;
let panel = null;
let badgeEl = null;
let pending = 0;
let pollId = null;
let isOpen = false;

export function initFriends(appRef) {
  app = appRef;
  clearInterval(pollId);
  pollId = setInterval(() => {
    if (app?.state.user) refreshBadge();
  }, 60_000);
  refreshBadge();
}

export function mountFriendsButton() {
  badgeEl = document.getElementById('friends-badge');
  updateBadge();
}

export function setPending(n) {
  pending = Number(n) || 0;
  updateBadge();
}

function updateBadge() {
  badgeEl = badgeEl || document.getElementById('friends-badge');
  if (!badgeEl) return;
  badgeEl.hidden = !(app?.state.user && pending > 0);
  badgeEl.textContent = pending > 99 ? '99+' : String(pending);
}

export async function refreshBadge() {
  if (!app?.state.user) {
    pending = 0;
    updateBadge();
    return;
  }
  try {
    const me = await api.me();
    pending = me.friendRequests || 0;
    if (app.state) app.state.friendRequests = pending;
    updateBadge();
    if (isOpen) render();
  } catch {}
}

function ensurePanel() {
  if (panel) return panel;
  panel = document.createElement('div');
  panel.className = 'friends-pop';
  panel.id = 'friends-pop';
  panel.innerHTML = `
    <div class="fp-head">
      <div class="fp-title">${icons.users}<span>Друзья</span></div>
      <button class="fp-close" id="fp-close" aria-label="Закрыть">×</button>
    </div>
    <div class="fp-body" id="fp-body"></div>`;
  document.body.appendChild(panel);
  panel.querySelector('#fp-close').addEventListener('click', close);
  panel.querySelector('#fp-body').addEventListener('click', onBodyClick);
  panel.querySelector('#fp-body').addEventListener('keydown', (e) => {
    if (e.key === 'Enter' && e.target.id === 'fp-name') {
      e.preventDefault();
      addByName(panel.querySelector('#fp-name').value);
    }
  });
  document.addEventListener('click', (e) => {
    if (!isOpen) return;
    if (panel.contains(e.target) || e.target.closest('#friends-trigger')) return;
    close();
  });
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && isOpen) close();
  });
  window.addEventListener('hashchange', close);
  return panel;
}

export function toggleFriends() {
  if (isOpen) close();
  else open();
}

export function open() {
  ensurePanel();
  isOpen = true;
  panel.classList.add('open');
  render();
  setTimeout(() => document.getElementById('fp-name')?.focus(), 30);
}

export function close() {
  isOpen = false;
  panel?.classList.remove('open');
}

async function render() {
  const body = panel?.querySelector('#fp-body');
  if (!body) return;
  if (!app?.state.user) {
    body.innerHTML = `
      <div class="fp-guest">
        <div class="fp-guest-ic">${icons.users}</div>
        <h3>Друзья в BLOXTOPIA</h3>
        <p>Войди в аккаунт, чтобы добавлять друзей по нику, принимать заявки и видеть, кто сейчас играет.</p>
        <div class="fp-guest-btns">
          <a class="btn dark sm" href="#/login">Войти</a>
          <a class="btn sm" href="#/signup">Регистрация</a>
        </div>
      </div>`;
    return;
  }

  body.innerHTML = `<div class="fp-loading">Загружаю друзей…</div>`;
  let data;
  try {
    data = await api.friends();
  } catch (err) {
    body.innerHTML = `<div class="fp-empty">${esc(err.message || 'Не удалось загрузить друзей')}</div>`;
    return;
  }
  pending = (data.incoming || []).length;
  if (app.state) app.state.friendRequests = pending;
  updateBadge();

  const friends = data.friends || [];
  const incoming = data.incoming || [];
  const outgoing = data.outgoing || [];

  const row = (p, actions, clickable = true) => `
    <div class="fp-row" ${clickable ? `data-profile="${esc(p.name)}"` : ''}>
      ${avatarBadge(p.avatar)}
      <div class="fp-who">
        <b>${esc(p.name)}</b>
        <span class="${p.online ? 'on' : ''}">${
          p.online ? `● Играет в ${esc(p.placeTitle || 'мир')}` : 'Не в игре'
        }</span>
      </div>
      <div class="fp-actions">${actions}</div>
    </div>`;

  body.innerHTML = `
    <div class="fp-add">
      <input id="fp-name" maxlength="16" placeholder="Ник игрока" autocomplete="off" spellcheck="false" />
      <button class="btn dark sm" id="fp-add-btn" data-act="request">Добавить</button>
    </div>
    <div class="fp-error" id="fp-error"></div>
    ${
      incoming.length
        ? `<div class="fp-sec">
            <div class="fp-sec-title">Заявки <b>${incoming.length}</b></div>
            ${incoming
              .map((p) =>
                row(
                  p,
                  `<button class="fp-icon ok" data-act="accept" data-name="${esc(p.name)}" title="Принять">✓</button>
                   <button class="fp-icon no" data-act="decline" data-name="${esc(p.name)}" title="Отклонить">✕</button>`
                )
              )
              .join('')}
          </div>`
        : ''
    }
    <div class="fp-sec">
      <div class="fp-sec-title">Мои друзья <b>${friends.length}</b></div>
      ${
        friends.length
          ? friends
              .map((p) =>
                row(
                  p,
                  `<button class="fp-icon no" data-act="remove" data-name="${esc(p.name)}" title="Удалить из друзей">✕</button>`
                )
              )
              .join('')
          : `<div class="fp-empty">Пока никого. Введи ник друга выше — он получит заявку.</div>`
      }
    </div>
    ${
      outgoing.length
        ? `<div class="fp-sec">
            <div class="fp-sec-title">Отправленные <b>${outgoing.length}</b></div>
            ${outgoing.map((p) => row(p, `<span class="fp-wait">ждём ответа</span>`, false)).join('')}
          </div>`
        : ''
    }`;
}

function showError(text) {
  const box = panel?.querySelector('#fp-error');
  if (!box) {
    toast(text);
    return;
  }
  box.textContent = text;
  box.classList.add('show');
  setTimeout(() => box.classList.remove('show'), 4000);
}

async function addByName(raw) {
  const name = String(raw || '').trim();
  if (!name) {
    showError('Введи ник игрока');
    return;
  }
  try {
    const res = await api.friendRequest(name);
    toast(`Заявка отправлена: ${res.name}`);
    await render();
  } catch (err) {
    showError(err.message);
  }
}

async function onBodyClick(e) {
  const btn = e.target.closest('[data-act]');
  if (btn) {
    e.stopPropagation();
    const name = btn.dataset.name;
    const act = btn.dataset.act;
    if (act === 'request') {
      addByName(panel.querySelector('#fp-name').value);
      return;
    }
    btn.disabled = true;
    try {
      if (act === 'accept') {
        await api.friendAccept(name);
        toast(`Теперь вы друзья: ${name}`);
      } else if (act === 'decline') {
        await api.friendDecline(name);
        toast('Заявка отклонена');
      } else if (act === 'remove') {
        await api.friendRemove(name);
        toast(`Удалён из друзей: ${name}`);
      }
      await render();
    } catch (err) {
      toast(err.message);
      btn.disabled = false;
    }
    return;
  }
  const rowEl = e.target.closest('[data-profile]');
  if (rowEl) {
    close();
    location.hash = `#/profile/${encodeURIComponent(rowEl.dataset.profile)}`;
  }
}
