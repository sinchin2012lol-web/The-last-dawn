import { api } from '../api.js';
import { esc, toast } from '../ui.js';

export async function render({ kind, app, state }) {
  const isSignup = kind === 'signup';
  const blobs = Array.from({ length: 8 })
    .map((_, i) => {
      const size = 40 + ((i * 37) % 90);
      const x = (i * 61) % 90;
      const y = (i * 43) % 80;
      const rot = (i * 23) % 40;
      return `<i style="width:${size}px;height:${size}px;left:${x}%;top:${y}%;transform:rotate(${rot}deg)"></i>`;
    })
    .join('');

  return {
    title: isSignup ? 'Регистрация' : 'Вход',
    html: `<div class="container page">
      <div class="auth-wrap">
        <div class="auth-art">
          <div class="blobs">${blobs}</div>
          <div class="auth-figure" aria-hidden="true">
            <div class="fig hat"></div>
            <div class="fig head"><i class="eye l"></i><i class="eye r"></i><i class="smile"></i></div>
            <div class="fig torso"></div>
            <div class="fig arm l"></div>
            <div class="fig arm r"></div>
            <div class="fig leg l"></div>
            <div class="fig leg r"></div>
          </div>
          <h2>Прыгай по блокам.<br>Падай. Возвращайся.</h2>
          <p>BLOXTOPIA — это блочные миры, живые серверы и аватар, которого ты соберёшь сам. С аккаунтом твой прогресс, монеты и рекорды никуда не денутся.</p>
          <div style="display:flex;gap:8px;margin-top:22px;flex-wrap:wrap">
            <span class="hero-badge" style="margin:0">Монеты</span>
            <span class="hero-badge" style="margin:0">Рекорды</span>
            <span class="hero-badge" style="margin:0">Свой аватар</span>
          </div>
        </div>

        <div class="auth-card">
          <div class="tabs">
            <a href="#/login" style="display:grid;place-items:center;font-weight:700;font-size:14px;border-radius:9px;${!isSignup ? 'background:#16181d;color:#fff' : 'color:#6d7380'}">Вход</a>
            <a href="#/signup" style="display:grid;place-items:center;font-weight:700;font-size:14px;border-radius:9px;${isSignup ? 'background:#16181d;color:#fff' : 'color:#6d7380'}">Регистрация</a>
          </div>
          <form id="auth-form" autocomplete="on">
            <div class="form-error" id="auth-error"></div>
            <div class="field">
              <label for="auth-name">Имя игрока</label>
              <input id="auth-name" name="username" type="text" placeholder="Например, BloxHero" maxlength="16" autocomplete="username" required value="${state.user ? esc(state.user.name) : ''}">
            </div>
            <div class="field">
              <label for="auth-pass">Пароль${isSignup ? ' (минимум 4 символа)' : ''}</label>
              <input id="auth-pass" name="password" type="password" placeholder="••••••" maxlength="64" autocomplete="${isSignup ? 'new-password' : 'current-password'}" required>
            </div>
            <button class="btn dark lg" type="submit" style="width:100%" id="auth-submit">${isSignup ? 'Создать аккаунт' : 'Войти'}</button>
            <p class="form-note">${isSignup ? 'Никаких почт и подтверждений — только имя и пароль. Пароль хранится в виде scrypt-хеша.' : 'Нет аккаунта? <a href="#/signup" style="color:#0f7bd7;font-weight:700">Зарегистрируйся за 5 секунд</a>.'}</p>
          </form>
        </div>
      </div>
    </div>`,
    mount(root) {
      const form = root.querySelector('#auth-form');
      const errBox = root.querySelector('#auth-error');
      const submit = root.querySelector('#auth-submit');

      form.addEventListener('submit', async (e) => {
        e.preventDefault();
        errBox.classList.remove('show');
        const name = root.querySelector('#auth-name').value.trim();
        const password = root.querySelector('#auth-pass').value;
        if (!name || !password) {
          errBox.textContent = 'Заполни имя и пароль';
          errBox.classList.add('show');
          return;
        }
        submit.disabled = true;
        submit.textContent = isSignup ? 'Создаём...' : 'Входим...';
        try {
          const res = isSignup ? await api.signup(name, password) : await api.login(name, password);
          state.user = res.user;
          await app.refreshMe();
          toast(isSignup ? `Добро пожаловать, ${res.user.name}!` : `С возвращением, ${res.user.name}!`);
          location.hash = '#/';
        } catch (err) {
          errBox.textContent = err.message;
          errBox.classList.add('show');
          submit.disabled = false;
          submit.textContent = isSignup ? 'Создать аккаунт' : 'Войти';
        }
      });
    }
  };
}
