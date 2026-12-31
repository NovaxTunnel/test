#!/usr/bin/env python3
"""Original art pipeline: anti-aliased SDF rasterizer + value noise -> one texture atlas + parallax layers."""
import json, math, os, random, struct, zlib
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f"{ROOT}/assets/gfx"
os.makedirs(OUT, exist_ok=True)


def save_png(path, rgba):
    img = (np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w, _ = img.shape
    raw = b"".join(b"\x00" + img[y].tobytes() for y in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def C(h, a=1.0):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)] + [a])


def mix(a, b, t):
    return a * (1 - t) + b * t


def noise(w, h, cell, seed, tile_x=True):
    r = np.random.RandomState(seed)
    gw, gh = max(1, int(math.ceil(w / cell))), int(math.ceil(h / cell)) + 2
    g = r.rand(gh, gw + 1)
    if tile_x:
        g[:, -1] = g[:, 0]
    xs = np.linspace(0, gw, w, endpoint=False)
    ys = np.arange(h) / cell
    xi, yi = xs.astype(int), ys.astype(int)
    fx, fy = xs - xi, ys - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = g[yi][:, xi] * (1 - fx) + g[yi][:, xi + 1] * fx
    b = g[yi + 1][:, xi] * (1 - fx) + g[yi + 1][:, xi + 1] * fx
    return a * (1 - fy[:, None]) + b * fy[:, None]


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.p = np.zeros((h, w, 4))
        self.y, self.x = np.mgrid[0:h, 0:w] + 0.5

    def _box(self, x0, y0, x1, y1, pad):
        x0, y0 = max(0, int(x0 - pad)), max(0, int(y0 - pad))
        x1, y1 = min(self.w, int(x1 + pad) + 1), min(self.h, int(y1 + pad) + 1)
        return (slice(y0, max(y0, y1)), slice(x0, max(x0, x1)))

    def blend(self, sl, cov, col, col2=None, gy=None):
        if cov.size == 0:
            return
        if col2 is not None:
            ys = self.y[sl]
            t = np.clip((ys - gy[0]) / max(1, gy[1] - gy[0]), 0, 1)[..., None]
            color = col * (1 - t) + col2 * t
        else:
            color = np.broadcast_to(col, cov.shape + (4,))
        a = (cov * color[..., 3])[..., None]
        dst = self.p[sl]
        oa = a + dst[..., 3:4] * (1 - a)
        rgb = (color[..., :3] * a + dst[..., :3] * dst[..., 3:4] * (1 - a)) / np.maximum(oa, 1e-6)
        self.p[sl] = np.concatenate([rgb, oa], axis=2)

    def circle(self, cx, cy, r, col, soft=1.0, col2=None):
        sl = self._box(cx - r, cy - r, cx + r, cy + r, soft + 1)
        d = np.hypot(self.x[sl] - cx, self.y[sl] - cy) - r
        self.blend(sl, np.clip(0.5 - d / soft, 0, 1), col, col2, (cy - r, cy + r))

    def glow(self, cx, cy, r, col, power=2.0):
        sl = self._box(cx - r, cy - r, cx + r, cy + r, 1)
        d = np.hypot(self.x[sl] - cx, self.y[sl] - cy) / r
        self.blend(sl, np.clip(1 - d, 0, 1) ** power, col)

    def line(self, x0, y0, x1, y1, r0, col, r1=None, col2=None):
        r1 = r0 if r1 is None else r1
        m = max(r0, r1)
        sl = self._box(min(x0, x1) - m, min(y0, y1) - m, max(x0, x1) + m, max(y0, y1) + m, 2)
        px, py = self.x[sl] - x0, self.y[sl] - y0
        dx, dy = x1 - x0, y1 - y0
        t = np.clip((px * dx + py * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
        d = np.hypot(px - dx * t, py - dy * t) - (r0 + (r1 - r0) * t)
        self.blend(sl, np.clip(0.5 - d, 0, 1), col, col2, (min(y0, y1) - m, max(y0, y1) + m))

    def poly(self, pts, col, col2=None, soft=1.0):
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
        sl = self._box(min(xs), min(ys), max(xs), max(ys), 2)
        X, Y = self.x[sl], self.y[sl]
        d = np.full(X.shape, 1e9); inside = np.zeros(X.shape, bool)
        for i in range(len(pts)):
            ax, ay = pts[i]; bx, by = pts[(i + 1) % len(pts)]
            dx, dy = bx - ax, by - ay
            t = np.clip(((X - ax) * dx + (Y - ay) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
            d = np.minimum(d, np.hypot(X - ax - dx * t, Y - ay - dy * t))
            if dy != 0:
                cross = ((ay > Y) != (by > Y)) & (X < ax + dx * (Y - ay) / dy)
                inside ^= cross
        sd = np.where(inside, -d, d)
        self.blend(sl, np.clip(0.5 - sd / soft, 0, 1), col, col2, (min(ys), max(ys)))

    def rect(self, x, y, w, h, col, col2=None):
        self.poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], col, col2)

    def texture(self, seed, cell, amt):
        n = noise(self.w, self.h, cell, seed) - 0.5
        n += (noise(self.w, self.h, max(2, cell / 3), seed + 7) - 0.5) * 0.5
        self.p[..., :3] = np.clip(self.p[..., :3] * (1 + n[..., None] * amt), 0, 1)

    def rim(self, col, dx=-3, dy=-3):
        a = self.p[..., 3]
        shifted = np.zeros_like(a)
        ay, ax = abs(dy), abs(dx)
        src = a[ay if dy < 0 else 0:self.h - (0 if dy < 0 else ay), ax if dx < 0 else 0:self.w - (0 if dx < 0 else ax)]
        shifted[0 if dy < 0 else ay:(self.h - ay) if dy < 0 else self.h, 0 if dx < 0 else ax:(self.w - ax) if dx < 0 else self.w] = src
        # pixels that are solid but whose neighbour towards the light is empty
        lit = np.zeros_like(a)
        lit = np.clip(a - np.roll(np.roll(a, -dy, axis=0), -dx, axis=1), 0, 1)
        lit[:max(0, -dy)] = lit[:max(0, -dy)]
        k = (lit * col[3])[..., None]
        self.p[..., :3] = self.p[..., :3] * (1 - k) + col[:3] * k


# world palette: body dark, body light, surface, accent, silhouette mid, silhouette far
PAL = [
    ("101d1a", "243b32", "6fbf5a", "b8ff9a", "17362f", "3f6e66", "grass"),
    ("2a1a12", "5a3b25", "d9a35b", "ffd98a", "3a2418", "8a5a3c", "brick"),
    ("142236", "2e4a6b", "e8f6ff", "9fe8ff", "1d3553", "4d74a0", "snow"),
    ("1a0c0c", "3d1c16", "ff7a2a", "ffc04d", "2a0f0d", "6b2418", "ember"),
    ("17161f", "34323f", "8d8a9c", "ffd27a", "23212e", "55506a", "brick"),
    ("0d0a1a", "241b3d", "7a5cff", "66ffe0", "160f2b", "332660", "grass"),
    ("120a14", "2b1a30", "a0325a", "ff5c7a", "1c0e22", "4a2445", "brick"),
    ("1c2c48", "3f5f88", "8fe0a8", "fff0b0", "3a5c88", "7fa8d0", "grass"),
    ("1f1c17", "4a4334", "c9b98f", "8ff0d8", "342f25", "7a705a", "brick"),
    ("120e26", "2d2258", "ffd36b", "fff1c0", "1f1644", "4c3a86", "snow"),
]
ATLAS_W = 2048
atlas = Canvas(2048, 2048)
regions = {}
cur = [2, 2, 0]


def put(name, c):
    x, y, rowh = cur
    if x + c.w + 2 > ATLAS_W:
        x, y, rowh = 2, y + rowh + 3, 0
    assert y + c.h < 2048, "atlas full at " + name
    atlas.p[y:y + c.h, x:x + c.w] = c.p
    regions[name] = [x, y, c.w, c.h]
    cur[0], cur[1], cur[2] = x + c.w + 3, y, max(rowh, c.h)


def tiles():
    for w, (dark, light, surf, acc, _, _, style) in enumerate(PAL):
        for v in range(3):
            c = Canvas(96, 96)
            c.rect(0, 0, 96, 96, C(dark))
            r = random.Random(w * 10 + v)
            if style == "brick":
                for row in range(3):
                    off = (row % 2) * 24 + v * 7
                    for k in range(-1, 3):
                        bx = k * 48 + off
                        c.rect(bx + 2, row * 32 + 2, 44, 28, mix(C(light), C(dark), r.uniform(0.25, 0.6)), C(dark))
                        c.line(bx + 4, row * 32 + 4, bx + 42, row * 32 + 4, 1.0, C(light, 0.7))
            else:
                for _ in range(9):
                    cx, cy, rr = r.uniform(12, 84), r.uniform(12, 84), r.uniform(7, 17)
                    pts = [(cx + math.cos(a) * rr * r.uniform(.7, 1.2), cy + math.sin(a) * rr * r.uniform(.6, 1.0)) for a in np.linspace(0, 6.28, 8)[:-1]]
                    c.poly(pts, mix(C(light), C(dark), r.uniform(0.3, 0.7)), C(dark))
            c.texture(w * 31 + v, 16, 0.45)
            put(f"fill{w}_{v}", c)
        for v in range(3):
            c = Canvas(96, 40)
            r = random.Random(w * 100 + v)
            if style == "grass":
                c.rect(0, 14, 96, 12, C(surf), C(light, 0))
                c.rect(0, 14, 96, 5, mix(C(surf), C("ffffff"), .15))
                for k in range(34):
                    x = r.uniform(2, 94)
                    c.line(x, 17, x + r.uniform(-6, 6), r.uniform(1, 13), 2.2, mix(C(surf), C(acc), r.random() * .6), 0.2)
            elif style == "snow":
                c.rect(0, 12, 96, 12, C(surf), C(light, 0))
                for k in range(9):
                    c.circle(6 + k * 11 + r.uniform(-3, 3), 15 + r.uniform(-2, 1), r.uniform(5, 9), C(surf))
                if w == 2:
                    for k in range(4):
                        x = r.uniform(8, 88)
                        c.poly([(x - 3, 20), (x + 3, 20), (x, 36)], C("bfe9ff", .85))
            elif style == "ember":
                c.rect(0, 14, 96, 8, C(light), C(dark))
                for k in range(7):
                    x = r.uniform(0, 96)
                    c.line(x, 16, x + r.uniform(-12, 12), 30, 1.4, C(surf, .85), 0.3)
                c.rect(0, 13, 96, 3, C(surf))
            else:
                c.rect(0, 12, 96, 12, mix(C(surf), C(light), .3), C(light))
                c.rect(0, 12, 96, 3, mix(C(surf), C("ffffff"), .3))
                for k in range(3):
                    c.line(16 + k * 32 + v * 4, 15, 16 + k * 32 + v * 4, 24, 1.0, C(dark, .8))
                c.rect(0, 24, 96, 3, C(dark, .6))
            c.texture(w * 57 + v, 10, 0.3)
            put(f"top{w}_{v}", c)
        c = Canvas(96, 36)
        c.rect(0, 2, 96, 16, C(light), C(dark))
        c.rect(0, 2, 96, 5, C(surf))
        for k in range(4):
            c.poly([(k * 24 + 4, 17), (k * 24 + 20, 17), (k * 24 + 12, 32)], C(dark, .9))
        c.texture(w + 400, 9, 0.35)
        put(f"plat{w}", c)


def deco():
    for w, (dark, light, surf, acc, mid, _, style) in enumerate(PAL):
        r = random.Random(w + 900)
        for k in range(6):
            c = Canvas(112, 128)
            base = 126
            if k < 2:  # tufts / shards
                for i in range(16):
                    x = 56 + r.uniform(-34, 34)
                    if style in ("snow", "ember"):
                        c.poly([(x - 6, base), (x + 6, base), (x + r.uniform(-12, 12), base - r.uniform(20, 60))], C(light), C(dark))
                    else:
                        c.line(x, base, x + r.uniform(-18, 18), base - r.uniform(16, 56), 3.0, C(light), 0.2, C(dark))
                c.rim(C(surf, .8), -1, -2)
            elif k == 2:  # lantern
                c.line(56, base, 56, 54, 4, C(dark))
                c.glow(56, 42, 40, C(acc, .55))
                c.poly([(42, 30), (70, 30), (64, 56), (48, 56)], C(acc), C(surf))
                c.poly([(38, 32), (56, 18), (74, 32)], C(dark))
                c.rect(46, 55, 20, 5, C(dark))
            elif k == 3:  # mushrooms / crystals
                for i in range(4):
                    x = 28 + i * 18 + r.uniform(-4, 4)
                    hh = r.uniform(22, 62)
                    if w in (2, 3, 9):
                        c.poly([(x - 8, base), (x - 5, base - hh), (x, base - hh - 14), (x + 6, base - hh), (x + 9, base)], C(acc, .9), C(mid))
                    else:
                        c.line(x, base, x, base - hh, 3, C(light))
                        c.glow(x, base - hh, 18, C(acc, .5))
                        c.poly([(x - 13, base - hh + 3), (x - 8, base - hh - 8), (x, base - hh - 12), (x + 8, base - hh - 8), (x + 13, base - hh + 3)], C(acc), C(surf))
            elif k == 4:  # rock cluster
                for i in range(4):
                    x, rr = 30 + i * 17, r.uniform(14, 28)
                    c.poly([(x - rr, base), (x - rr * .6, base - rr), (x + rr * .2, base - rr * 1.25), (x + rr * .8, base - rr * .6), (x + rr, base)], C(light), C(dark))
                c.texture(k + w, 12, .4)
                c.rim(C(surf, .9), -2, -3)
            else:  # tall plant / broken pillar
                if style == "brick":
                    c.rect(40, 36, 30, 90, C(light), C(dark))
                    c.rect(34, 28, 42, 10, C(light))
                    for i in range(3):
                        c.line(46 + i * 9, 40, 46 + i * 9, 122, 1.3, C(dark))
                    c.poly([(34, 28), (50, 10), (58, 24), (66, 16), (76, 28)], C(light))
                    c.texture(w + 5, 10, .4)
                else:
                    rr = random.Random(w * 41 + 7)
                    c.line(56, base, 50, 74, 6.5, C(mid), 4.5)
                    for ex, ey in ((30, 50), (62, 30), (84, 62), (44, 34)):
                        c.line(50, 76, (50 + ex) / 2 + rr.uniform(-6, 6), (76 + ey) / 2, 3.4, C(mid), 2.4)
                        c.line((50 + ex) / 2, (76 + ey) / 2, ex, ey, 2.4, C(mid), 1.0)
                        for n in range(46):
                            a, d = rr.uniform(0, math.tau), rr.random() ** .6 * 21
                            x, y = ex + math.cos(a) * d, ey + math.sin(a) * d * .75
                            an = rr.uniform(-.9, .9)
                            c.line(x, y, x + math.cos(an) * 7, y + math.sin(an) * 7, 2.7, mix(C(light), C(surf), rr.random() * .55), .3)
                c.rim(C(surf, .7), -2, -2)
            put(f"deco{w}_{k}", c)


def props():
    c = Canvas(96, 96)
    for i in range(4):
        x = i * 24
        c.poly([(x + 1, 96), (x + 12, 46), (x + 23, 96)], C("f4f0ff"), C("4b4766"))
        c.line(x + 12, 50, x + 9, 90, 1.2, C("ffffff", .9))
    c.rect(0, 90, 96, 6, C("1b1826"))
    put("spike", c)
    for f in range(2):
        c = Canvas(96, 96)
        c.rect(0, 20, 96, 76, C("ff8a1f"), C("8a1500"))
        for i in range(5):
            c.circle(i * 24 + f * 12, 22, 13, C("ffb43b"))
        r = random.Random(f)
        for i in range(12):
            c.glow(r.uniform(10, 86), r.uniform(30, 80), r.uniform(8, 16), C("ffe27a", .8))
        put(f"lava{f}", c)
    c = Canvas(96, 96)
    for k, x in enumerate((30, 62)):
        for i in range(8):
            y = i * 12
            c.line(x + math.sin(i * .9 + k) * 6, y, x + math.sin((i + 1) * .9 + k) * 6, y + 12, 3.5, C("3f7a3a"))
            c.poly([(x + math.sin(i * .9 + k) * 6, y + 4), (x + (14 if (i + k) % 2 else -14), y), (x + (10 if (i + k) % 2 else -10), y + 10)], C("7fd35e"), C("2e6b33"))
    put("vine", c)
    c = Canvas(96, 96)
    c.rect(2, 2, 92, 34, C("b08a62"), C("4a3426"))
    for pts in ([(20, 2), (32, 20), (26, 36)], [(62, 2), (54, 18), (70, 36)], [(40, 12), (50, 22), (46, 36)]):
        for a, b in zip(pts, pts[1:]):
            c.line(*a, *b, 1.6, C("1d130d"))
    c.texture(3, 12, .4)
    put("crumble", c)
    for nm, col in (("phasea", "5fe6ff"), ("phaseb", "ff7ae0")):
        c = Canvas(96, 40)
        c.glow(48, 16, 52, C(col, .35), 1)
        c.rect(3, 4, 90, 22, C(col, .85), C(col, .25))
        c.rect(3, 4, 90, 4, C("ffffff", .9))
        for i in range(4):
            c.poly([(12 + i * 22, 15), (18 + i * 22, 9), (24 + i * 22, 15), (18 + i * 22, 21)], C("ffffff", .7))
        put(nm, c)
    c = Canvas(96, 48)
    c.rect(10, 26, 76, 20, C("3a2c55"), C("181026"))
    for i in range(3):
        c.line(20, 30 + i * 6, 76, 34 + i * 6, 1.6, C("c7b7ff", .8))
    c.glow(48, 14, 44, C("86ffcf", .7))
    c.poly([(8, 18), (20, 8), (76, 8), (88, 18), (80, 27), (16, 27)], C("a8ffd8"), C("2fbf8a"))
    put("bounce", c)
    c = Canvas(96, 96)
    c.rect(0, 0, 96, 96, C("bfeeff"), C("3f7fb8"))
    for i in range(5):
        c.line(i * 24 - 10, 90, i * 24 + 30, 20, 2.0, C("ffffff", .45))
    c.rect(0, 0, 96, 8, C("ffffff"))
    c.texture(8, 24, .2)
    put("ice", c)
    for nm, col in (("door", "c8873a"), ("gate", "6aa7c8")):
        c = Canvas(96, 96)
        c.rect(8, 0, 80, 96, C("2a1d16"))
        for i in range(3):
            c.rect(14 + i * 24, 0, 20, 96, C(col), C("3b2a1c"))
            c.line(17 + i * 24, 0, 17 + i * 24, 96, 1.2, C("fff0c8", .5))
        c.rect(8, 40, 80, 14, C("1a120d"))
        c.glow(48, 47, 16, C("fff3a0", .9))
        c.circle(48, 47, 5, C("fff8d0"))
        put(nm, c)
    c = Canvas(288, 56)
    c.poly([(4, 6), (284, 6), (270, 30), (18, 30)], C("8d7b68"), C("352a26"))
    c.rect(2, 3, 284, 7, C("e8c987"))
    for i in range(8):
        c.circle(24 + i * 34, 19, 4, C("ffd978"))
    for x in (60, 144, 228):
        c.glow(x, 40, 20, C("7fe8ff", .9))
        c.poly([(x - 12, 30), (x + 12, 30), (x, 46)], C("9ff0ff"))
    c.texture(12, 18, .25)
    put("mover", c)
    c = Canvas(96, 96)
    for i in range(10):
        a = i * math.tau / 10
        c.poly([(48 + math.cos(a - .22) * 30, 48 + math.sin(a - .22) * 30), (48 + math.cos(a + .25) * 46, 48 + math.sin(a + .25) * 46),
                (48 + math.cos(a + .28) * 30, 48 + math.sin(a + .28) * 30)], C("e9e6ff"), C("8b86b0"))
    c.circle(48, 48, 33, C("aaa6c8"), col2=C("3c385a"))
    c.circle(48, 48, 19, C("221d38"))
    c.glow(48, 48, 18, C("ff6b9a"))
    put("saw", c)
    c = Canvas(96, 96)
    c.glow(48, 48, 48, C("c58cff", .7))
    c.circle(48, 48, 25, C("e6c9ff"), col2=C("4a1f7a"))
    c.circle(40, 39, 8, C("ffffff", .8), soft=8)
    put("orb", c)
    c = Canvas(192, 192)
    c.rect(8, 8, 176, 150, C("7a6e66"), C("2b2528"))
    for i in range(4):
        c.poly([(8 + i * 44, 156), (52 + i * 44, 156), (30 + i * 44, 190)], C("cfc6c0"), C("4b4246"))
    c.rect(20, 20, 152, 120, C("4c424a"), C("2e272e"))
    for x in (66, 126):
        c.glow(x, 76, 30, C("ff5a3c", .9)); c.poly([(x - 16, 70), (x + 16, 80), (x - 12, 86)] if x < 96 else [(x + 16, 70), (x - 16, 80), (x + 12, 86)], C("ffd2a0"))
    c.texture(21, 22, .4)
    put("crusher", c)
    c = Canvas(64, 64)
    c.circle(32, 32, 20, C("7a6a90"), col2=C("241b33")); c.glow(32, 32, 16, C("ff7090"))
    put("emitter", c)
    c = Canvas(64, 64)
    c.glow(32, 32, 32, C("fff0a0", .7)); c.circle(22, 32, 11, C("ffd34d"), col2=C("c98a12")); c.circle(22, 32, 4, C("5a3b00"))
    c.line(32, 32, 56, 32, 4, C("ffd34d")); c.line(48, 32, 48, 44, 3.5, C("e0a528")); c.line(55, 32, 55, 41, 3.5, C("e0a528"))
    put("key", c)
    for on in (0, 1):
        c = Canvas(64, 64)
        c.rect(14, 46, 36, 14, C("4a3c55"), C("1f1828"))
        x = 48 if on else 16
        c.line(32, 48, x, 16, 4, C("c9b7a0"))
        c.glow(x, 16, 16, C("7dffb0" if on else "ff8a6a")); c.circle(x, 16, 7, C("d9ffe8" if on else "ffd0c0"))
        put(f"lever{on}", c)
    for f in range(4):
        c = Canvas(48, 48)
        sx = [1.0, 0.7, 0.3, 0.7][f]
        c.glow(24, 24, 23, C("8ff6ff", .55))
        c.poly([(24, 7), (24 + 12 * sx, 24), (24, 41), (24 - 12 * sx, 24)], C("eaffff"), C("2fb6d8"))
        c.line(24, 11, 24 - 6 * sx, 24, 1.2, C("ffffff"))
        put(f"coin{f}", c)
    c = Canvas(64, 64)
    c.glow(32, 32, 31, C("ffe6a0", .7)); c.rect(17, 14, 30, 36, C("fff1cf"), C("d9b77a"))
    c.line(14, 14, 50, 14, 5, C("8a4b2a")); c.line(14, 50, 50, 50, 5, C("8a4b2a"))
    for i in range(4):
        c.line(22, 23 + i * 6, 42, 23 + i * 6, 1.1, C("7a5a3a"))
    put("scroll", c)
    c = Canvas(64, 64)
    c.glow(32, 32, 32, C("ff9ae8", .8)); c.poly([(32, 6), (41, 24), (58, 32), (41, 40), (32, 58), (23, 40), (6, 32), (23, 24)], C("fff0fb"), C("ff4fc0"))
    put("relic", c)
    for on in (0, 1):
        c = Canvas(64, 128)
        c.line(32, 126, 32, 40, 4, C("2b2236"))
        c.rect(18, 118, 28, 10, C("40334f"))
        if on:
            c.glow(32, 30, 32, C("ffcf6a", .9))
        c.poly([(18, 20), (46, 20), (40, 48), (24, 48)], C("ffe39a" if on else "6b6480"), C("ff9a3a" if on else "3a3450"))
        c.poly([(12, 22), (32, 6), (52, 22)], C("2b2236"))
        put(f"check{on}", c)
    c = Canvas(144, 176)
    c.glow(72, 92, 76, C("fff0b0", .6))
    c.poly([(20, 176), (20, 70), (40, 34), (72, 18), (104, 34), (124, 70), (124, 176), (106, 176), (106, 76), (92, 52), (72, 42), (52, 52), (38, 76), (38, 176)], C("6a5a7e"), C("2a2138"))
    c.poly([(38, 176), (38, 76), (52, 52), (72, 42), (92, 52), (106, 76), (106, 176)], C("fff6cf", .95), C("ffb04a", .75))
    c.circle(72, 24, 7, C("fff3a0"))
    c.rim(C("ffd9a0", .7), -2, -2)
    put("exit", c)
    c = Canvas(96, 128)  # sage npc
    c.glow(48, 60, 48, C("ffe2a0", .25))
    c.poly([(24, 126), (32, 62), (48, 50), (64, 62), (74, 126)], C("5a4a8a"), C("2a1f4a"))
    c.circle(48, 42, 17, C("f0c9a0"))
    c.poly([(34, 46), (62, 46), (48, 84)], C("f4f1ea"), C("bfb8c8"))
    c.poly([(16, 34), (48, 6), (80, 34)], C("8a6a3a"), C("5a4022"))
    c.line(78, 126, 78, 50, 3, C("7a5230")); c.glow(78, 44, 18, C("9fffe0")); c.circle(78, 44, 6, C("e0fff4"))
    c.circle(42, 39, 2, C("2a1a10")); c.circle(54, 39, 2, C("2a1a10"))
    put("sage", c)


def hero():
    body, edge, rim = C("2b2650"), C("100d22"), C("8fd8ff", .95)
    def limb(name, w, h, r0, r1, extra=None):
        c = Canvas(w, h)
        c.line(w / 2, r0 + 1, w / 2, h - r1 - 1, r0, body, r1, edge)
        if extra:
            extra(c)
        c.rim(rim, -2, -1)
        put(name, c)
    limb("h_uarm", 24, 46, 9, 7)
    limb("h_farm", 24, 46, 8, 6, lambda c: (c.rect(5, 24, 14, 10, C("6a5aa8")), c.circle(12, 40, 6, C("17132c"))))
    limb("h_thigh", 30, 50, 12, 8)
    limb("h_shin", 40, 52, 8, 6, lambda c: (c.rect(13, 28, 14, 12, C("5b4c96")), c.poly([(13, 40), (27, 40), (38, 50), (13, 51)], edge)))
    c = Canvas(52, 66)
    c.poly([(10, 8), (42, 8), (47, 26), (38, 48), (42, 64), (10, 64), (15, 46), (6, 24)], body, edge)
    c.poly([(12, 10), (22, 10), (40, 44), (34, 50)], C("6a5aa8"))
    c.rect(13, 46, 28, 8, C("e0515f"), C("9a2440"))
    c.circle(27, 50, 4, C("ffd36b"))
    c.rim(rim, -2, -1)
    put("h_torso", c)
    c = Canvas(60, 60)
    c.circle(30, 31, 22, body, col2=edge)
    c.poly([(12, 18), (30, 4), (50, 14), (52, 24), (34, 14), (16, 30)], body)
    c.poly([(30, 24), (55, 27), (52, 37), (30, 36)], C("f2c7a4"))
    c.line(36, 29, 47, 30, 2.6, C("ffffff"))
    c.circle(45, 30, 2.6, C("34d8ff"))
    c.line(9, 24, 52, 21, 3.2, C("e0515f"))
    c.rim(rim, -2, -1)
    put("h_head", c)
    c = Canvas(24, 96)
    c.poly([(9, 30), (16, 30), (15, 80), (12, 94), (9, 80)], C("ffffff"), C("8fd0ff"))
    c.line(12, 34, 12, 80, 1.0, C("5aa0e0"))
    c.rect(4, 25, 17, 6, C("ffd36b"))
    c.rect(9, 6, 7, 20, C("3a2030"))
    put("h_blade", c)


def enemies():
    for f in range(2):
        k = f * 5
        c = Canvas(96, 96)  # crawler beetle-spirit
        for i, x in enumerate((24, 40, 58, 74)):
            c.line(x, 66, x + (k if i % 2 else -k) - 3, 92, 4, C("1a1026"))
        c.poly([(10, 70), (16, 44), (36, 28), (64, 30), (84, 48), (88, 70)], C("5b3a7a"), C("1e1232"))
        for x in (30, 48, 66):
            c.poly([(x - 7, 34), (x, 14 + f * 3), (x + 7, 34)], C("9a6ac8"))
        c.glow(74, 54, 14, C("ffdd55")); c.circle(74, 54, 4.5, C("fff7b0"))
        c.rim(C("d09cff", .9))
        put(f"e_crawler{f}", c)
        c = Canvas(96, 96)  # wisp
        c.glow(48, 46, 46, C("6fffd8", .5))
        c.poly([(28, 46), (34, 72 + k), (42, 62), (48, 88 - k), (56, 62), (64, 74 + k), (68, 46)], C("63e8c8", .85), C("1b8a8a", .2))
        c.circle(48, 44, 23, C("d8fff4"), col2=C("2bb8a8"))
        c.circle(40, 42, 5, C("103038")); c.circle(58, 42, 5, C("103038")); c.circle(41, 40, 1.6, C("ffffff")); c.circle(59, 40, 1.6, C("ffffff"))
        put(f"e_wisp{f}", c)
        c = Canvas(96, 112)  # totem shooter
        c.poly([(22, 110), (28, 40 + f * 3), (48, 26 + f * 3), (68, 40 + f * 3), (74, 110)], C("8a6a58"), C("32222c"))
        c.rect(16, 92, 64, 12, C("5a4048"))
        c.poly([(20, 44 + f * 3), (30, 16), (42, 34)], C("b08a68")); c.poly([(76, 44 + f * 3), (66, 16), (54, 34)], C("b08a68"))
        c.glow(48, 58, 22, C("ff7a4a", .9)); c.circle(48, 58, 8 + f * 2, C("ffe0b0"))
        c.texture(f + 30, 14, .35); c.rim(C("ffb080", .8))
        put(f"e_totem{f}", c)
        c = Canvas(96, 96)  # hopper
        sq = f * 10
        c.line(26, 76, 18, 92, 7, C("2a4a2a")); c.line(70, 76, 80, 92, 7, C("2a4a2a"))
        c.poly([(12, 74), (20, 46 + sq), (48, 30 + sq), (76, 46 + sq), (84, 74), (48, 86)], C("8ad86a"), C("23603a"))
        for x in (34, 62):
            c.circle(x, 50 + sq, 10, C("fff8d0")); c.circle(x + 2, 51 + sq, 4.5, C("201808"))
        c.line(36, 70, 60, 70, 2.4, C("123018")); c.rim(C("e0ffb0", .8))
        put(f"e_hopper{f}", c)
        c = Canvas(112, 80)  # bat
        wy = 8 if f == 0 else 56
        for s in (-1, 1):
            c.poly([(56, 36), (56 + s * 52, wy), (56 + s * 40, 42), (56 + s * 30, 34), (56 + s * 22, 50), (56 + s * 8, 48)], C("4a2a66"), C("1c0e2e"))
        c.circle(56, 40, 15, C("5e3a80"), col2=C("22102e"))
        c.poly([(44, 32), (46, 16), (54, 28)], C("5e3a80")); c.poly([(68, 32), (66, 16), (58, 28)], C("5e3a80"))
        c.glow(50, 38, 8, C("ff5577")); c.glow(62, 38, 8, C("ff5577")); c.circle(50, 38, 2.4, C("ffd0d8")); c.circle(62, 38, 2.4, C("ffd0d8"))
        c.rim(C("c890ff", .8))
        put(f"e_bat{f}", c)
        c = Canvas(96, 112)  # guardian with front shield (faces right)
        c.line(34, 80, 30 - k, 108, 8, C("2a2438")); c.line(54, 80, 58 + k, 108, 8, C("2a2438"))
        c.poly([(22, 84), (26, 36), (44, 24), (62, 36), (64, 84)], C("76688e"), C("2c2442"))
        c.circle(46, 24, 15, C("8a7aa6"), col2=C("352c4c"))
        c.poly([(34, 14), (30, 0), (44, 10)], C("d8c890")); c.glow(54, 24, 10, C("66e0ff")); c.line(48, 24, 60, 24, 2.4, C("d0fbff"))
        c.poly([(66, 30), (88, 38), (88, 82), (66, 96), (58, 62)], C("e0c27a"), C("6a4a22"))
        c.circle(73, 60, 7, C("7af0ff")); c.rim(C("cbb8ff", .8))
        put(f"e_guardian{f}", c)


def bosses():
    r = random.Random(77)
    for w, (dark, light, surf, acc, mid, far, _) in enumerate(PAL):
        c = Canvas(240, 240)
        cx, cy = 120, 122
        c.glow(cx, cy, 118, C(acc, .35))
        n = 4 + w % 5
        for i in range(n * 2):
            a = i * math.tau / (n * 2) + w * .3
            L = 112 if i % 2 == 0 else 88
            if w % 3 == 0:
                c.line(cx, cy, cx + math.cos(a) * L, cy + math.sin(a) * L, 13, C(mid), 1.5, C(dark))
            elif w % 3 == 1:
                c.poly([(cx + math.cos(a - .2) * 56, cy + math.sin(a - .2) * 56), (cx + math.cos(a) * L, cy + math.sin(a) * L), (cx + math.cos(a + .2) * 56, cy + math.sin(a + .2) * 56)], C(light), C(dark))
            else:
                c.circle(cx + math.cos(a) * (L - 18), cy + math.sin(a) * (L - 18), 13 + (i % 2) * 4, C(light), col2=C(dark))
        sides = 5 + w % 4
        c.poly([(cx + math.cos(i * math.tau / sides - 1.57) * 70, cy + math.sin(i * math.tau / sides - 1.57) * 70) for i in range(sides)], C(light), C(dark))
        c.poly([(cx + math.cos(i * math.tau / sides - 1.57) * 52, cy + math.sin(i * math.tau / sides - 1.57) * 52) for i in range(sides)], C(dark), C(mid))
        for s in (-1, 1):  # horns
            c.line(cx + s * 36, cy - 50, cx + s * (58 + w * 2), cy - 96, 11, C(surf), 1.0)
            c.glow(cx + s * 24, cy - 14, 22, C(acc))
            c.poly([(cx + s * 10, cy - 16), (cx + s * 38, cy - 26), (cx + s * 34, cy - 8)], C("ffffff"))
        c.glow(cx, cy + 24, 30, C(acc)); c.circle(cx, cy + 24, 11, C("ffffff"), soft=2)
        c.texture(w + 200, 20, .35)
        c.rim(C(acc, .9), -3, -3)
        put(f"boss{w}", c)


def fx_ui():
    c = Canvas(8, 8); c.rect(-2, -2, 12, 12, C("ffffff")); put("white", c)
    c = Canvas(64, 64); c.glow(32, 32, 32, C("ffffff"), 2.0); put("glow", c)
    c = Canvas(16, 16); c.circle(8, 8, 6, C("ffffff"), soft=3); put("dot", c)
    c = Canvas(32, 16); c.poly([(1, 8), (12, 2), (31, 8), (12, 14)], C("ffffff")); put("leaf", c)
    c = Canvas(6, 32); c.line(3, 2, 3, 30, 0.5, C("ffffff", 0), 2.0, C("ffffff", .9)); put("rain", c)
    c = Canvas(128, 128)
    for i in range(40):
        a = -1.2 + i * .06
        c.line(64 + math.cos(a) * 50, 64 + math.sin(a) * 50, 64 + math.cos(a + .06) * 50, 64 + math.sin(a + .06) * 50, max(.3, 10 * math.sin(i / 40 * math.pi)), C("cdf4ff", .85))
    put("slash", c)
    W = C("ffffff")
    def icon(name, fn):
        c = Canvas(96, 96); fn(c); put("i_" + name, c)
    icon("left", lambda c: c.poly([(26, 48), (62, 18), (62, 78)], W))
    icon("right", lambda c: c.poly([(70, 48), (34, 18), (34, 78)], W))
    icon("jump", lambda c: (c.poly([(48, 14), (78, 48), (18, 48)], W), c.poly([(48, 46), (78, 80), (18, 80)], C("ffffff", .6))))
    icon("dash", lambda c: (c.poly([(84, 48), (50, 22), (58, 48), (50, 74)], W), c.line(12, 36, 46, 36, 4, W), c.line(6, 48, 50, 48, 4, W), c.line(12, 60, 46, 60, 4, W)))
    icon("slash", lambda c: (c.line(22, 74, 74, 22, 6, W, 1), c.line(22, 56, 40, 74, 5, W), c.line(16, 80, 26, 70, 6, W)))
    icon("slide", lambda c: (c.poly([(48, 78), (20, 46), (76, 46)], W), c.rect(14, 16, 68, 12, C("ffffff", .7))))
    icon("shield", lambda c: (c.poly([(48, 10), (80, 22), (74, 62), (48, 86), (22, 62), (16, 22)], W), c.poly([(48, 24), (66, 32), (62, 58), (48, 70)], C("8ad8ff"))))
    icon("time", lambda c: (c.poly([(24, 14), (72, 14), (52, 48), (72, 82), (24, 82), (44, 48)], W), c.line(20, 14, 76, 14, 4, W), c.line(20, 82, 76, 82, 4, W)))
    icon("pause", lambda c: (c.rect(26, 20, 16, 56, W), c.rect(54, 20, 16, 56, W)))
    star = [(48 + math.cos(-1.5708 + i * math.pi / 5) * (44 if i % 2 == 0 else 19), 50 + math.sin(-1.5708 + i * math.pi / 5) * (44 if i % 2 == 0 else 19)) for i in range(10)]
    icon("star", lambda c: c.poly(star, W))
    icon("lock", lambda c: (c.circle(48, 34, 21, W), c.circle(48, 34, 11, C("000000", .55)), c.rect(20, 40, 56, 42, W), c.circle(48, 60, 7, C("333333"))))
    icon("heart", lambda c: (c.circle(32, 36, 20, C("ff6a86")), c.circle(64, 36, 20, C("ff6a86")), c.poly([(13, 44), (83, 44), (48, 84)], C("ff6a86"))))


def warp(c, amp, cell, seed):
    """Domain warp: turns smooth vector edges into ragged, organic ones (keeps horizontal tiling)."""
    dx = (noise(c.w, c.h, cell, seed) - 0.5) * 2 * amp
    dy = (noise(c.w, c.h, cell, seed + 9) - 0.5) * 2 * amp
    xx = np.mod((c.x - 0.5 + dx).round().astype(int), c.w)
    yy = np.clip((c.y - 0.5 + dy).round().astype(int), 0, c.h - 1)
    c.p = c.p[yy, xx]


def leaves(c, rr, cx, cy, rad, n, col):
    for _ in range(n):
        a, d = rr.uniform(0, math.tau), rr.random() ** 0.6 * rad
        x, y = cx + math.cos(a) * d * 1.35, cy + math.sin(a) * d * 0.7
        an = rr.uniform(-0.7, 0.7)
        c.line(x, y, x + math.cos(an) * 8, y + math.sin(an) * 8, 3.6, col, 0.4)


def branch(c, rr, x, y, ang, length, width, col, depth, leaf):
    ex, ey = x + math.cos(ang) * length, y + math.sin(ang) * length
    mx, my = (x + ex) / 2 + rr.uniform(-9, 9), (y + ey) / 2 + rr.uniform(-6, 6)
    c.line(x, y, mx, my, width, col, width * 0.8)
    c.line(mx, my, ex, ey, width * 0.8, col, width * 0.55)
    if depth <= 0:
        leaves(c, rr, ex, ey, leaf, int(leaf * 1.5), col)
        return
    for k in (-1, 1):
        branch(c, rr, ex, ey, ang + k * rr.uniform(0.35, 0.85), length * rr.uniform(0.62, 0.8), width * 0.55, col, depth - 1, leaf)


def ragged(rr, x0, y0, x1, y1, n, amp):
    return [(x0 + (x1 - x0) * i / n + rr.uniform(-amp, amp), y0 + (y1 - y0) * i / n + rr.uniform(-amp, amp)) for i in range(n)]


def outline(rr, pts, n=7, amp=5):
    out = []
    for i in range(len(pts)):
        out += ragged(rr, *pts[i], *pts[(i + 1) % len(pts)], n, amp)
    return out


def motif(c, rr, kind, px, base, hh, col, acc):
    top = base - hh
    if kind == "tree":
        branch(c, rr, px, base + 24, -1.57 + rr.uniform(-.18, .18), hh * 0.44, 10, col, 3, 24)
        for k in range(5):
            x = px + rr.uniform(-55, 55)
            c.line(x, top + rr.uniform(30, 80), x + rr.uniform(-6, 6), top + rr.uniform(100, 170), 1.3, col, 0.3)
    elif kind == "pillar":
        c.poly(outline(rr, [(px - 17, top), (px + 17, top + rr.uniform(0, 18)), (px + 20, base + 30), (px - 20, base + 30)], 9, 2.5), col)
        for y in (top - 6, top + 6):
            c.rect(px - 27, y, 54, 7, col)
        for k in (-7, 0, 7):
            c.line(px + k, top + 20, px + k, base, 1.0, C("000000", .25))
        if rr.random() < .5:
            for side in (-1, 1):
                pts = [(px + side * 80 * math.sin(t), top - 8 - 52 * (1 - math.cos(t))) for t in np.linspace(0, 1.25, 8)]
                for u, v in zip(pts, pts[1:]):
                    c.line(*u, *v, 9, col, 7)
    elif kind == "peak":
        c.poly(outline(rr, [(px - 135, base + 30), (px - 62, top + 78), (px - 20, top), (px + 14, top + 40), (px + 36, top + 16), (px + 78, top + 90), (px + 140, base + 30)], 9, 5), col)
        c.poly(outline(rr, [(px - 46, top + 46), (px - 20, top), (px + 14, top + 40), (px + 36, top + 16), (px + 60, top + 58), (px + 30, top + 48), (px + 14, top + 70), (px - 8, top + 40)], 5, 3), C("d7e9ff", col[3] * .5))
    elif kind in ("spire", "tower"):
        w = 26 if kind == "spire" else 34
        c.poly(outline(rr, [(px - w, top + 34), (px + w, top + 34), (px + w + 8, base + 30), (px - w - 8, base + 30)], 9, 2.5), col)
        c.poly([(px - w - 8, top + 36), (px, top - 34), (px + w + 8, top + 36)], col)
        c.line(px, top - 30, px, top - 56, 1.6, col)
        for side in (-1, 1):
            tx = px + side * (w + 12)
            c.rect(tx - 8, top + 76, 16, hh, col)
            c.poly([(tx - 13, top + 78), (tx, top + 36), (tx + 13, top + 78)], col)
        c.rect(px - w - 7, top + 38, (w + 7) * 2, 6, col)
        for k in range(int(hh // 30)):
            for ox in (-12, 6):
                if rr.random() < .34:
                    y = top + 52 + k * 28
                    c.rect(px + ox, y, 6, 12, C(acc, .6)); c.circle(px + ox + 3, y, 3, C(acc, .6))
    elif kind == "island":
        iy = top + rr.uniform(0, 60)
        under = [(px - 86, iy), (px + 86, iy), (px + 60, iy + 22), (px + 40, iy + 30), (px + 22, iy + 70), (px + 4, iy + 58), (px - 8, iy + 104), (px - 28, iy + 54), (px - 52, iy + 42), (px - 66, iy + 18)]
        c.poly(outline(rr, under, 5, 4), col)
        branch(c, rr, px + rr.uniform(-30, 30), iy, -1.57, 34, 5, col, 2, 15)
        for k in range(46):
            x = px + rr.uniform(-82, 82)
            c.line(x, iy + 3, x + rr.uniform(-5, 5), iy - rr.uniform(4, 13), 2.0, col, 0.3)
        for k in range(8):
            x, L = px + rr.uniform(-70, 70), rr.uniform(30, 96)
            c.line(x, iy + 10, x + rr.uniform(-8, 8), iy + L, 1.2, col, 0.4)
    elif kind == "ruin":
        cy = top + 66
        for k in range(44):
            a0, a1 = k * math.tau / 44, (k + 1) * math.tau / 44
            if not 0.6 < a0 < 1.7:
                c.line(px + math.cos(a0) * 62, cy + math.sin(a0) * 62, px + math.cos(a1) * 62, cy + math.sin(a1) * 62, 8, col)
                if k % 3 == 0:
                    c.line(px + math.cos(a0) * 66, cy + math.sin(a0) * 66, px + math.cos(a0) * 80, cy + math.sin(a0) * 80, 4.5, col)
        for k in range(5):
            a = k * math.tau / 5 + rr.random()
            c.line(px, cy, px + math.cos(a) * 60, cy + math.sin(a) * 60, 3.5, col)
        c.circle(px, cy, 14, col)
        c.poly(outline(rr, [(px - 38, base + 30), (px - 18, cy + 44), (px + 20, cy + 50), (px + 40, base + 30)], 6, 5), col)
    else:  # crystals
        for k in range(7):
            ox, h2 = rr.uniform(-60, 60), rr.uniform(hh * .25, hh)
            lean = ox * .25
            c.poly([(px + ox - 15, base + 30), (px + ox + lean - 11, base - h2), (px + ox + lean + 3, base - h2 - 30), (px + ox + lean + 14, base - h2 + 4), (px + ox + 17, base + 30)], col)
            c.line(px + ox, base, px + ox + lean + 2, base - h2 - 24, 1.2, C(acc, .4))


def silhouettes():
    """Two tileable parallax layers per world + a shared foreground."""
    for w, (dark, light, surf, acc, mid, far, style) in enumerate(PAL):
        for layer, (col, seed) in enumerate(((far, 1), (mid, 2))):
            c = Canvas(1024, 384)
            r = random.Random(w * 7 + seed)
            color = C(col, (.46 if w in (3, 6, 7) else .66) if layer == 0 else .94)
            base = 310 + layer * 20
            pts = [(0, 384)] + [(x, base + 24 * math.sin(x / 1024 * math.tau * 3 + seed) + 10 * math.sin(x / 1024 * math.tau * 7)) for x in range(0, 1025, 32)] + [(1024, 384)]
            c.poly(pts, color)
            n = 7 if layer == 0 else 5
            for i in range(n):
                x = i * 1024 / n + r.uniform(-45, 45)
                hh = r.uniform(120, 240) if layer == 0 else r.uniform(80, 190)
                kind = ["tree", "pillar", "peak", "spire", "tower", "tree", "spire", "island", "ruin", "crystal"][w]
                rs = r.randrange(10 ** 6)
                sc = 1.0 if layer == 0 else 0.85
                for o in (-1024, 0, 1024):
                    if -220 < x + o < 1244:
                        motif(c, random.Random(rs), kind, x + o, base, hh * sc, color, acc)
            # undergrowth: thousands of blades / shards along the ground line
            for i in range(260):
                x = i * 1024 / 260
                y = base + 24 * math.sin(x / 1024 * math.tau * 3 + seed) + 10 * math.sin(x / 1024 * math.tau * 7)
                c.line(x, y + 4, x + r.uniform(-9, 9), y - r.uniform(5, 30 if style == "grass" else 17), 2.6, color, 0.3)
            warp(c, 5.0 if style == "grass" else 3.0, 11, w * 5 + layer)
            c.texture(w * 3 + layer, 40, .34)
            if layer == 1:
                c.rim(C(acc, .3), -2, -2)
            fade = np.clip((c.y - 235) / 149, 0, 1)
            c.p[..., :3] = c.p[..., :3] * (1 - fade[..., None] * .4) + C(dark)[:3] * fade[..., None] * .4
            save_png(f"{OUT}/sil{w}_{layer}.png", c.p)
        c = Canvas(1024, 200)  # foreground foliage, very dark
        r = random.Random(w + 33)
        for i in range(10):
            x = r.uniform(60, 964)
            for k in range(14):
                if style == "grass":
                    c.line(x, 210, x + r.uniform(-60, 60), 210 - r.uniform(30, 120), 6, C("05080a", .93), 0.3)
                else:
                    px = x + r.uniform(-50, 50)
                    c.poly([(px - 16, 200), (px + r.uniform(-8, 8), 200 - r.uniform(18, 80)), (px + 18, 200)], C("05060a", .93))
        save_png(f"{OUT}/fg{w}.png", c.p)


tiles(); deco(); props(); hero(); enemies(); bosses(); fx_ui(); silhouettes()
save_png(f"{OUT}/atlas.png", atlas.p)
json.dump(regions, open(f"{OUT}/atlas.json", "w"))
# app icon
c = Canvas(432, 432)
c.rect(0, 0, 432, 432, C("1b1440"), C("0a2a3a"))
c.glow(300, 120, 190, C("ffd36b", .8)); c.circle(300, 120, 70, C("fff0c0"))
c.circle(200, 250, 110, C("14101f"))
c.poly([(200, 226), (330, 236), (318, 286), (200, 280)], C("f2c7a4"))
c.line(230, 254, 290, 258, 11, C("ffffff")); c.circle(282, 258, 11, C("34d8ff"))
c.line(92, 222, 312, 204, 16, C("e0515f")); c.line(96, 224, 20, 190, 16, C("e0515f"), 2); c.line(96, 232, 34, 270, 13, C("e0515f"), 2)
save_png(f"{ROOT}/icon.png", c.p)
print("atlas regions:", len(regions), "used height", cur[1] + cur[2])
