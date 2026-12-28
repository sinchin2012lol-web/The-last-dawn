// Блочный аватар в стиле классического Roblox + превью на three.js.
import * as THREE from 'three';

const cache = new Map();

export function drawFace(ctx, face = 'smile', size = 256) {
  ctx.clearRect(0, 0, size, size);
  const s = size / 256;
  ctx.save();
  ctx.scale(s, s);
  ctx.fillStyle = '#101216';
  ctx.strokeStyle = '#101216';
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';

  const eye = (x, y, rx = 21, ry = 26) => {
    ctx.beginPath();
    ctx.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#ffffff';
    ctx.beginPath();
    ctx.ellipse(x - 6, y - 8, 6, 7, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#101216';
  };

  if (face === 'cool') {
    // Солнечные очки
    ctx.fillRect(52, 88, 152, 42);
    ctx.beginPath();
    ctx.roundRect ? ctx.roundRect(52, 88, 152, 42, 10) : ctx.rect(52, 88, 152, 42);
    ctx.fill();
    ctx.fillStyle = 'rgba(255,255,255,0.35)';
    ctx.fillRect(64, 96, 42, 8);
    ctx.fillRect(148, 96, 30, 8);
    ctx.fillStyle = '#101216';
    ctx.strokeStyle = '#101216';
  } else if (face === 'robot') {
    ctx.fillRect(62, 90, 40, 40);
    ctx.fillRect(154, 90, 40, 40);
    ctx.lineWidth = 6;
    ctx.beginPath();
    for (let i = 0; i < 4; i++) {
      ctx.moveTo(88 + i * 22, 176);
      ctx.lineTo(88 + i * 22, 190);
    }
    ctx.stroke();
  } else if (face === 'wink') {
    eye(86, 112, 20, 25);
    ctx.lineWidth = 9;
    ctx.beginPath();
    ctx.moveTo(146, 112);
    ctx.quadraticCurveTo(176, 96, 200, 112);
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(128, 150, 40, 0.15 * Math.PI, 0.85 * Math.PI);
    ctx.stroke();
  } else if (face === 'angry') {
    eye(86, 118, 20, 22);
    eye(178, 118, 20, 22);
    ctx.lineWidth = 9;
    ctx.beginPath();
    ctx.moveTo(58, 76);
    ctx.lineTo(108, 92);
    ctx.moveTo(200, 76);
    ctx.lineTo(150, 92);
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(128, 208, 42, 1.15 * Math.PI, 1.85 * Math.PI);
    ctx.stroke();
  } else if (face === 'grin') {
    eye(86, 108);
    eye(178, 108);
    ctx.beginPath();
    ctx.moveTo(74, 158);
    ctx.quadraticCurveTo(128, 222, 190, 158);
    ctx.closePath();
    ctx.fill();
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(96, 160, 24, 14);
    ctx.fillRect(128, 160, 24, 14);
    ctx.fillStyle = '#101216';
  } else {
    eye(86, 108);
    eye(178, 108);
    ctx.lineWidth = 9;
    ctx.beginPath();
    ctx.arc(128, 148, 40, 0.12 * Math.PI, 0.88 * Math.PI);
    ctx.stroke();
  }
  ctx.restore();
}

export function faceTexture(face) {
  const key = 'face:' + face;
  if (cache.has(key)) return cache.get(key);
  const canvas = document.createElement('canvas');
  canvas.width = 256;
  canvas.height = 256;
  drawFace(canvas.getContext('2d'), face);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 4;
  cache.set(key, tex);
  return tex;
}

function std(color, extra = {}) {
  return new THREE.MeshStandardMaterial({ color, roughness: 0.7, metalness: 0.02, ...extra });
}

function box(w, h, d, mat) {
  const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat);
  m.castShadow = true;
  m.receiveShadow = true;
  return m;
}

