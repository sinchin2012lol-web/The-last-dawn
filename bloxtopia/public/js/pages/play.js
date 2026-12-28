import { api } from '../api.js';
import { esc, fmtNum, fmtMs, toast, icons, playersLabel } from '../ui.js';
import { Game } from '../play/engine.js';

const RACE_TIPS = [
  'Совет: W — газ, S — тормоз, A и D — руль.',
  'Совет: круг засчитывается, только если проехать все ворота по порядку.',
  'Совет: на повороте сбрось газ, иначе карт улетит с трассы.',
  'Совет: время за все круги попадает в таблицу рекордов мира.'
];

const FRUITS_TIPS = [
  'Совет: ЛКМ или F — удар, E — съесть фрукт.',
  'Совет: фрукт даёт прибавку к урону на время.',
  'Совет: за победы над врагами растёт уровень и урон.',
  'Совет: на дальнем острове сидит босс — иди туда с уровнем повыше.'
];

const TIPS = [
  'Совет: после падения ты возвращаешься на последний чекпоинт.',
  'Совет: Shift — бег. Иногда разбег важнее прыжка.',
  'Совет: оранжевые площадки подбрасывают вверх.',
  'Совет: монеты появляются снова через 30 секунд.',
  'Совет: клик по экрану захватывает мышь, Esc — отпускает.',
  'Совет: на мобильном слева джойстик, справа кнопка прыжка.'
];

function ensureCss() {
  if (!document.querySelector('link[data-play-css]')) {
    const link = document.createElement('link');
    link.rel = 'stylesheet';
    link.href = '/css/play.css';
    link.dataset.playCss = '1';
    document.head.appendChild(link);
  }
}

