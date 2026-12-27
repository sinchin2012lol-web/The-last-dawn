#!/usr/bin/env python3
"""Генератор простых звуковых эффектов для «Последнего рассвета».

Все звуки синтезируются процедурно (без внешних сэмплов),
поэтому проект не тянет за собой лицензионные ассеты.

Запуск:  python3 tools/gen_audio.py
Результат: assets/audio/*.wav  (22050 Hz, mono, 16 bit)
"""

import math
import os
import random
import struct
import wave

SR = 22050
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")


def write_wav(name, samples, gain=1.0):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    frames = bytearray()
    for s in samples:
        v = max(-1.0, min(1.0, s * gain))
        frames += struct.pack("<h", int(v * 32000))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(bytes(frames))
    print("  %-18s %6.1f KB" % (name, os.path.getsize(path) / 1024.0))


def noise(seed=1):
    r = random.Random(seed)
    while True:
        yield r.uniform(-1.0, 1.0)


def lowpass(samples, alpha):
    out = []
    prev = 0.0
    for s in samples:
        prev = prev + alpha * (s - prev)
        out.append(prev)
    return out


def highpass(samples, alpha):
    return [s - lp for s, lp in zip(samples, lowpass(samples, alpha))]


def env_exp(n, attack=0.01, decay=3.0):
    e = []
    a = max(1, int(attack * SR))
    for i in range(n):
        x = i / float(n)
        e.append((i / a if i < a else 1.0) * math.exp(-decay * x))
    return e


def tone(n, f0, f1=None, kind="sine"):
    f1 = f0 if f1 is None else f1
    out = []
    phase = 0.0
    for i in range(n):
        f = f0 + (f1 - f0) * (i / float(n))
        phase += 2.0 * math.pi * f / SR
        if kind == "sine":
            out.append(math.sin(phase))
        elif kind == "saw":
            out.append(2.0 * ((phase / (2 * math.pi)) % 1.0) - 1.0)
        else:
            out.append(1.0 if math.sin(phase) >= 0 else -1.0)
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    out = [0.0] * n
    for p in parts:
        for i, v in enumerate(p):
            out[i] += v
    return out


def apply_env(samples, envelope):
    return [s * e for s, e in zip(samples, envelope)]


# ---------------------------------------------------------------- звуки

def gen_step():
    n = int(0.13 * SR)
    nz = lowpass(highpass([next(noise(11)) for _ in range(n)], 0.05), 0.35)
    return apply_env(nz, env_exp(n, 0.004, 5.0))


def gen_pickup():
    n = int(0.22 * SR)
    a = tone(n, 880, 1320)
    b = tone(n, 1320, 1760)
    s = [0.5 * x + 0.3 * y for x, y in zip(a, b)]
    return apply_env(s, env_exp(n, 0.002, 4.0))


def gen_click():
    n = int(0.07 * SR)
    s = tone(n, 1500, 900)
    return apply_env(s, env_exp(n, 0.001, 8.0))


def gen_eat():
    n = int(0.45 * SR)
    r = random.Random(3)
    s = []
    for i in range(n):
        env = math.exp(-4.0 * i / n) * (0.5 + 0.5 * math.sin(i * 0.004))
        s.append(r.uniform(-1, 1) * env)
    return lowpass(s, 0.25)


def gen_drink():
    n = int(0.6 * SR)
    s = []
    for i in range(n):
        t = i / SR
        env = math.exp(-3.0 * i / n)
        s.append(math.sin(2 * math.pi * (320 + 120 * math.sin(t * 22)) * t) * env * 0.6)
    return lowpass(s, 0.5)


def gen_hurt():
    n = int(0.4 * SR)
    s = tone(n, 220, 90, "saw")
    s = lowpass(s, 0.2)
    return apply_env(s, env_exp(n, 0.004, 3.0))


def gen_shot():
    n = int(0.55 * SR)
    nz = [next(noise(7)) for _ in range(n)]
    burst = apply_env(nz, env_exp(n, 0.001, 9.0))
    thump = apply_env(tone(n, 130, 45), env_exp(n, 0.001, 6.0))
    return mix(burst, [0.8 * t for t in thump])


