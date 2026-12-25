"""Trees and bushes with real leaves: a sheet of painted twigs (every needle and petal is drawn by itself), and the
meshes that carry them on cards.

    python plants.py sheet            writes out/leaf_color.png (its alpha cuts the leaves out), _normal.png, _rough.png
    python plants.py [Piece ...]      adds the meshes to out/grounds.npz

A piece called Tree stands on wood from the sheet of craft.py; what grows on it is a second piece, Tree_leaf, with the
sheet from here. Both have the same origin."""
import json
import math
import os
import sys
import numpy as np
import numba as nb
from scipy.ndimage import gaussian_filter
from PIL import Image
import grounds as G
from grounds import on, log, PLAIN, BARK, HUES
from arena import Soup, join, unit, smooth, sweep, rock, shade, weld, GROUND, OUT

CELL, BIG = 512, 1024  # a twig on the sheet, and how large it is painted
TAU = 2 * math.pi
R = np.random.default_rng(5)


# ---------------------------------------------------------------- painting
@nb.jit(nopython=True, fastmath=True, cache=True)
def _leaves(C, A, N, M, q):
    """q: x, y, angle, length, half width, bend, shape, r, g, b, light, cup, vein. Later ones lie on top"""
    n = A.shape[0]
    for x, y, a, L, W, bend, kind, r, g, b, light, cup, vein in q:
        k = max(4, int(L * 1.5))
        for s in range(k + 1):
            u = s / k
            if kind == 0:  # long and pointed at both ends
                w = math.sin(math.pi * u ** 0.72) ** 0.9
            elif kind == 1:  # a petal: round, with a notch
                w = math.sin(math.pi * min(u, 1.0) ** 1.25 * 0.86) ** 0.75
            elif kind == 2:  # a needle
                w = 1 - u ** 8
            elif kind == 3:  # egg shaped
                w = math.sin(math.pi * u ** 0.60) ** 0.80
            else:  # a blade of grass
                w = min(1.0, 0.6 + 1.6 * u) * (1 - u ** 2.4)
            ww = W * w
            ca, sa = math.cos(a), math.sin(a)
            m = int(ww * 1.5) + 1
            for e in range(-m, m + 1):
                v = e / m
                if kind == 1 and u > 0.90 - 0.10 * abs(v) and abs(v) < 0.30 * (u - 0.86) / 0.14:
                    continue
                i, j = int(x - sa * v * ww), int(y + ca * v * ww)
                if i < 0 or j < 0 or i >= n or j >= n:
                    continue
                t = light * (0.74 + 0.30 * u) * (1.0 + 0.16 * v) * (1 - vein * math.exp(-(v * ww / (0.7 + 0.03 * W)) ** 2))
                if kind != 2 and vein > 0:  # side veins
                    t *= 1 - 0.35 * vein * max(0.0, math.cos((u * 9 - abs(v) * 1.6) * 2 * math.pi)) ** 6
                C[j, i, 0], C[j, i, 1], C[j, i, 2] = r * t, g * t, b * t
                A[j, i] = 1.0
                nx, ny = -sa * v * cup, ca * v * cup
                N[j, i, 0], N[j, i, 1] = nx, ny
                M[j, i] = 1.0 if kind != 2 else 0.6
            x += ca * L / k
            y += sa * L / k
            a += bend / k


class Twig:
    def __init__(self, seed):
        self.r = np.random.default_rng(seed)
        self.C, self.A = np.zeros((BIG, BIG, 3)), np.zeros((BIG, BIG))
        self.N, self.M = np.zeros((BIG, BIG, 2)), np.zeros((BIG, BIG))
        self.q = []

    def leaf(self, x, y, a, L, W, col, bend=0.0, kind=0, light=1.0, cup=0.5, vein=0.25):
        """y points down on the picture; angles in radians, 0 to the right, up is -pi/2. Sizes in shares of the picture"""
        c = np.asarray(col, float) / 255
        self.q.append((x * BIG, y * BIG, a, L * BIG, W * BIG, bend, kind, c[0], c[1], c[2], light, cup, vein))

    def dark(self, much=0.6, soft=10):
        """what was painted so far steps back, darker near what will come"""
        self.flush()
        self.C *= much

    def flush(self):
        if self.q:
            _leaves(self.C, self.A, self.N, self.M, np.array(self.q))
            self.q = []

    def stem(self, pts, w0, w1, col):
        p = np.asarray(pts, float)
        for i in range(len(p) - 1):
            d = p[i + 1] - p[i]
            u = i / (len(p) - 1)
            self.leaf(p[i][0], p[i][1], math.atan2(d[1], d[0]), np.hypot(*d) * 1.06, w0 + (w1 - w0) * u, col, kind=2, light=0.95, cup=0.9, vein=0)

    def done(self):
        self.flush()
        k = BIG // CELL
        a = self.A.reshape(CELL, k, CELL, k).mean((1, 3))
        f = lambda q: (q * self.A[..., None]).reshape(CELL, k, CELL, k, -1).mean((1, 3)) / np.maximum(a, 1e-4)[..., None]
        return f(self.C), a, f(self.N)


def curve(r, x, y, a, L, k, wild=0.10, pull=0.0):
    """a stem as points; pull: how much it is drawn down"""
    p = [(x, y)]
    for i in range(k):
        x, y = x + math.cos(a) * L / k, y + math.sin(a) * L / k
        p.append((x, y))
        a += r.normal(0, wild) + pull / k * math.cos(a)
    return np.array(p)


