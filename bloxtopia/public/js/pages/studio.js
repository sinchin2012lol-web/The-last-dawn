// BLOXTOPIA Studio — редактор миров: ставишь блоки на сетку, сохраняешь и публикуешь.
import * as THREE from 'three';
import { api } from '../api.js';
import { esc, fmtNum, toast, section } from '../ui.js';
import { CELL, LAYER, LIMIT, MAX_LAYER, STUDIO_TOOLS, STUDIO_GENRES, STUDIO_DIFFICULTY, STUDIO_MODES } from '/shared/studio.js';
import { THEMES } from '/shared/places.js';

const THEME_KEYS = Object.keys(THEMES);

const KIND_ICON = {
  solid: '<rect x="4" y="9" width="16" height="9" rx="2"/>',
  bounce: '<path d="M4 16c4-9 12-9 16 0"/><path d="M4 20h16"/>',
  hazard: '<path d="M12 3 2 21h20z"/>',
  checkpoint: '<path d="M6 21V4h11l-2 4 2 4H6z"/>',
  coin: '<circle cx="12" cy="12" r="8"/><path d="M12 8v8"/>',
  finish: '<path d="M5 21V4M5 5h13l-3 3 3 3H5"/>',
  start: '<circle cx="12" cy="12" r="8"/><path d="M10 9l6 3-6 3z"/>'
};

const blockKey = (b) => `${b.x}:${b.y}:${b.z}:${b.kind}`;

const KIND_COLOR = {
  bounce: '#ff9f1c',
  hazard: '#ff3b1f',
  checkpoint: '#38e08c',
  finish: '#ffd84d',
  start: '#ffffff',
  coin: '#ffc93c'
};

function starterBlocks() {
  const blocks = [];
  for (let x = -3; x <= 3; x++) blocks.push({ x, y: 0, z: 0, kind: 'solid' });
  blocks.push({ x: -3, y: 0, z: 0, kind: 'start' });
  blocks.push({ x: 3, y: 0, z: 0, kind: 'finish' });
  blocks.push({ x: 0, y: 0, z: 0, kind: 'coin' });
  blocks.push({ x: 1, y: 0, z: 0, kind: 'bounce' });
  blocks.push({ x: 0, y: 0, z: -2, kind: 'solid' });
  blocks.push({ x: 0, y: 0, z: -2, kind: 'coin' });
  blocks.push({ x: 2, y: 1, z: -3, kind: 'solid' });
  blocks.push({ x: 1, y: 1, z: -3, kind: 'solid' });
  blocks.push({ x: 1, y: 1, z: -3, kind: 'checkpoint' });
  return blocks;
}

// Готовая заготовка гоночной трассы: кольцо из плит, ворота и финиш.
function starterRaceBlocks() {
  const blocks = [];
  const radius = 8;
  for (let i = 0; i < 28; i++) {
    const a = (i / 28) * Math.PI * 2;
    blocks.push({ x: Math.round(Math.cos(a) * radius), y: 0, z: Math.round(Math.sin(a) * radius), kind: 'solid' });
  }
  for (let k = 1; k <= 4; k++) {
    const a = (k / 5) * Math.PI * 2 + 0.4;
    blocks.push({ x: Math.round(Math.cos(a) * radius), y: 0, z: Math.round(Math.sin(a) * radius), kind: 'checkpoint' });
  }
  blocks.push({ x: radius, y: 0, z: 0, kind: 'finish' });
  blocks.push({ x: radius - 1, y: 0, z: 0, kind: 'start' });
  return blocks;
}

// ---------- 3D-редактор ----------