def gen_explosion():
    n = int(2.6 * SR)
    nz = lowpass([next(noise(21)) for _ in range(n)], 0.06)
    body = apply_env(nz, env_exp(n, 0.01, 2.4))
    rumble = apply_env(tone(n, 60, 28), env_exp(n, 0.02, 1.6))
    return mix(body, [1.2 * r for r in rumble])


def gen_bark():
    n = int(0.34 * SR)
    r = random.Random(31)
    nz = [r.uniform(-1, 1) for _ in range(n)]
    bark = apply_env(lowpass(nz, 0.12), env_exp(n, 0.005, 6.0))
    growl = apply_env(tone(n, 260, 150, "saw"), env_exp(n, 0.005, 5.0))
    return mix([0.7 * b for b in bark], [0.5 * g for g in growl])


def gen_whine():
    n = int(1.5 * SR)
    s = []
    for i in range(n):
        t = i / SR
        env = math.sin(math.pi * (i / float(n))) ** 0.7
        vib = 1.0 + 0.02 * math.sin(2 * math.pi * 6.0 * t)
        f = (620 + 180 * math.sin(2 * math.pi * 0.7 * t)) * vib
        s.append(0.45 * math.sin(2 * math.pi * f * t) * env)
    return lowpass(s, 0.6)


def gen_heartbeat():
    n = int(1.0 * SR)
    one = apply_env(tone(int(0.16 * SR), 70, 40), env_exp(int(0.16 * SR), 0.005, 4.0))
    two = apply_env(tone(int(0.14 * SR), 60, 35), env_exp(int(0.14 * SR), 0.005, 4.0))
    s = [0.0] * n
    for i, v in enumerate(one):
        s[i] += v
    off = int(0.26 * SR)
    for i, v in enumerate(two):
        if off + i < n:
            s[off + i] += 0.7 * v
    return s


def gen_wind():
    n = int(6.0 * SR)
    nz = lowpass([next(noise(43)) for _ in range(n)], 0.02)
    s = []
    for i in range(n):
        t = i / SR
        g = 0.55 + 0.45 * math.sin(2 * math.pi * 0.16 * t) * math.sin(2 * math.pi * 0.05 * t + 1.0)
        s.append(nz[i] * g)
    return s


def gen_fire():
    n = int(3.0 * SR)
    r = random.Random(57)
    base = lowpass([r.uniform(-1, 1) for _ in range(n)], 0.02)
    s = [0.35 * b for b in base]
    for _ in range(26):
        pos = r.randrange(0, n - 400)
        ln = r.randrange(120, 380)
        amp = r.uniform(0.2, 0.6)
        for i in range(ln):
            s[pos + i] += amp * r.uniform(-1, 1) * math.exp(-i / (ln * 0.25))
    return s


def gen_radio():
    n = int(2.4 * SR)
    r = random.Random(71)
    static = [r.uniform(-1, 1) * 0.35 for _ in range(n)]
    static = highpass(lowpass(static, 0.4), 0.02)
    beeps = [0.0] * n
    for start in (0.15, 0.45, 1.5, 1.8):
        ln = int(0.12 * SR)
        pos = int(start * SR)
        b = apply_env(tone(ln, 1046), env_exp(ln, 0.005, 3.0))
        for i, v in enumerate(b):
            if pos + i < n:
                beeps[pos + i] += 0.5 * v
    return mix(static, beeps)


def gen_trade():
    n = int(0.5 * SR)
    notes = [523, 659, 784]
    s = [0.0] * n
    per = int(n / 3)
    for k, f in enumerate(notes):
        ln = per
        t = apply_env(tone(ln, f), env_exp(ln, 0.004, 4.0))
        for i, v in enumerate(t):
            idx = k * per + i
            if idx < n:
                s[idx] += 0.5 * v
    return s


def gen_dogfound():
    n = int(0.9 * SR)
    a = apply_env(tone(int(0.18 * SR), 700, 900), env_exp(int(0.18 * SR), 0.004, 4.0))
    b = apply_env(tone(int(0.25 * SR), 900, 1200), env_exp(int(0.25 * SR), 0.004, 3.5))
    s = [0.0] * n
    for i, v in enumerate(a):
        s[i] += v
    for i, v in enumerate(b):
        if 9000 + i < n:
            s[9000 + i] += v
    return s