def flower(t, x, y, s, col, light, open_=1.0, heart=(236, 190, 96)):
    a0, sq = t.r.random() * TAU, t.r.uniform(0.62, 1.0)
    lean = t.r.random() * TAU
    for i in range(5):
        a = a0 + i * TAU / 5 + t.r.normal(0, 0.06)
        d = math.hypot(math.cos(a - lean), sq * math.sin(a - lean))
        c = np.array(col) * t.r.uniform(0.94, 1.05)
        t.leaf(x + math.cos(a) * s * 0.06, y + math.sin(a) * s * 0.06, a, s * d * open_, s * 0.40, np.minimum(c, 255), kind=1, light=light * t.r.uniform(0.92, 1.06), cup=0.35, vein=0.05)
    for i in range(9):
        a = t.r.random() * TAU
        t.leaf(x, y, a, s * t.r.uniform(0.16, 0.40), s * 0.022, (222, 120, 138), kind=2, light=light, vein=0)
    t.leaf(x - s * 0.07, y, 0, s * 0.14, s * 0.07, heart, kind=3, light=light, vein=0)


def cherry(seed, full):
    t = Twig(seed)
    r = t.r
    for layer in range(3):
        L = (0.56, 0.80, 1.02)[layer]
        stems = [curve(r, 0.50 + r.normal(0, 0.03), 0.97, -math.pi / 2 + a, l, 9, 0.10) for a, l in ((r.normal(0, 0.12), 0.80), (-0.62, 0.66), (0.62, 0.66), (-1.1, 0.46), (1.1, 0.46))]
        for s in stems:
            t.stem(s, 0.0085, 0.003, (92, 66, 58))
        for s in stems:
            for q in s[2:]:
                for _ in range(full):
                    x, y = q + r.normal(0, 0.060, 2)
                    if not (0.07 < x < 0.93 and 0.07 < y < 0.90):
                        continue
                    if r.random() < 0.13:
                        t.leaf(x, y, r.normal(-math.pi / 2, 0.9), r.uniform(0.07, 0.11), 0.017, (128, 96, 62), r.normal(0, 0.5), 0, L, 0.6, 0.3)
                    elif r.random() < 0.13:
                        t.leaf(x, y, r.normal(-math.pi / 2, 0.8), 0.034, 0.013, (226, 104, 138), kind=3, light=L, vein=0)
                    else:
                        c = (250, 206, 218) if r.random() < 0.65 else (242, 172, 192) if r.random() < 0.8 else (255, 238, 240)
                        flower(t, x, y, r.uniform(0.030, 0.046), c, L)
        if layer < 2:
            t.dark(0.80)
    return t.done()


def fir(seed, snow=False):
    """a bough seen from above: a stem, side twigs and needles on all of them"""
    t = Twig(seed)
    r = t.r
    main = curve(r, 0.5, 0.98, -math.pi / 2, 0.92, 26, 0.025)
    for layer in range(3):
        L = (0.50, 0.76, 1.05)[layer]
        t.stem(main, 0.010, 0.003, (82, 62, 46))
        twigs = [(main, 0.036)]
        for i in range(2, 25):
            u = i / 26
            for s in (-1, 1):
                if r.random() < 0.10 + 0.25 * (layer == 0):
                    continue
                l = (0.44 * (1 - u) ** 0.72 + 0.05) * r.uniform(0.78, 1.08)
                a = -math.pi / 2 + s * r.uniform(0.75, 1.02)
                c = curve(r, main[i][0], main[i][1], a, l, max(3, int(l * 26)), 0.03, 0)
                t.stem(c, 0.0050, 0.0020, (92, 70, 50))
                twigs.append((c, 0.030))
        for c, long in twigs:
            for i in range(len(c) - 1):
                d = c[i + 1] - c[i]
                a = math.atan2(d[1], d[0])
                for k in range(11):
                    p = c[i] + d * r.random()
                    s = 1 if k % 2 else -1
                    green = np.array([54, 88, 58]) if r.random() < 0.7 else np.array([82, 114, 66])
                    if i > len(c) - 4:
                        green = green * 1.0 + np.array([26, 30, 8])  # young tips
                    t.leaf(p[0], p[1], a + s * r.uniform(0.45, 1.05), long * r.uniform(0.75, 1.1), 0.0026, np.clip(green * r.uniform(0.85, 1.15), 0, 255), r.normal(0, 0.15), 2, L, 0.5, 0)
        if layer < 2:
            t.dark(0.78)
    col, a, n = t.done()
    if snow:  # it lies on the boughs, thick in the middle and torn at the rim
        body = gaussian_filter(a, 9)
        lump = gaussian_filter(t.r.normal(size=a.shape), 11)
        lump = lump / lump.std()
        fine = gaussian_filter(t.r.normal(size=a.shape), 2.0)
        fine = fine / fine.std()
        h = body * 1.5 + 0.17 * lump + 0.05 * fine
        k = np.clip((h - 0.80) / 0.16, 0, 1)
        k = k * k * (3 - 2 * k) * (gaussian_filter(a, 3) > 0.25)
        gy, gx = np.gradient(gaussian_filter(h, 2.5))
        tone = np.clip(0.90 + 3.0 * (-gy - gx) * 0.6, 0.62, 1.0)
        white = np.stack([tone * 0.94, tone * 0.965, tone], -1)
        col = col * (1 - k[..., None]) + white * k[..., None]
        n = n * (1 - k[..., None]) + np.stack([-gx, -gy], -1) * 9 * k[..., None]
        a = np.maximum(a, k)
    return col, a, n


