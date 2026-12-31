#!/usr/bin/env python3
"""Level composer: builds every level from a library of parametric obstacle segments.
Output: godot/levels/*.json + godot/data/levels_index.json
Every level is afterwards proven completable by tools/verify_levels.gd (real game physics).
Usage: python3 tools/gen_levels.py [--reseed id1,id2,...]
"""
import json, os, random, sys, hashlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
H = 24

WORLDS = [
    dict(name="جنگل مه‌آلود", pre=["پیچک‌های", "مهِ", "ریشه‌های", "آبشارِ", "برگ‌های"], suf=["بیدار", "کهن", "خاموش", "سبز", "پنهان"],
         seg=["vine", "mover_h", "crumble", "islands", "secret", "pendulum"], enemy=["crawler", "wisp", "hopper"]),
    dict(name="معبد باستانی", pre=["تالارِ", "ستون‌های", "دروازه‌ی", "کتیبه‌ی", "گنبدِ"], suf=["خورشید", "فراموشی", "مهرها", "شن", "نگهبانان"],
         seg=["lever_gate", "beams", "crushers", "key_door", "elevator", "secret"], enemy=["crawler", "totem", "guardian"]),
    dict(name="کوهستان یخی", pre=["گذرگاهِ", "قله‌ی", "شکافِ", "بلورهای", "بهمنِ"], suf=["سپید", "کبود", "زمزمه", "جاوید", "بادها"],
         seg=["ice", "updraft", "crushers", "chimney", "mover_h", "islands"], enemy=["hopper", "wisp", "bat"]),
    dict(name="سرزمین آتش", pre=["رودِ", "کوره‌ی", "دره‌ی", "دهانه‌ی", "خاکسترِ"], suf=["گدازه", "سرخ", "ققنوس", "جوشان", "شعله‌ها"],
         seg=["jets", "lava", "mover_h", "elevator", "saws", "dashgap"], enemy=["totem", "bat", "hopper"]),
    dict(name="شهر متروکه", pre=["کوچه‌ی", "بادگیرِ", "بازارِ", "بام‌های", "برجِ"], suf=["باران", "بی‌صدا", "فانوس‌ها", "شکسته", "دیروز"],
         seg=["crumble", "key_door", "tunnel", "chimney", "elevator", "islands"], enemy=["crawler", "guardian", "bat"]),
    dict(name="جنگل تاریک", pre=["قارچ‌های", "نجوای", "درختِ", "مردابِ", "چشم‌های"], suf=["شب", "کبود", "ناپیدا", "لرزان", "مه‌تاب"],
         seg=["phase", "vine", "pendulum", "tunnel", "crumble", "secret"], enemy=["wisp", "hopper", "crawler"]),
    dict(name="قلعه سایه‌ها", pre=["دالانِ", "برجِ", "سیاهچالِ", "پلِ", "تاجِ"], suf=["سایه", "ماه سرخ", "زنجیرها", "بیدارخواب", "آینه"],
         seg=["saws", "pendulum", "lever_gate", "chimney", "beams", "crushers"], enemy=["guardian", "totem", "bat"]),
    dict(name="سرزمین شناور", pre=["جزیره‌ی", "آسمانِ", "نردبانِ", "ابرهای", "پرِ"], suf=["معلق", "فیروزه", "سیمرغ", "بی‌کران", "نسیم"],
         seg=["islands", "updraft", "bounce", "mover_h", "elevator", "dashgap"], enemy=["bat", "wisp", "totem"]),
    dict(name="دنیای فراموش‌شده", pre=["چرخ‌دنده‌ی", "تندیسِ", "ساعتِ", "یادِ", "ویرانه‌ی"], suf=["زمان", "گمشده", "خاکستری", "نخستین", "خواب"],
         seg=["phase", "saws", "beams", "bounce", "lever_gate", "dashgap", "tunnel"], enemy=["guardian", "totem", "wisp"]),
    dict(name="قلمرو نهایی", pre=["آستانه‌ی", "ستاره‌ی", "شکستِ", "قلبِ", "پژواکِ"], suf=["سپیده", "بی‌نام", "نور", "ابدیت", "زروان"],
         seg=["phase", "saws", "beams", "bounce", "chimney", "vine", "dashgap", "crushers", "jets", "updraft", "pendulum", "tunnel"],
         enemy=["guardian", "totem", "bat", "wisp", "hopper"]),
]
COMMON = ["flat", "gap", "steps", "highwall"]


