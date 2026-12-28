import { api } from './api.js';
import { esc, fmtNum, avatarBadge, icons, toast } from './ui.js';
import { initFriends, mountFriendsButton, setPending, toggleFriends } from './friends.js';
import * as home from './pages/home.js';
import * as discover from './pages/discover.js';
import * as game from './pages/game.js';
import * as avatarPage from './pages/avatar.js';
import * as profile from './pages/profile.js';
import * as auth from './pages/auth.js';
import * as play from './pages/play.js';
import * as studio from './pages/studio.js';

export const state = {
  user: null,
  places: null,
  totalOnline: 0,
  accounts: 0,
  friendRequests: 0,
  guest: null
};

const root = document.getElementById('app');
let cleanup = null;
let placesPromise = null;

const app = {
  state,
  getPlaces(force = false) {
    if (!placesPromise || force) {
      placesPromise = api.places().then((data) => {
        state.places = data.places;
        state.totalOnline = data.totalOnline;
        state.accounts = data.accounts;
        return data;
      });
    }
    return placesPromise;
  },
  refreshMe: async () => {
    const me = await api.me();
    state.user = me.user;
    state.totalOnline = me.online;
    state.accounts = me.accounts;
    state.friendRequests = me.friendRequests || 0;
    setPending(state.friendRequests);
    updateTopActions();
    return me;
  },
  go(hash) {
    if (location.hash === hash) route();
    else location.hash = hash;
  },
  toast
};

// ---------- Гость ----------
function loadGuest() {
  let g = null;
  try {
    g = JSON.parse(localStorage.getItem('blox_guest') || 'null');
  } catch {}
  if (!g || !g.name) {
    const skins = ['#f5cd30', '#f6c89a', '#e8b07a', '#c98b57', '#a1663a', '#6f4526'];
    g = {
      name: 'Гость' + Math.floor(1000 + Math.random() * 9000),
      avatar: {
        skin: skins[Math.floor(Math.random() * skins.length)],
        shirt: ['#0f9bd7', '#e2231a', '#3fa34d', '#8e44ad', '#f39c12'][Math.floor(Math.random() * 5)],
        pants: '#2f3b52',
        hat: 'none',
        face: 'smile'
      }
    };
    try {
      localStorage.setItem('blox_guest', JSON.stringify(g));
    } catch {}
  }
  state.guest = g;
}

export function saveGuest(patch) {
  state.guest = { ...state.guest, ...patch };
  try {
    localStorage.setItem('blox_guest', JSON.stringify(state.guest));
  } catch {}
  updateTopActions();
}

export function currentAvatar() {
  return state.user?.avatar || state.guest?.avatar || { skin: '#f5cd30', shirt: '#0f9bd7', pants: '#2f3b52', hat: 'none', face: 'smile' };
}

// ---------- Каркас ----------
function shell() {
  root.innerHTML = `
  <header class="topbar">
    <div class="container topbar-inner">
      <a class="brand" href="#/" aria-label="BLOXTOPIA">
        <span class="brand-mark"></span>
        <span class="brand-word">BLOX<span>TOPIA</span></span>
      </a>
      <nav class="nav" id="main-nav">
        <a href="#/" data-nav="/">Главная</a>
        <a href="#/discover" data-nav="/discover">Обзор</a>
        <a href="#/studio" data-nav="/studio">Студия</a>
        <a href="#/avatar" data-nav="/avatar">Аватар</a>
        <a href="#/profile" data-nav="/profile">Профиль</a>
      </nav>
      <form class="search" id="search-form" role="search">
        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><circle cx="11" cy="11" r="7"></circle><path d="m20 20-3.5-3.5"></path></svg>
        <input id="search-input" type="search" placeholder="Поиск игр" autocomplete="off">
      </form>
      <div class="top-actions" id="top-actions"></div>
    </div>
  </header>
  <main id="view"></main>
  <nav class="mobile-nav" id="mobile-nav">
    <a href="#/" data-nav="/"><svg width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 11.5 12 4l9 7.5"/><path d="M5.5 10.5V20h13v-9.5"/></svg><span>Главная</span></a>
    <a href="#/discover" data-nav="/discover"><svg width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round"><circle cx="12" cy="12" r="8.5"/><path d="m15.5 8.5-2 5-5 2 2-5z"/></svg><span>Обзор</span></a>
    <a href="#/studio" data-nav="/studio"><svg width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 20V9l8-5 8 5v11"/><path d="M4 14h16"/></svg><span>Студия</span></a>
    <a href="#/avatar" data-nav="/avatar"><svg width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="12" cy="8" r="3.6"/><path d="M5 20c0-3.3 3.1-5.4 7-5.4s7 2.1 7 5.4"/></svg><span>Аватар</span></a>
    <a href="#/profile" data-nav="/profile"><svg width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M4 6h16M4 12h16M4 18h10"/></svg><span>Профиль</span></a>
  </nav>
  <footer class="footer">
    <div class="container row">
      <div><b>BLOXTOPIA</b> — играй, прыгай, собирай монеты. Учебный проект в духе Roblox.</div>
      <div>Не связан с Roblox Corporation · three.js · Node.js + WebSocket</div>
    </div>
  </footer>`;

  document.getElementById('search-form').addEventListener('submit', (e) => {
    e.preventDefault();
    const q = document.getElementById('search-input').value.trim();
    app.go(q ? `#/discover?q=${encodeURIComponent(q)}` : '#/discover');
  });
}

