#!/usr/bin/env python3
"""Generates the original audio, foliage textures and app icon of the game."""
import math, os, random, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
SR = 22050
rng = np.random.default_rng(7)
random.seed(7)


def save_wav(name, data, gain=0.8):
    data = data / (np.max(np.abs(data)) + 1e-9) * gain
    os.makedirs(os.path.join(ROOT, "audio"), exist_ok=True)
    with wave.open(os.path.join(ROOT, "audio", name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((data * 32767).astype(np.int16).tobytes())


def noise(n, low, high):
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec *= (f > low) * (1.0 / (1.0 + (f / high) ** 4))
    return np.fft.irfft(spec, n)


def t(sec):
    return np.arange(int(sec * SR)) / SR


def engine():
    x = t(1.0)
    s = sum(np.sin(2 * np.pi * 55 * k * x + k) / k for k in range(1, 9))
    s *= 0.8 + 0.2 * np.sin(2 * np.pi * 27 * x)
    save_wav("engine", s + noise(len(x), 30, 400) * 3, 0.6)


def ambience():
    x = t(8.0)
    city = noise(len(x), 40, 350) * (1 + 0.25 * np.sin(2 * np.pi * x / 8))
    save_wav("city", city, 0.35)
    rain = noise(len(x), 700, 6000)
    save_wav("rain", rain, 0.45)
    sea = noise(len(x), 80, 900) * (0.25 + np.maximum(0, np.sin(2 * np.pi * x / 8)) ** 2)
    save_wav("sea", sea, 0.5)
    birds = np.zeros(len(x))
    for _ in range(14):
        start = random.randrange(0, len(x) - SR)
        f0 = random.uniform(2200, 3800)
        for j in range(random.randint(2, 5)):
            d = t(0.07)
            chirp = np.sin(2 * np.pi * (f0 * d + 6000 * d * d)) * np.sin(np.pi * d / 0.07)
            p = start + j * int(0.1 * SR)
            birds[p:p + len(d)] += chirp
    save_wav("birds", birds, 0.25)


def effects():
    d = t(0.12)
    save_wav("step", noise(len(d), 100, 1500) * np.exp(-d * 45), 0.5)
    d = t(0.07)
    save_wav("click", np.sin(2 * np.pi * 900 * d) * np.exp(-d * 60), 0.5)
    d = t(0.9)
    chime = sum(np.sin(2 * np.pi * f * d) * np.exp(-np.maximum(0, d - i * 0.09) * 6) * (d > i * 0.09)
                for i, f in enumerate([659, 831, 988, 1319]))
    save_wav("collect", chime, 0.5)
    d = t(0.5)
    horn = np.sign(np.sin(2 * np.pi * 392 * d)) + np.sign(np.sin(2 * np.pi * 494 * d))
    save_wav("horn", horn * np.minimum(1, (0.5 - d) * 20), 0.35)
    d = t(0.35)
    save_wav("door", noise(len(d), 50, 700) * np.exp(-d * 18), 0.7)
    d = t(0.5)
    save_wav("bump", noise(len(d), 30, 500) * np.exp(-d * 12), 0.8)
    d = t(3.0)
    save_wav("thunder", noise(len(d), 20, 220) * np.exp(-d * 1.4) * (1 + np.sin(2 * np.pi * 7 * d) * 0.4), 0.8)


def pluck(freq, dur):
    """Karplus-Strong plucked string (santur-like timbre)."""
    n = int(dur * SR)
    p = int(SR / freq)
    buf = rng.uniform(-1, 1, p)
    buf = np.convolve(buf, [0.5, 0.5], mode="same")
    out = np.zeros(n)
    for i in range(n):
        out[i] = buf[i % p]
        buf[i % p] = 0.996 * 0.5 * (buf[i % p] + buf[(i + 1) % p])
    return out


def music():
    # Original melody in a mode close to Dastgah-e Mahur.
    base = 293.66
    scale = [0, 2, 4, 5, 7, 9, 10, 12, 14, 16]
    melody = [0, 2, 4, 3, 4, 7, 6, 4, 5, 4, 2, 3, 2, 0, 1, 2,
              4, 5, 7, 9, 8, 7, 6, 7, 4, 5, 3, 2, 3, 1, 0, 0]
    beat = 0.375
    total = int((len(melody) * beat + 2) * SR)
    out = np.zeros(total)
    for i, deg in enumerate(melody):
        f = base * 2 ** (scale[deg] / 12)
        reps = 3 if i % 8 == 7 else 1
        for r in range(reps):
            note = pluck(f * (1.001 if r % 2 else 1.0), 1.4)
            s = int((i * beat + r * beat / 3) * SR)
            e = min(total, s + len(note))
            out[s:e] += note[:e - s] * (1.0 if r == 0 else 0.55)
        if i % 4 == 0:
            bass = pluck(base / 2 * 2 ** (scale[[0, 0, 4, 0, 3, 4, 1, 0][i // 4]] / 12), 2.0)
            s = int(i * beat * SR)
            e = min(total, s + len(bass))
            out[s:e] += bass[:e - s] * 0.8
    loop = int(len(melody) * beat * SR)
    out[:total - loop] += out[loop:]
    save_wav("music", out[:loop], 0.55)


def tex_dir():
    p = os.path.join(ROOT, "textures", "foliage")
    os.makedirs(p, exist_ok=True)
    return p


def leaves(name, base, count=420):
    s = 512
    img = Image.new("RGBA", (s, s), (base[0], base[1], base[2], 0))
    for i in range(count):
        a = random.uniform(0, math.tau)
        r = math.sqrt(random.random()) * s * 0.44
        cx, cy = s / 2 + math.cos(a) * r, s / 2 + math.sin(a) * r
        length, width = random.uniform(26, 46), random.uniform(10, 18)
        shade = 0.55 + 0.6 * (i / count) + random.uniform(-0.08, 0.08)
        col = tuple(min(255, int(c * shade)) for c in base) + (255,)
        ang = random.uniform(0, math.tau)
        ux, uy = math.cos(ang), math.sin(ang)
        pts = [(cx - ux * length / 2, cy - uy * length / 2), (cx - uy * width / 2, cy + ux * width / 2),
               (cx + ux * length / 2, cy + uy * length / 2), (cx + uy * width / 2, cy - ux * width / 2)]
        d = ImageDraw.Draw(img)
        d.polygon(pts, fill=col)
        d.line([pts[0], pts[2]], fill=tuple(min(255, c + 22) for c in col[:3]) + (255,), width=1)
    img.save(os.path.join(tex_dir(), name + ".png"))


def palm():
    w, h = 256, 768
    img = Image.new("RGBA", (w, h), (60, 110, 40, 0))
    d = ImageDraw.Draw(img)
    for i in range(90):
        y = h - 20 - i * (h - 60) / 90
        ln = 120 * math.sin(math.pi * (0.12 + 0.86 * i / 90))
        for side in (-1, 1):
            shade = random.uniform(0.75, 1.15)
            col = (int(70 * shade), int(128 * shade), int(42 * shade), 255)
            tip = (w / 2 + side * ln, y - ln * 0.75)
            d.polygon([(w / 2, y + 7), tip, (w / 2, y - 7)], fill=col)
    d.line([(w / 2, h), (w / 2, 20)], fill=(150, 140, 70, 255), width=7)
    img.save(os.path.join(tex_dir(), "palm.png"))


def icon():
    s = 432
    img = Image.new("RGB", (s, s))
    d = ImageDraw.Draw(img)
    for y in range(s):
        k = y / s
        d.line([(0, y), (s, y)], fill=(int(20 + 230 * k ** 2), int(40 + 100 * k), int(90 + 20 * (1 - k))))
    d.ellipse([130, 140, 300, 310], fill=(255, 196, 92))
    for x, hh, ww in [(30, 170, 56), (90, 240, 48), (280, 210, 52), (338, 150, 66)]:
        d.rectangle([x, 310 - hh, x + ww, 310], fill=(12, 24, 44))
        for wy in range(310 - hh + 12, 300, 24):
            for wx in range(x + 9, x + ww - 9, 16):
                if random.random() < 0.6:
                    d.rectangle([wx, wy, wx + 7, wy + 10], fill=(255, 214, 120))
    d.rectangle([0, 310, s, s], fill=(14, 108, 128))
    for i in range(12):
        y = 322 + i * 9
        d.line([(216 - 90 + i * 6, y), (216 + 90 - i * 6, y)], fill=(255, 200, 110), width=4)
    img.resize((192, 192), Image.LANCZOS).save(os.path.join(ROOT, "icon.png"))


engine(); ambience(); effects(); music()
leaves("leaves", (66, 112, 38))
leaves("leaves_orange", (48, 98, 36))
palm(); icon()
print("generated")