def bamboo(seed):
    t = Twig(seed)
    r = t.r
    for layer in range(3):
        L = (0.55, 0.80, 1.05)[layer]
        for a0, l in ((-math.pi / 2, 0.70), (-math.pi / 2 - 0.55, 0.60), (-math.pi / 2 + 0.55, 0.60), (-math.pi / 2 - 1.0, 0.44), (-math.pi / 2 + 1.0, 0.44)):
            c = curve(r, 0.5, 0.96, a0 + r.normal(0, 0.10), l, 8, 0.06)
            t.stem(c, 0.0052, 0.0018, (128, 138, 72))
            for i in range(2, 9):
                for s in (-1, 1, 0)[: 3 if i == 8 else 2]:
                    d = c[i] - c[i - 1]
                    a = math.atan2(d[1], d[0]) + s * r.uniform(0.35, 0.8)
                    g = np.array([112, 142, 66]) if r.random() < 0.75 else np.array([160, 158, 84]) if r.random() < 0.6 else np.array([84, 118, 60])
                    t.leaf(c[i][0], c[i][1], a, r.uniform(0.15, 0.25), r.uniform(0.012, 0.018), np.clip(g * r.uniform(0.88, 1.12), 0, 255), r.normal(0, 0.35) + 0.25 * math.cos(a), 0, L, 0.8, 0.30)
        if layer < 2:
            t.dark(0.80)
    return t.done()


def azalea(seed, bloom):
    t = Twig(seed)
    r = t.r
    for layer in range(4):
        L = (0.42, 0.62, 0.84, 1.06)[layer]
        for i in range(46):
            a, d = r.random() * TAU, math.sqrt(r.random()) * 0.36
            x, y = 0.5 + math.cos(a) * d, 0.5 + math.sin(a) * d
            t.stem(curve(r, 0.5 + math.cos(a) * d * 0.4, 0.5 + math.sin(a) * d * 0.4, a, d * 0.6, 3), 0.004, 0.002, (96, 78, 58))
            for k in range(r.integers(4, 7)):
                b = r.random() * TAU
                g = np.array([70, 104, 52]) if r.random() < 0.7 else np.array([104, 134, 62])
                l = r.uniform(0.050, 0.082)
                if math.hypot(x + math.cos(b) * l - 0.5, y + math.sin(b) * l - 0.5) < 0.455:
                    t.leaf(x, y, b, l, l * 0.23, np.clip(g * r.uniform(0.85, 1.15), 0, 255), r.normal(0, 0.3), 3, L, 0.7, 0.32)
            if bloom and layer > 1 and r.random() < 0.42 and d < 0.31:
                flower(t, x, y, r.uniform(0.048, 0.066), (232, 104, 146) if r.random() < 0.75 else (246, 164, 186), L, heart=(180, 60, 96))
        if layer < 3:
            t.dark(0.85)
    return t.done()


def grass(seed, dry, tall=1.0, seeds=False):
    t = Twig(seed)
    r = t.r
    for layer in range(3):
        L = (0.56, 0.80, 1.05)[layer]
        for i in range(30 if tall > 0.9 else 38):
            x = 0.5 + r.normal(0, 0.085)
            lean = (x - 0.5) * 3.2 + r.normal(0, 0.22)
            l = r.uniform(0.42, 0.88) * tall * (1 - 0.35 * abs(lean))
            c = np.array([112, 136, 62]) if r.random() > dry else np.array([188, 166, 104])
            t.leaf(x, 0.985, -math.pi / 2 + lean * 0.62, l, r.uniform(0.0065, 0.0120), np.clip(c * r.uniform(0.82, 1.15), 0, 255), lean * 1.3 + r.normal(0, 0.25), 4, L, 0.6, 0.18)
            if seeds and r.random() < 0.30:
                s = curve(r, x, 0.985, -math.pi / 2 + lean * 0.3, 0.80 * tall, 12, 0.03, 0)
                t.stem(s, 0.0035, 0.002, (176, 156, 100))
                for q in s[8:]:
                    for k in (-1, 1):
                        t.leaf(q[0], q[1], -math.pi / 2 + k * 0.5, 0.040, 0.007, (206, 180, 118), kind=3, light=L, vein=0.1)
        if layer < 2:
            t.dark(0.82)
    return t.done()


def reeds(seed):
    t = Twig(seed)
    r = t.r
    for layer in range(2):
        L = (0.65, 1.05)[layer]
        for i in range(13):
            x = 0.5 + r.normal(0, 0.12)
            lean = (x - 0.5) * 1.2 + r.normal(0, 0.10)
            t.leaf(x, 0.985, -math.pi / 2 + lean * 0.5, r.uniform(0.6, 0.94), r.uniform(0.008, 0.013), np.array([112, 134, 76]) * r.uniform(0.85, 1.15), lean * 0.9, 4, L, 0.6, 0.2)
        for i in range(3):
            s = curve(r, 0.5 + r.normal(0, 0.12), 0.985, -math.pi / 2 + r.normal(0, 0.08), r.uniform(0.70, 0.88), 14, 0.012)
            t.stem(s, 0.0050, 0.0040, (146, 140, 88))
            t.stem(s[10:13], 0.021, 0.021, (104, 66, 42))
        if layer < 1:
            t.dark(0.8)
    return t.done()


