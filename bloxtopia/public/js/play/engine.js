// 3D-движок мира: блочный аватар, физика прыжков, камера от третьего лица,
// монеты, чекпоинты, финиш и остальные игроки.
import * as THREE from 'three';
import { RoundedBoxGeometry } from '../../vendor/RoundedBoxGeometry.js';
import { createAvatar, poseAvatar, nameSprite } from '../avatar3d.js';

const roundedCache = new Map();
/** Скруглённая геометрия платформ: блоки выглядят мягче, чем голые кубы. */
function plateGeometry(w, h, d) {
  const key = `${w}:${h}:${d}`;
  if (!roundedCache.has(key)) {
    const radius = Math.min(0.18, Math.min(w, h, d) * 0.2);
    roundedCache.set(key, new RoundedBoxGeometry(w, h, d, 2, radius));
  }
  return roundedCache.get(key);
}

const GRAVITY = 54;
const JUMP = 17.5;
const SPEED = 8.6;
const RUN_SPEED = 11.6;
const PLAYER_H = 2.72;
const HALF = 0.44;
const NET_HZ = 15;

const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const lerpAngle = (a, b, t) => {
  let d = ((b - a + Math.PI) % (Math.PI * 2)) - Math.PI;
  if (d < -Math.PI) d += Math.PI * 2;
  return a + d * t;
};

export class Game {
  constructor({ canvas, level, avatar, name, spawn, onEvent, mode }) {
    this.canvas = canvas;
    this.level = level;
    this.mode = mode || level.mode || 'obby';
    this.avatar = avatar;
    this.name = name;
    this.onEvent = onEvent || (() => {});
    this.disposed = false;

    // Личная точка появления: чуть в стороне от центра площадки, чтобы игроки не слипались
    this.spawn = spawn
      ? new THREE.Vector3(spawn.x, spawn.y, spawn.z)
      : new THREE.Vector3(level.spawn.x, level.spawn.y, level.spawn.z);
    this.pos = this.spawn.clone();
    this.vel = new THREE.Vector3();
    this.onGround = false;
    this.groundBox = null;
    this.yaw = 0;
    this.yawTarget = 0;
    this.camYaw = 0.9;
    this.camPitch = 0.28;
    this.camDist = 8.4;
    this.keys = new Set();
    this.joystick = { x: 0, y: 0 };
    this.jumpQueued = false;
    this.coyote = 0;
    this.inputEnabled = true;
    this.dead = false;
    this.finished = false;
    this.stage = 0;
    this.coins = 0;
    this.respawnTo = new THREE.Vector3(this.spawn.x, this.spawn.y + 0.05, this.spawn.z);
    this.teleportFlag = false;
    this.netAcc = 0;
    this.time = 0;
    this.remotes = new Map();
    this.coinMeshes = new Map();
    this.pointerLocked = false;
    this.dragging = false;
    this.lastPointer = null;

    this.minY = Math.min(...level.platforms.map((p) => p.y));
    this.killY = this.minY - 24;

    // Разворачиваем камеру так, чтобы первая платформа была впереди
    const first = this.mode === 'race' ? null : this.level.platforms.find((p) => p.i === 1) || this.level.platforms[1];
    if (this.mode === 'race') {
      const yaw = Number.isFinite(this.level.spawnYaw) ? this.level.spawnYaw : 0;
      this.yaw = yaw;
      this.yawTarget = yaw;
      this.camYaw = yaw + Math.PI;
      this.camPitch = 0.24;
      this.camDist = 11.5;
    } else if (first) {
      const yaw = Math.atan2(first.x - level.spawn.x, first.z - level.spawn.z);
      this.yaw = yaw;
      this.yawTarget = yaw;
      this.camYaw = yaw + Math.PI;
    }

    this.initThree();
    this.buildWorld();
    this.buildPlayer();
    if (this.mode === 'race') this.buildKart();
    if (this.mode === 'fruits') this.buildFruits();
    this.bindInput();
    this.lastTime = performance.now();
    this.loop = this.loop.bind(this);
    this.raf = requestAnimationFrame(this.loop);
  }

  // ---------- Инициализация сцены ----------
  initThree() {
    const theme = this.level.theme;
    this.renderer = new THREE.WebGLRenderer({ canvas: this.canvas, antialias: true, powerPreference: 'high-performance' });
    this.renderer.setPixelRatio(Math.min(1.5, window.devicePixelRatio || 1));
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this.renderer.toneMapping = THREE.NeutralToneMapping || THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.0;
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;

    this.scene = new THREE.Scene();
    this.scene.fog = new THREE.Fog(new THREE.Color(theme.fog), 150, 620);

    this.camera = new THREE.PerspectiveCamera(60, 1, 0.1, 1400);

    // Небо: градиент, полоса горизонта, солнце и звёзды для тёмных тем
    const skyGeo = new THREE.SphereGeometry(900, 32, 20);
    const dark = new THREE.Color(theme.skyTop).getHSL({}).l < 0.45;
    const skyMat = new THREE.ShaderMaterial({
      uniforms: {
        top: { value: new THREE.Color(theme.skyTop) },
        bottom: { value: new THREE.Color(theme.skyBottom) },
        horizon: { value: new THREE.Color(theme.fog) },
        sunColor: { value: new THREE.Color(theme.sun) },
        sunDir: { value: new THREE.Vector3(-420, 190, -520).normalize() },
        stars: { value: dark ? (this.level.themeKey === 'neon' ? 1 : 0.55) : 0.0 },
        glow: { value: theme.glow || 0.05 }
      },
      vertexShader:
        'varying vec3 vPos; void main(){ vPos = position; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }',
      fragmentShader: `
        uniform vec3 top; uniform vec3 bottom; uniform vec3 horizon; uniform vec3 sunColor;
        uniform vec3 sunDir; uniform float stars; uniform float glow;
        varying vec3 vPos;
        float hash(vec3 p) {
          return fract(sin(dot(floor(p), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
        }
        void main() {
          vec3 dir = normalize(vPos);
          float h = clamp(dir.y * 1.6 + 0.06, 0.0, 1.0);
          vec3 col = mix(bottom, top, pow(h, 0.62));
          float band = exp(-abs(dir.y) * 14.0);
          col = mix(col, horizon, band * 0.22);
          float sd = max(dot(dir, normalize(sunDir)), 0.0);
          col += sunColor * pow(sd, 320.0) * 2.2;
          col += sunColor * pow(sd, 9.0) * (0.05 + glow * 0.35);
          if (stars > 0.01 && dir.y > 0.02) {
            float n = hash(dir * 240.0);
            float s = smoothstep(0.9975, 1.0, n);
            float twinkle = 0.6 + 0.4 * sin(dir.x * 120.0 + dir.z * 90.0);
            col += vec3(0.9, 0.95, 1.0) * s * stars * 1.8 * twinkle;
          }
          gl_FragColor = vec4(col, 1.0);
          #include <tonemapping_fragment>
          #include <colorspace_fragment>
        }
      `,
      side: THREE.BackSide,
      depthWrite: false,
      fog: false
    });
    this.scene.add(new THREE.Mesh(skyGeo, skyMat));

    const hemi = new THREE.HemisphereLight(new THREE.Color(theme.hemi[0]), new THREE.Color(theme.hemi[1]), (theme.hemi[2] ?? 1) * 1.15);
    this.scene.add(hemi);

    // Мягкий заполняющий свет снизу, чтобы низ платформ не был чёрным
    const fill = new THREE.DirectionalLight(new THREE.Color(theme.hemi[0]), 0.42);
    fill.position.set(-18, -26, -14);
    this.scene.add(fill);

    this.sun = new THREE.DirectionalLight(new THREE.Color(theme.sun), theme.sunIntensity ?? 2);
    this.sun.castShadow = true;
    const small = window.innerWidth < 720;
    this.sun.shadow.mapSize.set(small ? 1024 : 2048, small ? 1024 : 2048);
    const c = this.sun.shadow.camera;
    c.left = -34;
    c.right = 34;
    c.top = 34;
    c.bottom = -34;
    c.near = 1;
    c.far = 180;
    this.sun.shadow.bias = -0.0002;
    this.sun.shadow.normalBias = 0.055;
    this.scene.add(this.sun);
    this.sun.target.position.set(0, 0, 0);
    this.scene.add(this.sun.target);

    const sunSprite = new THREE.Sprite(
      new THREE.SpriteMaterial({ map: glowTexture(theme.sun), transparent: true, depthWrite: false, fog: false, blending: THREE.AdditiveBlending })
    );
    sunSprite.position.set(-420, 190, -520);
    sunSprite.scale.set(140, 140, 1);
    sunSprite.material.opacity = 0.45;
    this.scene.add(sunSprite);

    const core = new THREE.Sprite(
      new THREE.SpriteMaterial({ map: glowTexture('#ffffff'), transparent: true, depthWrite: false, fog: false, blending: THREE.AdditiveBlending })
    );
    core.position.copy(sunSprite.position);
    core.scale.set(40, 40, 1);
    core.material.opacity = 0.85;
    this.scene.add(core);

    // Контровой свет: подсвечивает контур аватара и блоков
    const rim = new THREE.DirectionalLight(new THREE.Color(theme.sun), 0.5);
    rim.position.set(60, 34, 70);
    this.scene.add(rim);

    // Лёгкая «пыль» в воздухе для объёма
    const dustCount = window.innerWidth < 720 ? 60 : 150;
    const positions = new Float32Array(dustCount * 3);
    const bounds = this.level.bounds || { minX: -60, maxX: 60, minZ: -60, maxZ: 60, maxY: 60 };
    for (let i = 0; i < dustCount; i += 1) {
      positions[i * 3] = bounds.minX + Math.random() * (bounds.maxX - bounds.minX);
      positions[i * 3 + 1] = 2 + Math.random() * Math.min(70, bounds.maxY + 10);
      positions[i * 3 + 2] = bounds.minZ + Math.random() * (bounds.maxZ - bounds.minZ);
    }
    const dustGeo = new THREE.BufferGeometry();
    dustGeo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
    const dustMat = new THREE.PointsMaterial({
      color: new THREE.Color(theme.sun),
      size: 0.3,
      transparent: true,
      opacity: 0.26,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
      sizeAttenuation: true
    });
    this.dust = new THREE.Points(dustGeo, dustMat);
    this.scene.add(this.dust);
  }