function makeHat(kind) {
  const g = new THREE.Group();
  const gold = std('#ffcf3f', { metalness: 0.45, roughness: 0.35 });
  const dark = std('#22262f');
  if (kind === 'cap') {
    const crown = new THREE.Mesh(new THREE.SphereGeometry(0.4, 20, 12, 0, Math.PI * 2, 0, Math.PI / 2), std('#e2231a'));
    crown.position.y = 0.02;
    crown.scale.y = 0.8;
    g.add(crown);
    const brim = box(0.55, 0.07, 0.42, std('#e2231a'));
    brim.position.set(0, 0.03, 0.42);
    g.add(brim);
  } else if (kind === 'tophat') {
    const brim = new THREE.Mesh(new THREE.CylinderGeometry(0.5, 0.5, 0.06, 22), dark);
    brim.position.y = 0.03;
    const crown = new THREE.Mesh(new THREE.CylinderGeometry(0.33, 0.33, 0.62, 22), dark);
    crown.position.y = 0.36;
    const band = new THREE.Mesh(new THREE.CylinderGeometry(0.335, 0.335, 0.12, 22), std('#e2231a'));
    band.position.y = 0.14;
    g.add(brim, crown, band);
  } else if (kind === 'crown') {
    const band = new THREE.Mesh(new THREE.CylinderGeometry(0.35, 0.35, 0.14, 16, 1, true), gold);
    band.position.y = 0.07;
    band.material.side = THREE.DoubleSide;
    g.add(band);
    for (let i = 0; i < 5; i++) {
      const spike = new THREE.Mesh(new THREE.ConeGeometry(0.075, 0.22, 4), gold);
      const a = (i / 5) * Math.PI * 2;
      spike.position.set(Math.cos(a) * 0.28, 0.24, Math.sin(a) * 0.28);
      g.add(spike);
    }
  } else if (kind === 'headphones') {
    const arc = new THREE.Mesh(new THREE.TorusGeometry(0.42, 0.055, 10, 24, Math.PI), dark);
    arc.rotation.z = Math.PI;
    arc.position.y = 0.12;
    g.add(arc);
    for (const x of [-0.43, 0.43]) {
      const cup = new THREE.Mesh(new THREE.CylinderGeometry(0.17, 0.17, 0.14, 18), std('#0f7bd7'));
      cup.rotation.z = Math.PI / 2;
      cup.position.set(x, 0.02, 0);
      g.add(cup);
    }
  } else if (kind === 'horns') {
    for (const x of [-0.22, 0.22]) {
      const horn = new THREE.Mesh(new THREE.ConeGeometry(0.11, 0.42, 10), std('#f2e8d5'));
      horn.position.set(x, 0.2, 0);
      horn.rotation.z = x > 0 ? -0.3 : 0.3;
      g.add(horn);
    }
  } else if (kind === 'halo') {
    const halo = new THREE.Mesh(new THREE.TorusGeometry(0.34, 0.05, 10, 26), std('#ffe066', { emissive: '#ffcc33', emissiveIntensity: 0.8 }));
    halo.rotation.x = Math.PI / 2;
    halo.position.y = 0.5;
    g.add(halo);
  }
  return g;
}

