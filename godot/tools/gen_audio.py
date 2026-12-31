#!/usr/bin/env python3
"""Original soundtrack + SFX synthesis (numpy), encoded to OGG Vorbis."""
import os, subprocess, tempfile, wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 32000
rng = np.random.RandomState(5)


def save(name, data, q=2):
    path = f"{ROOT}/assets/audio/{name}.ogg"
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = data / max(1.0, np.abs(data).max() / 0.92)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as t:
        with wave.open(t.name, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((data * 32767).astype(np.int16).tobytes())
    subprocess.run(["oggenc", "-Q", "-q", str(q), "-o", path, t.name], check=True)
    os.unlink(t.name)


def tt(d):
    return np.arange(int(d * SR)) / SR


def env(n, a=0.01, r=0.1):
    e = np.ones(n)
    na, nr = min(n, int(a * SR)), min(n, int(r * SR))
    e[:na] *= np.linspace(0, 1, na)
    e[n - nr:] *= np.linspace(1, 0, nr)
    return e


def hz(m):
    return 440 * 2 ** ((m - 69) / 12)


def pluck(f, d, bright=0.5):
    """Karplus-Strong string (santur / tar colour)."""
    n = int(d * SR); p = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, p)
    buf = buf * bright + np.convolve(buf, np.ones(4) / 4, "same") * (1 - bright)
    out = np.empty(n)
    for start in range(0, n, p):
        out[start:start + p] = buf[: n - start]
        buf = 0.996 * 0.5 * (buf + np.roll(buf, -1))
    return out * env(n, 0.002, 0.05)


def flute(f, d):
    t = tt(d)
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t * 3, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    s = np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.08 * np.sin(3 * ph)
    breath = np.convolve(rng.uniform(-1, 1, len(t)), np.ones(8) / 8, "same") * 0.15
    return (s + breath) * env(len(t), 0.09, 0.25)


def pad(f, d):
    t = tt(d)
    s = sum(np.sin(2 * np.pi * f * dt * t + k) + 0.3 * np.sin(4 * np.pi * f * dt * t) for k, dt in enumerate((0.996, 1.0, 1.005)))
    return s / 3 * env(len(t), d * 0.3, d * 0.35)


def bell(f, d):
    t = tt(d)
    return sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * k) for r, a, k in ((1, 1, 3), (2.76, 0.5, 5), (5.4, 0.25, 9))) * env(len(t), 0.002, 0.05)


def drum(kind):
    if kind == "kick":
        t = tt(0.32)
        return np.sin(2 * np.pi * np.cumsum(45 + 90 * np.exp(-t * 28)) / SR) * np.exp(-t * 11)
    if kind == "tom":
        t = tt(0.22)
        return (np.sin(2 * np.pi * np.cumsum(120 + 60 * np.exp(-t * 30)) / SR) + 0.2 * rng.uniform(-1, 1, len(t))) * np.exp(-t * 18)
    t = tt(0.08)
    n = rng.uniform(-1, 1, len(t))
    return np.diff(n, prepend=0) * np.exp(-t * 60) * 0.6


def place(mix, s, at, gain):
    i = int(at * SR) % len(mix)
    n = min(len(s), len(mix))
    end = i + n
    if end <= len(mix):
        mix[i:end] += s[:n] * gain
    else:  # wrap tails so the loop is seamless
        k = len(mix) - i
        mix[i:] += s[:k] * gain
        mix[:n - k] += s[k:n] * gain


SCALES = {
    "shur": [0, 1, 3, 5, 7, 8, 10], "homayun": [0, 1, 4, 5, 7, 8, 10], "esfahan": [0, 2, 3, 5, 7, 8, 11],
    "mahur": [0, 2, 4, 5, 7, 9, 11], "nava": [0, 2, 3, 5, 7, 9, 10], "dark": [0, 1, 3, 5, 6, 8, 10],
}