  buildWorld() {
    const theme = this.level.theme;
    this.worldGroup = new THREE.Group();
    this.scene.add(this.worldGroup);
    this.boxes = [];
    this.solidMeshes = [];
    this.spinners = [];
    this.checkpointVisuals = new Map();
    this.hazardMeshes = [];

    const studPositions = [];
    const matCache = new Map();
    const mat = (color, extra = {}) => {
      const key = color + JSON.stringify(extra);
      if (!matCache.has(key)) {
        matCache.set(
          key,
          new THREE.MeshStandardMaterial({
            color,
            roughness: 0.82,
            metalness: 0.03,
            emissive: new THREE.Color(color),
            emissiveIntensity: theme.glow || 0,
            ...extra
          })
        );
      }
      return matCache.get(key);
    };

    for (const p of this.level.platforms) {
      let color = p.color;
      if (p.kind === 'checkpoint') color = theme.checkpoint;
      if (p.kind === 'finish') color = theme.finish;
      if (p.kind === 'bounce') color = theme.bounce;
      if (p.kind === 'hazard') color = '#ff3b1f';

      const material =
        p.kind === 'hazard'
          ? new THREE.MeshStandardMaterial({ color, emissive: new THREE.Color('#ff2200'), emissiveIntensity: 0.5, roughness: 0.5 })
          : p.kind === 'finish'
            ? new THREE.MeshStandardMaterial({ color, emissive: new THREE.Color(theme.finish), emissiveIntensity: 0.35, roughness: 0.5, metalness: 0.2 })
            : p.kind === 'checkpoint'
              ? new THREE.MeshStandardMaterial({ color: theme.checkpoint, emissive: new THREE.Color(theme.checkpoint), emissiveIntensity: 0.22, roughness: 0.55 })
              : mat(color);

      const big = p.w * p.h * p.d > 4000;
      const mesh = new THREE.Mesh(big ? new THREE.BoxGeometry(p.w, p.h, p.d) : plateGeometry(p.w, p.h, p.d), material);
      mesh.position.set(p.x, p.y + p.h / 2, p.z);
      // Огромные плиты (трасса, острова) тени не отбрасывают — так сцена заметно легче.
      mesh.castShadow = p.w * p.d < 200;
      mesh.receiveShadow = true;
      this.worldGroup.add(mesh);
      this.solidMeshes.push(mesh);
      if (p.kind === 'hazard') this.hazardMeshes.push(mesh);

      this.boxes.push({ x1: p.x - p.w / 2, x2: p.x + p.w / 2, y1: p.y, y2: p.y + p.h, z1: p.z - p.d / 2, z2: p.z + p.d / 2, kind: p.kind, ci: p.ci, mesh });

      // Шпильки-«студы» сверху, как на классических блоках
      if ((p.kind === 'solid' || p.kind === 'start') && p.w * p.d < 500) {
        const step = p.w * p.d > 120 ? 2.2 : 1.45;
        const nx = Math.floor((p.w - 1) / step);
        const nz = Math.floor((p.d - 1) / step);
        for (let ix = 0; ix < nx; ix++) {
          for (let iz = 0; iz < nz; iz++) {
            studPositions.push({
              x: p.x - p.w / 2 + step * (ix + 0.5) + (p.w - nx * step) / 2,
              y: p.y + p.h + 0.085,
              z: p.z - p.d / 2 + step * (iz + 0.5) + (p.d - nz * step) / 2,
              color
            });
          }
        }
      }

      if (p.kind === 'checkpoint') {
        const beam = new THREE.Mesh(
          new THREE.CylinderGeometry(0.62, 0.62, 5.5, 16, 1, true),
          new THREE.MeshBasicMaterial({ color: theme.checkpoint, transparent: true, opacity: 0.14, side: THREE.DoubleSide, depthWrite: false })
        );
        beam.position.set(p.x, p.y + p.h + 2.75, p.z);
        this.worldGroup.add(beam);
        const ring = new THREE.Mesh(
          new THREE.TorusGeometry(1.1, 0.07, 8, 28),
          new THREE.MeshStandardMaterial({ color: '#ffffff', emissive: new THREE.Color(theme.checkpoint), emissiveIntensity: 0.7, roughness: 0.4 })
        );
        ring.position.set(p.x, p.y + p.h + 1.5, p.z);
        ring.rotation.x = Math.PI / 2;
        this.worldGroup.add(ring);
        this.checkpointVisuals.set(p.ci, { beam, ring, mesh, active: false });
      }
    }

    // Инстансы шпилек
    if (studPositions.length) {
      const geo = new THREE.CylinderGeometry(0.56, 0.6, 0.3, 14);
      const inst = new THREE.InstancedMesh(
        geo,
        new THREE.MeshStandardMaterial({ roughness: 0.78, metalness: 0.02 }),
        studPositions.length
      );
      const m = new THREE.Matrix4();
      const col = new THREE.Color();
      studPositions.forEach((s, i) => {
        m.makeTranslation(s.x, s.y, s.z);
        inst.setMatrixAt(i, m);
        col.set(s.color).lerp(new THREE.Color('#ffffff'), 0.12);
        inst.setColorAt(i, col);
      });
      this.worldGroup.add(inst);
    }

    // Финиш: кольцо и колонна света (в Blox Fruits финиша нет)
    if (this.mode !== 'fruits') this.buildFinish();
    this.buildProps(mat);
  }