def small():
    """four little ones on one cell: ivy, a lily pad, a petal of the lotus, and the skin of a bamboo stem"""
    out = [np.zeros((CELL, CELL, 3)), np.zeros((CELL, CELL)), np.zeros((CELL, CELL, 2))]
    h = CELL // 2

    def put(k, q):
        r, c = divmod(k, 2)
        for o, i in zip(out, q):
            o[r * h:r * h + h, c * h:c * h + h] = i.reshape(h, 2, h, 2, *i.shape[2:]).mean((1, 3)) if i.shape[0] == CELL else i
    t = Twig(71)
    r = t.r
    for layer in range(3):
        L = (0.55, 0.80, 1.05)[layer]
        for i in range(15):
            x, y = r.uniform(0.18, 0.82, 2)
            a = r.normal(math.pi / 2, 0.5)
            g = np.array([66, 98, 56]) * r.uniform(0.85, 1.2)
            s = r.uniform(0.13, 0.18)
            for b, l in ((-1.25, 0.62), (1.25, 0.62), (-0.62, 0.84), (0.62, 0.84), (0, 1.0)):
                t.leaf(x, y, a + b, s * l, s * 0.24, g, 0, 3, L, 0.4, 0.45)
        if layer < 2:
            t.dark(0.8)
    put(0, t.done())
    y, x = np.mgrid[0:h, 0:h]
    x, y = (x + 0.5) / h * 2 - 1, (y + 0.5) / h * 2 - 1
    d, a = np.hypot(x, y), np.arctan2(y, x)
    n = gaussian_filter(R.normal(size=(h, h)), 9)
    n = n / n.std()
    rim = 0.93 + 0.015 * np.sin(a * 7)
    pad = (d < rim) & ~((np.abs(a) < 0.17) & (d > 0.08))
    vein = np.maximum(0, np.cos(a * 11)) ** 40 * (d > 0.1) * (1 - 0.5 * d)
    c = np.stack([0.30 + 0.05 * n, 0.46 + 0.06 * n, 0.24 + 0.03 * n], -1) * (0.82 + 0.26 * d)[..., None]
    c = c * (1 + 0.32 * vein)[..., None]
    c = np.where((d > rim - 0.05)[..., None], c * [1.3, 0.92, 0.8], c)
    put(1, (c, pad * 1.0, np.stack([x, y], -1) * (0.25 * (d > 0.85) - 0.1 * vein)[..., None]))
    u, v = (1 - y) / 2, x  # a petal, its tip up
    w = 0.80 * np.sin(np.clip(u, 0, 1) ** 0.75 * math.pi) ** 0.8
    c = np.stack([0.98 - 0.02 * (1 - u), 0.80 - 0.30 * np.clip(u - 0.45, 0, 1), 0.88 - 0.16 * np.clip(u - 0.45, 0, 1)], -1) * (0.94 + 0.06 * np.cos(v * 26))[..., None]
    put(2, (c, (np.abs(v) < w) * 1.0, np.stack([v * 0.5, 0 * v], -1)))
    v = (y + 1) / 2  # two pieces of stem with a ring between them, all around: x repeats
    grain = gaussian_filter(R.normal(size=(h, h)), (40, 0.8), mode="wrap")
    grain = grain / grain.std()
    c = np.stack([0.48 + 0.03 * grain + 0.05 * n, 0.56 + 0.03 * grain + 0.04 * n, 0.27 + 0.02 * grain], -1)
    ring = np.exp(-((v - 0.5) / 0.012) ** 2)
    pale = np.exp(-((v - 0.535) / 0.02) ** 2)
    c = c * (1 - 0.5 * ring)[..., None] + 0.18 * pale[..., None]
    put(3, (c, np.ones((h, h)), np.stack([0 * v, np.gradient(gaussian_filter(ring, 1.5), axis=0) * 6], -1)))
    return out


CELLS = [lambda: cherry(11, 5), lambda: cherry(12, 4), lambda: cherry(13, 2), lambda: grass(14, 0.75, 0.9, True),
         lambda: fir(21), lambda: fir(22), lambda: fir(23, True), lambda: fir(24, True),
         lambda: bamboo(31), lambda: bamboo(32), lambda: azalea(33, False), lambda: azalea(34, True),
         lambda: grass(41, 0.12), lambda: grass(42, 0.35), lambda: reeds(43), small]
CHERRY, CHERRY2, CHERRY3, HAY, FIR, FIR2, SNOW, SNOW2, BAMBOO, BAMBOO2, BUSH, BLOOM, GRASS, GRASS2, REED, SMALL = range(16)