function updateTopActions() {
  const box = document.getElementById('top-actions');
  if (!box) return;
  const coins = state.user?.stats?.bloxbux ?? 0;
  const right = state.user
    ? `<div class="menu-wrap">
        <button class="avatar-btn" id="user-menu-btn">${avatarBadge(state.user.avatar)}<span>${esc(state.user.name)}</span></button>
        <div class="menu" id="user-menu">
          <a href="#/profile">Профиль</a>
          <a href="#/studio">BLOXTOPIA Studio</a>
          <a href="#/avatar">Редактор аватара</a>
          <a href="#/discover">Все игры</a>
          <div class="sep"></div>
          <button id="logout-btn">Выйти</button>
        </div>
      </div>`
    : `<a class="btn ghost sm" href="#/login">Войти</a><a class="btn dark sm" href="#/signup">Регистрация</a>`;

  box.innerHTML = `
    <button class="icon-btn friends-btn" id="friends-trigger" aria-label="Друзья" title="Друзья">
      ${icons.users}<span class="ping-badge" id="friends-badge" hidden></span>
    </button>
    <span class="pill" title="Блоксбаксы"><span class="coin">B</span>${fmtNum(coins)}</span>
    ${right}`;

  document.getElementById('friends-trigger')?.addEventListener('click', (e) => {
    e.stopPropagation();
    toggleFriends();
  });
  mountFriendsButton();

  const menuBtn = document.getElementById('user-menu-btn');
  const menu = document.getElementById('user-menu');
  menuBtn?.addEventListener('click', (e) => {
    e.stopPropagation();
    menu.classList.toggle('open');
  });
  document.addEventListener('click', () => menu?.classList.remove('open'), { once: true });
  document.getElementById('logout-btn')?.addEventListener('click', async () => {
    await api.logout();
    state.user = null;
    toast('Ты вышел из аккаунта');
    updateTopActions();
    if (location.hash.startsWith('#/profile')) location.hash = '#/';
    else route();
  });
}

function setNav(path) {
  document.querySelectorAll('#main-nav a, #mobile-nav a').forEach((a) => {
    const target = a.getAttribute('data-nav');
    a.classList.toggle('active', target === '/' ? path === '/' : path.startsWith(target));
  });
}

// ---------- Роутер ----------
function parseHash() {
  const raw = location.hash.replace(/^#/, '') || '/';
  const [pathPart, queryPart] = raw.split('?');
  const segments = pathPart.split('/').filter(Boolean).map((s) => {
    try {
      return decodeURIComponent(s);
    } catch {
      return s;
    }
  });
  return { path: '/' + segments.join('/'), segments, query: new URLSearchParams(queryPart || '') };
}

async function route() {
  const { path, segments, query } = parseHash();
  cleanup?.();
  cleanup = null;
  document.body.classList.remove('playing');

  const view = document.getElementById('view');
  if (!view) return;
  view.innerHTML = `<div class="container page"><div class="skeleton" style="height:44px;width:260px;margin-bottom:18px"></div><div class="skeleton" style="height:300px"></div></div>`;

  const ctx = { app, state, segments, query, path };
  let page = null;

  try {
    if (segments.length === 0) page = home;
    else if (segments[0] === 'discover') page = discover;
    else if (segments[0] === 'games' && segments[1]) page = game;
    else if (segments[0] === 'studio') page = studio;
    else if (segments[0] === 'avatar') page = avatarPage;
    else if (segments[0] === 'profile') page = profile;
    else if (segments[0] === 'login') page = auth;
    else if (segments[0] === 'signup') page = auth;
    else if (segments[0] === 'play' && segments[1]) page = play;
    else page = null;

    if (!page) {
      view.innerHTML = `<div class="container page"><div class="empty"><h2 style="margin:0 0 8px">Страница не найдена</h2><p>Похоже, этот блок ещё не построили.</p><a class="btn dark" href="#/">На главную</a></div></div>`;
      return;
    }

    const result = await page.render({
      ...ctx,
      kind: segments[0] === 'signup' || segments[0] === 'login' ? segments[0] : undefined,
      id: segments[1],
      name: segments[0] === 'profile' ? segments[1] : undefined
    });

    view.innerHTML = result.html;
    document.title = (result.title ? result.title + ' · ' : '') + 'BLOXTOPIA';
    if (result.fullscreen) document.body.classList.add('playing');
    cleanup = result.mount?.(view, ctx) || result.cleanup || null;
  } catch (err) {
    console.error(err);
    view.innerHTML = `<div class="container page"><div class="empty"><h2 style="margin:0 0 8px">Что-то сломалось</h2><p>${esc(err.message || 'Неизвестная ошибка')}</p><a class="btn dark" href="#/">На главную</a></div></div>`;
  }

  setNav(path);
  window.scrollTo({ top: 0, behavior: 'instant' in window ? 'instant' : 'auto' });
}

async function boot() {
  loadGuest();
  shell();
  updateTopActions();
  initFriends(app);
  try {
    const me = await app.refreshMe();
    if (me.user) state.user = me.user;
  } catch {}
  window.addEventListener('hashchange', route);
  if (!location.hash) location.hash = '#/';
  await route();
}

boot();

window.bloxtopia = app;