  buildFinish() {
    const theme = this.level.theme;
    const f = this.level.finish;
    const finishBeam = new THREE.Mesh(
      new THREE.CylinderGeometry(1.05, 1.05, 9.5, 20, 1, true),
      new THREE.MeshBasicMaterial({ color: theme.finish, transparent: true, opacity: 0.16, side: THREE.DoubleSide, depthWrite: false })
    );
    finishBeam.position.set(f.x, f.y + 4.75, f.z);
    this.worldGroup.add(finishBeam);
    this.finishRing = new THREE.Mesh(
      new THREE.TorusGeometry(1.5, 0.12, 10, 32),
      new THREE.MeshStandardMaterial({ color: '#fff3a8', emissive: new THREE.Color(theme.finish), emissiveIntensity: 0.9, roughness: 0.3 })
    );
    this.finishRing.position.set(f.x, f.y + 1.2, f.z);
    this.finishRing.rotation.x = Math.PI / 2;
    this.worldGroup.add(this.finishRing);

    const label = textSprite('ФИНИШ', '#4a3200', theme.finish);
    label.position.set(f.x, f.y + 4.4, f.z);
    this.worldGroup.add(label);
  }

  buildProps(mat) {
    const theme = this.level.theme;

    // Декор: облака, кубы, колонны, блочные постройки
    for (const pr of this.level.props) {
      if (pr.type === 'cloud') {
        const cloud = makeCloud(pr.s || 3, theme.cloud);
        cloud.position.set(pr.x, pr.y, pr.z);
        this.worldGroup.add(cloud);
      } else if (pr.type === 'cube') {
        const cube = new THREE.Mesh(new THREE.BoxGeometry(pr.s, pr.s, pr.s), mat(theme.palette[pr.x > 0 ? 2 : 4] || '#ffffff'));
        cube.position.set(pr.x, pr.y, pr.z);
        cube.castShadow = true;
        this.worldGroup.add(cube);
        this.spinners.push({ mesh: cube, speed: 0.2 + (pr.x % 5) * 0.05, baseY: pr.y });
      } else if (pr.type === 'pillar') {
        const pillar = new THREE.Mesh(new THREE.BoxGeometry(0.7, pr.h || 4, 0.7), mat(pr.color || '#ffe066', { emissive: new THREE.Color('#ffcc33'), emissiveIntensity: 0.25 }));
        pillar.position.set(pr.x, pr.y + (pr.h || 4) / 2, pr.z);
        pillar.castShadow = true;
        this.worldGroup.add(pillar);
      } else if (pr.type === 'block') {
        const mesh = new THREE.Mesh(new THREE.BoxGeometry(pr.w, pr.h, pr.d), mat(pr.color || '#ffffff'));
        mesh.position.set(pr.x, pr.y + pr.h / 2, pr.z);
        mesh.castShadow = true;
        mesh.receiveShadow = true;
        this.worldGroup.add(mesh);
        this.solidMeshes.push(mesh);
        this.boxes.push({ x1: pr.x - pr.w / 2, x2: pr.x + pr.w / 2, y1: pr.y, y2: pr.y + pr.h, z1: pr.z - pr.d / 2, z2: pr.z + pr.d / 2, kind: 'solid' });
      } else if (pr.type === 'beam' && pr.w) {
        const bar = new THREE.Mesh(
          new THREE.BoxGeometry(pr.w || 12, 0.7, 0.7),
          mat(pr.color || '#ffe066', { emissive: new THREE.Color(pr.color || '#ffe066'), emissiveIntensity: 0.3 })
        );
        bar.position.set(pr.x, pr.y, pr.z);
        bar.castShadow = true;
        this.worldGroup.add(bar);
      } else if (pr.type === 'palm') {
        const palm = new THREE.Group();
        const h = pr.h || 5;
        const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.3, 0.42, h, 8), mat('#8a5a2b'));
        trunk.position.y = h / 2;
        palm.add(trunk);
        for (let k = 0; k < 5; k++) {
          const a = (k / 5) * Math.PI * 2;
          const leaf = new THREE.Mesh(new THREE.BoxGeometry(3.4, 0.22, 0.9), mat('#3fa34d'));
          leaf.position.set(Math.cos(a) * 1.4, h + 0.2, Math.sin(a) * 1.4);
          leaf.rotation.y = -a;
          leaf.rotation.z = -0.22;
          palm.add(leaf);
        }
        palm.position.set(pr.x, pr.y, pr.z);
        palm.traverse((o) => {
          if (o.isMesh) o.castShadow = true;
        });
        this.worldGroup.add(palm);
      } else if (pr.type === 'water') {
        const water = new THREE.Mesh(
          new THREE.PlaneGeometry(1400, 1400),
          new THREE.MeshStandardMaterial({ color: '#2f8fe0', roughness: 0.25, metalness: 0.15, transparent: true, opacity: 0.9 })
        );
        water.rotation.x = -Math.PI / 2;
        water.position.set(0, pr.y ?? -2.4, 0);
        this.worldGroup.add(water);
      } else if (pr.type === 'cloudFloor') {
        const floor = new THREE.Mesh(
          new THREE.PlaneGeometry(1600, 1600),
          new THREE.MeshStandardMaterial({ color: theme.cloud, roughness: 1, transparent: true, opacity: 0.92 })
        );
        floor.rotation.x = -Math.PI / 2;
        floor.position.set(0, pr.y, 0);
        floor.receiveShadow = false;
        this.worldGroup.add(floor);
      }
    }

    // Монеты
    this.coinGeo = new THREE.CylinderGeometry(0.44, 0.44, 0.12, 20);
    this.coinMat = new THREE.MeshStandardMaterial({ color: theme.coin, emissive: new THREE.Color(theme.coin), emissiveIntensity: 0.45, metalness: 0.5, roughness: 0.3 });
    this.coinGroup = new THREE.Group();
    this.scene.add(this.coinGroup);
    for (const c of this.level.coins) {
      const g = new THREE.Group();
      const mesh = new THREE.Mesh(this.coinGeo, this.coinMat);
      mesh.rotation.x = Math.PI / 2;
      mesh.castShadow = true;
      g.add(mesh);
      g.position.set(c.x, c.y, c.z);
      g.userData.baseY = c.y;
      g.userData.phase = (c.x * 0.7 + c.z * 0.3) % (Math.PI * 2);
      g.visible = false;
      this.coinGroup.add(g);
      this.coinMeshes.set(c.id, g);
    }
  }

  buildPlayer() {
    this.player = createAvatar(this.avatar, { showName: false });
    this.player.traverse((o) => {
      if (o.isMesh) {
        o.castShadow = true;
        o.receiveShadow = true;
      }
    });
    this.scene.add(this.player);
    this.player.position.copy(this.pos);
    this.shadowBlob = new THREE.Mesh(
      new THREE.CircleGeometry(0.55, 20),
      new THREE.MeshBasicMaterial({ color: '#000000', transparent: true, opacity: 0.16, depthWrite: false })
    );
    this.shadowBlob.rotation.x = -Math.PI / 2;
    this.scene.add(this.shadowBlob);

    // Точка появления на карте
    const marker = new THREE.Mesh(
      new THREE.RingGeometry(0.9, 1.15, 28),
      new THREE.MeshBasicMaterial({ color: '#ffffff', transparent: true, opacity: 0.32, side: THREE.DoubleSide })
    );
    marker.rotation.x = -Math.PI / 2;
    marker.position.set(this.level.spawn.x, this.level.spawn.y + 0.02, this.level.spawn.z);
    this.scene.add(marker);
  }

  // ---------- Управление ----------
  bindInput() {
    this.onKeyDown = (e) => {
      if (e.target && /INPUT|TEXTAREA|SELECT/.test(e.target.tagName)) return;
      if (!this.inputEnabled) return;
      const code = e.code;
      if (['KeyW', 'KeyA', 'KeyS', 'KeyD', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Space', 'ShiftLeft'].includes(code)) e.preventDefault();
      this.keys.add(code);
      if (code === 'Space') {
        this.jumpQueued = true;
      }
      if (code === 'KeyF' || code === 'KeyJ') this.attack();
    };
    this.onKeyUp = (e) => this.keys.delete(e.code);
    window.addEventListener('keydown', this.onKeyDown);
    window.addEventListener('keyup', this.onKeyUp);

    this.onPointerDown = (e) => {
      if (!this.inputEnabled) return;
      if (e.target !== this.canvas) return;
      this.dragging = true;
      this.lastPointer = { x: e.clientX, y: e.clientY };
      // В Blox Fruits клик по миру — это удар клинком.
      if (this.mode === 'fruits' && e.button === 0) this.attack();
      if (!this.pointerLocked && e.pointerType === 'mouse') {
        this.canvas.requestPointerLock?.();
      }
    };
    this.onPointerUp = () => {
      this.dragging = false;
      this.lastPointer = null;
    };
    this.onPointerMove = (e) => {
      if (!this.inputEnabled) return;
      if (this.pointerLocked) {
        this.camYaw -= e.movementX * 0.0026;
        this.camPitch = clamp(this.camPitch + e.movementY * 0.0022, -0.55, 1.15);
      } else if (this.dragging && this.lastPointer) {
        this.camYaw -= (e.clientX - this.lastPointer.x) * 0.006;
        this.camPitch = clamp(this.camPitch + (e.clientY - this.lastPointer.y) * 0.004, -0.55, 1.15);
        this.lastPointer = { x: e.clientX, y: e.clientY };
      }
    };
    this.onWheel = (e) => {
      if (!this.inputEnabled) return;
      if (e.target !== this.canvas) return;
      this.camDist = clamp(this.camDist + Math.sign(e.deltaY) * 0.8, 4.5, 16);
      e.preventDefault();
    };
    this.onLockChange = () => {
      this.pointerLocked = document.pointerLockElement === this.canvas;
      this.onEvent('pointerlock', this.pointerLocked);
    };
    this.onContext = (e) => e.preventDefault();

    this.canvas.addEventListener('pointerdown', this.onPointerDown);
    window.addEventListener('pointerup', this.onPointerUp);
    window.addEventListener('pointermove', this.onPointerMove);
    this.canvas.addEventListener('wheel', this.onWheel, { passive: false });
    this.canvas.addEventListener('contextmenu', this.onContext);
    document.addEventListener('pointerlockchange', this.onLockChange);

    this.onResize = () => this.resize();
    window.addEventListener('resize', this.onResize);
    if (window.ResizeObserver) {
      this.resizeObserver = new ResizeObserver(this.onResize);
      this.resizeObserver.observe(this.canvas);
    }
    this.resize();
  }

  resize() {
    const w = this.canvas.clientWidth || window.innerWidth;
    const h = this.canvas.clientHeight || window.innerHeight;
    if (!w || !h) return;
    this.renderer.setSize(w, h, false);
    this.camera.aspect = w / h;
    this.camera.updateProjectionMatrix();
    this.mobileFactor = this.camera.aspect < 0.85 ? 1.28 : 1;
    if (this.camera.aspect < 0.85) this.camPitch = Math.min(this.camPitch, 0.24);
  }

  setInputEnabled(on) {
    this.inputEnabled = on;
    if (!on) {
      this.keys.clear();
      this.joystick = { x: 0, y: 0 };
      if (this.pointerLocked) document.exitPointerLock?.();
    }
  }

  setJoystick(x, y) {
    this.joystick.x = clamp(x, -1, 1);
    this.joystick.y = clamp(y, -1, 1);
  }

  doJump() {
    this.jumpQueued = true;
  }

  onAttackButton() {
    this.attack();
  }

  rotateCamera(dx, dy) {
    this.camYaw -= dx * 0.006;
    this.camPitch = clamp(this.camPitch + dy * 0.004, -0.55, 1.15);
  }

  // ---------- Сеть ----------
  addRemote(player) {
    if (!player || this.remotes.has(player.id)) return;
    const model = createAvatar(player.avatar, { name: player.name, showName: true });
    model.position.set(player.x ?? this.level.spawn.x, player.y ?? this.level.spawn.y, player.z ?? this.level.spawn.z);
    model.traverse((o) => {
      if (o.isMesh) {
        o.castShadow = true;
        o.receiveShadow = true;
      }
    });
    this.scene.add(model);
    this.remotes.set(player.id, {
      id: player.id,
      name: player.name,
      model,
      target: new THREE.Vector3(player.x ?? 0, player.y ?? 0, player.z ?? 0),
      yaw: player.yaw || 0,
      yawTarget: player.yaw || 0,
      anim: player.anim || 'idle',
      stage: player.stage || 0,
      coins: player.coins || 0,
      speed: 0
    });
  }

  removeRemote(id) {
    const r = this.remotes.get(id);
    if (!r) return;
    this.scene.remove(r.model);
    disposeTree(r.model);
    this.remotes.delete(id);
  }

  applySnapshot(players) {
    if (!Array.isArray(players)) return;
    const seen = new Set();
    for (const p of players) {
      if (!Array.isArray(p) || p.length < 6) continue;
      const [id, x, y, z, yaw, anim] = p;
      seen.add(id);
      let r = this.remotes.get(id);
      if (!r) continue;
      const prev = r.target.clone();
      r.target.set(x, y, z);
      r.speed = Math.min(1, prev.distanceTo(r.target) * 6);
      r.yawTarget = yaw;
      r.anim = anim;
    }
    for (const id of this.remotes.keys()) if (!seen.has(id)) this.removeRemote(id);
  }

  setCoinsActive(ids) {
    const set = new Set(ids || []);
    for (const [id, mesh] of this.coinMeshes) mesh.visible = set.has(id);
  }

  spawnCoin(id) {
    const mesh = this.coinMeshes.get(id);
    if (mesh) {
      mesh.visible = true;
      mesh.scale.setScalar(0.01);
      mesh.userData.pop = 0;
    }
  }

  collectCoin(id, mine = true) {
    const mesh = this.coinMeshes.get(id);
    if (!mesh || !mesh.visible) return;
    mesh.visible = false;
    if (mine) {
      this.coins++;
      this.onEvent('coin', this.coins);
    }
    // вспышка
    const flash = new THREE.Mesh(new THREE.SphereGeometry(0.7, 12, 10), new THREE.MeshBasicMaterial({ color: '#ffe066', transparent: true, opacity: 0.6 }));
    flash.position.copy(mesh.position);
    this.scene.add(flash);
    let life = 0;
    const anim = () => {
      life += 0.05;
      flash.scale.setScalar(1 + life * 3);
      flash.material.opacity = Math.max(0, 0.6 - life * 2);
      if (life < 0.35 && !this.disposed) requestAnimationFrame(anim);
      else {
        this.scene.remove(flash);
        flash.geometry.dispose();
        flash.material.dispose();
      }
    };
    anim();
  }

  setServerCoins(n) {
    this.coins = n;
    this.onEvent('coin', n);
  }

  setServerStage(stage) {
    if (stage <= this.stage) return;
    this.stage = stage;
    const cp = this.level.checkpoints.find((c) => c.i === stage);
    if (cp) {
      this.respawnTo.set(cp.x, cp.y + 0.15, cp.z);
      this.activateCheckpointVisual(stage);
      this.onEvent('checkpoint', stage);
    }
  }

  activateCheckpointVisual(stage) {
    const v = this.checkpointVisuals.get(stage);
    if (!v || v.active) return;
    v.active = true;
    v.ring.material.color.set('#7dffc0');
    v.ring.material.emissiveIntensity = 1.4;
    v.beam.material.opacity = 0.3;
    if (v.mesh) v.mesh.material.emissiveIntensity = 0.5;
  }

  // ---------- Физика ----------
  stepPhysics(dt) {
    if (this.dead) return;
    const keys = this.keys;
    const forward = new THREE.Vector3(-Math.sin(this.camYaw), 0, -Math.cos(this.camYaw));
    const right = new THREE.Vector3(-forward.z, 0, forward.x);

    let mx = 0;
    let mz = 0;
    if (this.inputEnabled) {
      if (keys.has('KeyW') || keys.has('ArrowUp')) mz += 1;
      if (keys.has('KeyS') || keys.has('ArrowDown')) mz -= 1;
      if (keys.has('KeyD') || keys.has('ArrowRight')) mx += 1;
      if (keys.has('KeyA') || keys.has('ArrowLeft')) mx -= 1;
      mx += this.joystick.x;
      mz += this.joystick.y;
    }

    const dir = new THREE.Vector3().addScaledVector(forward, mz).addScaledVector(right, mx);
    if (dir.lengthSq() > 1) dir.normalize();
    const running = keys.has('ShiftLeft') || keys.has('ShiftRight') || Math.hypot(this.joystick.x, this.joystick.y) > 0.92;
    const speed = running ? RUN_SPEED : SPEED;

    const accel = this.onGround ? 18 : 7;
    this.vel.x += (dir.x * speed - this.vel.x) * Math.min(1, accel * dt);
    this.vel.z += (dir.z * speed - this.vel.z) * Math.min(1, accel * dt);

    if (dir.lengthSq() > 0.001) this.yawTarget = Math.atan2(dir.x, dir.z);

    if (this.jumpQueued) {
      this.jumpQueued = false;
      if (this.onGround || this.coyote > 0) {
        this.vel.y = JUMP;
        this.onGround = false;
        this.coyote = 0;
      }
    }

    this.vel.y = Math.max(-70, this.vel.y - GRAVITY * dt);

    this.onGround = false;
    this.groundBox = null;
    this.moveAxis('y', this.vel.y * dt);
    this.moveAxis('x', this.vel.x * dt);
    this.moveAxis('z', this.vel.z * dt);

    // Стоим на блоке?
    for (const b of this.boxes) {
      if (this.pos.x + HALF <= b.x1 || this.pos.x - HALF >= b.x2) continue;
      if (this.pos.z + HALF <= b.z1 || this.pos.z - HALF >= b.z2) continue;
      if (this.pos.y - b.y2 <= 0.06 && this.pos.y - b.y2 >= -0.09) {
        this.onGround = true;
        this.groundBox = b;
        if (this.vel.y < 0) this.vel.y = 0;
        break;
      }
    }

    if (this.onGround) {
      this.coyote = 0.12;
      if (this.groundBox?.kind === 'bounce' && this.vel.y <= 0) {
        this.vel.y = 26;
        this.onGround = false;
        this.onEvent('bounce');
      }
    } else {
      this.coyote = Math.max(0, this.coyote - dt);
    }

    // Ловушки
    for (const b of this.boxes) {
      if (b.kind !== 'hazard') continue;
      if (this.pos.x + HALF <= b.x1 || this.pos.x - HALF >= b.x2) continue;
      if (this.pos.z + HALF <= b.z1 || this.pos.z - HALF >= b.z2) continue;
      if (this.pos.y + PLAYER_H <= b.y1 || this.pos.y > b.y2 + 0.35) continue;
      this.die('hazard');
      return;
    }

    // Чекпоинты (в гонке и Blox Fruits их считает только сервер)
    if (this.mode === 'obby') for (const cp of this.level.checkpoints) {
      if (cp.i <= this.stage) continue;
      const dx = this.pos.x - cp.x;
      const dz = this.pos.z - cp.z;
      if (dx * dx + dz * dz < 2.6 * 2.6 && this.pos.y > cp.y - 1.5 && this.pos.y < cp.y + 3) {
        this.setServerStage(cp.i);
      }
    }

    // Финиш
    if (this.mode === 'obby' && !this.finished) {
      const f = this.level.finish;
      const dx = this.pos.x - f.x;
      const dz = this.pos.z - f.z;
      if (dx * dx + dz * dz < 3.0 * 3.0 && this.pos.y > f.y - 2 && this.pos.y < f.y + 3.5) {
        this.finished = true;
        this.onEvent('finishLocal');
      }
    }

    if (this.pos.y < this.killY) this.die('fall');
  }

  overlaps(b) {
    return (
      this.pos.x + HALF > b.x1 &&
      this.pos.x - HALF < b.x2 &&
      this.pos.z + HALF > b.z1 &&
      this.pos.z - HALF < b.z2 &&
      this.pos.y + PLAYER_H > b.y1 &&
      this.pos.y < b.y2
    );
  }

  moveAxis(axis, amount) {
    if (!amount) return;
    this.pos[axis] += amount;
    for (const b of this.boxes) {
      if (!this.overlaps(b)) continue;
      if (axis === 'y') {
        if (amount > 0) {
          this.pos.y = b.y1 - PLAYER_H - 0.001;
          if (this.vel.y > 0) this.vel.y = 0;
        } else {
          this.pos.y = b.y2 + 0.001;
          if (this.vel.y < 0) this.vel.y = 0;
          this.onGround = true;
          this.groundBox = b;
        }
      } else if (axis === 'x') {
        this.pos.x = amount > 0 ? b.x1 - HALF - 0.001 : b.x2 + HALF + 0.001;
        this.vel.x = 0;
      } else {
        this.pos.z = amount > 0 ? b.z1 - HALF - 0.001 : b.z2 + HALF + 0.001;
        this.vel.z = 0;
      }
    }
  }

  restart() {
    this.pos.set(this.spawn.x, this.spawn.y + 0.05, this.spawn.z);
    this.vel.set(0, 0, 0);
    this.respawnTo.set(this.spawn.x, this.spawn.y + 0.05, this.spawn.z);
    this.finished = false;
    this.dead = false;
    this.stage = 0;
    this.teleportFlag = true;
    this.onEvent('restart');
  }

  die(reason) {
    if (this.dead) return;
    this.dead = true;
    this.vel.set(0, 0, 0);
    this.onEvent('die', reason);
    const at = this.respawnTo.clone();
    setTimeout(() => {
      if (this.disposed) return;
      this.pos.copy(at);
      this.vel.set(0, 0, 0);
      this.dead = false;
      this.finished = false;
      this.teleportFlag = true;
      this.onEvent('respawn');
    }, 850);
  }


  // ---------- Гонки: карт ----------
  buildKart() {
    const g = new THREE.Group();
    const shirt = this.avatar?.shirt || '#e2231a';
    const bodyMat = new THREE.MeshStandardMaterial({ color: shirt, roughness: 0.42, metalness: 0.25 });
    const darkMat = new THREE.MeshStandardMaterial({ color: '#22262e', roughness: 0.75, metalness: 0.15 });
    const tyreMat = new THREE.MeshStandardMaterial({ color: '#14161b', roughness: 0.92 });

    const chassis = new THREE.Mesh(plateGeometry(3.1, 0.55, 4.3), bodyMat);
    chassis.position.y = 0.62;
    g.add(chassis);

    const nose = new THREE.Mesh(plateGeometry(2.5, 0.3, 1.5), bodyMat);
    nose.position.set(0, 0.42, 2.0);
    g.add(nose);

    const seat = new THREE.Mesh(plateGeometry(1.5, 0.75, 0.35), darkMat);
    seat.position.set(0, 1.12, -0.55);
    g.add(seat);

    const wing = new THREE.Mesh(plateGeometry(3.3, 0.16, 0.7), bodyMat);
    wing.position.set(0, 1.7, -2.05);
    g.add(wing);
    for (const sx of [-1.2, 1.2]) {
      const post = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.75, 0.18), darkMat);
      post.position.set(sx, 1.3, -2.05);
      g.add(post);
    }

    const wheelGeo = new THREE.CylinderGeometry(0.58, 0.58, 0.42, 16);
    const rimGeo = new THREE.CylinderGeometry(0.26, 0.26, 0.44, 12);
    const rimMat = new THREE.MeshStandardMaterial({ color: '#dfe6f2', roughness: 0.35, metalness: 0.6 });
    this.kartWheels = [];
    for (const [wx, wz] of [[-1.55, 1.35], [1.55, 1.35], [-1.55, -1.4], [1.55, -1.4]]) {
      const wheel = new THREE.Group();
      const tyre = new THREE.Mesh(wheelGeo, tyreMat);
      tyre.rotation.z = Math.PI / 2;
      const rim = new THREE.Mesh(rimGeo, rimMat);
      rim.rotation.z = Math.PI / 2;
      wheel.add(tyre, rim);
      wheel.position.set(wx, 0.58, wz);
      wheel.castShadow = true;
      g.add(wheel);
      this.kartWheels.push(wheel);
    }

    g.traverse((o) => {
      if (o.isMesh) {
        o.castShadow = true;
        o.receiveShadow = true;
      }
    });
    this.kart = g;
    this.scene.add(g);

    // Водитель сидит: подгибаем ноги и опускаем аватар в кокпит.
    const parts = this.player.userData?.parts;
    if (parts) {
      parts.legL.rotation.x = -1.15;
      parts.legR.rotation.x = -1.15;
      parts.armL.rotation.x = -1.05;
      parts.armR.rotation.x = -1.05;
    }
    this.driverOffset = 0.95;
    this.kartSpeed = 0;
  }

  stepKart(dt) {
    if (this.dead) return;
    const keys = this.keys;
    let throttle = 0;
    let steer = 0;
    if (this.inputEnabled) {
      if (keys.has('KeyW') || keys.has('ArrowUp')) throttle += 1;
      if (keys.has('KeyS') || keys.has('ArrowDown')) throttle -= 1;
      if (keys.has('KeyD') || keys.has('ArrowRight')) steer += 1;
      if (keys.has('KeyA') || keys.has('ArrowLeft')) steer -= 1;
      // На телефоне: джойстик вверх — газ, вниз — тормоз, влево/вправо — руль.
      throttle += -this.joystick.y;
      steer += this.joystick.x;
      throttle = clamp(throttle, -1, 1);
      steer = clamp(steer, -1, 1);
    }

    const maxFwd = 31;
    const maxRev = 9;
    if (throttle > 0) this.kartSpeed += 24 * dt;
    else if (throttle < 0) this.kartSpeed -= 30 * dt;
    else this.kartSpeed -= this.kartSpeed * 1.35 * dt;
    this.kartSpeed = clamp(this.kartSpeed, -maxRev, maxFwd);

    const steerRate = 1.75 * Math.min(1, Math.abs(this.kartSpeed) / 9);
    this.yaw += steer * steerRate * dt * (this.kartSpeed < -0.2 ? -1 : 1);
    this.yawTarget = this.yaw;

    this.vel.x = Math.sin(this.yaw) * this.kartSpeed;
    this.vel.z = Math.cos(this.yaw) * this.kartSpeed;
    this.vel.y = Math.max(-70, this.vel.y - GRAVITY * dt);

    this.onGround = false;
    this.groundBox = null;
    this.moveAxis('y', this.vel.y * dt);
    this.moveAxis('x', this.vel.x * dt);
    this.moveAxis('z', this.vel.z * dt);

    for (const b of this.boxes) {
      if (this.pos.x + HALF <= b.x1 || this.pos.x - HALF >= b.x2) continue;
      if (this.pos.z + HALF <= b.z1 || this.pos.z - HALF >= b.z2) continue;
      if (this.pos.y - b.y2 <= 0.08 && this.pos.y - b.y2 >= -0.12) {
        this.onGround = true;
        this.groundBox = b;
        if (this.vel.y < 0) this.vel.y = 0;
        break;
      }
    }
    if (this.onGround) this.kartSpeed *= 0.995;

    // Камера едет за картом
    this.camYaw = lerpAngle(this.camYaw, this.yaw + Math.PI, Math.min(1, dt * 5));

    if (this.pos.y < this.killY) this.die('fall');
  }

  // ---------- Blox Fruits: фрукты, враги и удары ----------
  buildFruits() {
    this.fruitMeshes = new Map();
    this.enemyMeshes = new Map();
    this.attackCooldown = 0;

    const fruitGeo = new THREE.SphereGeometry(0.62, 18, 14);
    for (const f of this.level.fruits || []) {
      const group = new THREE.Group();
      const mat = new THREE.MeshStandardMaterial({
        color: f.color || '#ff4d6d',
        emissive: new THREE.Color(f.color || '#ff4d6d'),
        emissiveIntensity: 0.5,
        roughness: 0.35,
        metalness: 0.15
      });
      const ball = new THREE.Mesh(fruitGeo, mat);
      ball.castShadow = true;
      group.add(ball);
      const stem = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.06, 0.35, 6), new THREE.MeshStandardMaterial({ color: '#4b7a3a' }));
      stem.position.y = 0.72;
      group.add(stem);
      group.position.set(f.x, f.y, f.z);
      group.userData = { baseY: f.y, phase: Math.random() * 6.28, id: f.id };
      this.scene.add(group);
      this.fruitMeshes.set(f.id, group);
    }

    for (const e of this.level.enemies || []) {
      this.addEnemyModel(e);
    }

    // Эффект удара: кольцо перед игроком
    const slash = new THREE.Mesh(
      new THREE.RingGeometry(1.1, 2.4, 24, 1, 0, Math.PI * 0.9),
      new THREE.MeshBasicMaterial({ color: '#fff2a8', transparent: true, opacity: 0, side: THREE.DoubleSide })
    );
    slash.rotation.x = -Math.PI / 2;
    this.slash = slash;
    this.scene.add(slash);
  }

  addEnemyModel(e) {
    const bodyColor = e.boss ? '#8a1b2f' : e.kind === 'brute' ? '#6b3fa0' : '#3a4256';
    const skinColor = e.boss ? '#e86a86' : '#c98b57';
    const scale = e.boss ? 1.8 : e.kind === 'brute' ? 1.25 : 1;
    const group = new THREE.Group();

    const torso = new THREE.Mesh(plateGeometry(1.5 * scale, 1.9 * scale, 0.9 * scale), new THREE.MeshStandardMaterial({ color: bodyColor, roughness: 0.7 }));
    torso.position.y = 1.9 * scale;
    group.add(torso);
    const head = new THREE.Mesh(plateGeometry(1.25 * scale, 1.15 * scale, 1.15 * scale), new THREE.MeshStandardMaterial({ color: skinColor, roughness: 0.75 }));
    head.position.y = 3.1 * scale;
    group.add(head);
    for (const sx of [-0.9, 0.9]) {
      const arm = new THREE.Mesh(plateGeometry(0.42 * scale, 1.6 * scale, 0.42 * scale), new THREE.MeshStandardMaterial({ color: skinColor, roughness: 0.75 }));
      arm.position.set(sx * scale, 2.0 * scale, 0);
      group.add(arm);
    }
    const hpBg = new THREE.Mesh(new THREE.PlaneGeometry(2.4 * scale, 0.26), new THREE.MeshBasicMaterial({ color: '#11151d', transparent: true, opacity: 0.75 }));
    hpBg.position.y = 4.2 * scale;
    const hpBar = new THREE.Mesh(new THREE.PlaneGeometry(2.3 * scale, 0.18), new THREE.MeshBasicMaterial({ color: e.boss ? '#ff3366' : '#ff5b3d' }));
    hpBar.position.y = 4.2 * scale;
    hpBar.position.z = 0.01;
    group.add(hpBg, hpBar);

    group.position.set(e.x, e.y, e.z);
    group.traverse((o) => {
      if (o.isMesh) o.castShadow = true;
    });
    this.scene.add(group);
    this.enemyMeshes.set(e.id, { group, hpBar, bg: hpBg, maxHp: e.maxHp || e.hp, scale, target: new THREE.Vector3(e.x, e.y, e.z) });
  }

  attack() {
    if (this.mode !== 'fruits' || !this.inputEnabled || this.dead) return;
    if (this.time < this.attackCooldown) return;
    this.attackCooldown = this.time + 0.42;
    this.onEvent('attack');
    if (this.slash) {
      const fx = Math.sin(this.yaw);
      const fz = Math.cos(this.yaw);
      this.slash.position.set(this.pos.x + fx * 1.5, this.pos.y + 1.6, this.pos.z + fz * 1.5);
      this.slash.rotation.z = -this.yaw;
      this.slash.userData.life = 0.24;
      this.slash.material.opacity = 0.85;
    }
  }

  applyEnemies(list) {
    if (!Array.isArray(list)) return;
    for (const info of list) {
      if (!Array.isArray(info)) continue;
      const [id, x, z, hp, maxHp, level, kind, alive] = info;
      let e = this.enemyMeshes.get(id);
      if (!e) {
        this.addEnemyModel({ id, x, z, y: 1, hp, maxHp, level, kind, boss: kind === 'boss' });
        e = this.enemyMeshes.get(id);
        if (!e) continue;
      }
      e.target.set(x, 1, z);
      e.hp = hp;
      e.maxHp = maxHp || e.maxHp;
      e.alive = !!alive;
      e.group.visible = !!alive;
      const ratio = Math.max(0, Math.min(1, hp / (e.maxHp || 1)));
      e.hpBar.scale.x = Math.max(0.001, ratio);
      e.hpBar.position.x = -((1 - ratio) * 1.15) * e.scale;
    }
  }

  updateEnemies(dt) {
    for (const e of this.enemyMeshes.values()) {
      if (!e.group.visible) continue;
      e.group.position.lerp(e.target, 1 - Math.exp(-8 * dt));
      e.group.rotation.y = Math.atan2(this.pos.x - e.group.position.x, this.pos.z - e.group.position.z);
      e.hpBar.quaternion.copy(this.camera.quaternion);
      e.bg.quaternion.copy(this.camera.quaternion);
      e.hpBar.rotation.z = 0;
    }
  }

  updateFruits(dt) {
    for (const f of this.fruitMeshes.values()) {
      if (!f.visible) continue;
      f.rotation.y += dt * 1.6;
      f.position.y = f.userData.baseY + Math.sin(this.time * 2 + f.userData.phase) * 0.2;
    }
    if (this.slash && this.slash.userData.life > 0) {
      this.slash.userData.life -= dt;
      this.slash.material.opacity = Math.max(0, this.slash.userData.life * 3.4);
    }
  }

  setFruitsActive(ids) {
    const set = new Set(ids || []);
    for (const [id, mesh] of this.fruitMeshes) mesh.visible = set.has(id);
  }

  takeFruit(id) {
    const mesh = this.fruitMeshes.get(id);
    if (mesh) mesh.visible = false;
  }

  showFruit(id) {
    const mesh = this.fruitMeshes.get(id);
    if (mesh) mesh.visible = true;
  }

  // ---------- Кадр ----------
  loop(now) {
    if (this.disposed) return;
    this.raf = requestAnimationFrame(this.loop);
    const raw = (now - this.lastTime) / 1000;
    this.lastTime = now;
    const dt = Math.min(0.05, Math.max(0.0001, raw));
    this.time += dt;

    // Физика подшагами
    let remaining = dt;
    let guard = 0;
    while (remaining > 0 && guard++ < 6) {
      const step = Math.min(remaining, 1 / 90);
      if (this.mode === 'race') this.stepKart(step);
      else this.stepPhysics(step);
      remaining -= step;
    }

    this.yaw = this.mode === 'race' ? this.yaw : lerpAngle(this.yaw, this.yawTarget, Math.min(1, dt * 14));
    if (this.mode === 'race') {
      this.player.position.set(this.pos.x, this.pos.y + (this.driverOffset || 0.95), this.pos.z);
      this.player.rotation.y = this.yaw;
      this.player.visible = !this.dead;
      if (this.kart) {
        this.kart.position.copy(this.pos);
        this.kart.rotation.y = this.yaw;
        this.kart.visible = !this.dead;
      }
      for (const w of this.kartWheels || []) w.rotation.x += this.kartSpeed * dt * 0.7;
      this.shadowBlob.position.set(this.pos.x, this.pos.y + 0.03, this.pos.z);
      this.shadowBlob.material.opacity = 0.2;
      this.shadowBlob.scale.setScalar(1.9);
      this.onEvent('speed', Math.abs(Math.round(this.kartSpeed * 3.6)));
      this.anim = 'idle';
    } else {
      this.player.position.copy(this.pos);
      this.player.rotation.y = this.yaw;
      const horizSpeed = Math.hypot(this.vel.x, this.vel.z) / SPEED;
      const anim = this.dead ? 'idle' : !this.onGround ? 'jump' : horizSpeed > 0.12 ? 'run' : 'idle';
      this.anim = anim;
      poseAvatar(this.player, { anim, t: this.time, speed: horizSpeed });
      this.player.visible = !this.dead;
      this.shadowBlob.position.set(this.pos.x, this.pos.y + 0.03, this.pos.z);
      this.shadowBlob.visible = !this.dead;
      this.shadowBlob.material.opacity = this.onGround ? 0.18 : 0.08;
    }
    const horizSpeed = Math.hypot(this.vel.x, this.vel.z) / SPEED;

    this.shadowBlob.visible = !this.dead;

    this.updateRemotes(dt);
    this.updateCoins();
    if (this.mode === 'fruits') {
      this.updateFruits(dt);
      this.updateEnemies(dt);
    }
    this.updateCamera(dt);
    this.updateSun();
    if (this.dust) {
      this.dust.rotation.y += dt * 0.012;
      this.dust.material.opacity = 0.2 + Math.sin(this.time * 0.6) * 0.06;
    }

    // Отправка состояния
    this.netAcc += dt;
    if (this.netAcc > 1 / NET_HZ) {
      this.netAcc = 0;
      const flag = this.teleportFlag;
      this.teleportFlag = false;
      this.onEvent('net', { p: [this.pos.x, this.pos.y, this.pos.z], y: this.yaw, a: this.anim || 'idle', r: flag ? 1 : 0 });
    }

    this.renderer.render(this.scene, this.camera);
  }

  updateRemotes(dt) {
    for (const r of this.remotes.values()) {
      const k = 1 - Math.exp(-13 * dt);
      const before = r.model.position.clone();
      r.model.position.lerp(r.target, k);
      r.yaw = lerpAngle(r.yaw, r.yawTarget, Math.min(1, dt * 12));
      r.model.rotation.y = r.yaw;
      const speed = Math.min(1, r.model.position.distanceTo(before) / (dt * SPEED + 0.0001));
      poseAvatar(r.model, { anim: r.anim, t: this.time + r.name.length, speed });
    }
  }

  updateCoins() {
    for (const [, mesh] of this.coinMeshes) {
      if (!mesh.visible) continue;
      mesh.rotation.y = this.time * 2.2 + mesh.userData.phase;
      mesh.position.y = mesh.userData.baseY + Math.sin(this.time * 2 + mesh.userData.phase) * 0.16;
      if (mesh.userData.pop !== undefined && mesh.userData.pop < 1) {
        mesh.userData.pop = Math.min(1, mesh.userData.pop + 0.06);
        mesh.scale.setScalar(mesh.userData.pop);
      }
    }
    if (this.finishRing) {
      this.finishRing.rotation.z = this.time * 0.6;
      this.finishRing.position.y = this.level.finish.y + 1.2 + Math.sin(this.time * 1.4) * 0.15;
    }
    for (const [ci, v] of this.checkpointVisuals) {
      v.ring.rotation.z = this.time * 0.8;
      v.ring.position.y += Math.sin(this.time * 1.8 + ci) * 0.001;
    }
    for (const s of this.spinners) {
      s.mesh.rotation.y += s.speed * 0.01;
      s.mesh.position.y = s.baseY + Math.sin(this.time * 0.6 + s.baseY) * 0.4;
    }
  }

  updateCamera(dt) {
    const target = new THREE.Vector3(this.pos.x, this.pos.y + 1.85, this.pos.z);
    const cosP = Math.cos(this.camPitch);
    const dist = this.camDist * (this.mobileFactor || 1);
    const offset = new THREE.Vector3(Math.sin(this.camYaw) * cosP, Math.sin(this.camPitch), Math.cos(this.camYaw) * cosP).multiplyScalar(dist);
    let desired = target.clone().add(offset);

    // Коллизия камеры с блоками
    const dir = desired.clone().sub(target);
    const maxDist = dir.length();
    dir.normalize();
    this.cameraRay = this.cameraRay || new THREE.Raycaster();
    this.cameraRay.set(target, dir);
    this.cameraRay.far = maxDist;
    const hits = this.cameraRay.intersectObjects(this.solidMeshes, false);
    if (hits.length) desired = target.clone().addScaledVector(dir, Math.max(0.8, hits[0].distance - 0.35));

    if (!this.cameraInit) {
      this.camera.position.copy(desired);
      this.cameraInit = true;
    } else {
      this.camera.position.lerp(desired, 1 - Math.exp(-16 * dt));
    }
    this.camera.lookAt(target);
  }

  updateSun() {
    this.sun.position.set(this.pos.x + 32, this.pos.y + 52, this.pos.z + 26);
    this.sun.target.position.set(this.pos.x, this.pos.y, this.pos.z);
    this.sun.target.updateMatrixWorld();
  }

  dispose() {
    this.disposed = true;
    cancelAnimationFrame(this.raf);
    window.removeEventListener('keydown', this.onKeyDown);
    window.removeEventListener('keyup', this.onKeyUp);
    window.removeEventListener('pointerup', this.onPointerUp);
    window.removeEventListener('pointermove', this.onPointerMove);
    window.removeEventListener('resize', this.onResize);
    this.canvas.removeEventListener('pointerdown', this.onPointerDown);
    this.canvas.removeEventListener('wheel', this.onWheel);
    this.canvas.removeEventListener('contextmenu', this.onContext);
    document.removeEventListener('pointerlockchange', this.onLockChange);
    this.resizeObserver?.disconnect();
    if (this.pointerLocked) document.exitPointerLock?.();
    for (const r of this.remotes.values()) disposeTree(r.model);
    disposeTree(this.scene);
    this.renderer.dispose();
  }
}