def sheet():
    S = CELL * 4
    col, a, n = np.zeros((S, S, 3)), np.zeros((S, S)), np.zeros((S, S, 2))
    for i, f in enumerate(CELLS):
        r, c = divmod(i, 4)
        at = np.s_[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL]
        q = f()
        if i != SMALL:  # nothing may touch the neighbour
            e = np.minimum(np.arange(CELL), np.arange(CELL)[::-1])
            q = (q[0], q[1] * (np.minimum(e[:, None], e[None]) > 3), q[2])
        col[at], a[at], n[at] = q
        print("twig", i, "covers", round(float((q[1] > 0.5).mean()), 2), flush=True)
    # the colour runs on under what is clear, so that no rim shows from afar; cell by cell
    full, w = col * a[..., None], a.copy()
    for k in (2, 5, 14, 40):
        s, sw = np.stack([gaussian_filter(full[..., i], k) for i in range(3)], -1), gaussian_filter(w, k)
        full, w = np.where(w[..., None] > 0.05, full, s), np.where(w > 0.05, w, sw)
    col = np.where(a[..., None] > 0.5, col, full / np.maximum(w, 1e-4)[..., None])
    nz = np.stack([n[..., 0] * 0.7, -n[..., 1] * 0.7, np.ones_like(a)], -1)  # green points up
    nz /= np.linalg.norm(nz, axis=-1, keepdims=True)
    u8 = lambda q: (np.clip(q, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(np.dstack([u8(col), u8(a)])).save(f"{OUT}/leaf_color.png")
    Image.fromarray(u8(nz * 0.5 + 0.5)).save(f"{OUT}/leaf_normal.png")
    Image.fromarray(u8(np.clip(0.72 + 0.1 * (1 - a), 0, 1))).save(f"{OUT}/leaf_rough.png")


# ---------------------------------------------------------------- meshes
def cell(c, u, v, sub=None):
    """a place on a twig: u to the right, v from its root (0) to its tip (1)"""
    r, q = divmod(c, 4)
    e = 4 / CELL
    u, v = e + np.asarray(u) * (1 - 2 * e), e + np.asarray(v) * (1 - 2 * e)
    if sub is not None:
        sr, sc = divmod(sub, 2)
        u, v = (sc + u) / 2, ((1 - sr) + v) / 2
    return np.stack([(q + u) / 4, (r + 1 - v) / 4], -1)


def cards(root, way, out, long, wide, which, light, bend=0.0, parts=2, soft=None, mix=0.65):
    """twigs that grow from root along way and face out. bend: how far the tip hangs, in shares of the length. soft: the
    direction the light sees, for a crown that is shaded as one body"""
    n = len(root)
    way = unit(way)
    side = unit(np.cross(way, out))
    face = np.cross(side, way)
    P, U, N = [], [], []
    down = np.array([0, -1.0, 0])
    at = lambda u, v: root + way * (long * v)[:, None] + side * (wide * (u - 0.5))[:, None] + down * (long * bend * v ** 2)[:, None] + face * (wide * 0.20 * (np.abs(u - 0.5) * 2) ** 2 * -1)[:, None]
    grid = [(i / parts, (i + 1) / parts) for i in range(parts)]
    for v0, v1 in grid:
        for t in (((0, v0), (1, v0), (1, v1)), ((0, v0), (1, v1), (0, v1))):
            P.append(np.stack([at(np.full(n, u), np.full(n, v)) for u, v in t], 1))
            U.append(np.stack([np.stack([cell(int(c), u, v) for c in which]) for u, v in t], 1))
    P, U = np.concatenate(P), np.concatenate(U)
    nn = unit(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]))
    f = np.tile(face, (parts * 2, 1))
    nn = np.where(((nn * f).sum(1) < 0)[:, None], -nn, nn)
    N = np.repeat(nn[:, None], 3, 1)
    if soft is not None:
        N = unit(N * (1 - mix) + np.tile(soft, (parts * 2, 1))[:, None] * mix)
    C = np.repeat(np.tile(light, parts * 2)[:, None], 3, 1)
    # both sides are made, with the same normals: a leaf seen from behind is as bright as from the front
    return Soup(np.concatenate([P, P[:, ::-1]]), np.concatenate([N, N[:, ::-1]]), np.concatenate([U, U[:, ::-1]]), np.concatenate([C, C[:, ::-1]]), PLAIN)


def boughs(seed, thick=1.35, tall=11.0):
    """the wood of a cherry: returns it and the places where twigs grow, with their directions"""
    r = np.random.default_rng(seed)
    out, ends = [], []
    prof = lambda k: [(math.cos(t), math.sin(t)) for t in np.linspace(0, TAU, k + 1)[:-1]][::-1]

    def bough(p, d, L, w, deep):
        k = (3, 5, 7, 9)[deep]
        path, rr = [np.array(p, float)], [w]
        d = unit(np.array(d, float))
        for i in range(k):
            d = unit(d + r.normal(0, 0.17, 3) + np.array([0, (0.02, 0.05, 0.03, -0.03)[deep], 0]))
            path.append(path[-1] + d * L / k)
            rr.append(w * (1 - (0.75 if deep == 0 else 0.55) * (i + 1) / k))
        q, rr = np.array(path), np.array(rr)
        s = sweep(q, prof((4, 6, 8, 12)[deep]), None, up=(0.3, 0.2, 1), crease=60, caps=False)
        j = np.linalg.norm(s.P[..., None, :] - q[None, None], axis=3).argmin(2)
        knob = 1 + (0.10 * np.sin(s.P[..., 1] * 1.3 + s.P[..., 0] * 2.1) * np.cos(s.P[..., 2] * 1.7) if deep > 1 else 0)
        s.P = q[j] + (s.P - q[j]) * (rr[j] * knob)[..., None]
        out.append(on(Soup(s.P, smooth(s.P, 60), s.U[..., ::-1]), "timber", 1.15 if deep > 1 else 0.95, BARK))
        if deep <= 1:
            for i in range(1, len(q)):
                ends.append((q[i], unit(q[i] - q[i - 1]), deep))
        if deep == 0:
            return
        for i in range((0, 4, 3, 4)[deep]):
            a = i * TAU / 4 + r.uniform(-0.35, 0.35) if deep == 3 else r.random() * TAU
            side = np.array([math.cos(a), (0, 0.15, 0.22, 0.42)[deep], math.sin(a)])
            way = unit(q[-1] * [1, 0, 1] + 1e-6) if deep < 3 else 0
            n = -1 - (i % 2 if deep == 3 else r.integers(0, 3))
            bough(q[n], d * 0.25 + side + way * 0.6, L * (0, 0.55, 0.60, 0.72)[deep] * r.uniform(0.85, 1.15), rr[n] * 0.80, deep - 1)
    bough((0, -0.5, 0), (0.16, 1, 0.07), tall, thick, 3)
    for i in range(7):  # roots
        a = i * 0.9 + 0.3
        path = [(math.cos(a) * q, y, math.sin(a) * q) for q, y in ((0.45, 1.8), (1.0, 0.7), (1.8, 0.15), (2.9, -0.35))]
        out.append(on(sweep(path, [(0.36 * x, 0.36 * y) for x, y in prof(6)], None, up=(0, 1, 0), crease=60), "timber", 1.1, BARK))
    return join(*out), ends