class Level:
    def __init__(self, rng, world, diff):
        self.rng, self.world, self.diff = rng, world, diff
        self.cells = {}
        self.ents = []
        self.way = []
        self.x = 0
        self.gy = 17
        self.ids = 0
        self.sequence = []

    # ---- helpers ----
    def set(self, x, y, c):
        if 0 <= y < H:
            self.cells[(x, y)] = c

    def ground(self, x0, x1, gy=None, c="#"):
        gy = self.gy if gy is None else gy
        for x in range(x0, x1):
            for y in range(gy, H):
                self.set(x, y, c)

    def pit(self, x0, x1, fill="^"):
        floor = min(H - 1, self.gy + 4)
        for x in range(x0, x1):
            self.set(x, floor, fill)
            for y in range(floor + 1, H):
                self.set(x, y, "#")

    def e(self, t, **kw):
        kw["t"] = t
        self.ents.append(kw)

    def coin(self, x, y):
        self.e("coin", x=round(x, 2), y=round(y, 2))

    def arc(self, x0, x1, y, n=4):
        for i in range(n):
            u = (i + 0.5) / n
            self.coin(x0 + (x1 - x0) * u, y - 1.2 - 4 * u * (1 - u) * 1.6)

    def pad(self, n=3, deco=True):
        self.ground(self.x, self.x + n)
        if deco:
            for i in range(n):
                if self.rng.random() < 0.55:
                    self.e("deco", x=self.x + i + self.rng.random(), y=self.gy, kind=self.rng.randrange(6))
        self.x += n

    def waypoint(self, dx=-1.5):
        self.way.append([round(self.x + dx, 2), self.gy])

    def enemy(self, x, y=None):
        kinds = WORLDS[self.world]["enemy"]
        kind = self.rng.choice(kinds)
        yy = self.gy if y is None else y
        if kind in ("wisp", "bat"):
            yy -= 3
        self.e("enemy", kind=kind, x=x, y=yy)

    def period(self, base):
        return round(base * (1.18 - 0.3 * self.diff) * self.rng.uniform(0.92, 1.1), 2)

    # ---- segments ----
    def flat(self):
        n = self.rng.randint(6, 10)
        x0 = self.x
        self.pad(n)
        if self.rng.random() < 0.35 + 0.55 * self.diff:
            self.enemy(x0 + n * 0.6)
        if n >= 8 and self.diff > 0.45:
            self.enemy(x0 + n * 0.3)
        if self.rng.random() < 0.5:
            px = x0 + self.rng.randint(1, n - 4)
            for i in range(3):
                self.set(px + i, self.gy - 3, "=")
                self.coin(px + i + 0.5, self.gy - 3.7)
        else:
            for i in range(1, n - 1, 2):
                self.coin(x0 + i + 0.5, self.gy - 0.8)

    def gap(self):
        w = self.rng.randint(2, 3 + int(self.diff * 2.4))
        self.pit(self.x, self.x + w)
        self.arc(self.x, self.x + w, self.gy)
        self.x += w
        dy = self.rng.choice([-1, 0, 0, 1])
        self.gy = max(9, min(18, self.gy + dy))
        self.pad(3)

    def steps(self):
        up = self.gy > 14 or (self.gy > 11 and self.rng.random() < 0.5)
        for _ in range(self.rng.randint(2, 3)):
            self.gy = max(9, min(19, self.gy + (-2 if up else 2)))
            self.pad(self.rng.randint(2, 4))
            self.coin(self.x - 1.5, self.gy - 0.8)

    def highwall(self):
        h = self.rng.randint(3, 4)
        if self.gy - h < 9:
            self.gy = min(19, self.gy + h)
            self.pad(4)
            return
        self.pad(2)
        self.gy -= h
        self.coin(self.x + 0.5, self.gy - 1)
        self.pad(4)

    def descend(self, target):
        while self.gy < target:
            self.gy = min(target, self.gy + 4)
            self.pad(3)

    def chimney(self):
        h = self.rng.randint(6, 8)
        if self.gy - h < 8:
            self.descend(min(19, 8 + h))
        x0, gy = self.x, self.gy
        self.ground(x0, x0 + 6)
        for y in range(gy - h, gy - 3):
            self.set(x0 + 2, y, "#")
        self.gy = gy - h
        for i in range(h // 2):
            self.coin(x0 + 4.5, gy - 2 - i * 2)
        self.x = x0 + 6
        self.pad(4)

    def vine(self):
        h = self.rng.randint(6, 9)
        if self.gy - h < 8:
            self.descend(min(19, 8 + h))
        self.pad(3)
        gy = self.gy
        for y in range(gy - h - 1, gy):
            self.set(self.x - 1, y, "H")
        self.gy = gy - h
        for i in range(1, h, 2):
            self.coin(self.x - 0.5, gy - i)
        self.pad(4)

    def mover_h(self):
        w = self.rng.randint(8, 11)
        x0 = self.x
        self.pit(x0, x0 + w)
        self.e("mover", x=x0 + 0.5, y=self.gy, w=3, dx=w - 4, dy=0, p=self.period(3.8), ph=round(self.rng.random(), 2))
        self.arc(x0, x0 + w, self.gy - 0.5, 5)
        self.x += w
        self.pad(4)

    def elevator(self):
        h = self.rng.randint(6, 8)
        if self.gy - h < 8:
            self.descend(min(19, 8 + h))
        x0, gy = self.x, self.gy
        self.pad(2)
        self.pit(self.x, self.x + 3, "#")
        self.ground(self.x, self.x + 3, gy + 1)
        self.e("mover", x=self.x, y=gy, w=3, dx=0, dy=-h, p=self.period(4.4), ph=0.0)
        for i in range(1, h, 2):
            self.coin(self.x + 1.5, gy - i - 0.5)
        self.x += 3
        self.gy = gy - h
        self.pad(4)

    def crumble(self):
        w = self.rng.randint(6, 9 + int(self.diff * 3))
        self.pit(self.x, self.x + w)
        for i in range(w):
            self.set(self.x + i, self.gy, "C")
            if i % 2:
                self.coin(self.x + i + 0.5, self.gy - 1)
        self.x += w
        self.pad(4)

    def phase(self):
        n = self.rng.randint(3, 3 + int(self.diff * 2))
        code = "P"
        for i in range(n):
            self.pit(self.x, self.x + 2)
            self.x += 2
            self.pit(self.x, self.x + 3)
            for k in range(3):
                self.set(self.x + k, self.gy, code)
            self.coin(self.x + 1.5, self.gy - 1)
            code = "Q" if code == "P" else "P"
            self.x += 3
        self.pit(self.x, self.x + 2)
        self.x += 2
        self.pad(4)

    def saws(self):
        n = self.rng.randint(2, 2 + int(self.diff * 2))
        self.pad(3, False)
        for i in range(n):
            x0 = self.x
            self.pad(5, False)
            self.e("saw", x=x0 + 2.5, y=self.gy - 0.4, dx=0, dy=-4.2, p=self.period(2.8), ph=round(self.rng.random(), 2), r=22)
            self.coin(x0 + 2.5, self.gy - 1.2)
        self.pad(3)

    def tunnel(self):
        n = self.rng.randint(4, 6 + int(self.diff * 3))
        self.pad(4, False)
        x0 = self.x
        self.pad(n, False)
        for x in range(x0, x0 + n):
            for y in range(max(0, self.gy - 9), self.gy - 1):
                self.set(x, y, "#")
            self.coin(x + 0.5, self.gy - 0.5)
        self.pad(4)

    def key_door(self):
        ident = self.ids
        self.ids += 1
        x0, gy = self.x, self.gy
        self.pad(12, False)
        for i in range(2, 5):
            self.set(x0 + i, gy - 4, "=")
        self.e("key", x=x0 + 3.5, y=gy - 4.6, id=ident)
        self.way.append([x0 + 3.5, gy - 4])
        for y in range(0, gy):
            self.set(x0 + 8, y, "#")
        for y in range(gy - 3, gy):
            self.set(x0 + 8, y, "D")
        self.e("link", x=x0 + 8, y0=gy - 3, y1=gy - 1, id=ident)
        self.enemy(x0 + 5.5)
        self.pad(2)

    def lever_gate(self):
        ident = self.ids
        self.ids += 1
        x0, gy = self.x, self.gy
        self.pad(14, False)
        for i in range(1, 4):
            self.set(x0 + i, gy - 3, "=")
        for i in range(5, 8):
            self.set(x0 + i, gy - 6, "=")
        self.e("lever", x=x0 + 6.5, y=gy - 6.6, id=ident)
        self.way.append([x0 + 6.5, gy - 6])
        for y in range(0, gy):
            self.set(x0 + 11, y, "#")
        for y in range(gy - 3, gy):
            self.set(x0 + 11, y, "G")
        self.e("link", x=x0 + 11, y0=gy - 3, y1=gy - 1, id=ident)
        self.pad(2)

    def bounce(self):
        h = 6
        if self.gy - h < 8:
            self.descend(min(19, 8 + h))
        self.pad(3)
        self.set(self.x - 1, self.gy, "B")
        self.coin(self.x - 0.5, self.gy - 3)
        self.coin(self.x - 0.5, self.gy - 5)
        self.gy -= h
        self.pad(5)

    def beams(self):
        n = self.rng.randint(2, 2 + int(self.diff * 2))
        self.pad(2, False)
        for i in range(n):
            x0 = self.x
            self.pad(4, False)
            for y in range(max(0, self.gy - 9), self.gy - 6):
                self.set(x0 + 2, y, "#")
            p = self.period(2.8)
            self.e("beam", x=x0 + 2.5, y0=self.gy - 6, y1=self.gy, p=p, on=round(p * 0.45, 2), ph=round(self.rng.random(), 2))
            self.coin(x0 + 0.5, self.gy - 0.8)
        self.pad(3)

    def jets(self):
        n = self.rng.randint(3, 3 + int(self.diff * 2))
        self.pad(2, False)
        for i in range(n):
            x0 = self.x
            self.pad(3, False)
            p = self.period(2.7)
            self.e("jet", x=x0 + 1.5, y=self.gy, h=3, p=p, on=round(p * 0.4, 2), ph=round((i * 0.23) % 1, 2))
            self.coin(x0 + 1.5, self.gy - 3.8)
        self.pad(3)

    def lava(self):
        for _ in range(self.rng.randint(2, 3)):
            w = self.rng.randint(3, 4)
            self.pit(self.x, self.x + w, "F")
            for x in range(self.x, self.x + w):
                for y in range(self.gy + 2, H):
                    self.set(x, y, "F")
            self.arc(self.x, self.x + w, self.gy, 3)
            self.x += w
            self.pad(3, False)
        self.pad(1)

    def pendulum(self):
        n = self.rng.randint(2, 2 + int(self.diff * 2))
        self.pad(2, False)
        for i in range(n):
            x0 = self.x
            self.pad(6, False)
            self.e("pendulum", x=x0 + 3, y=self.gy - 6, len=5.4, amp=1.05, p=self.period(3.0), ph=round(self.rng.random(), 2))
            self.coin(x0 + 3, self.gy - 0.8)
        self.pad(3)

    def islands(self):
        n = self.rng.randint(3, 4 + int(self.diff * 2))
        base = self.gy
        y = base
        for i in range(n):
            gap = self.rng.randint(2, 3)
            self.pit(self.x, self.x + gap)
            self.x += gap
            y = max(max(8, base - 3), min(base + 1, y + self.rng.choice([-2, -1, 0, 1, 2])))
            self.pit(self.x, self.x + 3)
            for k in range(3):
                self.set(self.x + k, y, "=")
            self.coin(self.x + 1.5, y - 1)
            if i == 1 and self.diff > 0.5:
                self.enemy(self.x + 1.5, y)
            self.x += 3
        self.pit(self.x, self.x + 2)
        self.x += 2
        self.gy = max(9, min(18, y + 1))
        self.pad(4)

    def updraft(self):
        h = self.rng.randint(7, 9)
        if self.gy - h < 8:
            self.descend(min(19, 8 + h))
        self.pad(2)
        gy = self.gy
        x0 = self.x
        self.pad(3, False)
        for x in range(x0, x0 + 3):
            for y in range(gy - h - 2, gy):
                self.set(x, y, "W")
        for i in range(1, h, 2):
            self.coin(x0 + 1.5, gy - i)
        self.gy = gy - h
        self.pad(5)

    def ice(self):
        n = self.rng.randint(8, 12)
        x0 = self.x
        self.ground(x0, x0 + n, c="I")
        self.x += n
        w = self.rng.randint(3, 4)
        self.pit(self.x, self.x + w)
        self.arc(self.x, self.x + w, self.gy)
        self.x += w
        self.ground(self.x, self.x + 4, c="I")
        self.x += 4
        if self.diff > 0.3:
            self.enemy(x0 + n * 0.5)
        self.pad(3)

    def dashgap(self):
        w = 6 + int(self.diff * 1.4)
        self.pad(2)
        self.pit(self.x, self.x + w)
        self.arc(self.x, self.x + w, self.gy - 1, 5)
        self.x += w
        self.pad(4)

    def crushers(self):
        n = self.rng.randint(2, 2 + int(self.diff * 2))
        self.pad(2, False)
        for i in range(n):
            x0 = self.x
            self.pad(5, False)
            top = self.gy - 6
            self.e("crusher", x=x0 + 1.5, y=top, drop=4, p=self.period(3.4), ph=round(self.rng.random(), 2))
            self.coin(x0 + 2.5, self.gy - 0.8)
        self.pad(3)

    def secret(self):
        x0, gy = self.x, self.gy
        self.pad(10)
        for i in range(1, 4):
            self.set(x0 + i, gy - 3, "=")
        for x in range(x0 + 4, x0 + 10):
            self.set(x, gy - 8, "#")
            self.set(x, gy - 5, "#")
        for y in range(gy - 8, gy - 4):
            self.set(x0 + 9, y, "#")
        for y in (gy - 7, gy - 6):
            self.set(x0 + 4, y, "X")
        for i in range(5, 9):
            self.coin(x0 + i + 0.5, gy - 5.6)


def build(world, idx, kind, seed):
    rng = random.Random(seed)
    w = WORLDS[world]
    if kind == "main":
        diff = min(1.0, world * 0.075 + idx * 0.017)
        count = 7 + idx // 4 + world // 3
    elif kind == "secret":
        diff, count = min(1.0, 0.45 + world * 0.06), 12
    elif kind == "bonus":
        diff, count = 0.2 + world * 0.03, 8
    elif kind == "challenge":
        diff, count = min(1.0, 0.55 + world * 0.05), 9
    else:
        diff, count = min(1.0, 0.2 + world * 0.08), 3
    lv = Level(rng, world, diff)
    lv.gy = rng.randint(14, 17)
    lv.e("start", x=2.5, y=lv.gy)
    lv.pad(6)
    pool = list(w["seg"])
    # early levels of the first world teach one mechanic at a time
    if world == 0 and idx < 4 and kind == "main":
        pool = [["mover_h"], ["vine"], ["crumble"], ["secret", "islands"]][idx]
    if kind == "bonus":
        pool = ["islands", "secret", "flat", "bounce", "mover_h"]
    bag = []
    last = None
    since_cp = 0
    for i in range(count):
        if not bag:
            bag = pool + rng.sample(COMMON, 2 if kind != "challenge" else 1)
            rng.shuffle(bag)
        name = bag.pop()
        if name == last and bag:
            name, bag[0] = bag[0], name
        last = name
        lv.sequence.append(name)
        getattr(lv, name)()
        lv.pad(2)
        lv.waypoint()
        since_cp += 1
        if since_cp >= 3 and kind != "challenge" and i < count - 1:
            lv.e("checkpoint", x=lv.x - 1.5, y=lv.gy)
            since_cp = 0
        if kind == "bonus":
            for k in range(8):
                lv.coin(lv.x - 8 + k, lv.gy - 2.2)
    coins = [e for e in lv.ents if e["t"] == "coin"]
    if kind == "main":
        if idx % 3 == 1:
            c = coins[len(coins) // 2]
            lv.e("scroll", x=c["x"], y=c["y"] - 0.2)
        if idx == 6:
            c = coins[int(len(coins) * 0.7)]
            lv.e("relic", x=c["x"], y=c["y"] - 0.3)
        if idx in (2, 9, 15):
            lv.e("npc", x=4.5, y=lv.ents[0]["y"], line={2: 0, 9: 1, 15: 2}[idx])
    if kind == "boss":
        lv.pad(3)
        lv.e("checkpoint", x=lv.x - 1.5, y=lv.gy)
        lv.way.append([lv.x - 1.5, lv.gy])
        x0, gy = lv.x, lv.gy
        lv.pad(28, False)
        for px in (3, 20):
            for i in range(5):
                lv.set(x0 + px + i, gy - 4, "=")
        for i in range(6):
            lv.set(x0 + 11 + i, gy - 7, "=")
        lv.e("boss", x=x0 + 16, y=gy - 5)
        lv.e("exit", x=x0 + 26, y=gy)
        lv.way.append([x0 + 26, gy])
        lv.pad(2, False)
    else:
        lv.pad(7)
        lv.e("exit", x=lv.x - 3, y=lv.gy)
        lv.way.append([lv.x - 3, lv.gy])

    width = lv.x
    rows = ["".join(lv.cells.get((x, y), ".") for x in range(width)) for y in range(H)]
    return lv, rows


def main():
    os.makedirs(f"{ROOT}/levels", exist_ok=True)
    os.makedirs(f"{ROOT}/data", exist_ok=True)
    seeds_path = f"{ROOT}/tools/seeds.json"
    seeds = json.load(open(seeds_path)) if os.path.exists(seeds_path) else {}
    if len(sys.argv) > 2 and sys.argv[1] == "--reseed":
        for lid in sys.argv[2].split(","):
            seeds[lid] = seeds.get(lid, 0) + 1
        json.dump(seeds, open(seeds_path, "w"))
    solved = {}
    for n in range(8):
        tp = f"{ROOT}/tools/solver_times_{n}.json"
        if os.path.exists(tp):
            solved.update(json.load(open(tp)))
    index = []
    hashes = set()
    for w, wd in enumerate(WORLDS):
        specs = [("main", i) for i in range(20)] + [("secret", 20), ("bonus", 21), ("challenge", 22)]
        for kind, i in specs:
            k = "boss" if (kind == "main" and i == 19) else kind
            lid = f"w{w+1:02d}_l{i+1:02d}"
            seed = f"{lid}-{seeds.get(lid, 0)}"
            lv, rows = build(w, i, k, seed)
            rng = random.Random(seed + "n")
            name = f"{rng.choice(wd['pre'])} {rng.choice(wd['suf'])}"
            if k == "boss":
                name = "نگهبانِ " + wd["name"]
            elif k != "main":
                name = {"secret": "راز: ", "bonus": "پاداش: ", "challenge": "چالش: "}[k] + name
            coins = sum(1 for e in lv.ents if e["t"] == "coin")
            # par comes from the solver's real run (tools/verify_levels.gd); the estimate is only a first pass
            par = int(solved[lid] * 1.8 + 8 + (40 if k == "boss" else 0)) if lid in solved else int(10 + len(rows[0]) * 0.22 + len(lv.sequence) * 1.3)
            data = dict(id=lid, world=w, index=i, kind=k, name=name, par=par, sequence=lv.sequence, tiles=rows, ents=lv.ents, waypoints=lv.way)
            h = hashlib.md5(json.dumps([rows, lv.ents], sort_keys=True).encode()).hexdigest()
            assert h not in hashes, "duplicate level " + lid
            hashes.add(h)
            with open(f"{ROOT}/levels/{lid}.json", "w", encoding="utf-8") as f:
                json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
            index.append(dict(id=lid, world=w, index=i, kind=k, name=name, par=par, coins=coins,
                              scroll=any(e["t"] == "scroll" for e in lv.ents), relic=any(e["t"] == "relic" for e in lv.ents)))
    json.dump(dict(worlds=[x["name"] for x in WORLDS], levels=index), open(f"{ROOT}/data/levels_index.json", "w", encoding="utf-8"), ensure_ascii=False)
    print("generated", len(index), "unique levels")


if __name__ == "__main__":
    main()
