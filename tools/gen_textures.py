#!/usr/bin/env python3
"""Процедурные текстуры города: albedo + normal в assets/textures/.

Все текстуры бесшовные (тайлятся), 512x512 albedo и 256x256 normal.
Нужны numpy и pillow:  python3 -m venv /tmp/imgenv && /tmp/imgenv/bin/pip install numpy pillow
"""
import math
import os
import random

import numpy as np
from PIL import Image

SIZE = 512
NORMAL_SIZE = 256
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "textures")


# ---------------------------------------------------------------------
#  Шум
# ---------------------------------------------------------------------

def _smooth(t):
    return t * t * (3.0 - 2.0 * t)


def _lattice(size, cx, cy, rng):
    g = rng.random((cy, cx)).astype(np.float32)
    ys = (np.arange(size, dtype=np.float32) + 0.5) / size * cy
    xs = (np.arange(size, dtype=np.float32) + 0.5) / size * cx
    y0 = np.floor(ys).astype(np.int32)
    x0 = np.floor(xs).astype(np.int32)
    fy = _smooth(ys - y0)[:, None]
    fx = _smooth(xs - x0)[None, :]
    iy0 = y0 % cy
    iy1 = (y0 + 1) % cy
    ix0 = x0 % cx
    ix1 = (x0 + 1) % cx
    a = g[np.ix_(iy0, ix0)]
    b = g[np.ix_(iy0, ix1)]
    c = g[np.ix_(iy1, ix0)]
    d = g[np.ix_(iy1, ix1)]
    top = a * (1.0 - fx) + b * fx
    bot = c * (1.0 - fx) + d * fx
    return top * (1.0 - fy) + bot * fy


def noise(size, cells, rng, octaves=4, gain=0.5, stretch=1):
    """Фрактальный бесшовный шум. stretch>1 растягивает по X (волокна, потёки)."""
    total = np.zeros((size, size), np.float32)
    amp = 1.0
    norm = 0.0
    c = cells
    for _ in range(octaves):
        cx = max(1, int(round(c * stretch)))
        total += amp * _lattice(size, cx, c, rng)
        norm += amp
        amp *= gain
        c *= 2
    total /= max(norm, 1e-6)
    lo = float(total.min())
    hi = float(total.max())
    return (total - lo) / max(hi - lo, 1e-6)


def fbm(size, rng, cells=4, octaves=5, stretch=1, gain=0.55):
    return noise(size, cells, rng, octaves, gain, stretch)


def smoothstep(a, b, x):
    t = np.clip((x - a) / max(b - a, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def blur(img, radius=1):
    out = img.astype(np.float32)
    for _ in range(radius):
        out = (np.roll(out, 1, axis=0) + np.roll(out, -1, axis=0) +
               np.roll(out, 1, axis=1) + np.roll(out, -1, axis=1) + out * 4.0) / 8.0
    return out


def mix(a, b, t):
    t = np.asarray(t, np.float32)
    if t.ndim == 2 and np.ndim(a) == 3:
        t = t[:, :, None]
    return a * (1.0 - t) + b * t


def over(img, color, mask):
    """Наложить цвет по маске (0..1)."""
    m = np.asarray(mask, np.float32)
    if m.ndim == 2:
        m = m[:, :, None]
    return img * (1.0 - m) + np.array(color, np.float32)[None, None, :] * m


def rgb(h, w=None):
    if w is None:
        w = h
    return np.dstack([h, w, h]).astype(np.float32)


def tint(gray, color):
    g = gray
    if g.ndim == 2:
        g = g[:, :, None]
    return g * np.array(color, np.float32)[None, None, :]


def add_speckle(img, rng, amount=0.05, strength=0.1):
    mask = rng.random((SIZE, SIZE)).astype(np.float32)
    d = (mask < amount).astype(np.float32) * strength
    d -= (mask > 1.0 - amount).astype(np.float32) * strength * 0.6
    return img + d[:, :, None]


def add_cracks(img, rng, count=10, length=90, darkness=0.35, width=1):
    h = img[:, :, 0]
    mask = np.zeros((SIZE, SIZE), np.float32)
    for _ in range(count):
        x = rng.uniform(0, SIZE)
        y = rng.uniform(0, SIZE)
        ang = rng.uniform(0, math.tau)
        steps = int(length * rng.uniform(0.4, 1.0))
        for _ in range(steps):
            ix = int(x) % SIZE
            iy = int(y) % SIZE
            mask[iy, ix] = 1.0
            if width > 1:
                mask[(iy + 1) % SIZE, ix] = max(mask[(iy + 1) % SIZE, ix], 0.6)
                mask[iy, (ix + 1) % SIZE] = max(mask[iy, (ix + 1) % SIZE], 0.6)
            ang += rng.uniform(-0.45, 0.45)
            x += math.cos(ang)
            y += math.sin(ang)
    mask = blur(mask, 1 if width <= 1 else 0)
    out = img * (1.0 - mask[:, :, None] * darkness)
    return out


def normal_from(height, strength=2.0):
    h = blur(height.astype(np.float32), 1)
    if h.shape[0] != NORMAL_SIZE:
        img = Image.fromarray((np.clip(h, 0, 1) * 255).astype(np.uint8))
        img = img.resize((NORMAL_SIZE, NORMAL_SIZE), Image.LANCZOS)
        h = np.asarray(img).astype(np.float32) / 255.0
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    nx = -dx
    ny = dy
    nz = np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx /= ln
    ny /= ln
    nz /= ln
    out = np.dstack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5])
    return out