class StudioEditor {
  constructor(canvas, world) {
    this.canvas = canvas;
    this.world = world;
    this.tool = 'solid';
    this.layer = 0;
    this.theme = THEMES[world.theme] || THEMES.sky;
    this.map = new Map();
    this.meshes = [];
    this.onChange = () => {};
    for (const b of world.blocks) this.map.set(blockKey(b), { ...b });

    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: false });
    this.renderer.setPixelRatio(Math.min(2, window.devicePixelRatio || 1));
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.05;
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;

    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color('#0f1420');
    this.scene.fog = new THREE.Fog(new THREE.Color('#0f1420'), 120, 320);

    this.camera = new THREE.PerspectiveCamera(42, 1, 0.5, 900);
    this.target = new THREE.Vector3(0, 4, 0);
    this.theta = Math.PI * 0.25;
    this.phi = 0.95;
    this.radius = 78;

    const hemi = new THREE.HemisphereLight(0xdfefff, 0x223044, 1.15);
    this.scene.add(hemi);
    const sun = new THREE.DirectionalLight(0xffffff, 2.1);
    sun.position.set(40, 70, 30);
    sun.castShadow = true;
    sun.shadow.mapSize.set(1024, 1024);
    const c = sun.shadow.camera;
    c.left = -80;
    c.right = 80;
    c.top = 80;
    c.bottom = -80;
    c.far = 260;
    this.scene.add(sun);

    // Сетка и подложка
    const gridSize = LIMIT * 2 * CELL;
    this.grid = new THREE.GridHelper(gridSize, LIMIT * 2, 0x3a4a63, 0x232e42);
    this.grid.position.y = -0.02;
    this.scene.add(this.grid);

    this.ground = new THREE.Mesh(
      new THREE.PlaneGeometry(gridSize + 60, gridSize + 60),
      new THREE.MeshStandardMaterial({ color: 0x182031, roughness: 1, metalness: 0 })
    );
    this.ground.rotation.x = -Math.PI / 2;
    this.ground.position.y = -0.05;
    this.ground.receiveShadow = true;
    this.scene.add(this.ground);

    this.blocksGroup = new THREE.Group();
    this.scene.add(this.blocksGroup);

    this.ghost = new THREE.Mesh(
      new THREE.BoxGeometry(CELL - 0.4, 1, CELL - 0.4),
      new THREE.MeshBasicMaterial({ color: 0x4fd1ff, transparent: true, opacity: 0.28, depthWrite: false })
    );
    this.ghost.visible = false;
    this.scene.add(this.ghost);

    // Плоскость для наведения: верх текущего слоя
    this.hoverPlane = new THREE.Mesh(
      new THREE.PlaneGeometry(gridSize + 60, gridSize + 60),
      new THREE.MeshBasicMaterial({ visible: false })
    );
    this.hoverPlane.rotation.x = -Math.PI / 2;
    this.scene.add(this.hoverPlane);

    this.raycaster = new THREE.Raycaster();
    this.pointer = new THREE.Vector2();
    this.hoverCell = null;

    this.bindPointer();
    this.resizeObserver = new ResizeObserver(() => this.resize());
    this.resizeObserver.observe(canvas.parentElement);
    this.resize();
    this.updateLayerPlane();
    this.rebuild();

    this.disposed = false;
    this.animate = this.animate.bind(this);
    this.raf = requestAnimationFrame(this.animate);
  }

  resize() {
    const el = this.canvas.parentElement;
    const w = el.clientWidth || 800;
    const h = el.clientHeight || 520;
    this.renderer.setSize(w, h, false);
    this.camera.aspect = w / h;
    this.camera.updateProjectionMatrix();
  }

  updateLayerPlane() {
    this.hoverPlane.position.y = this.layer * LAYER + 1;
  }

  setTool(kind) {
    this.tool = kind;
  }

  setLayer(n) {
    this.layer = Math.max(0, Math.min(MAX_LAYER, n));
    this.updateLayerPlane();
    this.updateGhost();
  }

  setTheme(key) {
    this.theme = THEMES[key] || THEMES.sky;
    this.rebuild();
  }

  resetCamera() {
    this.theta = Math.PI * 0.25;
    this.phi = 0.95;
    this.radius = 78;
    this.target.set(0, 4, 0);
  }

  blocks() {
    return [...this.map.values()].map((b) => ({ x: b.x, y: b.y, z: b.z, kind: b.kind }));
  }

  hasSolid(x, y, z) {
    return this.map.has(blockKey({ x, y, z, kind: 'solid' }));
  }

  lift(block) {
    if (block.kind === 'solid' || block.kind === 'start') return 0;
    return this.hasSolid(block.x, block.y, block.z) ? 1 : 0;
  }

  cellBusy(x, y, z) {
    for (const b of this.map.values()) if (b.x === x && b.y === y && b.z === z) return true;
    return false;
  }

  clear() {
    this.map.clear();
    this.rebuild();
  }

  colorFor(block, i) {
    if (KIND_COLOR[block.kind]) return KIND_COLOR[block.kind];
    const palette = this.theme.palette;
    return palette[(block.x * 3 + block.z * 5 + block.y + i) % palette.length];
  }

  rebuild() {
    for (const m of this.meshes) {
      this.blocksGroup.remove(m);
      m.geometry.dispose();
      m.material.dispose();
    }
    this.meshes = [];
    let i = 0;
    for (const b of this.map.values()) {
      i += 1;
      let mesh;
      const lift = this.lift(b);
      if (b.kind === 'coin') {
        mesh = new THREE.Mesh(
          new THREE.TorusGeometry(0.85, 0.32, 10, 20),
          new THREE.MeshStandardMaterial({ color: '#ffc93c', emissive: '#7a5200', emissiveIntensity: 0.5, metalness: 0.5, roughness: 0.3 })
        );
        mesh.position.set(b.x * CELL, b.y * LAYER + lift + 1.9, b.z * CELL);
        mesh.rotation.y = Math.PI / 2;
      } else {
        const h = b.kind === 'bounce' ? 0.35 : b.kind === 'hazard' ? 0.9 : b.kind === 'checkpoint' || b.kind === 'finish' ? 0.3 : 1;
        const size = b.kind === 'bounce' ? 3.4 : b.kind === 'checkpoint' ? 3.2 : b.kind === 'finish' ? 4 : CELL - 0.4;
        mesh = new THREE.Mesh(
          new THREE.BoxGeometry(size, h, size),
          new THREE.MeshStandardMaterial({
            color: this.colorFor(b, i),
            roughness: 0.78,
            metalness: 0.05,
            emissive: new THREE.Color(b.kind === 'hazard' ? '#ff2200' : this.colorFor(b, i)),
            emissiveIntensity: b.kind === 'hazard' ? 0.35 : 0.05
          })
        );
        mesh.position.set(b.x * CELL, b.y * LAYER + lift + h / 2, b.z * CELL);
      }
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      mesh.userData = { key: blockKey(b) };
      this.blocksGroup.add(mesh);
      this.meshes.push(mesh);
    }
  }

  bindPointer() {
    const el = this.canvas;
    let down = null;
    let dragged = false;

    const pick = (event) => {
      const rect = el.getBoundingClientRect();
      this.pointer.x = ((event.clientX - rect.left) / rect.width) * 2 - 1;
      this.pointer.y = -((event.clientY - rect.top) / rect.height) * 2 + 1;
      this.raycaster.setFromCamera(this.pointer, this.camera);
    };

    const overGround = () => {
      const hit = this.raycaster.intersectObject(this.hoverPlane, false)[0];
      if (!hit) return null;
      const x = Math.round(hit.point.x / CELL);
      const z = Math.round(hit.point.z / CELL);
      if (Math.abs(x) > LIMIT || Math.abs(z) > LIMIT) return null;
      return { x, z };
    };

    el.addEventListener('contextmenu', (e) => e.preventDefault());

    el.addEventListener('pointerdown', (e) => {
      el.setPointerCapture?.(e.pointerId);
      down = { x: e.clientX, y: e.clientY, button: e.button, shift: e.shiftKey };
      dragged = false;
    });

    el.addEventListener('pointermove', (e) => {
      if (down && (e.buttons & 1 || e.buttons & 4 || e.buttons & 2)) {
        const dx = e.clientX - down.x;
        const dy = e.clientY - down.y;
        if (Math.abs(dx) + Math.abs(dy) > 6) {
          dragged = true;
          this.theta -= dx * 0.006;
          this.phi = Math.max(0.18, Math.min(1.32, this.phi + dy * 0.005));
          down.x = e.clientX;
          down.y = e.clientY;
        }
        return;
      }
      pick(e);
      const cell = overGround();
      if (!cell) {
        this.ghost.visible = false;
        return;
      }
      this.hoverCell = cell;
      const occupied = this.cellBusy(cell.x, this.layer, cell.z);
      this.ghost.position.set(cell.x * CELL, this.layer * LAYER + 0.5, cell.z * CELL);
      this.ghost.material.opacity = occupied ? 0.05 : 0.28;
      this.ghost.visible = true;
    });

    el.addEventListener('pointerup', (e) => {
      const start = down;
      down = null;
      if (!start || dragged) {
        this.ghost.visible = false;
        return;
      }
      pick(e);
      const removing = start.button === 2 || start.shift;
      if (removing) {
        const hit = this.raycaster.intersectObjects(this.meshes, false)[0];
        const key = hit?.object?.userData?.key;
        if (key) {
          this.map.delete(key);
          this.rebuild();
          this.onChange();
        }
        return;
      }
      const cell = overGround();
      if (!cell) return;
      if (this.tool === 'finish' || this.tool === 'start') {
        for (const [k, b] of this.map) if (b.kind === this.tool) this.map.delete(k);
      }
      const block = { x: cell.x, y: this.layer, z: cell.z, kind: this.tool };
      this.map.set(blockKey(block), block);
      this.rebuild();
      this.onChange();
    });

    el.addEventListener('pointerleave', () => {
      this.ghost.visible = false;
    });

    el.addEventListener(
      'wheel',
      (e) => {
        e.preventDefault();
        this.radius = Math.max(26, Math.min(170, this.radius * (1 + e.deltaY * 0.0012)));
      },
      { passive: false }
    );
  }

  updateGhost() {
    if (this.hoverCell) {
      this.ghost.position.set(this.hoverCell.x * CELL, this.layer * LAYER + 0.5, this.hoverCell.z * CELL);
    }
  }

  animate() {
    if (this.disposed) return;
    this.raf = requestAnimationFrame(this.animate);
    const sp = new THREE.Spherical(this.radius, this.phi, this.theta);
    this.camera.position.setFromSpherical(sp).add(this.target);
    this.camera.lookAt(this.target);
    this.renderer.render(this.scene, this.camera);
  }

  dispose() {
    this.disposed = true;
    cancelAnimationFrame(this.raf);
    this.resizeObserver?.disconnect();
    for (const m of this.meshes) {
      m.geometry.dispose();
      m.material.dispose();
    }
    this.renderer.dispose();
  }
}