export function createAvatar(avatar, { name = '', showName = false, shadows = true } = {}) {
  const skin = avatar?.skin || '#f5cd30';
  const shirt = avatar?.shirt || '#0f9bd7';
  const pants = avatar?.pants || '#2f3b52';

  const root = new THREE.Group();
  const body = new THREE.Group();
  root.add(body);

  const skinMat = std(skin, { roughness: 0.6 });
  const shirtMat = std(shirt);
  const pantsMat = std(pants);

  const legL = new THREE.Group();
  const legR = new THREE.Group();
  legL.position.set(-0.245, 0.94, 0);
  legR.position.set(0.245, 0.94, 0);
  const legMeshL = box(0.42, 0.94, 0.46, pantsMat);
  const legMeshR = box(0.42, 0.94, 0.46, pantsMat);
  legMeshL.position.y = -0.47;
  legMeshR.position.y = -0.47;
  legL.add(legMeshL);
  legR.add(legMeshR);
  body.add(legL, legR);

  const torso = box(0.98, 0.94, 0.5, shirtMat);
  torso.position.y = 1.42;
  body.add(torso);

  const armL = new THREE.Group();
  const armR = new THREE.Group();
  armL.position.set(-0.66, 1.89, 0);
  armR.position.set(0.66, 1.89, 0);
  const armMeshL = box(0.32, 0.94, 0.44, shirtMat);
  const armMeshR = box(0.32, 0.94, 0.44, shirtMat);
  armMeshL.position.y = -0.46;
  armMeshR.position.y = -0.46;
  const handL = box(0.3, 0.16, 0.42, skinMat);
  const handR = box(0.3, 0.16, 0.42, skinMat);
  handL.position.y = -0.96;
  handR.position.y = -0.96;
  armL.add(armMeshL, handL);
  armR.add(armMeshR, handR);
  body.add(armL, armR);

  const headGroup = new THREE.Group();
  headGroup.position.y = 2.27;
  const head = new THREE.Mesh(new THREE.BoxGeometry(0.76, 0.7, 0.64), skinMat);
  head.castShadow = shadows;
  head.receiveShadow = shadows;
  headGroup.add(head);
  const facePlane = new THREE.Mesh(
    new THREE.PlaneGeometry(0.73, 0.67),
    new THREE.MeshBasicMaterial({ map: faceTexture(avatar?.face || 'smile'), transparent: true, depthWrite: false, toneMapped: false })
  );
  facePlane.position.set(0, 0, 0.325);
  headGroup.add(facePlane);
  body.add(headGroup);

  const hat = makeHat(avatar?.hat || 'none');
  hat.position.y = 2.64;
  body.add(hat);

  let tag = null;
  if (showName && name) {
    tag = nameSprite(name);
    tag.position.y = 3.35;
    root.add(tag);
  }

  root.userData = { body, legs: [legL, legR], arms: [armL, armR], head: headGroup, hat, tag, parts: { legL, legR, armL, armR, head: headGroup, torso }, shadow: shadows };
  return root;
}

export function poseAvatar(root, { anim = 'idle', t = 0, speed = 0 } = {}) {
  const u = root.userData;
  if (!u) return;
  const swing = anim === 'jump' ? 0.9 : Math.min(1, speed) * 0.85;
  const phase = t * 9;
  const target = anim === 'jump' ? { leg: 0.5, arm: -1.1 } : { leg: Math.sin(phase) * swing * 0.7, arm: Math.sin(phase + Math.PI) * swing * 0.75 };
  u.legs[0].rotation.x += (target.leg - u.legs[0].rotation.x) * 0.35;
  u.legs[1].rotation.x += (-target.leg - u.legs[1].rotation.x) * 0.35;
  u.arms[0].rotation.x += (target.arm - u.arms[0].rotation.x) * 0.3;
  u.arms[1].rotation.x += (-target.arm - u.arms[1].rotation.x) * 0.3;
  if (anim === 'idle') {
    u.body.position.y = Math.sin(t * 1.6) * 0.02;
    u.head.rotation.z = Math.sin(t * 0.9) * 0.02;
  } else {
    u.body.position.y += (0 - u.body.position.y) * 0.2;
  }
}