def tree(seed=36):
    return boughs(seed)[0]


def tree_leaf(seed=36, many=4600):
    ends = boughs(seed)[1]
    r = np.random.default_rng(seed + 1)
    E, D = np.array([e[0] for e in ends]), np.array([e[1] for e in ends])
    mid = E.mean(0) - [0, 2.0, 0]
    k = r.integers(0, len(E), many)
    root = E[k] + r.normal(0, 0.42, (many, 3))
    away = unit(root - mid)
    way = unit(D[k] * 0.5 + away * 0.55 + r.normal(0, 0.62, (many, 3)) + [0, 0.15, 0])
    out = unit(away + r.normal(0, 0.55, (many, 3)))
    long = r.uniform(1.6, 2.7, many)
    height = (root[:, 1] - E[:, 1].min()) / np.ptp(E[:, 1])
    deep = np.linalg.norm((root - mid) / [1, 0.8, 1], axis=1)
    deep = deep / np.quantile(deep, 0.95)
    light = np.clip(0.52 + 0.30 * height + 0.28 * deep, 0.5, 1.12) * r.uniform(0.92, 1.06, many)
    which = r.choice([CHERRY, CHERRY2, CHERRY3], many, p=[0.5, 0.38, 0.12])
    return cards(root, way, out, long, long * r.uniform(0.85, 1.0, many), which, light, 0.10, 1, away)


def pine(seed, far=False):
    r = np.random.default_rng(seed)
    p = log(19.4, 0.60, 5 if far else 9, 2 if far else 7, 0.6, 0.12, False)
    p.H[:] = BARK
    if far:
        return p
    out = [p]
    for i in range(9):  # dead snags under the crown
        a, y = r.random() * TAU, r.uniform(1.6, 4.2)
        d = np.array([math.cos(a), r.uniform(-0.3, 0.1), math.sin(a)])
        q = [np.array([0, y, 0]) + d * s for s in (0.3, r.uniform(0.9, 1.7))]
        g = on(sweep(np.array(q), [(0.07, 0), (0, 0.07), (-0.07, 0), (0, -0.07)], None, up=(0, 1, 0), crease=60), "timber", 0.9, BARK)
        out.append(g)
    return join(*out)


def pine_leaf(seed, snow, far=False):
    """tiers of boughs that hang, each one a flat card and one that stands on edge below it. far: a seventh of the
    triangles, for trees that are only seen from a distance"""
    r = np.random.default_rng(seed)
    roots, ways, outs, longs, wides, lights, kinds, softs = ([] for _ in range(8))
    tiers = 17 if far else 23
    for t in range(tiers):
        u = t / (tiers - 1)
        y = 3.9 + 14.9 * (1 - (1 - u) ** 1.12)
        reach = 5.7 * (1 - u) ** 0.78 + 0.95
        n = int(round(6 - 0.6 * u if far else 9 - 3 * u))
        a0 = r.random() * TAU
        for i in range(n):
            a = a0 + (i + r.uniform(-0.3, 0.3)) / n * TAU
            L = reach * r.uniform(0.80, 1.15)
            d = np.array([math.cos(a), (0.26 if far else 0.30) + 0.45 * u + r.normal(0, 0.05), math.sin(a)])
            flat_ = unit(d * [1, 0, 1])
            up = np.array([0, 1.0, 0])
            roll = r.normal(0, 0.34 if far else 0.24)
            side = np.cross(flat_, up)
            for edge in (0, 1):
                if edge and (far or u > 0.9 or r.random() < 0.25):
                    continue
                roots.append(np.array([0, y - 0.05 * edge, 0]) - flat_ * 0.05)
                ways.append(d - (up * 0.10 if edge else 0))
                outs.append(unit(up + side * (roll + (1.15 if edge and i % 2 else -1.15 if edge else 0))))
                longs.append(L * (0.92 if edge else 1.0)), wides.append((L * 0.62 + 0.7) * (0.8 if edge else 1.35 if far else 1.0))
                lights.append((0.72 + 0.36 * u) * (0.72 if edge else 1.0) * r.uniform(0.9, 1.08))
                kinds.append((SNOW if r.random() < 0.5 else SNOW2) if snow and (not edge or r.random() < 0.4) else FIR if r.random() < 0.5 else FIR2)
                softs.append(unit(flat_ * 0.8 + up * (0.55 + 0.4 * u)))
    f = np.array
    tip = cards(f([[0, 18.4, 0]] * 3), f([[0, 1.0, 0]] * 3), f([[1, 0, 0], [-0.5, 0, 0.87], [-0.5, 0, -0.87]]), f([2.1] * 3), f([1.0] * 3), [SNOW if snow else FIR] * 3, f([1.08] * 3), 0, 1)
    return join(cards(f(roots), f(ways), f(outs), f(longs), f(wides), kinds, f(lights), 0.40, 2 if far else 4, f(softs), 0.55), tip)