// ---------- Вспомогательные ----------
function makeCloud(size, color) {
  const g = new THREE.Group();
  const mat = new THREE.MeshStandardMaterial({
    color,
    roughness: 1,
    transparent: true,
    opacity: 0.5,
    fog: true,
    emissive: new THREE.Color(color),
    emissiveIntensity: 0.18
  });
  const parts = [
    [0, 0, 0, 1],
    [0.95, -0.08, 0.18, 0.72],
    [-0.9, -0.1, -0.12, 0.62],
    [0.12, 0.34, -0.1, 0.5]
  ];
  for (const [x, y, z, s] of parts) {
    const m = new THREE.Mesh(new THREE.BoxGeometry(size * s, size * s * 0.42, size * s * 0.85), mat);
    m.position.set(x * size, y * size * 0.5, z * size);
    g.add(m);
  }
  return g;
}

function textSprite(text, color, bg) {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 128;
  const ctx = c.getContext('2d');
  ctx.fillStyle = bg;
  roundRect(ctx, 18, 18, 476, 92, 28);
  ctx.fill();
  ctx.fillStyle = color;
  ctx.font = '800 58px "Segoe UI", system-ui, sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(text, 256, 66);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false }));
  sprite.scale.set(2.3, 0.58, 1);
  return sprite;
}

function roundRect(ctx, x, y, w, h, r) {
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}

function glowTexture(color) {
  const c = document.createElement('canvas');
  c.width = 256;
  c.height = 256;
  const ctx = c.getContext('2d');
  const g = ctx.createRadialGradient(128, 128, 0, 128, 128, 128);
  g.addColorStop(0, color);
  g.addColorStop(0.25, color);
  g.addColorStop(0.45, hexA(color, 0.35));
  g.addColorStop(1, hexA(color, 0));
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 256, 256);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function hexA(hex, a) {
  const n = parseInt(hex.slice(1), 16);
  return `rgba(${(n >> 16) & 255},${(n >> 8) & 255},${n & 255},${a})`;
}

function disposeTree(obj) {
  obj.traverse?.((o) => {
    if (o.geometry) o.geometry.dispose();
    if (o.material) {
      const mats = Array.isArray(o.material) ? o.material : [o.material];
      for (const m of mats) {
        if (m.map) m.map.dispose?.();
        m.dispose?.();
      }
    }
  });
}