export function nameSprite(name) {
  const canvas = document.createElement('canvas');
  const ctx = canvas.getContext('2d');
  const text = String(name).slice(0, 18);
  const font = '600 42px "Segoe UI", system-ui, sans-serif';
  ctx.font = font;
  const w = Math.ceil(ctx.measureText(text).width) + 44;
  canvas.width = Math.max(128, w);
  canvas.height = 96;
  const c = canvas.getContext('2d');
  c.font = font;
  c.fillStyle = 'rgba(12,16,22,0.6)';
  const bw = Math.min(canvas.width, c.measureText(text).width + 40);
  const x = (canvas.width - bw) / 2;
  roundRect(c, x, 12, bw, 62, 22);
  c.fill();
  c.fillStyle = '#ffffff';
  c.textAlign = 'center';
  c.textBaseline = 'middle';
  c.fillText(text, canvas.width / 2, 44);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  const mat = new THREE.SpriteMaterial({ map: tex, depthTest: false, transparent: true });
  const sprite = new THREE.Sprite(mat);
  const scale = 0.0055;
  sprite.scale.set(canvas.width * scale, canvas.height * scale, 1);
  sprite.renderOrder = 999;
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

// ---------- Превью для редактора аватара / профиля ----------
export function createAvatarPreview(canvas, avatar, opts = {}) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true });
  renderer.setPixelRatio(Math.min(2, window.devicePixelRatio || 1));
  renderer.outputColorSpace = THREE.SRGBColorSpace;

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(32, 1, 0.1, 60);
  camera.position.set(0, 2.0, 6.6);
  camera.lookAt(0, 1.35, 0);

  scene.add(new THREE.HemisphereLight(0xffffff, 0x8fa3bd, 1.25));
  const key = new THREE.DirectionalLight(0xffffff, 2.1);
  key.position.set(4, 8, 6);
  scene.add(key);
  const rim = new THREE.DirectionalLight(0x9dc4ff, 0.9);
  rim.position.set(-6, 4, -5);
  scene.add(rim);

  // Мягкая «контактная» тень вместо жёсткой карты теней
  const floor = new THREE.Mesh(
    new THREE.PlaneGeometry(3.6, 2.3),
    new THREE.MeshBasicMaterial({ map: contactShadowTexture(), transparent: true, depthWrite: false, opacity: 0.5 })
  );
  floor.rotation.x = -Math.PI / 2;
  floor.position.y = 0.006;
  scene.add(floor);

  const root = new THREE.Group();
  scene.add(root);
  let model = null;
  let yaw = opts.yaw ?? 0.34;
  let targetYaw = yaw;
  let auto = opts.autoRotate ?? true;
  let dragging = false;
  let lastX = 0;
  let disposed = false;
  let t = 0;
  let anim = opts.anim || 'idle';

  function setAvatar(a) {
    if (model) {
      root.remove(model);
      disposeTree(model);
    }
    model = createAvatar(a, { showName: false, shadows: false });
    root.add(model);
    yaw = opts.yaw ?? 0.34;
    targetYaw = yaw;
  }

  const onDown = (e) => {
    dragging = true;
    auto = false;
    lastX = e.clientX ?? e.touches?.[0]?.clientX ?? 0;
    canvas.setPointerCapture?.(e.pointerId);
  };
  const onMove = (e) => {
    if (!dragging) return;
    const x = e.clientX ?? e.touches?.[0]?.clientX ?? 0;
    targetYaw += (x - lastX) * 0.01;
    lastX = x;
  };
  const onUp = () => {
    dragging = false;
  };
  canvas.addEventListener('pointerdown', onDown);
  window.addEventListener('pointermove', onMove);
  window.addEventListener('pointerup', onUp);

  const resize = () => {
    const w = canvas.clientWidth || 300;
    const h = canvas.clientHeight || 300;
    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
  };
  const ro = new ResizeObserver(resize);
  ro.observe(canvas);
  resize();

  const clock = new THREE.Clock();
  function frame() {
    if (disposed) return;
    requestAnimationFrame(frame);
    const dt = Math.min(0.05, clock.getDelta());
    t += dt;
    if (auto) targetYaw += dt * 0.13;
    yaw += (targetYaw - yaw) * Math.min(1, dt * 8);
    root.rotation.y = yaw;
    if (model) poseAvatar(model, { anim, t, speed: 0 });
    renderer.render(scene, camera);
  }
  setAvatar(avatar);
  frame();

  return {
    setAvatar,
    setAnim(a) {
      anim = a;
    },
    dispose() {
      disposed = true;
      ro.disconnect();
      canvas.removeEventListener('pointerdown', onDown);
      window.removeEventListener('pointermove', onMove);
      window.removeEventListener('pointerup', onUp);
      disposeTree(root);
      renderer.dispose();
    }
  };
}

function contactShadowTexture() {
  const c = document.createElement('canvas');
  c.width = 128;
  c.height = 128;
  const ctx = c.getContext('2d');
  const g = ctx.createRadialGradient(64, 64, 4, 64, 64, 62);
  g.addColorStop(0, 'rgba(20,30,50,0.55)');
  g.addColorStop(0.55, 'rgba(20,30,50,0.22)');
  g.addColorStop(1, 'rgba(20,30,50,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 128, 128);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function disposeTree(obj) {
  obj.traverse?.((o) => {
    if (o.geometry) o.geometry.dispose();
    if (o.material) {
      const mats = Array.isArray(o.material) ? o.material : [o.material];
      for (const m of mats) {
        if (m.map && !m.map.userData?.shared) m.map.dispose?.();
        m.dispose?.();
      }
    }
  });
}
