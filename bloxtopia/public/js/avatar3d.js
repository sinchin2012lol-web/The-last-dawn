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
  } else if (face === 'surprised') {
    eye(86, 106, 24, 29);
    eye(178, 106, 24, 29);
    ctx.beginPath();
    ctx.ellipse(128, 172, 20, 26, 0, 0, Math.PI * 2);
    ctx.fill();
  } else if (face === 'tongue') {
    eye(86, 108);
    eye(178, 108);
    ctx.lineWidth = 9;
    ctx.beginPath();
    ctx.arc(128, 146, 40, 0.12 * Math.PI, 0.88 * Math.PI);
    ctx.stroke();
    ctx.fillStyle = '#ff5d8f';
    ctx.beginPath();
    ctx.ellipse(140, 190, 20, 26, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#101216';
  } else if (face === 'sleepy') {
    ctx.lineWidth = 9;
    ctx.beginPath();
    ctx.moveTo(62, 108);
    ctx.lineTo(108, 108);
    ctx.moveTo(150, 108);
    ctx.lineTo(196, 108);
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(128, 158, 22, 0.15 * Math.PI, 0.85 * Math.PI);
    ctx.stroke();
  } else if (face === 'love') {
    const heart = (x, y) => {
      ctx.beginPath();
      ctx.moveTo(x, y + 10);
      ctx.bezierCurveTo(x - 26, y - 8, x - 20, y - 30, x, y - 14);
      ctx.bezierCurveTo(x + 20, y - 30, x + 26, y - 8, x, y + 10);
      ctx.fill();
    };
    heart(86, 112);
    heart(178, 112);
    ctx.lineWidth = 9;
    ctx.beginPath();
    ctx.arc(128, 150, 36, 0.15 * Math.PI, 0.85 * Math.PI);
    ctx.stroke();
  } else if (face === 'cat') {
    eye(86, 106, 20, 24);
    eye(178, 106, 20, 24);
    ctx.beginPath();
    ctx.moveTo(128, 150);
    ctx.lineTo(112, 136);
    ctx.lineTo(144, 136);
    ctx.closePath();
    ctx.fill();
    ctx.lineWidth = 5;
    ctx.beginPath();
    for (let i = 0; i < 3; i++) {
      ctx.moveTo(60, 150 + i * 14);
      ctx.lineTo(96, 156 + i * 10);
      ctx.moveTo(196, 150 + i * 14);
      ctx.lineTo(160, 156 + i * 10);
    }
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(128, 182, 26, 0.2 * Math.PI, 0.8 * Math.PI);
    ctx.stroke();
  } else if (face === 'skull') {
    ctx.fillRect(58, 78, 140, 108);
    ctx.fillStyle = '#ffffff';
    ctx.beginPath();
    ctx.ellipse(84, 128, 20, 24, 0, 0, Math.PI * 2);
    ctx.ellipse(172, 128, 20, 24, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.beginPath();
    ctx.moveTo(128, 146);
    ctx.lineTo(142, 168);
    ctx.lineTo(114, 168);
    ctx.closePath();
    ctx.fill();
    for (let i = 0; i < 5; i++) ctx.fillRect(88 + i * 18, 186, 7, 22);
    ctx.fillStyle = '#101216';
  } else if (face === 'ninja') {
    ctx.fillRect(0, 92, 256, 46);
    ctx.fillStyle = '#ffffff';
    ctx.beginPath();
    ctx.ellipse(88, 114, 19, 13, 0, 0, Math.PI * 2);
    ctx.ellipse(168, 114, 19, 13, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#101216';
    ctx.beginPath();
    ctx.ellipse(92, 114, 8, 8, 0, 0, Math.PI * 2);
    ctx.ellipse(164, 114, 8, 8, 0, 0, Math.PI * 2);
    ctx.fill();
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
  } else if (kind === 'beanie') {
    const dome = new THREE.Mesh(new THREE.SphereGeometry(0.42, 20, 12, 0, Math.PI * 2, 0, Math.PI / 2), std('#2f7fd8'));
    dome.scale.y = 0.9;
    dome.position.y = 0.02;
    const band = new THREE.Mesh(new THREE.TorusGeometry(0.41, 0.075, 12, 24), std('#1f5fa8'));
    band.rotation.x = Math.PI / 2;
    band.position.y = 0.04;
    const pompom = new THREE.Mesh(new THREE.SphereGeometry(0.1, 12, 10), std('#ffffff'));
    pompom.position.y = 0.44;
    g.add(dome, band, pompom);
  } else if (kind === 'wizard') {
    const brim = new THREE.Mesh(new THREE.CylinderGeometry(0.54, 0.54, 0.07, 24), std('#4b2d8f'));
    brim.position.y = 0.03;
    const cone = new THREE.Mesh(new THREE.ConeGeometry(0.36, 0.92, 22), std('#6c5ce7'));
    cone.position.y = 0.5;
    const tip = new THREE.Mesh(new THREE.SphereGeometry(0.07, 10, 8), std('#ffe066', { emissive: '#ffcc33', emissiveIntensity: 0.7 }));
    tip.position.y = 0.98;
    const starMat = std('#ffe066', { emissive: '#ffd84d', emissiveIntensity: 0.5 });
    for (let i = 0; i < 5; i++) {
      const star = new THREE.Mesh(new THREE.OctahedronGeometry(0.05), starMat);
      const a = (i / 5) * Math.PI * 2;
      star.position.set(Math.cos(a) * 0.22, 0.3 + i * 0.1, Math.sin(a) * 0.22);
      g.add(star);
    }
    g.add(brim, cone, tip);
  } else if (kind === 'bucket') {
    const crown = new THREE.Mesh(new THREE.CylinderGeometry(0.33, 0.42, 0.3, 22), std('#f2c14e'));
    crown.position.y = 0.17;
    const brim = new THREE.Mesh(new THREE.CylinderGeometry(0.56, 0.56, 0.06, 26), std('#e0a92f'));
    brim.position.y = 0.02;
    const strap = new THREE.Mesh(new THREE.TorusGeometry(0.4, 0.035, 8, 22, Math.PI), std('#ffffff'));
    strap.rotation.x = Math.PI / 2;
    strap.rotation.z = Math.PI;
    strap.position.y = 0.06;
    g.add(crown, brim, strap);
  } else if (kind === 'propeller') {
    const cap = new THREE.Mesh(new THREE.SphereGeometry(0.4, 20, 12, 0, Math.PI * 2, 0, Math.PI / 2), std('#e2231a'));
    cap.scale.y = 0.85;
    cap.position.y = 0.02;
    const stem = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, 0.2, 8), std('#8a909c'));
    stem.position.y = 0.34;
    const bladeMat = std('#4fa8f0');
    const blade1 = box(0.72, 0.045, 0.12, bladeMat);
    blade1.position.y = 0.44;
    const blade2 = box(0.12, 0.045, 0.72, bladeMat);
    blade2.position.y = 0.44;
    g.add(cap, stem, blade1, blade2);
  } else if (kind === 'bunny') {
    const earMat = std('#ffffff');
    const innerMat = std('#ffb3c9');
    for (const x of [-0.18, 0.18]) {
      const ear = new THREE.Mesh(new THREE.CapsuleGeometry(0.085, 0.34, 6, 12), earMat);
      ear.position.set(x, 0.34, -0.02);
      ear.rotation.z = x > 0 ? -0.18 : 0.18;
      const inner = new THREE.Mesh(new THREE.CapsuleGeometry(0.045, 0.26, 6, 10), innerMat);
      inner.position.set(x, 0.34, 0.02);
      inner.rotation.z = ear.rotation.z;
      g.add(ear, inner);
    }
  } else if (kind === 'antenna') {
    const stem = new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.025, 0.56, 8), std('#c8d3e2'));
    stem.position.y = 0.3;
    const ball = new THREE.Mesh(new THREE.SphereGeometry(0.1, 14, 12), std('#4fd1ff', { emissive: '#22d3ee', emissiveIntensity: 1.1 }));
    ball.position.y = 0.6;
    const base = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.14, 0.06, 12), std('#8a909c'));
    base.position.y = 0.03;
    g.add(stem, ball, base);
  } else if (kind === 'viking') {
    const dome = new THREE.Mesh(new THREE.SphereGeometry(0.44, 20, 12, 0, Math.PI * 2, 0, Math.PI / 2), std('#9aa7b8', { metalness: 0.65, roughness: 0.35 }));
    dome.scale.y = 0.85;
    dome.position.y = 0.02;
    const rim = new THREE.Mesh(new THREE.TorusGeometry(0.43, 0.05, 8, 24), std('#71808f', { metalness: 0.6, roughness: 0.4 }));
    rim.rotation.x = Math.PI / 2;
    rim.position.y = 0.03;
    const nose = box(0.09, 0.34, 0.08, std('#71808f', { metalness: 0.6, roughness: 0.4 }));
    nose.position.set(0, 0.12, 0.36);
    const hornMat = std('#f2e8d5');
    for (const x of [-0.4, 0.4]) {
      const horn = new THREE.Mesh(new THREE.ConeGeometry(0.1, 0.44, 10), hornMat);
      horn.position.set(x, 0.16, 0);
      horn.rotation.z = x > 0 ? -0.9 : 0.9;
      g.add(horn);
    }
    g.add(dome, rim, nose);
  } else if (kind === 'pirate') {
    const bandana = new THREE.Mesh(new THREE.SphereGeometry(0.41, 20, 12, 0, Math.PI * 2, 0, Math.PI / 2), std('#c0392b'));
    bandana.scale.y = 0.72;
    bandana.position.y = 0.04;
    const knot = new THREE.Mesh(new THREE.SphereGeometry(0.1, 10, 8), std('#a03024'));
    knot.position.set(0.36, 0.16, -0.2);
    const tailMat = std('#a03024');
    for (const [i, r] of [[0, 0.4], [1, -0.2]]) {
      const tail = box(0.09, 0.3, 0.06, tailMat);
      tail.position.set(0.44, 0.02, -0.22);
      tail.rotation.z = r;
      g.add(tail);
    }
    g.add(bandana, knot);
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