def gen_lamp_click():
    n = int(0.10 * SR)
    r = random.Random(91)
    s = tone(n, 2400, 620, "square")
    nz = highpass([r.uniform(-1.0, 1.0) for _ in range(n)], 0.55)
    mixed = [0.55 * a + 0.45 * b for a, b in zip(s, nz)]
    return apply_env(mixed, env_exp(n, 0.001, 11.0))


def gen_lamp_buzz():
    n = int(0.6 * SR)
    r = random.Random(53)
    hum = tone(n, 100, 96, "saw")
    sub = tone(n, 50, 48)
    nz = lowpass([r.uniform(-1.0, 1.0) for _ in range(n)], 0.18)
    env = []
    for i in range(n):
        x = i / float(n)
        pul = 0.55 + 0.45 * math.sin(2.0 * math.pi * 7.5 * i / SR)
        env.append(min(1.0, x * 10.0) * math.exp(-2.2 * x) * pul)
    s = [0.45 * a + 0.3 * b + 0.25 * c for a, b, c in zip(hum, sub, nz)]
    return apply_env(s, env)


def _mix_into(base, extra, offset=0, gain=1.0):
    out = list(base)
    for i, v in enumerate(extra):
        idx = offset + i
        if 0 <= idx < len(out):
            out[idx] += v * gain
    return out


def _puff(r, length, amp, cutoff, sharp=1.2):
    n = max(1, int(length * SR))
    nz = lowpass([r.uniform(-1.0, 1.0) for _ in range(n)], cutoff)
    a = max(1, int(0.05 * SR))
    out = []
    for i in range(n):
        x = i / float(n)
        env = (i / a if i < a else 1.0) * (math.sin(math.pi * x) ** sharp)
        out.append(nz[i] * amp * env)
    return out


def gen_step_stone(seed):
    n = int(0.16 * SR)
    r = random.Random(seed)
    nz = highpass(lowpass([r.uniform(-1.0, 1.0) for _ in range(n)], 0.5), 0.1)
    body = tone(n, 190, 85)
    s = [0.55 * a + 0.45 * b for a, b in zip(nz, body)]
    return apply_env(s, env_exp(n, 0.002, 9.0))


def gen_step_grass(seed):
    n = int(0.22 * SR)
    r = random.Random(seed)
    nz = lowpass([r.uniform(-1.0, 1.0) for _ in range(n)], 0.1)
    s = [v * (0.45 + 0.55 * abs(math.sin(i * 0.07 + seed))) for i, v in enumerate(nz)]
    return apply_env(s, env_exp(n, 0.012, 5.0))


def gen_step_wood(seed):
    n = int(0.24 * SR)
    r = random.Random(seed)
    thud = tone(n, 130, 72)
    nz = lowpass([r.uniform(-1.0, 1.0) for _ in range(n)], 0.25)
    s = [0.55 * a + 0.3 * b for a, b in zip(thud, nz)]
    creak_n = int(0.1 * SR)
    creak = apply_env(tone(creak_n, 780, 520, "saw"), env_exp(creak_n, 0.004, 6.0))
    s = _mix_into(s, creak, 0, 0.22)
    return apply_env(s, env_exp(n, 0.002, 7.0))


def gen_step_water(seed):
    n = int(0.3 * SR)
    r = random.Random(seed)
    nz = highpass(lowpass([r.uniform(-1.0, 1.0) for _ in range(n)], 0.35), 0.02)
    s = [v * math.sin(math.pi * (i / float(n))) for i, v in enumerate(nz)]
    burp = tone(n, 320, 140)
    return [0.75 * a + 0.25 * b * math.exp(-6.0 * i / n) for i, (a, b) in enumerate(zip(s, burp))]


def gen_step_rubble(seed):
    n = int(0.2 * SR)
    r = random.Random(seed)
    nz = highpass([r.uniform(-1.0, 1.0) for _ in range(n)], 0.35)
    s = [v * (1.0 if (i * 7) % 11 < 5 else 0.4) for i, v in enumerate(nz)]
    return apply_env(s, env_exp(n, 0.001, 10.0))


def gen_breath_calm():
    r = random.Random(301)
    inh = _puff(r, 0.34, 0.5, 0.09, 1.6)
    exh = _puff(r, 0.46, 0.65, 0.07, 1.3)
    return inh + [0.0] * int(0.10 * SR) + exh