def save(name, albedo, height, strength=2.0):
    os.makedirs(OUT, exist_ok=True)
    a = np.clip(albedo, 0.0, 1.0)
    Image.fromarray((a * 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"), optimize=True)
    n = np.clip(normal_from(height, strength), 0.0, 1.0)
    Image.fromarray((n * 255).astype(np.uint8)).save(os.path.join(OUT, name + "_n.png"), optimize=True)
    print("  %-12s %6.1f KB" % (name, os.path.getsize(os.path.join(OUT, name + ".png")) / 1024.0))


# ---------------------------------------------------------------------
#  Текстуры
# ---------------------------------------------------------------------

def tex_asphalt():
    rng = np.random.default_rng(11)
    base = 0.20 + fbm(SIZE, rng, 6, 5) * 0.10 + fbm(SIZE, rng, 64, 3) * 0.06
    # заплатки и пятна масла
    patch = smoothstep(0.56, 0.78, fbm(SIZE, rng, 3, 4))
    base = base * (1.0 - patch * 0.30) + patch * 0.06
    oil = smoothstep(0.72, 0.86, fbm(SIZE, rng, 5, 3))
    base = base * (1.0 - oil * 0.35)
    img = rgb(base)
    img = add_speckle(img, rng, 0.08, 0.07)
    img = add_cracks(img, rng, 12, 120, 0.45, 1)
    # толстые битумные швы
    h = img[:, :, 0]
    seam = np.zeros((SIZE, SIZE), np.float32)
    for _ in range(2):
        x = rng.uniform(0, SIZE)
        y = rng.uniform(0, SIZE)
        ang = rng.uniform(0, math.tau)
        for _ in range(400):
            ix = int(x) % SIZE
            iy = int(y) % SIZE
            seam[iy, ix] = 1.0
            seam[(iy + 1) % SIZE, ix] = 1.0
            seam[iy, (ix + 1) % SIZE] = 1.0
            ang += rng.uniform(-0.25, 0.25)
            x += math.cos(ang) * 1.2
            y += math.sin(ang) * 1.2
    img = img * (1.0 - blur(seam, 1)[:, :, None] * 0.55)
    height = img[:, :, 0] * 0.6 + blur(seam, 1) * 0.4
    save("asphalt", img, height, 1.4)


def tex_sidewalk():
    rng = np.random.default_rng(21)
    slabs = 4
    step = SIZE // slabs
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    height = np.zeros((SIZE, SIZE), np.float32)
    grain = fbm(SIZE, rng, 32, 4)
    for sy in range(slabs):
        for sx in range(slabs):
            y0 = sy * step
            x0 = sx * step
            shade = 0.46 + rng.uniform(-0.05, 0.05)
            tile = np.full((step, step), shade, np.float32)
            tile += (grain[y0:y0 + step, x0:x0 + step] - 0.5) * 0.10
            # сколотые углы
            for cy in (0, step - 1):
                for cx in (0, step - 1):
                    if rng.random() < 0.35:
                        r = rng.integers(6, 18)
                        yy, xx = np.ogrid[-cy:step - cy, -cx:step - cx]
                        tile[yy * yy + xx * xx < r * r] -= 0.10
            img[y0:y0 + step, x0:x0 + step] = rgb(tile)
            height[y0:y0 + step, x0:x0 + step] = tile
    # швы
    seam = np.zeros((SIZE, SIZE), np.float32)
    for i in range(slabs + 1):
        p = min(SIZE - 1, i * step)
        seam[max(0, p - 2):p + 2, :] = 1.0
        seam[:, max(0, p - 2):p + 2] = 1.0
    grime = fbm(SIZE, rng, 8, 4)
    img = img * (1.0 - seam[:, :, None] * 0.45)
    img = img * (0.88 + grime[:, :, None] * 0.24)
    img = add_speckle(img, rng, 0.05, 0.05)
    img = add_cracks(img, rng, 4, 60, 0.25, 1)
    height = height * 0.7 + (1.0 - seam) * 0.3
    save("sidewalk", img, height, 2.2)


def tex_concrete():
    rng = np.random.default_rng(31)
    base = 0.52 + fbm(SIZE, rng, 5, 5) * 0.14
    streaks = fbm(SIZE, rng, 24, 4, stretch=4)
    base = base * (0.9 + streaks * 0.2)
    img = rgb(base)
    # ржавые подтёки и грязь
    rust = smoothstep(0.70, 0.88, fbm(SIZE, rng, 7, 3))
    img = over(img, (0.40, 0.25, 0.16), rust * 0.55)
    dirt = smoothstep(0.55, 0.8, fbm(SIZE, rng, 3, 4))
    img = img * (1.0 - dirt[:, :, None] * 0.18)
    img = add_speckle(img, rng, 0.03, 0.05)
    img = add_cracks(img, rng, 6, 70, 0.3, 1)
    height = img[:, :, 0] * 0.7 + fbm(SIZE, rng, 96, 2) * 0.3
    save("concrete", img, height, 1.2)


def tex_plaster():
    rng = np.random.default_rng(41)
    base = 0.70 + fbm(SIZE, rng, 6, 5) * 0.10
    img = tint(base, (1.0, 0.95, 0.86))
    # отслоившаяся краска — видна штукатурка
    peel = smoothstep(0.62, 0.74, fbm(SIZE, rng, 4, 5))
    under = 0.52 + fbm(SIZE, rng, 40, 3) * 0.12
    img = mix(img, tint(under, (0.86, 0.8, 0.72)), peel * 0.9)
    # тёмные разводы от воды
    stain = smoothstep(0.66, 0.85, fbm(SIZE, rng, 5, 4))
    img = img * (1.0 - stain[:, :, None] * 0.22)
    img = add_speckle(img, rng, 0.02, 0.03)
    img = add_cracks(img, rng, 5, 50, 0.25, 1)
    height = img[:, :, 0] * 0.8 + peel * 0.2
    save("plaster", img, height, 1.0)


def tex_brick():
    rng = np.random.default_rng(51)
    rows = 36
    bh = SIZE // rows
    bw = bh * 3
    mortar = 0.55
    img = np.full((SIZE, SIZE, 3), mortar, np.float32)
    img[:, :, 0] *= 1.0
    img[:, :, 1] *= 1.0
    img[:, :, 2] *= 1.0
    img = tint(img[:, :, 0], (0.62, 0.6, 0.56))
    height = np.full((SIZE, SIZE), 0.25, np.float32)
    gap = 3
    for r in range(rows):
        y0 = r * bh
        offset = (bw // 2) if r % 2 else 0
        x = -offset
        while x < SIZE:
            x0 = x
            w = bw
            shade = rng.uniform(0.0, 1.0)
            col = mix(np.array([0.40, 0.22, 0.16], np.float32),
                      np.array([0.63, 0.36, 0.25], np.float32), shade)
            if rng.random() < 0.07:
                col = col * 0.55  # пережжённый кирпич
            if rng.random() < 0.05:
                col = col * 0.7 + np.array([0.2, 0.2, 0.2], np.float32) * 0.3
            for yy in range(y0 + gap, y0 + bh):
                if yy >= SIZE:
                    continue
                for xx in range(x0 + gap, x0 + w):
                    px = xx % SIZE
                    img[yy, px] = col
                    height[yy, px] = 1.0
            x += w
    # расшивка: тени
    grime = fbm(SIZE, rng, 10, 4)
    img = img * (0.9 + grime[:, :, None] * 0.22)
    # светлая кромка сверху кирпича (объём)
    img = np.clip(img + (height[:, :, None] > 0.5) * 0.02, 0, 1)
    img = add_speckle(img, rng, 0.03, 0.04)
    save("brick", img, blur(height, 1), 2.6)


def tex_panel():
    rng = np.random.default_rng(61)
    slabs = 2
    step = SIZE // slabs
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    height = np.zeros((SIZE, SIZE), np.float32)
    grain = fbm(SIZE, rng, 40, 4)
    for sy in range(slabs):
        for sx in range(slabs):
            y0 = sy * step
            x0 = sx * step
            base = 0.58 + rng.uniform(-0.025, 0.025)
            tile = np.full((step, step), base, np.float32)
            tile += (grain[y0:y0 + step, x0:x0 + step] - 0.5) * 0.08
            img[y0:y0 + step, x0:x0 + step] = tint(tile, (1.0, 1.0, 1.04))
            height[y0:y0 + step, x0:x0 + step] = 1.0
    seam = np.zeros((SIZE, SIZE), np.float32)
    for i in range(slabs + 1):
        p = min(SIZE - 1, i * step)
        seam[max(0, p - 3):p + 3, :] = 1.0
        seam[:, max(0, p - 3):p + 3] = 1.0
    img = img * (1.0 - seam[:, :, None] * 0.38)
    # потёки от стыков и ржавые точки
    streak = fbm(SIZE, rng, 48, 4, stretch=1)
    streak = smoothstep(0.55, 0.8, streak) * blur(seam, 3)
    img = img * (1.0 - streak[:, :, None] * 0.35)
    rust = smoothstep(0.80, 0.95, fbm(SIZE, rng, 64, 2)) * blur(seam, 2)
    img = over(img, (0.45, 0.28, 0.18), rust * 0.7)
    img = add_speckle(img, rng, 0.02, 0.04)
    height = height * 0.6 + (1.0 - seam) * 0.4
    save("panel", img, height, 1.8)


def tex_wood():
    rng = np.random.default_rng(71)
    planks = 5
    ph = SIZE // planks
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    height = np.zeros((SIZE, SIZE), np.float32)
    grain = fbm(SIZE, rng, 240, 3, stretch=8)
    wave = (np.sin(np.arange(SIZE) / SIZE * math.tau * 26.0)[None, :] * 0.5 + 0.5)
    for p in range(planks):
        y0 = p * ph
        tone = rng.uniform(0.0, 1.0)
        base = mix(np.array([0.30, 0.21, 0.14], np.float32),
                   np.array([0.55, 0.42, 0.28], np.float32), tone)
        tile = np.zeros((ph, SIZE, 3), np.float32)
        g = grain[y0:y0 + ph, :]
        w = wave[:, :]
        shade = (0.68 + g * 0.55 + w * 0.10)
        tile[:, :, 0] = base[0] * shade
        tile[:, :, 1] = base[1] * shade
        tile[:, :, 2] = base[2] * shade
        # сучки
        for _ in range(2):
            if rng.random() < 0.6:
                cy = rng.integers(6, max(7, ph - 6))
                cx = rng.integers(0, SIZE)
                r = rng.integers(3, 8)
                for dy in range(-r, r + 1):
                    for dx in range(-r, r + 1):
                        if dy * dy * 3 + dx * dx < r * r:
                            yy = y0 + (cy + dy) % ph
                            xx = (cx + dx) % SIZE
                            tile[(cy + dy) % ph, xx] *= 0.62
        img[y0:y0 + ph, :, :] = tile
        height[y0:y0 + ph, :] = 1.0
        # тёмный стык
        img[y0:y0 + 2, :, :] *= 0.55
        height[y0:y0 + 2, :] = 0.2
    # гвозди
    for p in range(planks):
        for x in (10, SIZE - 14):
            if rng.random() < 0.5:
                y0 = p * ph
                img[y0 + 6:y0 + 9, x:x + 3, :] = 0.35
    img = add_speckle(img, rng, 0.02, 0.03)
    save("wood", img, height * 0.5 + grain * 0.5, 1.4)


def tex_roof():
    rng = np.random.default_rng(81)
    period = 32
    ramp = (np.sin(np.arange(SIZE) / SIZE * math.tau * (SIZE / period)) * 0.5 + 0.5)
    shade = 0.33 + ramp[None, :] * 0.18
    base = np.tile(shade, (SIZE, 1))
    base += (fbm(SIZE, rng, 16, 4) - 0.5) * 0.06
    img = tint(base, (0.86, 0.88, 0.92))
    rust = smoothstep(0.62, 0.86, fbm(SIZE, rng, 6, 4))
    img = over(img, (0.45, 0.26, 0.15), rust * 0.65)
    streak = smoothstep(0.6, 0.85, fbm(SIZE, rng, 40, 3, stretch=6))
    img = img * (1.0 - streak[:, :, None] * 0.25)
    img = add_speckle(img, rng, 0.04, 0.05)
    height = ramp[None, :] * 0.7 + rust * 0.3
    height = np.tile(height, (SIZE, 1)) if height.shape[0] == 1 else height
    save("roof", img, height, 2.2)


def tex_grass():
    rng = np.random.default_rng(91)
    base = 0.24 + fbm(SIZE, rng, 5, 5) * 0.12
    img = tint(base, (0.78, 0.95, 0.62))
    # сухие пятна
    dry = smoothstep(0.55, 0.8, fbm(SIZE, rng, 4, 4))
    img = mix(img, tint(base * 1.1, (1.25, 1.05, 0.55)), dry * 0.8)
    dirt = smoothstep(0.74, 0.9, fbm(SIZE, rng, 3, 3))
    img = mix(img, tint(base, (1.15, 0.95, 0.7)), dirt * 0.7)
    # травинки
    h = img[:, :, 0].copy()
    for _ in range(2600):
        x = rng.integers(0, SIZE)
        y = rng.integers(0, SIZE)
        ln = rng.integers(2, 7)
        bright = rng.uniform(-0.06, 0.10)
        for i in range(ln):
            yy = (y - i) % SIZE
            xx = (x + (i // 3)) % SIZE
            img[yy, xx] = np.clip(img[yy, xx] + bright, 0, 1)
    height = h * 0.6 + fbm(SIZE, rng, 128, 2) * 0.4
    save("grass", img, height, 0.8)


def tex_ground():
    rng = np.random.default_rng(101)
    base = 0.26 + fbm(SIZE, rng, 5, 5) * 0.14
    img = tint(base, (1.1, 0.98, 0.82))
    patch = smoothstep(0.58, 0.82, fbm(SIZE, rng, 4, 4))
    img = mix(img, tint(base * 0.85, (1.0, 0.9, 0.8)), patch * 0.6)
    # камешки
    for _ in range(700):
        x = rng.integers(0, SIZE)
        y = rng.integers(0, SIZE)
        r = rng.integers(1, 4)
        c = rng.uniform(0.26, 0.42)
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if dy * dy + dx * dx <= r * r:
                    img[(y + dy) % SIZE, (x + dx) % SIZE] = np.array([c * 1.02, c, c * 0.94], np.float32)
    # листья
    for _ in range(90):
        x = rng.integers(0, SIZE)
        y = rng.integers(0, SIZE)
        col = mix(np.array([0.45, 0.26, 0.12], np.float32),
                  np.array([0.62, 0.45, 0.16], np.float32), rng.random())
        for dy in range(-2, 3):
            for dx in range(-4, 5):
                if (dx * dx) / 12.0 + (dy * dy) / 3.0 <= 1.0:
                    img[(y + dy) % SIZE, (x + dx) % SIZE] = col * rng.uniform(0.85, 1.05)
    img = add_speckle(img, rng, 0.05, 0.05)
    height = img[:, :, 0] * 0.7 + fbm(SIZE, rng, 96, 2) * 0.3
    save("ground", img, height, 1.0)


def tex_tile():
    rng = np.random.default_rng(111)
    tiles = 8
    step = SIZE // tiles
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    for ty in range(tiles):
        for tx in range(tiles):
            y0 = ty * step
            x0 = tx * step
            if rng.random() < 0.05:
                col = np.array([0.42, 0.4, 0.36], np.float32)
            else:
                v = 0.80 + rng.uniform(-0.05, 0.04)
                col = np.array([v, v * 0.99, v * 0.94], np.float32)
            img[y0:y0 + step, x0:x0 + step] = col
    grain = fbm(SIZE, rng, 64, 3)
    img = img * (0.95 + grain[:, :, None] * 0.10)
    seam = np.zeros((SIZE, SIZE), np.float32)
    for i in range(tiles + 1):
        p = min(SIZE - 1, i * step)
        seam[max(0, p - 2):p + 1, :] = 1.0
        seam[:, max(0, p - 2):p + 1] = 1.0
    dirt = smoothstep(0.35, 0.85, fbm(SIZE, rng, 7, 4))
    img = img * (1.0 - seam[:, :, None] * 0.45)
    img = img * (1.0 - (blur(seam, 2) * dirt)[:, :, None] * 0.35)
    height = (1.0 - seam) * 0.8
    save("tile", img, height, 1.6)


def tex_wallpaper():
    rng = np.random.default_rng(121)
    x = np.arange(SIZE)[None, :]
    y = np.arange(SIZE)[:, None]
    stripes = (np.sin(x / SIZE * math.tau * 8.0) * 0.5 + 0.5) * 0.06
    base = 0.62 + stripes + (fbm(SIZE, rng, 8, 4) - 0.5) * 0.06
    img = tint(base, (1.0, 0.93, 0.78))
    # мелкий узор ромбиками
    motif = ((x + y) % 32 < 3) | ((x - y) % 32 < 3)
    img = mix(img, tint(base * 0.9, (1.0, 0.88, 0.7)), motif.astype(np.float32) * 0.5)
    # потёки и выцветание
    stain = smoothstep(0.6, 0.9, fbm(SIZE, rng, 4, 4))
    img = img * (1.0 - stain[:, :, None] * 0.18)
    # отставший угол
    peel = smoothstep(0.85, 0.97, fbm(SIZE, rng, 3, 3))
    img = mix(img, tint(np.full((SIZE, SIZE), 0.55, np.float32), (0.9, 0.86, 0.78)), peel * 0.9)
    height = img[:, :, 0] * 0.6 + motif.astype(np.float32) * 0.4
    save("wallpaper", img, height, 0.5)


def tex_metal():
    rng = np.random.default_rng(131)
    base = 0.50 + fbm(SIZE, rng, 8, 4) * 0.10
    img = tint(base, (0.95, 0.97, 1.0))
    rust = smoothstep(0.5, 0.82, fbm(SIZE, rng, 5, 5))
    img = over(img, (0.48, 0.27, 0.15), rust * 0.8)
    streak = smoothstep(0.6, 0.9, fbm(SIZE, rng, 30, 3, stretch=5))
    img = img * (1.0 - streak[:, :, None] * 0.2)
    # заклёпки по краям
    for i in range(16):
        for axis in (0, 1):
            for pos in (18, SIZE - 18):
                cy, cx = (pos, i * SIZE // 16 + 16) if axis == 0 else (i * SIZE // 16 + 16, pos)
                r = 4
                for dy in range(-r, r + 1):
                    for dx in range(-r, r + 1):
                        if dy * dy + dx * dx <= r * r:
                            img[(cy + dy) % SIZE, (cx + dx) % SIZE] = np.array([0.55, 0.55, 0.56], np.float32)
    # царапины
    for _ in range(40):
        x = rng.integers(0, SIZE)
        y = rng.integers(0, SIZE)
        ln = rng.integers(8, 40)
        ang = rng.uniform(0, math.tau)
        for i in range(ln):
            xx = int(x + math.cos(ang) * i) % SIZE
            yy = int(y + math.sin(ang) * i) % SIZE
            img[yy, xx] = np.clip(img[yy, xx] + 0.06, 0, 1)
    height = img[:, :, 0] * 0.6 + rust * 0.4
    save("metal", img, height, 1.2)


def main():
    print("Генерация текстур в", OUT)
    tex_asphalt()
    tex_sidewalk()
    tex_concrete()
    tex_plaster()
    tex_brick()
    tex_panel()
    tex_wood()
    tex_roof()
    tex_grass()
    tex_ground()
    tex_tile()
    tex_wallpaper()
    tex_metal()
    total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".png"))
    print("Итого: %.1f MB" % (total / (1024.0 * 1024.0)))


if __name__ == "__main__":
    main()