// ---------- Страницы ----------

async function listPage(app) {
  let data = { places: [] };
  try {
    data = await api.myPlaces();
  } catch (err) {
    toast(err.message, 'error');
  }
  const places = data.places || [];

  const cards = places
    .map(
      (p) => `<div class="st-card">
        <a class="st-card-thumb" href="#/studio/${esc(p.id)}"><img src="${esc(p.thumb)}?w=640&h=360" alt=""></a>
        <div class="st-card-body">
          <b>${esc(p.title)}</b>
          <span>${p.mode === 'race' ? 'Гонки' : esc(p.genre)} · ${esc(p.difficulty)} · ${fmtNum(p.online)} онлайн</span>
          <div class="st-card-actions">
            <a class="btn sm" href="#/studio/${esc(p.id)}">Редактировать</a>
            <a class="btn dark sm" href="#/play/${esc(p.id)}">Играть</a>
          </div>
        </div>
      </div>`
    )
    .join('');

  return {
    title: 'BLOXTOPIA Studio',
    html: `<div class="container page">
      <div class="page-head">
        <div>
          <div class="studio-kicker">BLOXTOPIA Studio</div>
          <h1>Мои миры</h1>
          <p>Собери мир из блоков и опубликуй: он появится в каталоге, и в него смогут зайти другие игроки.</p>
        </div>
        <a class="btn dark lg" href="#/studio/new">+ Создать мир</a>
      </div>
      ${
        places.length
          ? `<div class="st-cards">${cards}</div>`
          : `<div class="empty"><h2 style="margin:0 0 8px">Пока ни одного мира</h2>
             <p style="margin:0 0 16px">Начни с готового шаблона: несколько плит, батут и финиш. Дальше — как фантазия подскажет.</p>
             <a class="btn dark" href="#/studio/new">Создать первый мир</a></div>`
      }
      <section class="section">
        ${section('Как это работает', null)}
        <div class="grid" style="grid-template-columns:repeat(auto-fit,minmax(220px,1fr))">
          <div class="panel"><h2 style="margin:0 0 6px">1. Ставь блоки</h2><div class="muted">Плиты, батуты, лава, монеты, чекпоинты и финиш — всё на сетке.</div></div>
          <div class="panel"><h2 style="margin:0 0 6px">2. Настрой мир</h2><div class="muted">Название, описание, тема неба и сложность.</div></div>
          <div class="panel"><h2 style="margin:0 0 6px">3. Публикуй</h2><div class="muted">Мир попадёт в каталог, и друзья смогут пройти его онлайн.</div></div>
        </div>
      </section>
    </div>`
  };
}