def gen_breath_tired():
    r = random.Random(302)
    inh = _puff(r, 0.24, 0.8, 0.12, 1.1)
    exh = _puff(r, 0.32, 0.95, 0.09, 1.0)
    s = inh + [0.0] * int(0.06 * SR) + exh
    s = s + [0.0] * int(0.08 * SR)
    return s + _puff(r, 0.22, 0.5, 0.11, 1.2)


def gen_breath_hurt():
    r = random.Random(303)
    n = int(0.7 * SR)
    groan = lowpass(tone(n, 165, 118, "saw"), 0.07)
    env = [math.sin(math.pi * i / n) * (0.7 + 0.3 * math.sin(i * 0.02)) for i in range(n)]
    inh = _puff(r, 0.3, 0.6, 0.1, 1.2)
    exh = _puff(r, 0.4, 0.8, 0.08, 1.1)
    base = inh + [0.0] * int(0.05 * SR) + exh
    base = base + [0.0] * max(0, n - len(base))
    out = [base[i] for i in range(n)]
    for i in range(n):
        out[i] += groan[i] * env[i] * 0.4
    return out


def gen_breath_cold():
    r = random.Random(304)
    n = int(0.85 * SR)
    out = [0.0] * n
    step = int(0.055 * SR)
    for k in range(9):
        click_n = int(0.03 * SR)
        c = apply_env(tone(click_n, 1800, 1150, "square"), env_exp(click_n, 0.001, 16.0))
        out = _mix_into(out, c, int(0.02 * SR) + k * step, 0.22)
    exh = _puff(r, 0.4, 0.5, 0.07, 1.3)
    out = _mix_into(out, exh, 0, 1.0)
    return out


def main():
    print("Генерация звуков в", OUT_DIR)
    write_wav("step.wav", gen_step(), 0.5)
    write_wav("pickup.wav", gen_pickup(), 0.5)
    write_wav("click.wav", gen_click(), 0.35)
    write_wav("eat.wav", gen_eat(), 0.5)
    write_wav("drink.wav", gen_drink(), 0.5)
    write_wav("hurt.wav", gen_hurt(), 0.6)
    write_wav("shot.wav", gen_shot(), 0.75)
    write_wav("explosion.wav", gen_explosion(), 0.85)
    write_wav("bark.wav", gen_bark(), 0.7)
    write_wav("whine.wav", gen_whine(), 0.6)
    write_wav("heartbeat.wav", gen_heartbeat(), 0.7)
    write_wav("wind.wav", gen_wind(), 0.45)
    write_wav("fire.wav", gen_fire(), 0.55)
    write_wav("radio.wav", gen_radio(), 0.55)
    write_wav("trade.wav", gen_trade(), 0.45)
    write_wav("step_stone_1.wav", gen_step_stone(11), 0.5)
    write_wav("step_stone_2.wav", gen_step_stone(12), 0.5)
    write_wav("step_stone_3.wav", gen_step_stone(13), 0.5)
    write_wav("step_grass_1.wav", gen_step_grass(21), 0.45)
    write_wav("step_grass_2.wav", gen_step_grass(22), 0.45)
    write_wav("step_wood_1.wav", gen_step_wood(31), 0.55)
    write_wav("step_wood_2.wav", gen_step_wood(32), 0.55)
    write_wav("step_water_1.wav", gen_step_water(41), 0.5)
    write_wav("step_rubble_1.wav", gen_step_rubble(51), 0.5)
    write_wav("step_rubble_2.wav", gen_step_rubble(52), 0.5)
    write_wav("breath_calm.wav", gen_breath_calm(), 0.4)
    write_wav("breath_tired.wav", gen_breath_tired(), 0.55)
    write_wav("breath_hurt.wav", gen_breath_hurt(), 0.5)
    write_wav("breath_cold.wav", gen_breath_cold(), 0.45)
    write_wav("lamp_click.wav", gen_lamp_click(), 0.45)
    write_wav("lamp_buzz.wav", gen_lamp_buzz(), 0.4)
    write_wav("dog_found.wav", gen_dogfound(), 0.5)
    print("Готово.")


if __name__ == "__main__":
    main()