def stalks(seed, n=7, wide=(1.7, 0.7)):
    """a stand of bamboo, stems and leaves in one"""
    r = np.random.default_rng(seed)
    out, roots, ways, faces = [], [], [], []
    for i in range(n):
        x, z, H = r.uniform(-wide[0], wide[0]), r.uniform(-wide[1], wide[1]), r.uniform(12, 19)
        lean = r.normal(0, 0.055, 2)
        arch = r.normal(0, 0.012, 2)
        at = lambda y: np.array([x + lean[0] * y + arch[0] * y * y * 0.5, y, z + lean[1] * y + arch[1] * y * y * 0.5])
        tone, w0 = r.uniform(0.80, 1.10), r.uniform(0.15, 0.23)
        seg = 1.7
        y = -0.3
        while y < H:
            y2 = min(y + seg, H)
            w1, w2 = w0 * (1 - 0.72 * max(y, 0) / H), w0 * (1 - 0.72 * y2 / H)
            a, b = at(y), at(y2)
            for q in range(7):
                t0, t1 = q / 7 * TAU, (q + 1) / 7 * TAU
                c = lambda p, w, t: p + np.array([math.cos(t), 0, math.sin(t)]) * w
                for tri, uv in (((c(a, w1, t0), c(b, w2, t1), c(a, w1, t1)), ((q / 7, 0.02), ((q + 1) / 7, 0.98), ((q + 1) / 7, 0.02))), ((c(a, w1, t0), c(b, w2, t0), c(b, w2, t1)), ((q / 7, 0.02), (q / 7, 0.98), ((q + 1) / 7, 0.98)))):
                    N = np.array([[math.cos(t), 0.0, math.sin(t)] for t in (t0, t1, t1)]) if uv[1][0] != q / 7 else np.array([[math.cos(t), 0.0, math.sin(t)] for t in (t0, t0, t1)])
                    out.append(Soup([np.array(tri)], [N], [cell(SMALL, [k[0] for k in uv], [k[1] for k in uv], 3)], tone * (0.55 + 0.5 * min(1, max(y, 0) / 7)), PLAIN))
            y = y2
        for _ in range(int(H * 1.75)):
            u = r.uniform(0.36, 1.0) ** 0.8
            a = r.random() * TAU
            roots.append(at(H * u)), ways.append([math.cos(a), r.uniform(-0.1, 0.75), math.sin(a)])
            faces.append(unit(np.array([math.cos(a) * 0.4, 1, math.sin(a) * 0.4]) + r.normal(0, 0.4, 3)))
    roots, ways, faces = np.array(roots), np.array(ways), np.array(faces)
    m = len(roots)
    long = r.uniform(1.9, 3.1, m)
    soft = unit(ways * [1, 0, 1] + [0, 0.7, 0])
    out.append(cards(roots, ways, faces, long, long * 0.95, r.choice([BAMBOO, BAMBOO2], m), (0.62 + 0.42 * roots[:, 1] / 19) * r.uniform(0.9, 1.1, m), 0.35, 2, soft, 0.5))
    return join(*out)


def bush(seed, bloom=0.5, size=(2.15, 1.45, 1.45), many=520):
    """a clipped bush of the garden, four studs of a hedge"""
    r = np.random.default_rng(seed)
    core = rock(r, 1.0, 1.0, 0.06, 1)
    core.P = core.P * np.array(size) * 0.80 + [0, size[1] * 0.92, 0]
    core.U = np.broadcast_to(cell(BUSH, 0.5, 0.5), core.U.shape).copy() + (core.P[..., [0, 1]] * 0.012)
    core.C = np.full_like(core.C, 0.34)
    core.H[:] = PLAIN
    v = unit(r.normal(size=(many, 3)))
    v[:, 1] = np.abs(v[:, 1]) * 1.05 - 0.25
    v = unit(v)
    p = v * np.array(size) * r.uniform(0.86, 1.04, (many, 1)) + [0, size[1] * 0.92, 0]
    p[:, 1] = np.maximum(p[:, 1], 0.25)
    n = unit(v / np.array(size))
    way = unit(np.cross(n, unit(r.normal(size=(many, 3)))) + n * 0.45)
    long = r.uniform(1.0, 1.5, many)
    which = np.where(r.random(many) < bloom, BLOOM, BUSH)
    light = np.clip(0.56 + 0.42 * (p[:, 1] / (size[1] * 1.9)), 0.4, 1.05) * r.uniform(0.9, 1.08, many)
    return join(core, cards(p - way * long[:, None] * 0.5, way, n, long, long, which, light, 0.0, 1, n, 0.7))


def tufts(seed, kinds, n=9, reach=1.8, tall=(0.55, 1.05), fold=3):
    r = np.random.default_rng(seed)
    roots, ways, outs, longs, which, lights = [], [], [], [], [], []
    for i in range(n):
        a, d = r.random() * TAU, reach * math.sqrt(r.random())
        p, h, k = np.array([math.cos(a) * d, -0.06, math.sin(a) * d]), r.uniform(*tall), r.choice(kinds)
        a0, tone = r.random() * TAU, r.uniform(0.86, 1.08)
        for q in range(fold):
            b = a0 + q * math.pi / fold
            roots.append(p), ways.append([r.normal(0, 0.10), 1, r.normal(0, 0.10)]), outs.append([math.cos(b), 0.001, math.sin(b)])
            longs.append(h), which.append(k), lights.append(tone)
    f = np.array
    up = np.tile([0.0, 1.0, 0.0], (len(roots), 1))
    return cards(f(roots), f(ways), f(outs), f(longs), f(longs) * 1.05, which, f(lights), 0.0, 1, up, 0.85)