export async function render({ app, state, id }) {
  const data = await api.place(id);
  const place = data.place;
  const mode = place.mode || 'obby';
  const laps = place.laps || 3;
  const totalCheckpoints = data.trajectory.checkpoints;
  const hint =
    mode === 'race'
      ? 'W — газ · S — тормоз · A/D — руль · Enter — чат · F11 — на весь экран · Esc — выход'
      : mode === 'fruits'
        ? 'WASD — бег · ЛКМ или F — удар · E — съесть фрукт · Enter — чат · F11 — на весь экран'
        : 'WASD — движение · Пробел — прыжок · клик — мышь · Enter — чат · F11 — на весь экран · Esc — выход';
  const tipList = mode === 'race' ? RACE_TIPS : mode === 'fruits' ? FRUITS_TIPS : TIPS;
  const tip = tipList[Math.floor(Math.random() * tipList.length)];

  return {
    title: place.title,
    fullscreen: true,
    html: `<div class="play-root" id="play-root">
      <canvas id="game-canvas" tabindex="0"></canvas>

      <div class="hud">
        <div class="hud-top">
          <div class="hud-left">
            <button class="hud-btn" id="exit-game" title="Выйти в каталог">←</button>
            <div class="hud-title"><b>${esc(place.title)}</b><span id="hud-room">Подключение…</span></div>
          </div>
          <div class="hud-right">
            <div class="hud-stat" title="Собрано монет"><span class="coin">B</span><span id="hud-coins">0</span></div>
            <div class="hud-stat" title="Время в мире"><span id="hud-time">0:00</span></div>
            <div class="hud-stat hide-mobile" title="Чекпоинт" ${mode !== 'obby' ? 'hidden' : ''}><small>ЧП</small><span id="hud-stage">0/${totalCheckpoints}</span></div>
            <div class="hud-stat" id="hud-lap-wrap" title="Круг" ${mode === 'race' ? '' : 'hidden'}><small>Круг</small><span id="hud-lap">1/${laps}</span></div>
            <div class="hud-stat" id="hud-speed-wrap" title="Скорость" ${mode === 'race' ? '' : 'hidden'}><span id="hud-speed">0</span><small>км/ч</small></div>
            <div class="hud-stat" id="hud-level-wrap" title="Уровень" ${mode === 'fruits' ? '' : 'hidden'}><small>Ур.</small><span id="hud-level">1</span></div>
            <div class="hud-stat hide-mobile" title="Задержка"><span id="hud-ping">— мс</span></div>
            <button class="hud-btn" id="fs-btn" title="На весь экран (F11)" aria-label="На весь экран">
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 9V4h5M20 15v5h-5M15 4h5v5M9 20H4v-5"/></svg>
            </button>
            <button class="hud-btn" id="toggle-players" title="Игроки">${icons.users}<span id="hud-players">1</span></button>
          </div>
        </div>

        <div class="chat" id="chat">
          <div class="chat-log" id="chat-log"></div>
          <form class="chat-form" id="chat-form">
            <input id="chat-input" maxlength="140" placeholder="Чат — Enter, чтобы писать…" autocomplete="off">
          </form>
        </div>

        <div class="hud-hint" id="hud-hint">${hint}</div>

        <div class="combat-hud" id="combat-hud" ${mode === 'fruits' ? '' : 'hidden'}>
          <div class="hp-track"><i id="hp-fill" style="width:100%"></i><span id="hp-text">100 / 100</span></div>
          <div class="combat-row">
            <span>Фруктов: <b id="c-fruits">0</b></span>
            <span>Побед: <b id="c-kills">0</b></span>
            <span class="combat-tip">E — съесть фрукт</span>
          </div>
        </div>
      </div>

      <div class="mobile-controls">
        <div class="joystick" id="joystick"><div class="knob" id="joystick-knob"></div></div>
        <div class="mobile-actions">
          <button class="jump-btn attack-btn" id="attack-btn" ${mode === 'fruits' ? '' : 'hidden'}>Удар</button>
          <button class="jump-btn" id="jump-btn" ${mode === 'race' ? 'hidden' : ''}>${mode === 'race' ? 'Газ' : 'Прыжок'}</button>
        </div>
      </div>

      <div class="players-panel" id="players-panel">
        <h3>На сервере</h3>
        <div id="players-list"></div>
      </div>

      <div class="death-flash" id="death-flash"><span>Ты упал! Возвращаемся на чекпоинт…</span></div>

      <div class="finish-modal" id="finish-modal">
        <div class="finish-card">
          <div class="medal"><svg width="34" height="34" viewBox="0 0 24 24" fill="#8a5a00"><path d="M6 3h12v6a6 6 0 0 1-12 0z"/><path d="M4 4.5h2V8H4zM18 4.5h2V8h-2z"/><path d="M11 15h2v4h3v2H8v-2h3z"/></svg></div>
          <h2>Финиш!</h2>
          <p id="finish-sub">Ты добрался до вершины</p>
          <div class="finish-stats">
            <div><div class="k">Время</div><div class="v" id="finish-time">—</div></div>
            <div><div class="k">Монеты</div><div class="v" id="finish-coins">0</div></div>
            <div><div class="k">Блоксбаксы</div><div class="v" id="finish-bux">+25</div></div>
            <div><div class="k">Лучшее время</div><div class="v" id="finish-best">—</div></div>
          </div>
          <div class="finish-actions">
            <button class="btn dark" id="finish-again">Ещё раз</button>
            <a class="btn ghost" href="#/games/${esc(place.id)}" id="finish-back">К миру</a>
          </div>
        </div>
      </div>

      <div class="connection-lost" id="connection-lost">
        <h2>Связь с сервером потеряна</h2>
        <p>Мир подождёт. Попробуй переподключиться или вернись в каталог.</p>
        <div style="display:flex;gap:10px;flex-wrap:wrap;justify-content:center">
          <button class="btn dark" id="retry">Переподключиться</button>
          <a class="btn ghost" href="#/games/${esc(place.id)}">В каталог</a>
        </div>
      </div>

      <div class="loading" id="loading">
        <div class="spinner"></div>
        <h2>Загружаем мир</h2>
        <p id="loading-text">Подключаемся к серверу…</p>
        <div class="tips">${esc(tip)}</div>
      </div>
    </div>`,
    mount(root) {
      ensureCss();
      const $ = (sel) => root.querySelector(sel);
      const canvas = $('#game-canvas');
      const loading = $('#loading');
      const loadingText = $('#loading-text');
      const deathFlash = $('#death-flash');
      const finishModal = $('#finish-modal');
      const chatLog = $('#chat-log');
      const chatInput = $('#chat-input');
      const chatForm = $('#chat-form');
      const playersPanel = $('#players-panel');
      const playersList = $('#players-list');
      const hudCoins = $('#hud-coins');
      const hudTime = $('#hud-time');
      const hudStage = $('#hud-stage');
      const hudPing = $('#hud-ping');
      const hudPlayers = $('#hud-players');
      const hudRoom = $('#hud-room');
      const hudHint = $('#hud-hint');
      const hudLap = $('#hud-lap');
      const hudSpeed = $('#hud-speed');
      const hudLevel = $('#hud-level');
      const hpFill = $('#hp-fill');
      const hpText = $('#hp-text');
      const cFruits = $('#c-fruits');
      const cKills = $('#c-kills');
      const attackBtn = $('#attack-btn');

      let game = null;
      let ws = null;
      let me = null;
      let destroyed = false;
      let startedAt = 0;
      let finishedAt = 0;
      let pingTimer = null;
      let tickTimer = null;
      let hintTimer = null;
      let joined = false;
      const players = new Map();

      const setPlayersCount = () => {
        hudPlayers.textContent = players.size;
        if (hudRoom && me) hudRoom.textContent = `${hudRoom.dataset.room || ''} · ${playersLabel(players.size)}`;
      };

      function renderPlayers() {
        playersList.innerHTML = [...players.values()]
          .map(
            (p) => `<div class="player-row ${p.id === me?.id ? 'me' : ''}">
              <div class="who"><span class="swatch-dot" style="background:${esc(p.avatar?.shirt || '#0f9bd7')}"></span><span>${esc(p.name)}</span></div>
              <span class="cp">${p.coins || 0} 🪙 · ЧП ${p.stage || 0}</span>
            </div>`
          )
          .join('');
      }

      function appendChat(msg) {
        const row = document.createElement('div');
        row.className = 'chat-msg' + (msg.system ? ' sys' : '') + (msg.id && msg.id === me?.id ? ' me' : '');
        if (msg.system) {
          row.textContent = msg.text;
        } else {
          const b = document.createElement('b');
          b.textContent = msg.name;
          row.append(b, document.createTextNode(' ' + msg.text));
        }
        chatLog.appendChild(row);
        while (chatLog.children.length > 8) chatLog.firstElementChild.remove();
        chatLog.scrollTop = chatLog.scrollHeight;
      }

      function fmtClock(ms) {
        const total = Math.max(0, Math.floor(ms / 1000));
        const m = Math.floor(total / 60);
        const s = total % 60;
        return `${m}:${String(s).padStart(2, '0')}`;
      }

      function updateHp(hp, maxHp = 100) {
        const ratio = Math.max(0, Math.min(1, hp / (maxHp || 100)));
        if (hpFill) hpFill.style.width = `${ratio * 100}%`;
        if (hpFill) hpFill.classList.toggle('low', ratio <= 0.3);
        if (hpText) hpText.textContent = `${Math.round(hp)} / ${Math.round(maxHp)}`;
      }

      function updateCombat(state) {
        if (state.level !== undefined && hudLevel) hudLevel.textContent = String(state.level);
        if (state.fruits !== undefined && cFruits) cFruits.textContent = String(state.fruits);
        if (state.kills !== undefined && cKills) cKills.textContent = String(state.kills);
      }

      function updateHudTime() {
        const ms = finishedAt ? finishedAt - startedAt : Date.now() - startedAt;
        hudTime.textContent = fmtClock(ms);
      }

      function onEvent(type, payload) {
        if (!game) return;
        if (type === 'net') {
          if (ws && ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify({ t: 'p', p: payload.p, y: payload.y, a: payload.a, r: payload.r }));
        } else if (type === 'coin') {
          hudCoins.textContent = payload;
        } else if (type === 'checkpoint') {
          hudStage.textContent = `${payload}/${totalCheckpoints}`;
          toast(`Чекпоинт ${payload} пройден!`);
        } else if (type === 'die') {
          deathFlash.classList.add('show');
        } else if (type === 'respawn') {
          deathFlash.classList.remove('show');
        } else if (type === 'finishLocal') {
          toast('Финиш! Ждём подтверждение сервера…');
        } else if (type === 'attack') {
          if (ws && ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify({ t: 'attack' }));
        } else if (type === 'speed') {
          if (hudSpeed) hudSpeed.textContent = String(payload);
        } else if (type === 'restart') {
          finishModal.classList.remove('open');
          finishedAt = 0;
          startedAt = Date.now();
          deathFlash.classList.remove('show');
          hudStage.textContent = `0/${totalCheckpoints}`;
        }
      }

      function showFinish(msg) {
        finishedAt = Date.now();
        $('#finish-time').textContent = fmtMs(msg.ms);
        $('#finish-coins').textContent = msg.coins ?? game?.coins ?? 0;
        $('#finish-bux').textContent = '+' + (msg.bloxbux ?? 25);
        $('#finish-best').textContent = msg.best ? fmtMs(msg.best) : '—';
        $('#finish-sub').textContent =
          mode === 'race'
            ? `Ты проехал ${msg.laps || laps || 3} круга за ${fmtMs(msg.ms)}`
            : `Ты добрался до финиша за ${fmtMs(msg.ms)}`;
        finishModal.classList.add('open');
        if (document.pointerLockElement) document.exitPointerLock?.();
        game?.setInputEnabled(false);
      }

      function handle(msg) {
        if (!msg || !msg.t) return;
        if (msg.t === 'welcome') {
          me = { ...msg.you };
          startedAt = Date.now();
          players.clear();
          for (const p of msg.room.players) players.set(p.id, p);
          hudRoom.dataset.room = msg.room.name;
          hudRoom.textContent = `${msg.room.name} · ${playersLabel(players.size)}`;
          hudCoins.textContent = me.coins || 0;
          hudStage.textContent = `${me.stage || 0}/${totalCheckpoints}`;

          const base = msg.level.spawn;
          let h = 0;
          for (const ch of String(me.id ?? '')) h = (h * 31 + ch.charCodeAt(0)) % 360;
          const ang = (h * Math.PI) / 180;
          game = new Game({
            canvas,
            level: msg.level,
            avatar: me.avatar,
            name: me.name,
            spawn: { x: base.x + Math.cos(ang) * 1.7, y: base.y, z: base.z + Math.sin(ang) * 1.7 },
            mode,
            onEvent
          });
          game.setCoinsActive(msg.coins || []);
          if (mode === 'fruits') {
            game.setFruitsActive(msg.fruits || []);
            game.applyEnemies(msg.enemies || []);
            if (me.hp !== undefined) updateHp(me.hp, me.maxHp || 100);
          }
          window.__game = game;
          for (const p of msg.room.players) if (p.id !== me.id) game.addRemote(p);
          for (const c of msg.chat || []) appendChat(c);
          renderPlayers();
          setPlayersCount();

          loading.classList.add('hidden');
          setTimeout(() => loading.remove(), 500);
          document.querySelector('.play-root')?.classList.add('ready');
          canvas.focus({ preventScroll: true });

          // таймеры
          tickTimer = setInterval(updateHudTime, 250);
          pingTimer = setInterval(() => {
            if (ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify({ t: 'ping', c: Date.now() }));
          }, 3000);
          hintTimer = setTimeout(() => hudHint.classList.add('hide'), 9000);
          return;
        }

        if (msg.t === 'snap') {
          game?.applySnapshot(msg.players);
          if (msg.enemies) game?.applyEnemies(msg.enemies);
          return;
        }

        if (msg.t === 'join') {
          players.set(msg.player.id, msg.player);
          if (msg.player.id !== me?.id) {
            game?.addRemote(msg.player);
            renderPlayers();
            setPlayersCount();
          }
          return;
        }

        if (msg.t === 'leave') {
          players.delete(msg.id);
          game?.removeRemote(msg.id);
          renderPlayers();
          setPlayersCount();
          return;
        }

        if (msg.t === 'coin') {
          if (msg.back) {
            game?.spawnCoin(msg.id);
          } else {
            game?.collectCoin(msg.id, msg.by === me?.id);
            if (msg.by === me?.id) {
              const p = players.get(me.id);
              if (p) p.coins = (p.coins || 0) + 1;
              hudCoins.textContent = p ? p.coins : (game?.coins || 0);
              renderPlayers();
            }
          }
          return;
        }

        if (msg.t === 'player') {
          const p = players.get(msg.id);
          if (p) {
            p.coins = msg.coins;
            p.stage = msg.stage;
            if (msg.lap !== undefined) p.lap = msg.lap;
          }
          if (msg.id === me?.id) {
            hudCoins.textContent = msg.coins;
            if (msg.stage !== undefined && mode !== 'race') hudStage.textContent = `${msg.stage}/${totalCheckpoints}`;
            if (msg.lap !== undefined && hudLap) hudLap.textContent = `${Math.min(msg.lap + 1, laps)}/${laps}`;
            game?.setServerStage(msg.stage);
          }
          renderPlayers();
          return;
        }

        if (msg.t === 'checkpoint') {
          game?.setServerStage(msg.stage);
          hudStage.textContent = `${msg.stage}/${totalCheckpoints}`;
          return;
        }

        if (msg.t === 'lap') {
          if (hudLap) hudLap.textContent = `${Math.min(msg.lap + 1, msg.laps)}/${msg.laps}`;
          toast(`Круг ${msg.lap}/${msg.laps} — ${fmtMs(msg.lapMs)}`);
          return;
        }

        if (msg.t === 'xp') {
          updateCombat(msg);
          return;
        }

        if (msg.t === 'hp') {
          updateHp(msg.hp, msg.maxHp);
          return;
        }

        if (msg.t === 'hurt') {
          updateHp(msg.hp, msg.maxHp);
          document.querySelector('.play-root')?.classList.add('hurt');
          setTimeout(() => document.querySelector('.play-root')?.classList.remove('hurt'), 220);
          return;
        }

        if (msg.t === 'died') {
          updateHp(msg.hp, msg.maxHp);
          deathFlash.classList.add('show');
          setTimeout(() => deathFlash.classList.remove('show'), 1200);
          toast('Ты проиграл бой и вернулся на берег');
          return;
        }

        if (msg.t === 'boost') {
          toast('Фрукт съеден: удар усилен на 12 секунд');
          return;
        }

        if (msg.t === 'swing') {
          return;
        }

        if (msg.t === 'enemyHit') {
          if (msg.dead) toast(`Враг побеждён! +${12} опыта`);
          return;
        }

        if (msg.t === 'enemyDead') {
          appendChat({ system: true, text: `${msg.name} победил ${msg.boss ? 'босса' : 'врага'} (+${msg.xp} опыта)` });
          return;
        }

        if (msg.t === 'enemyBack') {
          return;
        }

        if (msg.t === 'fruit') {
          if (msg.back) game?.showFruit(msg.id);
          else {
            game?.takeFruit(msg.id);
            if (msg.by === me?.id) toast('Фрукт собран! Нажми E, чтобы усилить удар');
          }
          return;
        }

        if (msg.t === 'chat') {
          appendChat(msg);
          return;
        }

        if (msg.t === 'system') {
          appendChat({ system: true, text: msg.text });
          return;
        }

        if (msg.t === 'finish') {
          if (msg.id !== me?.id) {
            appendChat({ system: true, text: `${msg.name} финишировал за ${fmtMs(msg.ms)}!` });
            toast(`${msg.name} добрался до финиша!`);
          }
          return;
        }

        if (msg.t === 'finished') {
          showFinish(msg);
          app.refreshMe().catch(() => {});
          return;
        }

        if (msg.t === 'pong') {
          if (typeof msg.c === 'number') hudPing.textContent = `${Math.max(1, Date.now() - msg.c)} мс`;
          return;
        }

        if (msg.t === 'error') {
          loadingText.textContent = msg.message || 'Ошибка сервера';
        }
      }

      function connect() {
        const proto = location.protocol === 'https:' ? 'wss:' : 'ws:';
        ws = new WebSocket(`${proto}//${location.host}/ws`);
        ws.onopen = () => {
          ws.send(
            JSON.stringify({
              t: 'hello',
              placeId: place.id,
              name: state.user?.name || state.guest?.name,
              avatar: state.user?.avatar || state.guest?.avatar
            })
          );
        };
        ws.onmessage = (e) => {
          let parsed = null;
          try {
            parsed = JSON.parse(e.data);
            handle(parsed);
          } catch (err) {
            console.error('bad ws message', parsed?.t, err);
            if (parsed?.t === 'welcome' && loadingText) {
              loadingText.textContent = 'Не удалось загрузить мир — обнови страницу.';
            }
          }
        };
        ws.onclose = () => {
          if (destroyed) return;
          $('#connection-lost').classList.add('open');
        };
        ws.onerror = () => {
          loadingText.textContent = 'Не удалось подключиться к серверу';
        };
      }

      // ---------- Управление UI ----------
      const exit = () => {
        location.hash = `#/games/${place.id}`;
      };
      $('#exit-game').addEventListener('click', exit);
      $('#retry').addEventListener('click', () => location.reload());
      $('#finish-back').addEventListener('click', exit);
      $('#finish-again').addEventListener('click', () => {
        game?.restart();
        game?.setInputEnabled(true);
        if (ws?.readyState === WebSocket.OPEN) ws.send(JSON.stringify({ t: 'restart' }));
        game.coins = 0;
        hudCoins.textContent = '0';
        renderPlayers();
      });

      attackBtn?.addEventListener('click', (e) => {
        e.preventDefault();
        game?.onAttackButton();
      });

      // E — съесть фрукт в Blox Fruits
      const onCombatKey = (e) => {
        if (e.target && /INPUT|TEXTAREA|SELECT/.test(e.target.tagName)) return;
        if (mode === 'fruits' && (e.code === 'KeyE' || e.code === 'KeyУ')) {
          if (ws?.readyState === WebSocket.OPEN) ws.send(JSON.stringify({ t: 'getFruit' }));
        }
      };
      window.addEventListener('keydown', onCombatKey);

      $('#toggle-players').addEventListener('click', (e) => {
        e.stopPropagation();
        playersPanel.classList.toggle('open');
        renderPlayers();
      });

      // Полный экран: F11 или кнопка в HUD
      const fsBtn = $('#fs-btn');
      const isFullscreen = () => Boolean(document.fullscreenElement || document.webkitFullscreenElement);
      const syncFsButton = () => {
        const on = isFullscreen();
        fsBtn.classList.toggle('active', on);
        fsBtn.title = on ? 'Выйти из полноэкранного режима (F11)' : 'На весь экран (F11)';
      };
      const toggleFullscreen = () => {
        try {
          if (!isFullscreen()) {
            const el = document.documentElement;
            const request = el.requestFullscreen || el.webkitRequestFullscreen;
            const res = request?.call(el);
            if (res && typeof res.catch === 'function') res.catch(() => {});
          } else {
            const exitFs = document.exitFullscreen || document.webkitExitFullscreen;
            exitFs?.call(document);
          }
        } catch {}
        setTimeout(syncFsButton, 180);
      };
      fsBtn.addEventListener('click', (e) => {
        e.stopPropagation();
        toggleFullscreen();
      });
      document.addEventListener('fullscreenchange', syncFsButton);
      document.addEventListener('webkitfullscreenchange', syncFsButton);

      const onDocKey = (e) => {
        if (e.code === 'F11' || e.key === 'F11') {
          e.preventDefault();
          toggleFullscreen();
          return;
        }
        if (e.code === 'Escape') {
          if (document.activeElement === chatInput) {
            chatInput.blur();
            game?.setInputEnabled(true);
            return;
          }
          if (finishModal.classList.contains('open')) {
            finishModal.classList.remove('open');
            game?.setInputEnabled(true);
            return;
          }
          exit();
        }
        if (e.code === 'Enter' && document.activeElement !== chatInput && !finishModal.classList.contains('open')) {
          e.preventDefault();
          chatInput.focus();
          game?.setInputEnabled(false);
        }
      };
      document.addEventListener('keydown', onDocKey);

      chatInput.addEventListener('focus', () => game?.setInputEnabled(false));
      chatInput.addEventListener('blur', () => game?.setInputEnabled(true));
      chatForm.addEventListener('submit', (e) => {
        e.preventDefault();
        const text = chatInput.value.trim();
        if (text && ws?.readyState === WebSocket.OPEN) {
          ws.send(JSON.stringify({ t: 'chat', text }));
          chatInput.value = '';
        }
        chatInput.blur();
        game?.setInputEnabled(true);
      });

      // Мобильный джойстик
      const joystick = $('#joystick');
      const knob = $('#joystick-knob');
      let joyId = null;
      const joyMove = (e) => {
        if (joyId === null || e.pointerId !== joyId) return;
        const rect = joystick.getBoundingClientRect();
        const cx = rect.left + rect.width / 2;
        const cy = rect.top + rect.height / 2;
        let dx = e.clientX - cx;
        let dy = e.clientY - cy;
        const max = rect.width * 0.36;
        const len = Math.hypot(dx, dy);
        if (len > max) {
          dx = (dx / len) * max;
          dy = (dy / len) * max;
        }
        knob.style.transform = `translate(${dx}px, ${dy}px)`;
        game?.setJoystick(dx / max, -dy / max);
      };
      joystick.addEventListener('pointerdown', (e) => {
        joyId = e.pointerId;
        joystick.setPointerCapture(e.pointerId);
        joyMove(e);
      });
      joystick.addEventListener('pointermove', joyMove);
      joystick.addEventListener('pointerup', () => {
        joyId = null;
        knob.style.transform = 'translate(0, 0)';
        game?.setJoystick(0, 0);
      });
      joystick.addEventListener('pointercancel', () => {
        joyId = null;
        knob.style.transform = 'translate(0, 0)';
        game?.setJoystick(0, 0);
      });

      const jumpBtn = $('#jump-btn');
      jumpBtn.addEventListener('pointerdown', (e) => {
        e.preventDefault();
        game?.doJump();
      });

      // drag-камера на мобильных в обход джойстика
      let camTouch = null;
      canvas.addEventListener('pointerdown', (e) => {
        if (e.pointerType === 'mouse') return;
        camTouch = { id: e.pointerId, x: e.clientX, y: e.clientY };
      });
      canvas.addEventListener('pointermove', (e) => {
        if (!camTouch || e.pointerId !== camTouch.id) return;
        const dx = e.clientX - camTouch.x;
        const dy = e.clientY - camTouch.y;
        camTouch.x = e.clientX;
        camTouch.y = e.clientY;
        game?.rotateCamera(dx * 1.6, dy * 1.6);
      });
      canvas.addEventListener('pointerup', (e) => {
        if (camTouch && e.pointerId === camTouch.id) camTouch = null;
      });

      // ---------- Запуск ----------
      loadingText.textContent = 'Соединяемся с миром…';
      connect();

      return () => {
        destroyed = true;
        clearInterval(tickTimer);
        clearInterval(pingTimer);
        clearTimeout(hintTimer);
        document.removeEventListener('keydown', onDocKey);
        window.removeEventListener('keydown', onCombatKey);
        try {
          ws?.close();
        } catch {}
        try {
          game?.dispose();
        } catch (err) {
          console.warn(err);
        }
        game = null;
        players.clear();
      };
    }
  };
}