export async function render({ app, state, id, ctx }) {
  if (!state.user) {
    return {
      title: 'Студия',
      html: `<div class="container page"><div class="empty studio-guest">
        <h1 style="margin:0 0 8px">BLOXTOPIA Studio</h1>
        <p style="margin:0 0 18px">Собери свой мир из блоков, опубликуй его и позови друзей. Нужен аккаунт — он бесплатный.</p>
        <div style="display:flex;gap:10px;justify-content:center;flex-wrap:wrap">
          <a class="btn dark lg" href="#/signup">Создать аккаунт</a>
          <a class="btn lg" href="#/login">Войти</a>
        </div>
      </div></div>`
    };
  }

  if (!id) return listPage(app);

  let place = null;
  if (id !== 'new') {
    try {
      const data = await api.studioGet(id);
      place = data.place;
    } catch (err) {
      return {
        title: 'Студия',
        html: `<div class="container page"><div class="empty"><h2 style="margin:0 0 8px">Мир не открылся</h2>
          <p>${esc(err.message)}</p><a class="btn dark" href="#/studio">К моим мирам</a></div></div>`
      };
    }
  }

  const world = {
    id: place?.id || null,
    title: place?.title || 'Мой первый обби',
    desc: place?.desc || 'Прыгай по плитам, собирай монеты и доберись до финиша.',
    genre: place?.genre || 'Обби',
    difficulty: place?.difficulty || 'Легко',
    theme: place?.theme || 'sky',
    mode: place?.mode || 'obby',
    blocks: place?.blocks?.length ? place.blocks : (place?.mode === 'race' ? starterRaceBlocks() : starterBlocks())
  };

  let disposeEditor = null;

  return {
    title: place ? place.title : 'Новый мир',
    html: `<div class="container page studio-page">
      <div class="studio-head">
        <div>
          <div class="studio-kicker">BLOXTOPIA Studio</div>
          <h1>${place ? 'Редактируем мир' : 'Создаём мир'}</h1>
          <p class="studio-sub">Ставь блоки на сетку, меняй слой и собери маршрут до финиша.</p>
        </div>
        <div class="studio-actions">
          <a class="btn sm" href="#/studio">Мои миры</a>
          <button class="btn sm" id="st-play" ${place ? '' : 'disabled'}>Играть</button>
          <button class="btn dark sm" id="st-save">Сохранить</button>
        </div>
      </div>
      <div class="studio-grid">
        <div class="studio-stage">
          <canvas id="st-canvas"></canvas>
          <div class="studio-toolbar">
            <button class="st-round" id="st-layer-down" title="Слой ниже (E)">−</button>
            <div class="st-layer">Слой <b id="st-layer">0</b></div>
            <button class="st-round" id="st-layer-up" title="Слой выше (Q)">+</button>
            <div class="st-sep"></div>
            <button class="st-round" id="st-reset" title="Сбросить камеру" aria-label="Сбросить камеру">
              <svg viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 12a9 9 0 1 0 3-6.7"/><path d="M3 4v5h5"/></svg></button>
            <button class="st-round" id="st-clear" title="Очистить всё" aria-label="Очистить всё">
              <svg viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7h16M9 7V5h6v2M6 7l1 13h10l1-13"/><path d="M10 11v6M14 11v6"/></svg></button>
          </div>
          <div class="studio-tip">ЛКМ — поставить · ПКМ — убрать · тяни мышкой — камера · колесо — зум</div>
        </div>
        <aside class="studio-side">
          <div class="st-group">
            <h3>Инструмент</h3>
            <div class="st-tools" id="st-tools">
              ${STUDIO_TOOLS.map(
                (t) => `<button class="st-tool ${t.kind === 'solid' ? 'active' : ''}" data-tool="${t.kind}" title="${esc(t.hint)}">
                  <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${KIND_ICON[t.kind] || ''}</svg>
                  <span>${esc(t.label)}</span></button>`
              ).join('')}
            </div>
            <div class="st-tool-hint" id="st-tool-hint">Обычная платформа, по ней бегают</div>
          </div>
          <div class="st-group">
            <h3>Название</h3>
            <input class="st-input" id="st-title" maxlength="42" value="${esc(world.title)}" placeholder="Например, Небесная башня">
          </div>
          <div class="st-group">
            <h3>Описание</h3>
            <textarea class="st-input" id="st-desc" maxlength="280" rows="3" placeholder="Что ждёт игроков?">${esc(world.desc)}</textarea>
          </div>
          <div class="st-group">
            <h3>Режим</h3>
            <div class="st-chips" id="st-mode">
              ${STUDIO_MODES.map((m) => `<button class="chip ${world.mode === m.id ? 'active' : ''}" data-mode="${m.id}" title="${esc(m.hint)}">${esc(m.label)}</button>`).join('')}
            </div>
            <div class="st-tool-hint" id="st-mode-hint">${esc(STUDIO_MODES.find((m) => m.id === world.mode)?.hint || '')}</div>
          </div>
          <div class="st-row">
            <div class="st-group">
              <h3>Тема</h3>
              <select class="st-input" id="st-theme">
                ${THEME_KEYS.map((k) => `<option value="${k}" ${world.theme === k ? 'selected' : ''}>${esc(THEMES[k].label)}</option>`).join('')}
              </select>
            </div>
            <div class="st-group">
              <h3>Жанр</h3>
              <select class="st-input" id="st-genre">
                ${STUDIO_GENRES.map((g) => `<option ${world.genre === g ? 'selected' : ''}>${esc(g)}</option>`).join('')}
              </select>
            </div>
          </div>
          <div class="st-group">
            <h3>Сложность</h3>
            <div class="st-chips" id="st-difficulty">
              ${STUDIO_DIFFICULTY.map((d) => `<button class="chip ${world.difficulty === d ? 'active' : ''}" data-diff="${esc(d)}">${esc(d)}</button>`).join('')}
            </div>
          </div>
          <div class="st-stats" id="st-stats"></div>
          <div class="st-error" id="st-error" hidden></div>
          ${place ? `<button class="st-delete" id="st-delete">Удалить мир</button>` : ''}
        </aside>
      </div>
    </div>`,
    mount(root) {
      const canvas = root.querySelector('#st-canvas');
      const editor = new StudioEditor(canvas, world);
      disposeEditor = () => editor.dispose();

      const errBox = root.querySelector('#st-error');
      const statsBox = root.querySelector('#st-stats');
      const toolHint = root.querySelector('#st-tool-hint');
      const title = root.querySelector('#st-title');
      const desc = root.querySelector('#st-desc');
      const themeSel = root.querySelector('#st-theme');
      const genreSel = root.querySelector('#st-genre');
      const playBtn = root.querySelector('#st-play');
      const saveBtn = root.querySelector('#st-save');
      let currentId = world.id;

      const refreshStats = () => {
        const list = editor.blocks();
        const count = (kind) => list.filter((b) => b.kind === kind).length;
        statsBox.innerHTML = `
          <div><b>${count('solid')}</b><span>плит</span></div>
          <div><b>${count('coin')}</b><span>монет</span></div>
          <div><b>${count('checkpoint')}</b><span>чекпоинтов</span></div>
          <div><b>${count('finish')}</b><span>финишей</span></div>`;
      };
      refreshStats();
      editor.onChange = refreshStats;

      root.querySelector('#st-tools').addEventListener('click', (e) => {
        const btn = e.target.closest('[data-tool]');
        if (!btn) return;
        root.querySelectorAll('.st-tool').forEach((b) => b.classList.toggle('active', b === btn));
        editor.setTool(btn.dataset.tool);
        toolHint.textContent = btn.title || '';
      });

      let mode = world.mode;
      const modeHint = root.querySelector('#st-mode-hint');
      root.querySelectorAll('#st-mode .chip').forEach((chip) => {
        chip.addEventListener('click', () => {
          root.querySelectorAll('#st-mode .chip').forEach((c) => c.classList.toggle('active', c === chip));
          mode = chip.dataset.mode;
          modeHint.textContent = chip.title || '';
          if (mode === 'race') {
            // Гонке нужны ворота и финиш — подсказываем, если их ещё нет
            const stats = editor.blocks();
            if (stats.filter((b) => b.kind === 'checkpoint').length < 2) {
              toast('Для гонки поставь минимум 2 чекпоинта-ворота и финиш', 'error');
            }
          }
        });
      });

      root.querySelectorAll('#st-difficulty .chip').forEach((chip) => {
        chip.addEventListener('click', () => {
          root.querySelectorAll('#st-difficulty .chip').forEach((c) => c.classList.toggle('active', c === chip));
        });
      });

      const layerLabel = root.querySelector('#st-layer');
      const setLayer = (n) => {
        editor.setLayer(n);
        layerLabel.textContent = String(editor.layer);
      };
      root.querySelector('#st-layer-up').addEventListener('click', () => setLayer(editor.layer + 1));
      root.querySelector('#st-layer-down').addEventListener('click', () => setLayer(editor.layer - 1));
      root.querySelector('#st-reset').addEventListener('click', () => editor.resetCamera());
      root.querySelector('#st-clear').addEventListener('click', () => {
        if (editor.blocks().length && !confirm('Удалить все блоки мира?')) return;
        editor.clear();
        refreshStats();
      });
      themeSel.addEventListener('change', () => editor.setTheme(themeSel.value));

      const onKey = (e) => {
        if (e.target.matches('input, textarea, select')) return;
        if (e.key === 'q' || e.key === 'Q' || e.key === 'й') setLayer(editor.layer + 1);
        if (e.key === 'e' || e.key === 'E' || e.key === 'у') setLayer(editor.layer - 1);
      };
      window.addEventListener('keydown', onKey);
      const prevDispose = disposeEditor;
      disposeEditor = () => {
        window.removeEventListener('keydown', onKey);
        prevDispose?.();
      };

      const showError = (text) => {
        errBox.hidden = !text;
        errBox.textContent = text || '';
      };

      let saving = false;
      saveBtn.addEventListener('click', async () => {
        if (saving) return;
        saving = true;
        showError('');
        saveBtn.disabled = true;
        saveBtn.textContent = 'Сохраняю…';
        try {
          const payload = {
            title: title.value,
            desc: desc.value,
            genre: genreSel.value,
            difficulty: root.querySelector('#st-difficulty .chip.active')?.dataset.diff || 'Легко',
            theme: themeSel.value,
            mode,
            blocks: editor.blocks()
          };
          const res = currentId ? await api.studioUpdate(currentId, payload) : await api.studioCreate(payload);
          currentId = res.place.id;
          history.replaceState(null, '', `#/studio/${currentId}`);
          playBtn.disabled = false;
          root.querySelector('#st-delete')?.removeAttribute('hidden');
          toast('Мир сохранён — он уже в каталоге');
        } catch (err) {
          showError(err.message);
          toast(err.message, 'error');
        } finally {
          saving = false;
          saveBtn.disabled = false;
          saveBtn.textContent = 'Сохранить';
        }
      });

      playBtn.addEventListener('click', () => {
        if (!currentId) return toast('Сначала сохрани мир');
        app.go(`#/play/${currentId}`);
      });

      root.querySelector('#st-delete')?.addEventListener('click', async () => {
        if (!currentId || !confirm('Удалить мир навсегда?')) return;
        try {
          await api.studioDelete(currentId);
          toast('Мир удалён');
          app.go('#/studio');
        } catch (err) {
          toast(err.message, 'error');
        }
      });

      return () => disposeEditor?.();
    }
  };
}