def ivy(seed, wide=5.0, tall=4.6, many=210):
    """a creeper on a wall that looks along +z"""
    r = np.random.default_rng(seed)
    x, y = r.uniform(-1, 1, many), r.random(many) ** 0.85
    keep = np.abs(x) < 0.35 + 0.65 * (1 - y) + 0.22 * np.sin(y * 9 + x * 3)
    x, y = x[keep] * wide / 2, y[keep] * tall
    n = len(x)
    p = np.stack([x, y, r.uniform(0.03, 0.22, n)], 1)
    a = r.normal(-math.pi / 2, 0.8, n)
    way = np.stack([np.cos(a), np.sin(a), r.normal(0.12, 0.10, n)], 1)
    face = unit(np.stack([r.normal(0, 0.25, n), r.normal(0.2, 0.25, n), np.ones(n)], 1))
    long = r.uniform(0.9, 1.4, n)
    s = cards(p - unit(way) * long[:, None] * 0.5, way, face, long, long, [SMALL] * n, r.uniform(0.75, 1.08, n), 0, 1, face, 0.4)
    r_, q = divmod(SMALL, 4)  # onto the ivy in the corner of its cell
    u = (s.U * 4 - [q, r_])
    s.U = (np.array([q, r_]) + u * 0.5) / 4
    return s


def lilies(seed, n=7, reach=(3.4, 2.2)):
    r = np.random.default_rng(seed)
    out = []
    for i in range(n):
        a, d, w = r.random() * TAU, math.sqrt(r.random()), r.uniform(0.5, 1.0)
        c = np.array([math.cos(a) * d * reach[0], 0.02 + 0.012 * i, math.sin(a) * d * reach[1]])
        b = r.random() * TAU
        e1, e2 = np.array([math.cos(b), 0.02, math.sin(b)]) * w, np.array([-math.sin(b), 0.02, math.cos(b)]) * w
        P = np.array([[c - e1 - e2, c + e1 + e2, c + e1 - e2], [c - e1 - e2, c - e1 + e2, c + e1 + e2]])
        U = np.stack([cell(SMALL, [0, 1, 1], [0, 1, 0], 1), cell(SMALL, [0, 0, 1], [0, 1, 1], 1)])
        out.append(Soup(P, np.broadcast_to([0, 1.0, 0], P.shape).copy(), U, r.uniform(0.85, 1.1), PLAIN))
        if i % 3 == 0:  # a lotus on it
            c = c + [0, 0.05, 0]
            for ring, (k, rise, L) in enumerate(((8, 0.35, 0.60), (7, 0.85, 0.54), (5, 1.7, 0.44))):
                g = np.arange(k) / k * TAU + ring * 0.4
                way = np.stack([np.cos(g), np.full(k, rise), np.sin(g)], 1)
                face = unit(np.stack([-np.cos(g) * rise, np.ones(k), -np.sin(g) * rise], 1))
                s = cards(np.tile(c, (k, 1)), way, face, np.full(k, L), np.full(k, L * 0.62), [SMALL] * k, np.full(k, 1.0), -0.2, 2, face, 0.5)
                r_, q = divmod(SMALL, 4)
                u = s.U * 4 - [q, r_]
                s.U = (np.array([q, r_]) + [0, 0.5] + u * 0.5) / 4
                out.append(s)
    return join(*out)


KIT = dict(Tree=tree, Tree_leaf=tree_leaf, Pine=lambda: pine(8), Pine_leaf=lambda: pine_leaf(8, False), PineSnow=lambda: pine(9), PineSnow_leaf=lambda: pine_leaf(9, True),
           PineFar=lambda: pine(8, True), PineFar_leaf=lambda: pine_leaf(8, False, True), PineSnowFar=lambda: pine(9, True), PineSnowFar_leaf=lambda: pine_leaf(9, True, True),
           Bamboo_leaf=lambda: stalks(3), Bush_leaf=lambda: bush(4), Grass_leaf=lambda: tufts(5, (GRASS, GRASS, GRASS2)), Hay_leaf=lambda: tufts(6, (HAY, GRASS2, HAY), 7, 1.6, (0.7, 1.35)),
           Reeds_leaf=lambda: tufts(7, (REED,), 6, 1.3, (2.0, 3.2)), Ivy_leaf=lambda: ivy(8), Lilies_leaf=lambda: lilies(9))


def main():
    names = sys.argv[1:] or ["sheet"] + list(KIT)
    if "sheet" in names:
        sheet()
        names.remove("sheet")
    path = os.path.join(OUT, "grounds.npz")
    done = {k: v for k, v in np.load(path).items()}
    for n in names:
        s = KIT[n]()
        assert s.U.min() > 0 and s.U.max() < 1, n
        if not n.endswith("_leaf"):
            shade(s, GROUND, 5.0, 40, 1.1, 0.32)
        m = weld(s)
        print(f"{n:14s} {len(m['V']):6d} corners {len(m['T']):6d} triangles  size {np.round(np.ptp(m['V'], axis=0), 2)} from {np.round(m['V'].min(0), 2)}", flush=True)
        assert len(m["T"]) <= 20000 and len(m["V"]) < 60000, n
        for k in [k for k in done if k.startswith(n + ".")]:
            del done[k]
        for k, v in m.items():
            done[f"{n}.{k}"] = v
    np.savez_compressed(path, **done)
    json.dump(dict(hues=HUES), open(os.path.join(OUT, "grounds.json"), "w"))


if __name__ == "__main__":
    main()