def song(name, root, scale, bpm, lead, drums, seed, bars=16):
    r = np.random.RandomState(seed)
    beat = 60 / bpm
    total = bars * 4 * beat
    mix = np.zeros(int(total * SR))
    sc = SCALES[scale]
    deg = lambda i: root + 12 * (i // 7) + sc[i % 7]
    prog = [0, 0, 3, 0, 5, 3, 1, 0]
    motif = [r.randint(0, 8) for _ in range(8)]
    for b in range(bars):
        ch = prog[b % len(prog)]
        t0 = b * 4 * beat
        for k in (0, 2, 4):
            place(mix, pad(hz(deg(ch + k)), 4.4 * beat), t0, 0.07)
        for q in range(4):
            if q % 2 == 0 or drums > 1:
                place(mix, pluck(hz(deg(ch) - 12), beat * 1.3, 0.2), t0 + q * beat, 0.23 if q == 0 else 0.15)
        for e in range(8):
            if r.rand() < (0.5 if drums < 2 else 0.8):
                place(mix, pluck(hz(deg(ch + [0, 2, 4, 7, 4, 2, 4, 6][e])), beat, 0.75), t0 + e * beat / 2, 0.11)
        if b >= 2 and (b // 4) % 2 == 0 or b % 8 >= 6:
            pos = 0.0
            while pos < 4:
                L = r.choice([0.5, 1, 1, 1.5, 2])
                L = min(L, 4 - pos)
                note = deg(7 + ch + motif[int(pos * 2) % 8] - 3 + (r.randint(-1, 2)))
                if lead == "flute":
                    place(mix, flute(hz(note), L * beat), t0 + pos * beat, 0.12)
                elif lead == "bell":
                    place(mix, bell(hz(note + 12), L * beat * 2), t0 + pos * beat, 0.09)
                else:  # santur tremolo
                    for i in range(int(L * 4)):
                        place(mix, pluck(hz(note), beat * 0.6, 0.9), t0 + (pos + i / 4) * beat, 0.12 if i == 0 else 0.06)
                pos += L
        if drums:
            for q in range(4):
                if q in (0, 2):
                    place(mix, drum("kick"), t0 + q * beat, 0.32 if drums > 1 else 0.2)
                else:
                    place(mix, drum("tom"), t0 + q * beat, 0.12 * drums)
                place(mix, drum("hat"), t0 + (q + 0.5) * beat, 0.10)
                if drums > 1:
                    place(mix, drum("tom"), t0 + (q + 0.75) * beat, 0.10)
    # simple room reverb (circular so loops stay seamless)
    wet = mix.copy()
    for d, g in ((0.043, 0.3), (0.071, 0.24), (0.113, 0.18), (0.197, 0.12)):
        wet += np.roll(mix, int(d * SR)) * g
    save(f"music/{name}", wet * 0.85, 2)


def lp(x, n):
    k = np.ones(n) / n
    return np.convolve(np.concatenate([x[-n:], x, x[:n]]), k, "same")[n:-n]


def ambience():
    d = 12; t = tt(d); n = len(t)
    noise = lambda: rng.uniform(-1, 1, n)
    wind = lp(noise(), 60) * (2.2 + 1.5 * np.sin(2 * np.pi * t / 6)) * 0.6
    save("amb/wind", wind, 1)
    rain = np.diff(noise(), prepend=0) * 0.1 + lp(noise(), 8) * 0.25
    for _ in range(400):
        place(rain, bell(rng.uniform(900, 2600), 0.04), rng.uniform(0, d), rng.uniform(0.01, 0.06))
    save("amb/rain", rain, 1)
    fire = lp(noise(), 120) * 2.5
    for _ in range(220):
        c = rng.uniform(-1, 1, 120) * np.linspace(1, 0, 120) ** 3
        place(fire, c, rng.uniform(0, d), rng.uniform(0.05, 0.35))
    save("amb/fire", fire, 1)
    night = lp(noise(), 90) * 1.2
    for i in range(40):
        f = rng.choice([4200, 4600, 3900])
        u = tt(0.25)
        place(night, np.sin(2 * np.pi * f * u) * (np.sin(2 * np.pi * 28 * u) > 0) * env(len(u), .02, .05), rng.uniform(0, d), 0.025)
    for i in range(3):
        place(night, flute(rng.choice([330, 392]), 0.9), i * 4 + 1.3, 0.05)
    save("amb/night", night, 1)


def sfx():
    def sweep(f0, f1, d, k=8.0, wave_="sin"):
        t = tt(d)
        ph = 2 * np.pi * np.cumsum(np.linspace(f0, f1, len(t))) / SR
        s = np.sin(ph) if wave_ == "sin" else np.sign(np.sin(ph)) * 0.4
        return s * np.exp(-t * k) * env(len(t), 0.004, 0.02)
    def nz(d, k, n=1):
        t = tt(d)
        x = rng.uniform(-1, 1, len(t))
        if n > 1:
            x = lp(x, n) * np.sqrt(n)
        return x * np.exp(-t * k) * env(len(t), 0.004, 0.02)
    def seq(notes, step, fn=bell, g=0.5):
        out = np.zeros(int((len(notes) * step + 0.5) * SR))
        for i, m in enumerate(notes):
            s = fn(hz(m), 0.5)
            a = int(i * step * SR)
            out[a:a + len(s)] += s[: len(out) - a] * g
        return out
    j = sweep(260, 620, 0.14, 14) * 0.5; j[: int(0.1 * SR)] += nz(0.1, 30, 4) * 0.25
    save("sfx/jump", j)
    save("sfx/double", sweep(420, 980, 0.18, 10) * 0.4 + 0.3 * np.pad(bell(1320, 0.18), (0, 0))[: int(0.18 * SR)])
    save("sfx/walljump", sweep(200, 700, 0.14, 16) * 0.5 + nz(0.14, 30, 3) * 0.3)
    save("sfx/land", nz(0.16, 28, 14) * 0.8 + sweep(130, 60, 0.16, 22))
    save("sfx/step", nz(0.06, 70, 10) * 0.45)
    save("sfx/dash", nz(0.3, 9, 3) * np.sin(np.linspace(0, np.pi, int(0.3 * SR))) * 0.9)
    save("sfx/slide", nz(0.4, 6, 8) * 0.5)
    save("sfx/slash", nz(0.18, 18) * 0.35 + sweep(1500, 500, 0.18, 16) * 0.35)
    save("sfx/hit", sweep(500, 100, 0.2, 12, "sq") + nz(0.2, 20, 4) * 0.4)
    save("sfx/enemy_fade", seq([76, 79, 83, 88], 0.04, bell, 0.28))
    save("sfx/hurt", sweep(320, 90, 0.35, 7, "sq"))
    save("sfx/die", seq([72, 67, 63, 55], 0.1, flute, 0.3))
    save("sfx/coin", seq([88, 95], 0.05, bell, 0.3))
    save("sfx/key", seq([79, 83, 86, 91], 0.07))
    save("sfx/lever", nz(0.12, 40, 5) + np.pad(sweep(180, 90, 0.1, 20), (0, int(0.02 * SR))))
    save("sfx/door", lp(rng.uniform(-1, 1, int(0.8 * SR)), 40) * env(int(0.8 * SR), 0.1, 0.3) * 4 + sweep(70, 110, 0.8, 2) * 0.5)
    save("sfx/checkpoint", seq([72, 76, 79, 84, 88], 0.08))
    save("sfx/bounce", sweep(150, 900, 0.3, 7) * 0.7)
    save("sfx/crumble", nz(0.5, 7, 12) * 0.9)
    save("sfx/shield", seq([67, 74, 79, 86], 0.03, bell, 0.3))
    save("sfx/time", sweep(900, 150, 0.7, 3) * 0.4 + seq([60], 0.2)[: int(0.7 * SR)])
    save("sfx/win", seq([72, 76, 79, 84, 79, 84, 88, 91], 0.12, bell, 0.35))
    save("sfx/ui", seq([84], 0.02, pluck, 0.5)[: int(0.15 * SR)] * env(int(0.15 * SR), 0.002, 0.1))
    save("sfx/buy", seq([76, 81, 88], 0.07))
    save("sfx/boss_roar", sweep(110, 45, 1.1, 2, "sq") + nz(1.1, 3, 20) * 0.8)
    save("sfx/shoot", sweep(900, 300, 0.2, 13) * 0.4)
    save("sfx/boom", nz(0.6, 7, 25) + sweep(90, 35, 0.6, 6))


if __name__ == "__main__":
    specs = [("menu", 62, "esfahan", 76, "santur", 0), ("boss", 50, "homayun", 138, "santur", 2),
             ("w01", 57, "nava", 84, "flute", 0), ("w02", 55, "homayun", 92, "santur", 1), ("w03", 64, "esfahan", 78, "bell", 0),
             ("w04", 52, "homayun", 112, "santur", 2), ("w05", 57, "shur", 72, "flute", 1), ("w06", 50, "dark", 80, "bell", 1),
             ("w07", 49, "dark", 96, "santur", 1), ("w08", 62, "mahur", 100, "flute", 1), ("w09", 53, "shur", 70, "bell", 0),
             ("w10", 57, "esfahan", 118, "santur", 2)]
    for i, (n, root, sc, bpm, lead, dr) in enumerate(specs):
        song(n, root, sc, bpm, lead, dr, 100 + i)
    ambience()
    sfx()
    print("audio ok")
