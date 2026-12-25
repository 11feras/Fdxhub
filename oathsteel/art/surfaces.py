"""The ground under the maps and the plain parts on it: pictures that repeat without a seam, for the materials of the
engine (rock, snow, grass, cobbles, planks ...). They are nearly without a colour of their own, because the engine
multiplies them with the colour of the part or of the terrain.

Grass, pebbles and leaves are really laid out one by one: every blade is drawn with its own height, and what lies on
top covers what is below.

    python surfaces.py [Snow Rock ...]     writes out/mat/<Name>_color.png, _normal.png, _rough.png (_glow.png, _metal.png)"""
import math
import os
import sys
import numpy as np
import numba as nb
from PIL import Image

OUT = os.environ.get("ART_OUT", "/tmp/claude-0/s/025640417456/scratchpad/bl/out") + "/mat"
SIZE = int(os.environ.get("MAT", 1024))
FINE = SIZE / 1024  # softening and edges are measured in texels of a small picture
TAU = 2 * math.pi


# ---------------------------------------------------------------- noise that repeats
def grid(n):
    a = (np.arange(n) + 0.5) / n
    return np.meshgrid(a, a)


X, Y = grid(SIZE)


def noise(fx, fy=None, seed=0, oct=1, gain=0.5, x=None, y=None):
    """smooth noise, about -1..1, with a whole number of waves over the tile"""
    x, y = X if x is None else x, Y if y is None else y
    fy = fy or fx
    return _noise(np.ascontiguousarray(x, np.float64), np.ascontiguousarray(y, np.float64), fx, fy, seed, oct, gain)


@nb.jit(nopython=True, cache=True)
def _table(seed, n):
    np.random.seed(seed)
    return np.random.random(n) * 2 * math.pi


@nb.jit(nopython=True, fastmath=True, parallel=True, cache=True)
def _noise(x, y, fx, fy, seed, oct, gain):
    h, w = x.shape
    out = np.zeros((h, w))
    amp, total = 1.0, 0.0
    for o in range(oct):
        g = _table(seed * 97 + o, fx * fy)
        for r in nb.prange(h):
            for c in range(w):
                u, v = x[r, c] * fx, y[r, c] * fy
                i, j = int(math.floor(u)), int(math.floor(v))
                a, b = u - i, v - j
                q = 0.0
                for di in range(2):
                    for dj in range(2):
                        t = g[((j + dj) % fy) * fx + (i + di) % fx]
                        p, s = a - di, b - dj
                        wa, wb = 1 - abs(p), 1 - abs(s)
                        wa, wb = wa * wa * wa * (wa * (wa * 6 - 15) + 10), wb * wb * wb * (wb * (wb * 6 - 15) + 10)
                        q += wa * wb * (math.cos(t) * p + math.sin(t) * s)
                out[r, c] += amp * q * 1.5
        total += amp
        amp *= gain
        fx, fy = fx * 2, fy * 2
    return out / total


@nb.jit(nopython=True, fastmath=True, parallel=True, cache=True)
def _cells(x, y, fx, fy, px, py, no):
    h, w = x.shape
    A, B, N, VX, VY = np.empty((h, w)), np.empty((h, w)), np.empty((h, w)), np.empty((h, w)), np.empty((h, w))
    for r in nb.prange(h):
        for c in range(w):
            u, v = x[r, c] * fx, y[r, c] * fy
            i, j = int(math.floor(u)), int(math.floor(v))
            a, b, n, vx, vy = 9.0, 9.0, 0.0, 0.0, 0.0
            for di in range(-2, 3):
                for dj in range(-2, 3):
                    ii, jj = (i + di) % fx, (j + dj) % fy
                    dx, dy = i + di + px[jj, ii] - u, j + dj + py[jj, ii] - v
                    d = math.sqrt(dx * dx + dy * dy)
                    if d < a:
                        a, b, n, vx, vy = d, a, no[jj, ii], dx, dy
                    elif d < b:
                        b = d
            A[r, c], B[r, c], N[r, c], VX[r, c], VY[r, c] = a, b, n, vx, vy
    return A, B, N, VX, VY


def cells(fx, seed=0, fy=None, x=None, y=None, even=0.0):
    """distance to the nearest and second nearest of scattered points, a number for the nearest, and the way to it"""
    fy = fy or fx
    x, y = X if x is None else x, Y if y is None else y
    r = np.random.default_rng(seed)
    q = lambda: 0.5 + (r.random((fy, fx)) - 0.5) * (1 - even)
    return _cells(np.ascontiguousarray(x), np.ascontiguousarray(y), fx, fy, q(), q(), r.random((fy, fx)))


@nb.jit(nopython=True, fastmath=True, cache=True)
def _chisel(H, I, at, R, gx, gy, z0, ids):
    """cuts flat faces: at every place whatever stands above a leaning plane is taken off"""
    n = H.shape[0]
    for q in range(len(at)):
        x, y, r = at[q, 0] * n, at[q, 1] * n, R[q] * n
        m = int(r) + 1
        i0, j0 = int(x), int(y)
        z = z0[q]
        for dj in range(-m, m + 1):
            for di in range(-m, m + 1):
                d = (di * di + dj * dj) / (r * r)
                if d >= 1:
                    continue
                top = z + (gx[q] * di + gy[q] * dj) / n + R[q] * 0.9 * d * d * d  # it runs out towards the rim, so no round outline is left
                j, i = (j0 + dj) % n, (i0 + di) % n
                if top < H[j, i]:
                    H[j, i], I[j, i] = top, ids[q]


def chisel(h, n, size, lean, deep, seed, keep=0.6):
    """h: height in shares of the tile. size: from, to. lean: how steep the faces are. deep: how far they go below the
    middle height of the place, so only what stands out is cut. Returns height and the number of the face"""
    r = np.random.default_rng(seed)
    H, I = h.astype(np.float64).copy(), np.zeros_like(h)
    for k in range(4):  # large faces first
        R = size[1] * (size[0] / size[1]) ** ((k + r.random(n)) / 4)
        soft = blur(H, size[1] * (size[0] / size[1]) ** (k / 4) * 1024 * 0.45)
        gy, gx = np.gradient(soft, 1 / SIZE)
        at = r.random((n, 2))
        j, i = (at[:, 1] * SIZE).astype(int) % SIZE, (at[:, 0] * SIZE).astype(int) % SIZE
        a, t = r.random(n) * TAU, lean * r.random(n) ** 0.7
        _chisel(H, I, at, R, keep * gx[j, i] + np.cos(a) * t, keep * gy[j, i] + np.sin(a) * t, soft[j, i] + R * deep * (r.random(n) - 0.65), r.random(n))
    return H, I


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)
    return a + (np.asarray(b) - a) * (t[..., None] if t.ndim == 2 else t)


def rgb(*c):
    return np.array(c, float) / 255


def flat(c):
    return np.broadcast_to(np.asarray(c, float), X.shape + (3,)).copy()


def blur(h, k):
    """a soft copy, over the edges of the tile. k in texels of a picture of 1024"""
    k = k * FINE
    f = np.fft.rfft2(h)
    fy, fx = np.fft.fftfreq(h.shape[0])[:, None], np.fft.rfftfreq(h.shape[1])[None]
    return np.fft.irfft2(f * np.exp(-2 * (math.pi * k) ** 2 * (fx ** 2 + fy ** 2)), s=h.shape)


def warp(f, amount, seed, oct=3):
    return (X + amount * noise(f, seed=seed, oct=oct)) % 1, (Y + amount * noise(f, seed=seed + 1, oct=oct)) % 1


def cracks(f, seed, wide, bend=0.03, share=0.3):
    x, y = warp(5, bend, seed + 1, 4)
    a, b, *_ = cells(f, seed, x=x, y=y)
    return (1 - step(0, wide, b - a)) * step(-0.05, share, noise(4, seed=seed + 3, oct=2))


def ridge(f, seed, oct=5, gain=0.5, x=None, y=None):
    """sharp crests, 0..1"""
    out, amp, all_ = 0, 1.0, 0
    for o in range(oct):
        out, all_ = out + amp * (1 - np.abs(noise(f * 2 ** o, seed=seed + o, x=x, y=y)) * 1.6).clip(0, 1) ** 2, all_ + amp
        amp *= gain
    return out / all_


def shade(h, reach=(3, 10, 30), tile=10.0):
    """how much of the sky a hollow still sees, from soft copies of the height (in studs)"""
    dark = 0
    for k in reach:
        dark = dark + np.clip((blur(h, k) - h) / (k * tile / 1024) * 1.1, 0, 1.4)
    return np.clip(1 - dark / len(reach) * 1.5, 0.12, 1)


# ---------------------------------------------------------------- things laid out one by one
@nb.jit(nopython=True, fastmath=True, cache=True)
def _blades(H, T, S, I, at, turn, long, wide, bend, base, rise, ids):
    """thin leaves: a curve from at, turned and bent, wide in the lower third and pointed at the end"""
    n = H.shape[0]
    for q in range(len(at)):
        x, y = at[q, 0] * n, at[q, 1] * n
        L, w = long[q] * n, wide[q] * n
        k = max(4, int(L * 1.6))
        a = turn[q]
        for s in range(k + 1):
            t = s / k
            z = base[q] + rise[q] * (t * (1.55 - 0.75 * t))
            ww = w * min(1.0, 0.55 + 1.6 * t) * (1 - t ** 2.2)
            cx, cy = math.cos(a), math.sin(a)
            m = int(math.ceil(ww * 1.6)) + 1
            for e in range(-m, m + 1):
                v = e / m
                px, py = x - cy * v * ww, y + cx * v * ww
                i, j = int(math.floor(px)) % n, int(math.floor(py)) % n
                zz = z + 0.35 * ww / n * (1 - abs(v))  # a fold along the middle
                if zz > H[j, i]:
                    H[j, i], T[j, i], S[j, i], I[j, i] = zz, t, v, ids[q]
            x += cx * L / k
            y += cy * L / k
            a += bend[q] / k


@nb.jit(nopython=True, fastmath=True, cache=True)
def _domes(H, T, S, I, at, r, squash, turn, high, base, bump, ids):
    """pebbles and clods: half balls, squashed and uneven"""
    n = H.shape[0]
    for q in range(len(at)):
        x, y, R = at[q, 0] * n, at[q, 1] * n, r[q] * n
        ca, sa, m = math.cos(turn[q]), math.sin(turn[q]), int(math.ceil(R * 1.35))
        for dj in range(-m, m + 1):
            for di in range(-m, m + 1):
                u, v = (di * ca + dj * sa) / R, (-di * sa + dj * ca) / (R * squash[q])
                g = math.atan2(v, u)
                edge = 1 + bump[q] * (0.5 * math.sin(2 * g + ids[q] * 40) + 0.32 * math.sin(3 * g + ids[q] * 90) + 0.18 * math.sin(5 * g + ids[q] * 170))
                d = math.sqrt(u * u + v * v) / edge
                if d >= 1:
                    continue
                z = base[q] + high[q] * (1 - d ** 2.6) ** 0.62
                i, j = (int(math.floor(x)) + di) % n, (int(math.floor(y)) + dj) % n
                if z > H[j, i]:
                    H[j, i], T[j, i], S[j, i], I[j, i] = z, d, 2.0, ids[q]


@nb.jit(nopython=True, fastmath=True, cache=True)
def _leaves(H, T, S, I, at, r, slim, turn, tilt, base, ids):
    """fallen leaves: pointed at both ends, with a vein and a curl"""
    n = H.shape[0]
    for q in range(len(at)):
        x, y, R = at[q, 0] * n, at[q, 1] * n, r[q] * n
        ca, sa, m = math.cos(turn[q]), math.sin(turn[q]), int(math.ceil(R)) + 1
        for dj in range(-m, m + 1):
            for di in range(-m, m + 1):
                u, v = (di * ca + dj * sa) / R, (-di * sa + dj * ca) / R
                if abs(u) >= 1:
                    continue
                w = slim[q] * (1 - u * u) ** 0.8 * (1 - 0.25 * u)
                if abs(v) >= w:
                    continue
                s = v / w
                z = base[q] + r[q] * (0.10 + tilt[q] * u + 0.16 * s * s - 0.05 * (abs(v) < 0.02))
                i, j = (int(math.floor(x)) + di) % n, (int(math.floor(y)) + dj) % n
                if z > H[j, i]:
                    H[j, i], T[j, i], S[j, i], I[j, i] = z, u, s, ids[q]


class Pile:
    """what lies on the ground: the height (in shares of the tile), and for every texel what it belongs to"""

    def __init__(self, h, seed=0):
        self.H = h.astype(np.float64).copy()
        self.T, self.S, self.I = np.zeros_like(self.H), np.full_like(self.H, 9.0), np.zeros_like(self.H)
        self.r = np.random.default_rng(seed)

    def place(self, n, where=None):
        at = self.r.random((int(n), 2))
        if where is not None:  # fewer where the picture `where` is dark
            j, i = (at[:, 1] * SIZE).astype(int), (at[:, 0] * SIZE).astype(int)
            at = at[self.r.random(len(at)) < where[j, i]]
        return at

    def floor(self, at, ground):
        return ground[(at[:, 1] * SIZE).astype(int) % SIZE, (at[:, 0] * SIZE).astype(int) % SIZE]

    def blades(self, n, long, wide, rise, bend=1.0, where=None, comb=None, clump=0, stray=0.55):
        """comb: a picture of the direction they lean to, in turns; clump: so many grow from one place"""
        r, ground = self.r, blur(self.H, 2)
        at = self.place(n / max(clump, 1), where)
        if clump:
            at = np.repeat(at, clump, 0) + r.normal(0, long[0] * 0.10, (len(at) * clump, 2))
            at %= 1
        k = len(at)
        turn = r.random(k) * TAU
        if comb is not None:
            turn = self.floor(at, comb) * TAU + r.normal(0, stray, k)
        L = r.uniform(*long, k)
        old = self.H.copy()
        ids = r.random(k)
        _blades(self.H, self.T, self.S, self.I, at, turn, L, r.uniform(*wide, k), r.normal(0, bend, k), self.floor(at, ground), L * r.uniform(*rise, k), ids)
        return self.H > old + 1e-9

    def domes(self, n, size, high=0.5, squash=(0.6, 1), bump=0.16, where=None, sink=0.3, power=2.2):
        r, ground = self.r, blur(self.H, 3)
        at = self.place(n, where)
        k = len(at)
        R = size[0] + (size[1] - size[0]) * r.random(k) ** power
        o = np.argsort(R)  # small ones first, the large lie on them
        at, R = at[o], R[o]
        old = self.H.copy()
        _domes(self.H, self.T, self.S, self.I, at, R, r.uniform(*squash, k), r.random(k) * TAU, R * high, self.floor(at, ground) - R * high * sink, np.full(k, bump), r.random(k))
        return self.H > old + 1e-9

    def leaves(self, n, size, slim=(0.3, 0.5), where=None):
        r, ground = self.r, blur(self.H, 4)
        at = self.place(n, where)
        k = len(at)
        old = self.H.copy()
        _leaves(self.H, self.T, self.S, self.I, at, r.uniform(*size, k), r.uniform(*slim, k), r.random(k) * TAU, r.normal(0, 0.16, k), self.floor(at, ground), r.random(k))
        return self.H > old + 1e-9


# ---------------------------------------------------------------- the pictures
def save(name, col, h, rough, tile=10.0, deep=1.0, level=0.80, glow=None, metal=None, ao=True, tint=0.0):
    """h: height in studs. The colour is scaled so that its middle brightness is `level` (as seen, 0 to 1): the
    colour of the part then comes out as it was meant. tint: how much of its own colour the picture keeps"""
    os.makedirs(OUT, exist_ok=True)
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * tile / SIZE)
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * tile / SIZE)
    n = np.stack([-dx * deep, dy * deep, np.ones_like(h)], -1)  # green points up, as the engine wants it
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    if ao:
        col = col * shade(h, tile=tile)[..., None]
    lin = np.clip(col, 0, None) ** 2.2
    mean = lin.reshape(-1, 3).mean(0)
    grey = mean @ [0.2126, 0.7152, 0.0722]
    own = grey * (1 - tint) + mean * tint  # the middle colour that is left in the picture
    lin = lin / mean * own / grey * level ** 2.2
    # what is too bright is bent down softly instead of being cut off
    lin = np.where(lin > 0.7, 0.7 + 0.3 * (1 - np.exp(-(lin - 0.7) / 0.3)), lin)
    col = lin ** (1 / 2.2)
    for k, a in dict(color=col, normal=n * 0.5 + 0.5, rough=np.broadcast_to(rough, h.shape)).items():
        Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/{name}_{k}.png")
    for k, a in dict(glow=glow, metal=metal).items():
        if a is not None:
            Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/{name}_{k}.png")


ALL = {}


def surface(f):
    ALL[f.__name__] = f
    return f


def edges(h, k=5, gain=14):
    """where stone is worn: just above its surroundings"""
    return np.clip((h - blur(h, k)) * gain, 0, 1)


@surface
def Rock():
    """broken mountain rock: large leaning faces, split again and again, with rubble in the clefts"""
    x, y = warp(4, 0.030, 1, 4)
    base = 0.10 * noise(3, seed=2, oct=6, gain=0.62, x=x, y=y) + 0.035 * ridge(6, 3, 4, 0.6)
    H, k = chisel(base, 420, (0.018, 0.24), 0.40, 0.10, 7)
    h1, k2 = chisel(H + 0.0050 * noise(26, seed=6, oct=5, gain=0.66), 3000, (0.005, 0.040), 0.40, 0.10, 8, 0.9)
    fine, mid = noise(60, seed=13, oct=4, gain=0.62), noise(9, seed=14, oct=5)
    bed = noise(3, 42, seed=11, oct=3, gain=0.6, x=x, y=(y + 0.22 * noise(2, seed=5, oct=3)) % 1)  # the beds it was laid down in
    cr = cracks(3, 15, 0.014, 0.06, 0.4)
    big = ridge(3, 9, 3, 0.55, x=x, y=y)
    h = 10 * h1 * 0.80 + 0.42 * big + 0.16 * noise(6, seed=10, oct=3, x=x, y=y) + 0.026 * bed + 0.016 * fine - 0.08 * cr
    low = step(0.03, 0.16, blur(h, 14) - h)
    p = Pile(h / 10, 3)
    rub = p.domes(5200, (0.0012, 0.0060), 0.7, (0.55, 1), 0.24, low * 0.8)
    h = p.H * 10
    c = flat(rgb(150, 146, 140)) * (1 + 0.12 * mid + 0.13 * fine + 0.12 * bed + 0.18 * (k - 0.5) + 0.16 * (k2 - 0.5))[..., None]
    c = mix(c, c * rgb(232, 206, 174), step(0.0, 0.6, noise(3, seed=21, oct=5)) * 0.6)  # rust runs out of the iron in it
    c = mix(c, c * rgb(190, 204, 222), step(0.1, 0.6, noise(4, seed=23, oct=4)) * 0.45)
    lx, ly = warp(24, 0.012, 33)
    la, _, lk, *_ = cells(26, 31, x=lx, y=ly)
    lich = (1 - step(0.14, 0.42, la + 0.2 * np.abs(noise(60, seed=35, oct=2)))) * (lk > 0.70) * step(0.0, 0.3, noise(4, seed=36, oct=3)) * (1 - rub)
    c = mix(c, np.where((lk > 0.88)[..., None], rgb(176, 140, 82), rgb(172, 178, 158)), lich * 0.5)
    c = mix(c, np.minimum(c * 1.45, 1), edges(h, 4, 10) * 0.55)
    c = c * (1 - 0.30 * low - 0.45 * cr)[..., None]
    c = np.where(rub[..., None], c * (0.75 + 0.5 * p.I)[..., None], c)
    save("Rock", c, h, np.clip(0.86 + 0.07 * fine - 0.06 * lich, 0.6, 1), tint=0.2)


@surface
def Slate():
    """cut and worn grey stone that splits in thin layers"""
    x, y = warp(5, 0.020, 41, 4)
    base = 0.030 * noise(3, seed=42, oct=5, gain=0.55, x=x, y=y)
    H, k = chisel(base, 380, (0.020, 0.26), 0.035, 0.020, 43, 0.35)
    fine, mid = noise(70, seed=44, oct=4, gain=0.62), noise(8, seed=45, oct=5)
    lv = H * 10 * 15 + 0.30 * noise(18, seed=49, oct=4)  # it breaks along its layers
    thin = (np.floor(lv) + step(0.0, 0.30, lv - np.floor(lv))) / 15
    H2, k2 = chisel(0.6 * thin / 10 + 0.4 * H + 0.0010 * noise(40, seed=50, oct=4, gain=0.6), 2400, (0.006, 0.05), 0.05, 0.020, 48, 0.8)
    grain = noise(7, 90, seed=46, oct=3, x=x, y=(y + 0.03 * noise(5, seed=54, oct=3)) % 1) * step(-0.3, 0.4, noise(6, seed=56, oct=3))
    cr = cracks(4, 47, 0.012, 0.05, 0.4)
    h = 10 * H2 * 1.5 + 0.007 * fine + 0.005 * grain - 0.050 * cr
    c = flat(rgb(148, 150, 154)) * (1 + 0.10 * mid + 0.10 * fine + 0.07 * grain + 0.14 * (k - 0.5) + 0.12 * (k2 - 0.5))[..., None]
    c = mix(c, c * rgb(224, 208, 188), step(0.1, 0.6, noise(3, seed=53, oct=4)) * 0.5)
    c = mix(c, np.minimum(c * 1.4, 1), edges(h, 4, 16) * 0.55)
    c = c * (1 - 0.5 * cr)[..., None]
    save("Slate", c, h, np.clip(0.72 + 0.09 * fine + 0.08 * noise(5, seed=55, oct=3), 0.5, 1), tint=0.15)


@surface
def Granite():
    """fine crystals, dressed flat with a pointed hammer"""
    a, b, k, *_ = cells(170, 61)
    _, _, k2, *_ = cells(250, 62)
    big, mid, fine = noise(4, seed=63, oct=5), noise(18, seed=65, oct=4), noise(110, seed=64, oct=3, gain=0.7)
    H, f = chisel(0.004 * big + 0.0020 * mid + 0.0012 * noise(60, seed=69, oct=3), 3000, (0.007, 0.045), 0.08, 0.03, 66, 0.4)
    cr = cracks(3, 67, 0.013, 0.05, 0.4)
    h = 10 * H * 1.6 + 0.007 * fine + 0.004 * (k - 0.5) - 0.045 * cr
    c = flat(rgb(156, 150, 146)) * (1 + 0.12 * big + 0.08 * mid + 0.08 * fine + 0.10 * (f - 0.5))[..., None]
    c = mix(c, rgb(84, 82, 84), (k > 0.80) * 0.50)
    c = mix(c, rgb(210, 202, 194), (k < 0.20) * 0.45)
    c = mix(c, rgb(186, 150, 134), ((k > 0.42) & (k < 0.52)) * 0.4)
    c = mix(c, rgb(240, 238, 232), (k2 > 0.97) * 0.6)
    c = mix(c, np.minimum(c * 1.3, 1), edges(h, 4, 16) * 0.4)
    c = c * (1 - 0.5 * cr)[..., None]
    c = mix(c, c * 0.72, step(0.1, 0.6, noise(3, 5, seed=68, oct=5)) * 0.6)
    save("Granite", c, h, np.clip(0.72 + 0.08 * fine + 0.10 * big - 0.12 * (k2 > 0.97), 0.4, 1), tint=0.15)


@surface
def Limestone():
    """pale stone, soft enough for rain to eat"""
    big, mid, fine = noise(3, seed=71, oct=6), noise(11, seed=72, oct=5), noise(120, seed=73, oct=3, gain=0.7)
    H, k = chisel(0.014 * big + 0.006 * mid, 1200, (0.010, 0.12), 0.09, 0.03, 74, 0.5)
    eat = step(0.26, 0.52, noise(46, seed=75, oct=4, gain=0.6) + 0.28 * noise(5, seed=77, oct=3))  # small holes in swarms
    bed = np.sin((Y * 6 + 0.55 * noise(3, seed=78, oct=4)) * TAU)
    cr = cracks(4, 79, 0.013, 0.07, 0.4)
    h = 10 * H * 1.3 + 0.008 * fine - 0.034 * eat + 0.012 * bed - 0.050 * cr
    c = flat(rgb(190, 178, 160)) * (1 + 0.10 * big + 0.08 * mid + 0.07 * fine + 0.03 * bed + 0.09 * (k - 0.5))[..., None]
    c = mix(c, c * rgb(240, 216, 182), step(0, 0.5, noise(4, seed=80, oct=4)) * 0.5)
    c = mix(c, c * 0.68, step(0.05, 0.55, noise(8, 3, seed=81, oct=5)) * 0.5)
    c = c * (1 - 0.45 * np.maximum(cr, eat * 0.75))[..., None]
    c = mix(c, np.minimum(c * 1.25, 1), edges(h, 5, 14) * 0.5)
    save("Limestone", c, h, np.clip(0.84 + 0.06 * fine + 0.05 * mid, 0.6, 1), tint=0.2)


@surface
def Basalt():
    """cooled lava: blocks with dark open joints, split faces and blown holes"""
    x, y = warp(7, 0.016, 91, 4)
    a, b, k, vx, vy = cells(7, 92, x=x, y=y, even=0.25)
    joint = 1 - step(0.010, 0.085, b - a)
    fine, mid = noise(60, seed=93, oct=4, gain=0.62), noise(12, seed=94, oct=4)
    top = 0.016 * k + 0.012 * ((k * 5) % 1 - 0.5) * vx + 0.012 * ((k * 9) % 1 - 0.5) * vy + 0.004 * mid - 0.018 * joint
    H, f = chisel(top + 0.0022 * noise(34, seed=98, oct=4, gain=0.62), 2400, (0.007, 0.07), 0.12, 0.04, 90, 0.7)
    hole = step(0.34, 0.60, noise(52, seed=95, oct=3, gain=0.6) + 0.25 * noise(6, seed=96, oct=2))
    h = 10 * H + 0.009 * fine - 0.022 * hole
    c = flat(rgb(120, 118, 122)) * (0.88 + 0.24 * k + 0.12 * mid + 0.12 * fine + 0.14 * (f - 0.5))[..., None]
    c = mix(c, c * rgb(230, 190, 168), step(0.1, 0.6, noise(4, seed=97, oct=4)) * 0.45)
    c = mix(c, np.minimum(c * 1.6, 1), edges(h, 4, 12) * 0.5)
    c = c * (1 - 0.6 * joint)[..., None] * (1 - 0.35 * hole)[..., None]
    save("Basalt", c, h, np.clip(0.72 + 0.10 * fine + 0.10 * joint, 0.45, 1), tint=0.15)


@surface
def CrackedLava():
    """a skin of black rock over fire"""
    x, y = warp(7, 0.034, 101, 5)
    a, b, k, vx, vy = cells(6, 102, x=x, y=y, even=0.1)
    a2, b2, k2, *_ = cells(19, 103, x=x, y=y)
    wide = 0.055 + 0.075 * step(-0.3, 0.5, noise(4, seed=104, oct=2))
    open_ = 1 - step(0.02, wide, b - a)
    warm = 1 - step(0.02, 3.0 * wide, b - a)  # the rock beside a crack is hot as well
    thin = (1 - step(0.0, 0.055, b2 - a2)) * step(0.05, 0.4, noise(5, seed=105, oct=2))
    fine = noise(60, seed=106, oct=4, gain=0.62)
    H, f = chisel(0.020 * k + 0.007 * noise(10, seed=107, oct=6, gain=0.62) - 0.022 * open_, 2400, (0.007, 0.08), 0.18, 0.05, 108, 0.7)
    h = 10 * H + 0.014 * fine - 0.05 * thin - 0.06 * open_
    c = flat(rgb(74, 66, 66)) * (0.9 + 0.3 * k2 + 0.2 * fine + 0.3 * (f - 0.5))[..., None]
    c = mix(c, np.minimum(c * 1.7, 1), edges(h, 4, 10) * 0.5)
    heat = np.clip(np.maximum(open_, thin * 0.7) * (0.72 + 0.45 * noise(16, seed=109, oct=3)) + 0.16 * warm ** 2, 0, 1)
    c = mix(c, rgb(255, 130, 40), heat)
    save("CrackedLava", c, h, np.clip(0.86 - 0.3 * open_ + 0.05 * fine, 0.3, 1), level=0.60, glow=np.clip(heat ** 1.3 * 1.1, 0, 1), ao=False, tint=1.0)


@surface
def Snow():
    """wind-packed snow: soft drifts, low ridges cut by the wind, and grains that glitter"""
    x, y = warp(3, 0.045, 111, 3)
    drift = noise(3, 4, seed=112, oct=3, gain=0.40, x=x, y=y)
    cut = np.abs(noise(5, 15, seed=113, oct=4, gain=0.46, x=x, y=y))  # long tongues that lie along the wind
    tongue = step(0.36, 0.0, cut) * step(-0.25, 0.35, noise(3, seed=114, oct=2))
    grain, soft = noise(230, seed=116, oct=2, gain=0.8), noise(26, seed=117, oct=4)
    h = 0.36 * drift + 0.070 * tongue + 0.0065 * grain + 0.020 * soft
    p = Pile(h / 10, 5)
    p.domes(900, (0.0009, 0.0045), 0.55, (0.6, 1), 0.2, 0.2 + 0.5 * (1 - tongue))
    h = p.H * 10
    c = flat(rgb(234, 240, 247)) * (1 + 0.03 * drift + 0.02 * soft + 0.03 * grain + 0.03 * tongue)[..., None]
    c = mix(c, c * rgb(212, 228, 252), step(0.2, -0.5, drift) * 0.55)
    sparkle = (cells(300, 118)[2] > 0.985) * 1.0
    save("Snow", c, h, np.clip(0.60 + 0.10 * soft + 0.08 * grain - 0.4 * sparkle, 0.18, 1), level=0.92, tint=0.35)


@surface
def Ground():
    """trodden earth with pebbles, roots and dry leaves"""
    big, mid, fine = noise(3, seed=121, oct=5), noise(14, seed=122, oct=5, gain=0.58), noise(120, seed=123, oct=3, gain=0.75)
    mudcr = cracks(9, 124, 0.05, 0.02, 0.5) * step(0.0, 0.4, -big)
    base = 0.14 * big + 0.085 * mid + 0.018 * fine - 0.05 * mudcr
    p = Pile(base / 10, 7)
    clods = p.domes(5200, (0.0010, 0.0060), 0.55, (0.6, 1), 0.26, 0.35 + 0.4 * step(-0.2, 0.4, mid))
    I0 = p.I.copy()
    peb = p.domes(620, (0.0030, 0.0150), 0.50, (0.55, 0.95), 0.10, 0.25 + 0.75 * step(-0.1, 0.4, noise(4, seed=126, oct=2)), sink=0.45)
    I1 = p.I.copy()
    straw = p.blades(900, (0.012, 0.045), (0.0006, 0.0013), (0.01, 0.07), 0.8)
    lv = p.leaves(230, (0.0070, 0.0135), (0.30, 0.48))
    h = p.H * 10
    c = flat(rgb(134, 112, 90)) * (1 + 0.16 * big + 0.18 * mid + 0.13 * fine)[..., None]
    c = mix(c, c * rgb(196, 182, 170), step(0.0, 0.5, noise(5, seed=127, oct=4)) * 0.55)
    c = np.where(clods[..., None], c * (0.80 + 0.45 * I0)[..., None], c)
    stone = mix(flat(rgb(150, 144, 136)), rgb(186, 166, 142), I1) * (0.72 + 0.5 * ((I1 * 13) % 1) + 0.10 * fine)[..., None]
    c = np.where((peb & ~straw & ~lv)[..., None], stone, c)
    c = np.where((straw & ~lv)[..., None], flat(rgb(196, 170, 116)) * (0.6 + 0.6 * p.I)[..., None], c)
    c = np.where(lv[..., None], mix(flat(rgb(150, 92, 48)), rgb(188, 142, 72), p.I) * (0.75 + 0.35 * np.abs(p.S) - 0.35 * (np.abs(p.S) < 0.07))[..., None], c)
    c = c * (1 - 0.35 * mudcr)[..., None]
    save("Ground", c, h, np.clip(0.90 + 0.05 * fine - 0.18 * peb * (p.S > 1.5), 0.55, 1), level=0.76, tint=0.25)


@surface
def Mud():
    """wet earth with water standing in the hollows"""
    big, mid, fine = noise(4, seed=131, oct=5, gain=0.45), noise(16, seed=132, oct=4), noise(100, seed=133, oct=3, gain=0.7)
    h = 0.24 * big + 0.075 * mid + 0.014 * fine
    p = Pile(h / 10, 9)
    p.domes(900, (0.002, 0.011), 0.45, (0.55, 1), 0.2, None, 0.5)
    h = p.H * 10
    pool = step(-0.035, -0.095, blur(h, 3))
    h = np.where(pool > 0, h * (1 - pool) + (-0.105) * pool, h)
    c = flat(rgb(112, 92, 74)) * (1 + 0.18 * big + 0.15 * mid + 0.10 * fine)[..., None]
    c = mix(c, c * 0.55, pool)
    save("Mud", c, h, np.clip(0.52 + 0.14 * mid + 0.10 * fine - 0.44 * pool, 0.06, 1), level=0.66, tint=0.25)


@surface
def Sand():
    """ripples of the wind"""
    x, y = warp(3, 0.040, 141, 3)
    ph = y * 15 + 1.1 * noise(3, seed=142, oct=4, gain=0.45) + x
    s = ph % 1
    rip = np.where(s < 0.68, s / 0.68, (1 - s) / 0.32)  # a long back and a steep front
    rip = rip * (0.55 + 0.45 * step(-0.4, 0.3, noise(4, seed=143, oct=2)))
    grain, big = noise(240, seed=144, oct=2, gain=0.8), noise(3, seed=145, oct=4)
    h = 0.115 * blur(rip, 3) + 0.10 * big + 0.007 * grain
    p = Pile(h / 10, 11)
    peb = p.domes(170, (0.0012, 0.0060), 0.5, (0.6, 1), 0.12, None, 0.5)
    h = p.H * 10
    c = flat(rgb(214, 188, 148)) * (1 + 0.05 * big + 0.09 * grain + 0.08 * (blur(rip, 3) - 0.5))[..., None]
    c = mix(c, c * rgb(214, 190, 170), step(0.3, 0.0, blur(rip, 3)) * 0.35)
    c = np.where(peb[..., None], c * (0.6 + 0.6 * p.I)[..., None], c)
    save("Sand", c, h, np.clip(0.88 + 0.08 * grain, 0.6, 1), level=0.84, tint=0.25)


def turf(name, seed, tall, thick, dry, level, tint):
    big, mid = noise(3, seed=seed, oct=4), noise(12, seed=seed + 1, oct=4)
    soil = 0.10 * big + 0.05 * mid + 0.012 * noise(110, seed=seed + 2, oct=3, gain=0.7)
    p = Pile(soil / 10, seed)
    comb = 0.5 + 0.30 * noise(2, seed=seed + 3, oct=3)
    full = 0.45 + 0.55 * step(-0.35, 0.15, noise(5, seed=seed + 4, oct=3))
    p.blades(9000, (0.018 * tall, 0.040 * tall), (0.0010 * thick, 0.0020 * thick), (0.10, 0.30), 1.4, full, comb, 5)
    old = p.I.copy() + 2 * (p.S < 5)
    p.blades(17000, (0.022 * tall, 0.055 * tall), (0.0009 * thick, 0.0021 * thick), (0.25, 0.62), 1.1, full, comb, 7)
    p.blades(5200, (0.030 * tall, 0.062 * tall), (0.0010 * thick, 0.0022 * thick), (0.45, 0.85), 0.9, full * step(-0.1, 0.4, mid), comb, 6)
    lv = p.leaves(60, (0.006, 0.010), (0.34, 0.5))
    grass = (p.S < 5) & ~lv
    h = p.H * 10
    hi = np.clip((h - soil) / (0.45 * tall), 0, 1)
    c = flat(rgb(96, 78, 56)) * (1 + 0.25 * mid + 0.2 * noise(90, seed=seed + 5, oct=3))[..., None]
    young, old_, straw = rgb(122, 158, 62), rgb(74, 112, 44), rgb(196, 176, 104)
    g = mix(flat(old_), young, np.clip(0.25 + 0.75 * p.T, 0, 1))
    g = mix(g, straw, ((p.I * 17) % 1 < dry) * (0.55 + 0.35 * p.T))
    g = g * (0.62 + 0.55 * p.I)[..., None] * (0.42 + 0.72 * hi ** 0.7)[..., None] * (1 - 0.22 * (np.abs(p.S) < 0.22) + 0.10 * np.abs(p.S))[..., None]
    g = g * (1 + 0.20 * big + 0.12 * mid)[..., None]
    c = np.where(grass[..., None], g, c * 0.62)
    c = np.where(lv[..., None], mix(flat(rgb(160, 96, 48)), rgb(196, 150, 76), p.I) * (0.8 + 0.3 * np.abs(p.S))[..., None], c)
    save(name, c, h * 0.55, np.clip(0.80 - 0.16 * p.T * grass, 0.5, 1), level=level, deep=0.62, tint=tint)


@surface
def Grass():
    turf("Grass", 151, 0.85, 1.0, 0.24, 0.74, 0.45)


@surface
def LeafyGrass():
    turf("LeafyGrass", 161, 1.15, 1.15, 0.04, 0.74, 0.62)


@surface
def Cobblestone():
    """round stones set by hand in earth, with moss between them"""
    x, y = warp(11, 0.0075, 171, 4)
    a, b, k, vx, vy = cells(14, 172, x=x, y=y, even=0.34)
    d = np.clip((b - a) / 0.62, 0, 1)
    dome = 1 - (1 - d) ** 2.4
    fine, mid, big = noise(90, seed=173, oct=3, gain=0.7), noise(20, seed=174, oct=4), noise(3, seed=175, oct=4)
    pits = step(0.40, 0.8, noise(60, seed=176, oct=2))
    top = 0.30 * dome + 0.09 * (k - 0.5) + 0.07 * ((k * 7) % 1 - 0.5) * vx + 0.07 * ((k * 11) % 1 - 0.5) * vy + 0.020 * mid + 0.009 * fine - 0.012 * pits
    earth = 0.130 + 0.035 * mid + 0.016 * fine + 0.03 * noise(7, seed=178, oct=3)
    gap = step(-0.012, 0.022, earth - top)
    h = np.maximum(top, earth) + 0.06 * big
    p = Pile(h / 10, 13)
    moss = gap * step(-0.15, 0.3, noise(5, seed=177, oct=3))
    grit = p.domes(9000, (0.0009, 0.0036), 0.6, (0.6, 1), 0.2, gap)
    tuft = p.blades(9000, (0.004, 0.011), (0.0006, 0.0011), (0.4, 0.9), 0.9, moss, None, 6)
    h = p.H * 10
    c = mix(flat(rgb(142, 138, 134)), rgb(172, 158, 140), step(0.3, 0.9, (k * 3.7) % 1)) * (0.80 + 0.36 * ((k * 5.3) % 1) + 0.12 * mid + 0.10 * fine)[..., None]
    c = mix(c, c * rgb(188, 200, 216), ((k * 9.1) % 1 > 0.7) * 0.6)
    c = mix(c, np.minimum(c * 1.25, 1), step(0.6, 1.0, dome) * 0.35)
    c = mix(c, flat(rgb(104, 90, 74)) * (0.9 + 0.3 * fine + 0.2 * mid)[..., None], gap)
    c = np.where(grit[..., None], flat(rgb(124, 112, 98)) * (0.7 + 0.6 * p.I)[..., None], c)
    c = mix(c, rgb(98, 112, 58), moss * 0.55)
    c = np.where(tuft[..., None], mix(flat(rgb(84, 104, 44)), rgb(140, 156, 72), p.T) * (0.7 + 0.5 * p.I)[..., None], c)
    save("Cobblestone", c, h, np.clip(0.68 + 0.10 * fine + 0.22 * gap - 0.08 * step(0.6, 1, dome), 0.42, 1), tint=0.2)


@surface
def Pavement():
    """slabs with worn corners, fitted without a pattern"""
    n = 4
    r = np.random.default_rng(181)
    row = np.floor(Y * n).astype(int)
    lo, hi, no = np.zeros_like(X), np.zeros_like(X), np.zeros_like(X)
    for j in range(n):
        m = r.integers(2, 4)
        c = np.sort((np.arange(m) + r.uniform(-0.18, 0.18, m)) / m + r.random()) % 1
        c = np.sort(c)
        w = row == j
        for i in range(m):
            p, q = c[i], c[(i + 1) % m] + (i == m - 1)
            for s in (0, 1):
                g = w & (X + s >= p) & (X + s < q)
                lo[g], hi[g], no[g] = X[g] + s - p, q - X[g] - s, r.random()
    v = (Y * n) % 1 / n
    wob = 0.004 * noise(16, seed=182, oct=3)
    edge = np.minimum(np.minimum(lo, hi), np.minimum(v, 1 / n - v)) + wob
    slab = step(0.002, 0.018, edge)
    fine, mid, big = noise(90, seed=183, oct=3, gain=0.7), noise(14, seed=184, oct=5), noise(3, seed=185, oct=4)
    cr = cracks(3, 186, 0.018, 0.04, 0.6) * slab
    chip = step(0.30, 0.55, noise(24, seed=188, oct=4)) * (1 - step(0.010, 0.040, edge))
    h = 0.13 * slab + 0.030 * (no - 0.5) + 0.018 * mid + 0.007 * fine - 0.050 * cr - 0.045 * chip * slab + 0.02 * big
    c = flat(rgb(160, 154, 146)) * (0.86 + 0.26 * no + 0.12 * mid + 0.08 * fine)[..., None]
    c = mix(c, c * 0.72, step(0.0, 0.5, noise(6, seed=189, oct=4)) * 0.45)
    c = c * (1 - 0.5 * cr)[..., None]
    c = mix(c, flat(rgb(84, 74, 62)) * (1 + 0.3 * fine)[..., None], 1 - slab)
    c = mix(c, rgb(104, 114, 72), (1 - step(0.004, 0.03, edge)) * step(0.0, 0.35, noise(5, seed=190, oct=3)) * 0.6)
    save("Pavement", c, h, np.clip(0.76 + 0.08 * fine + 0.14 * (1 - slab), 0.5, 1), tint=0.2)


@surface
def Brick():
    """a wall of hand-made bricks"""
    nx, ny = 9, 24
    fy = Y * ny + 0.05 * noise(9, seed=201, oct=2)
    j = np.floor(fy).astype(int)
    fx = X * nx + 0.5 * (j % 2) + 0.05 * noise(9, seed=202, oct=2)
    i = np.floor(fx).astype(int)
    r = np.random.default_rng(203).random((ny, nx, 4))
    q = r[j % ny, i % nx]
    u, v = np.minimum(fx - i, 1 - fx + i) / nx, np.minimum(fy - j, 1 - fy + j) / ny
    e = np.minimum(u, v) + 0.0011 * noise(40, seed=204, oct=3)
    brick = step(0.0028, 0.0075, e)
    fine, mid = noise(110, seed=205, oct=3, gain=0.72), noise(22, seed=206, oct=4)
    chip = step(0.34, 0.60, noise(30, seed=207, oct=4)) * (1 - step(0.006, 0.020, e))
    pits = step(0.45, 0.8, noise(70, seed=208, oct=2))
    h = 0.085 * brick + 0.030 * (q[..., 0] - 0.5) + 0.016 * mid + 0.012 * fine - 0.05 * chip * brick - 0.014 * pits
    c = mix(flat(rgb(172, 104, 78)), rgb(130, 74, 60), q[..., 1])
    c = mix(c, rgb(196, 146, 110), (q[..., 2] > 0.80) * 0.7)
    c = c * (0.80 + 0.36 * q[..., 3] + 0.12 * mid + 0.10 * fine)[..., None]
    c = mix(c, c * 0.45, step(0.2, 0.6, noise(4, seed=209, oct=4)) * 0.4)
    c = mix(c, flat(rgb(176, 166, 150)) * (0.85 + 0.2 * fine + 0.14 * mid)[..., None], 1 - brick)
    save("Brick", c, h, np.clip(0.84 + 0.06 * fine, 0.6, 1), tint=0.15)


def splits(seed, n=34, long=(0.05, 0.42), wide=(0.0005, 0.0019)):
    """drying cracks: long, nearly straight, closed at both ends. 0..1"""
    p = Pile(np.zeros((SIZE, SIZE)), seed)
    p.blades(n, long, wide, (0.01, 0.02), 0.10, None, np.full((SIZE, SIZE), 0.25), stray=0.03)
    return np.where(p.S < 5, 1 - np.abs(p.S) ** 3, 0)


def grainwood(u, v, seed, knots=True):
    """grain along v; u across, both repeat at whole numbers. Returns light 0..1 and height"""
    w = 0.10 * noise(3, 2, seed=seed, oct=3, x=u % 1, y=v % 1)
    a, _, k, vx, vy = cells(3, seed + 1, 3, x=u % 1, y=v % 1)
    knot = np.exp(-(vx ** 2 * 60 + vy ** 2 * 22)) * (k > 0.62) if knots else 0
    ph = (u + w + 0.18 * knot) * 13
    ring = 0.5 + 0.5 * np.sin(ph * TAU + 2.4 * noise(5, 2, seed=seed + 3, oct=3, x=u % 1, y=v % 1))
    fibre = noise(150, 5, seed=seed + 4, oct=3, gain=0.62, x=u % 1, y=v % 1)
    pore = step(0.35, 0.75, noise(210, 11, seed=seed + 5, oct=1, x=u % 1, y=v % 1))
    bent = u + 0.006 * noise(3, 4, seed=seed + 7, oct=3, x=u % 1, y=v % 1)
    crack = splits(seed + 6)[((v % 1) * SIZE).astype(int) % SIZE, ((bent % 1) * SIZE).astype(int) % SIZE]
    return ring, fibre, pore, crack, knot


@surface
def Wood():
    """a hewn beam: long grain, splits and the marks of the axe"""
    ring, fibre, pore, crack, knot = grainwood(X, Y, 211)
    axe = np.abs(noise(6, 9, seed=219, oct=2))
    h = 0.020 * ring + 0.020 * fibre - 0.012 * pore - 0.085 * crack + 0.045 * axe + 0.03 * noise(4, 2, seed=220, oct=2) + 0.03 * knot
    c = mix(flat(rgb(176, 136, 96)), rgb(120, 84, 54), 0.75 * ring) * (1 + 0.24 * fibre - 0.20 * pore)[..., None]
    c = mix(c, rgb(78, 50, 34), np.clip(knot, 0, 1) * 0.8)
    c = mix(c, c * 0.62, step(0.0, 0.5, noise(5, 2, seed=221, oct=4)) * 0.5)
    c = mix(c, np.minimum(c * 1.3, 1), edges(h, 4, 16) * 0.4)
    c = c * (1 - 0.75 * crack)[..., None]
    save("Wood", c, h, np.clip(0.76 + 0.10 * fibre + 0.10 * crack, 0.5, 1), tile=8.0, tint=0.2)


@surface
def WoodPlanks():
    """boards with nails"""
    n = 6
    fx = X * n
    i = np.floor(fx).astype(int)
    r = np.random.default_rng(231).random((n, 5))[i % n]
    cut = (Y + r[..., 0]) % 1  # every board is butted once
    e = np.minimum(np.minimum(fx - i, 1 - fx + i) / n + 0.0008 * noise(24, seed=232, oct=3), np.minimum(cut, 1 - cut) + 0.0008 * noise(24, seed=233, oct=3))
    board = step(0.0012, 0.0055, e)
    ring, fibre, pore, crack, knot = grainwood((X + r[..., 1]) % 1, (Y + r[..., 2]) % 1, 234)
    h = 0.075 * board + 0.026 * (r[..., 3] - 0.5) + 0.016 * ring + 0.016 * fibre - 0.010 * pore - 0.060 * crack + 0.02 * noise(18, 2, seed=241, oct=2)
    nx, ny = np.abs((fx - i) - 0.5) - 0.32, np.minimum(np.abs(cut - 0.025), np.abs(cut - 0.975))
    nail = 1 - step(0.0025, 0.0045, np.hypot(nx / n, ny))
    h = h + 0.02 * nail
    c = mix(flat(rgb(170, 130, 90)), rgb(118, 82, 54), 0.7 * ring) * ((0.78 + 0.42 * r[..., 4]) * (1 + 0.24 * fibre - 0.20 * pore))[..., None]
    c = mix(c, rgb(74, 48, 34), np.clip(knot, 0, 1) * 0.8)
    c = mix(c, c * 0.55, (1 - step(0.004, 0.03, e)) * 0.5)
    c = c * (1 - 0.7 * crack)[..., None]
    c = mix(c, rgb(42, 32, 26), 1 - board)
    c = mix(c, rgb(86, 78, 74), nail)
    c = mix(c, c * rgb(150, 110, 84), (1 - step(0.004, 0.022, np.hypot(nx / n, np.maximum(ny - 0.0, 0) * 0.45))) * (1 - nail) * 0.5)  # rust that ran
    save("WoodPlanks", c, h, np.clip(0.74 + 0.10 * fibre + 0.12 * (1 - board) - 0.2 * nail, 0.4, 1), tint=0.2)


@surface
def Metal():
    """forged iron: the marks of the hammer, scratches, and scale in the hollows"""
    H, k = chisel(0.0030 * noise(12, seed=291, oct=4, gain=0.6), 1500, (0.012, 0.06), 0.05, 0.03, 292, 0.5)
    fine, mid = noise(140, seed=293, oct=3, gain=0.7), noise(9, seed=294, oct=5)
    p = Pile(np.zeros_like(X), 295)
    p.blades(420, (0.02, 0.16), (0.00035, 0.00080), (0.01, 0.02), 0.25)
    scratch = np.where(p.S < 5, 1 - np.abs(p.S), 0)
    h = 10 * H * 1.2 + 0.003 * fine - 0.006 * scratch
    low = step(0.0, 0.03, blur(h, 10) - h)
    scale = np.clip(low * 0.8 + step(0.15, 0.55, mid) * 0.7, 0, 1)
    c = flat(rgb(150, 150, 154)) * (1 + 0.08 * mid + 0.05 * fine + 0.10 * (k - 0.5) + 0.30 * scratch)[..., None]
    c = mix(c, rgb(96, 84, 78), scale * 0.55)
    save("Metal", c, h, np.clip(0.40 + 0.10 * mid + 0.05 * fine + 0.30 * scale - 0.12 * scratch, 0.2, 1), metal=np.clip(0.95 - 0.55 * scale, 0, 1), tint=0.2)


@surface
def CorrodedMetal():
    """old iron: scale, rust and bare spots"""
    big, mid, fine = noise(4, seed=251, oct=5), noise(16, seed=252, oct=5, gain=0.6), noise(120, seed=253, oct=3, gain=0.75)
    rust = step(-0.15, 0.35, big + 0.45 * mid)
    flake = step(0.0, 0.10, noise(9, seed=254, oct=5, gain=0.58) - 0.12)
    pits = step(0.35, 0.75, noise(52, seed=255, oct=2)) * rust
    h = 0.014 * mid + 0.012 * fine * rust + 0.022 * flake * rust - 0.020 * pits
    c = flat(rgb(124, 120, 118)) * (1 + 0.12 * mid + 0.08 * fine)[..., None]
    r = mix(flat(rgb(150, 84, 46)), rgb(94, 52, 34), step(-0.3, 0.4, noise(12, seed=256, oct=4))) * (1 + 0.2 * fine + 0.12 * flake)[..., None]
    c = mix(c, r, rust * 0.9)
    c = c * (1 - 0.45 * pits)[..., None]
    save("CorrodedMetal", c, h, np.clip(0.52 + 0.36 * rust + 0.08 * fine, 0.35, 1), tint=0.4)


@surface
def Fabric():
    """coarse woven cloth"""
    n = 128
    u, v = X * n, Y * n
    i, j = np.floor(u), np.floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    up = ((i + j) % 2) * 2 - 1
    war = np.sqrt(np.maximum(1 - (2.05 * a) ** 2, 0)) * (0.5 + 0.5 * up * np.cos(b * math.pi))
    wef = np.sqrt(np.maximum(1 - (2.05 * b) ** 2, 0)) * (0.5 - 0.5 * up * np.cos(a * math.pi))
    t = np.maximum(war, wef)
    r = np.random.default_rng(261)
    slub = np.where(war > wef, r.random(n)[i.astype(int) % n], r.random(n)[j.astype(int) % n])
    fold, fuzz = noise(5, 3, seed=262, oct=3), noise(240, seed=263, oct=2)
    h = 0.018 * t + 0.10 * fold + 0.004 * fuzz
    c = flat(rgb(186, 180, 170)) * ((0.62 + 0.42 * t) * (0.86 + 0.28 * slub) * (1 + 0.10 * fuzz + 0.14 * fold))[..., None]
    c = mix(c, c * rgb(206, 186, 160), step(0.0, 0.6, noise(4, seed=264, oct=4)) * 0.5)
    save("Fabric", c, h, np.clip(0.92 + 0.05 * fuzz, 0.7, 1), tile=6.0, tint=0.1)


@surface
def ClayRoofTiles():
    """round tiles that lie over each other"""
    nx, ny = 10, 8
    r = np.random.default_rng(271).random((ny, nx, 3))
    fy = Y * ny + 0.02 * noise(7, seed=272, oct=2)
    j = np.floor(fy).astype(int)
    fx = X * nx + 0.5 * (j % 2)
    i = np.floor(fx).astype(int)
    q = r[j % ny, i % nx]
    u, v = fx - i - 0.5, fy - j
    lip = 0.72 + 0.10 * (q[..., 0] - 0.5) + 0.28 * np.sqrt(np.maximum(0.25 - u * u, 0)) * 1.1  # the lower end is round
    over = v < lip
    # below the lip the tile of the next row shows, set half a tile aside
    q2 = r[(j + 1) % ny, np.floor(fx + 0.5 - (j % 2)).astype(int) % nx]
    fine, mid = noise(110, seed=273, oct=3, gain=0.72), noise(18, seed=274, oct=4)
    h = np.where(over, 0.10 + 0.13 * v + 0.10 * np.cos(u * math.pi) + 0.02 * (q[..., 1] - 0.5), 0.02 + 0.05 * np.abs(u) * 2) + 0.010 * mid + 0.006 * fine
    gap = (1 - step(0.02, 0.07, 0.5 - np.abs(u))) * over
    h = h - 0.10 * gap
    c = mix(flat(rgb(176, 106, 78)), rgb(120, 76, 62), np.where(over, q[..., 2], q2[..., 2])) * (0.9 + 0.12 * mid + 0.10 * fine)[..., None]
    c = np.where(over[..., None], c * (0.72 + 0.34 * v / np.maximum(lip, 0.1))[..., None], c * 0.40)
    lich = step(0.25, 0.5, noise(20, seed=275, oct=4)) * step(0.0, 0.4, noise(3, seed=276, oct=2))
    c = mix(c, rgb(150, 156, 120), lich * 0.5)
    c = c * (1 - 0.5 * gap)[..., None]
    save("ClayRoofTiles", c, h, np.clip(0.78 + 0.08 * fine + 0.05 * lich, 0.5, 1), tint=0.15)


@surface
def Ice():
    """clear ice: deep white cracks, frozen air and polish"""
    big, fine = noise(3, seed=281, oct=4), noise(80, seed=282, oct=3)
    x, y = warp(4, 0.05, 283, 4)
    a, b, k, *_ = cells(5, 285, x=x, y=y)
    a2, b2, k2, *_ = cells(13, 286, x=x, y=y)
    deep, thin = 1 - step(0, 0.035, b - a), (1 - step(0, 0.030, b2 - a2)) * step(-0.1, 0.3, noise(4, seed=287, oct=2))
    veil = step(0.25, 0.0, b - a) * 0.5 * (1 - deep)
    ba, _, bk, *_ = cells(60, 288)
    bubble = (1 - step(0.10, 0.22, ba)) * (bk > 0.80) * step(0, 0.4, noise(5, seed=289, oct=2))
    frost = step(0.15, 0.55, noise(5, seed=290, oct=5, gain=0.6))
    h = 0.050 * big + 0.004 * fine - 0.035 * deep - 0.012 * thin + 0.012 * frost
    c = flat(rgb(164, 202, 222)) * (1 + 0.10 * big + 0.03 * fine)[..., None]
    c = mix(c, rgb(236, 246, 252), np.clip(deep + 0.7 * thin + veil + 0.6 * bubble, 0, 1) * 0.8)
    c = mix(c, rgb(238, 244, 250), frost * 0.55)
    save("Ice", c, h, np.clip(0.12 + 0.42 * frost + 0.25 * deep + 0.05 * np.abs(fine), 0.05, 1), level=0.86, tint=0.35)


@surface
def Plaster():
    """lime wash over a rough wall, cracked and stained"""
    big, mid, fine = noise(3, seed=301, oct=5), noise(14, seed=302, oct=4), noise(130, seed=303, oct=3, gain=0.7)
    trowel = np.abs(noise(9, 14, seed=304, oct=3))
    cr = cracks(4, 305, 0.016, 0.05, 0.6)
    off = step(0.34, 0.40, noise(4, seed=307, oct=6, gain=0.55))
    h = 0.040 * big + 0.026 * trowel + 0.008 * fine - 0.030 * cr - 0.045 * off + 0.020 * off * mid
    c = flat(rgb(206, 196, 180)) * (1 + 0.05 * big + 0.05 * mid + 0.04 * fine)[..., None]
    c = mix(c, c * rgb(206, 182, 152), step(0.0, 0.55, noise(7, 2, seed=308, oct=5)) * 0.6)
    c = mix(c, flat(rgb(160, 138, 114)) * (1 + 0.16 * mid + 0.12 * fine)[..., None], off)
    c = c * (1 - 0.45 * cr)[..., None]
    save("Plaster", c, h, np.clip(0.88 + 0.05 * fine, 0.7, 1), level=0.86, tint=0.2)


# ---------------------------------------------------------------- the sheets of the uploaded buildings
# They keep their own colours: the corners of those meshes only tint them. Made with MAT=2048.
SHEET = {}


def sheet(f):
    SHEET[f.__name__] = f
    return f


def keep(name, col, h, rough, deep=1.0, far=1.0):
    """as save(), with the colour as it was drawn"""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * 10 / SIZE)
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * 10 / SIZE)
    n = np.stack([-dx * deep, dy * deep, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    col = col * (1 - far + far * shade(h))[..., None]
    for k, a in dict(color=col, normal=n * 0.5 + 0.5, rough=np.broadcast_to(rough, h.shape)).items():
        Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/../{name}2_{k}.png")


@sheet
def timber():
    """old hewn wood; the grain runs along u"""
    ring, fibre, pore, crack, knot = grainwood(X, Y, 401)
    H, k = chisel(0.0016 * noise(9, 4, seed=402, oct=3), 700, (0.012, 0.09), 0.035, 0.02, 403, 0.4)  # the marks of the adze
    more = splits(404, 90, (0.02, 0.16), (0.0003, 0.0009))
    fine = noise(230, 9, seed=405, oct=3, gain=0.65)
    worm = step(0.46, 0.60, noise(90, seed=406, oct=2)) * step(0.15, 0.5, noise(4, seed=407, oct=2))
    h = 10 * H * 1.5 + 0.018 * ring + 0.020 * fibre + 0.010 * fine - 0.010 * pore - 0.090 * crack - 0.035 * more - 0.020 * worm + 0.03 * knot
    c = mix(flat(rgb(164, 122, 84)), rgb(112, 78, 52), 0.80 * ring) * (1 + 0.26 * fibre + 0.16 * fine - 0.20 * pore + 0.10 * (k - 0.5))[..., None]
    c = mix(c, rgb(146, 138, 128) * (1 + 0.30 * fibre + 0.18 * fine)[..., None], step(-0.10, 0.50, noise(4, 3, seed=408, oct=5)) * 0.55)  # weathered grey
    c = mix(c, rgb(70, 46, 32), np.clip(knot, 0, 1) * 0.75)
    c = mix(c, c * 0.60, step(0.10, 0.60, noise(6, 2, seed=409, oct=5)) * 0.6)
    c = mix(c, np.minimum(c * 1.35, 1), edges(h, 3, 18) * 0.45)
    c = c * (1 - 0.72 * np.maximum(crack, 0.8 * more))[..., None] * (1 - 0.5 * worm)[..., None]
    f = lambda a: np.ascontiguousarray(a.swapaxes(0, 1))
    keep("timber", f(c), f(h), f(np.clip(0.80 + 0.09 * fibre + 0.08 * crack - 0.05 * edges(h, 3, 18), 0.45, 1)))


@sheet
def tiles():
    """glazed half-round roof tiles, old: chipped lips, moss in the channels. u across the roof, v from the eave up"""
    n = 8
    u, v = X * n + 0.010 * noise(20, seed=411, oct=2), Y * n + 0.012 * noise(20, seed=412, oct=2)
    i, j = np.floor(u).astype(int) % n, np.floor(v).astype(int) % n
    a, b = u - np.floor(u), v - np.floor(v)
    r = np.random.default_rng(413).random((n, n, 5))
    q = r[j, i]
    fine, mid, big = noise(150, seed=414, oct=3, gain=0.7), noise(22, seed=415, oct=4), noise(4, seed=416, oct=5)
    lean = (q[..., 0] - 0.5) * 0.05 * (b - 0.5)
    s = np.abs(a - 0.5 + lean) / 0.29
    round_ = np.sqrt(np.clip(1 - s * s, 0, 1))
    on = s < 1
    chip = step(0.30, 0.50, noise(34, seed=417, oct=4) + 0.6 * (q[..., 1] - 0.62)) * step(0.13, 0.03, b)  # out of the lower lip
    d = np.minimum(a, 1 - a) / 0.21  # 0 in the middle of the channel
    dish = 0.07 * d ** 2
    lap = 0.085 * (1 - b)
    crack = splits(418, 26, (0.02, 0.10), (0.0003, 0.0008)).T
    h = np.where(on, 0.10 + 0.33 * round_ + lap - 0.05 * chip, dish + lap * 0.7) + 0.010 * mid + 0.004 * fine - 0.03 * crack + 0.02 * (q[..., 2] - 0.5)
    under = step(0.84, 1.0, b)  # the shadow under the tile above
    rim = step(0.075, 0.0, b) * (1 - chip)
    glaze = mix(mix(flat(rgb(78, 108, 114)), rgb(58, 82, 92), q[..., 3]), rgb(112, 128, 116), (q[..., 4] > 0.78) * 0.7)
    c = glaze * (0.84 + 0.22 * q[..., 2] + 0.14 * mid + 0.10 * fine + 0.12 * big)[..., None]
    bare = np.clip(step(0.22, 0.42, noise(26, seed=419, oct=5, gain=0.6)) * 0.8 + chip, 0, 1)  # where the glaze is gone, the clay shows
    c = mix(c, rgb(128, 104, 88) * (1 + 0.2 * mid + 0.15 * fine)[..., None], bare * 0.62)
    c = mix(c, np.minimum(c * 1.45, 1), np.maximum(rim, step(0.90, 1.0, round_) * on * 0.5) * 0.55)
    c = c * np.where(on, 0.55 + 0.45 * round_, 0.36 + 0.10 * d)[..., None] * (1 - 0.62 * under)[..., None]
    moss = step(0.05, 0.45, noise(5, seed=420, oct=5) + 0.22 * (1 - round_) - 0.05) * step(-0.3, 0.4, noise(60, seed=421, oct=3))
    c = mix(c, rgb(96, 108, 58) * (0.8 + 0.5 * noise(120, seed=422, oct=2))[..., None], moss * np.where(on, 0.35, 0.8))
    c = c * (1 - 0.6 * crack)[..., None]
    h = h + 0.018 * moss
    keep("tiles", c, h, np.clip(0.38 + 0.34 * bare + 0.42 * moss + 0.12 * (~on) + 0.08 * fine, 0.22, 1), far=0.7)


def masonry(seed):
    """what cut stone looks like after three hundred winters. Returns its fields"""
    big, mid, fine = noise(3, seed=seed, oct=6), noise(9, seed=seed + 1, oct=5), noise(120, seed=seed + 2, oct=4, gain=0.7)
    H, k = chisel(0.0075 * big + 0.0036 * mid + 0.0011 * noise(40, seed=seed + 3, oct=3), 2600, (0.006, 0.09), 0.075, 0.035, seed + 4, 0.5)
    _, _, patch, *_ = cells(9, seed + 5)
    p = Pile(np.zeros_like(X), seed + 6)  # the strokes of a chisel, in groups that lie the same way
    p.blades(4200, (0.008, 0.026), (0.0003, 0.0008), (0.01, 0.02), 0.12, step(-0.2, 0.3, noise(5, seed=seed + 7, oct=3)), np.floor(patch * 4) / 8 + 0.06, 0, 0.10)
    tool = np.where(p.S < 5, 1 - p.S ** 2, 0)
    eat = step(0.30, 0.56, noise(44, seed=seed + 8, oct=4, gain=0.6) + 0.30 * noise(5, seed=seed + 9, oct=3))
    cr = cracks(4, seed + 10, 0.016, 0.06, 0.35)
    return big, mid, fine, 10 * H * 1.5 + 0.009 * fine - 0.0060 * tool - 0.018 * eat - 0.060 * cr, k, tool, eat, cr


@sheet
def stone():
    big, mid, fine, h, k, tool, eat, cr = masonry(431)
    low = np.clip((blur(h, 14) - h) * 14, 0, 1)
    c = flat(rgb(146, 139, 131)) * (1 + 0.17 * big + 0.12 * mid + 0.11 * fine + 0.12 * (k - 0.5) + 0.06 * tool)[..., None]
    c = mix(c, c * rgb(228, 208, 182), step(0.0, 0.5, noise(4, seed=441, oct=4)) * 0.7)
    c = mix(c, c * rgb(196, 210, 226), step(0.05, 0.5, noise(4, seed=442, oct=4)) * 0.6)
    c = mix(c, c * 0.58, step(0.05, 0.55, noise(7, 2, seed=443, oct=6)) * 0.62)  # soot and rain draw darker veils
    lx, ly = warp(24, 0.014, 444)
    la, _, lk, *_ = cells(16, 445, x=lx, y=ly)
    lich = (1 - step(0.10, 0.38, la + 0.24 * np.abs(noise(50, seed=446, oct=3)))) * (lk > 0.70) * step(-0.05, 0.25, noise(3, seed=447, oct=3))
    c = mix(c, np.where((lk > 0.88)[..., None], rgb(168, 128, 66), rgb(152, 156, 134)) * (1 + 0.3 * fine)[..., None], lich * 0.62)
    c = c * (1 - 0.42 * low)[..., None] * (1 - 0.5 * np.maximum(cr, eat * 0.35))[..., None]
    c = mix(c, np.minimum(c * 1.35, 1), edges(h, 4, 14) * 0.5)
    keep("stone", c, h, np.clip(0.81 + 0.07 * mid + 0.06 * fine + 0.08 * low - 0.05 * lich, 0.5, 1), far=0.6)


@sheet
def pave():
    """slabs that feet have polished; ash in the hollows and rain in the deepest of them"""
    big, mid, fine, h, k, tool, eat, cr = masonry(461)
    top = np.quantile(h, 0.60)
    h = np.minimum(h, top + 0.28 * (h - top)) - top
    worn = step(-0.03, 0.02, h)
    low = np.clip((blur(h, 16) - h) * 16, 0, 1)
    c = flat(rgb(128, 125, 126)) * (1 + 0.15 * big + 0.12 * mid + 0.10 * fine + 0.12 * (k - 0.5))[..., None]
    c = mix(c, c * rgb(226, 208, 190), step(0.05, 0.5, noise(4, seed=471, oct=4)) * 0.6)
    c = mix(c, c * rgb(190, 204, 226), step(0.05, 0.5, noise(4, seed=472, oct=4)) * 0.6)
    ash = np.clip(low * 1.1 + step(0.12, 0.6, noise(5, seed=473, oct=5)) * 0.5, 0, 1)
    c = mix(c, rgb(66, 60, 60) * (1 + 0.25 * fine)[..., None], ash * 0.55)
    wet = step(0.12, 0.30, noise(3, seed=474, oct=4) - 4.0 * np.maximum(blur(h, 2), -0.05))
    c = mix(c, c * 0.52, wet * 0.85)
    c = mix(c, np.minimum(c * 1.25, 1), edges(h, 4, 14) * (1 - wet) * 0.45)
    c = c * (1 - 0.55 * cr)[..., None]
    r = 0.74 + 0.08 * mid + 0.06 * fine + 0.10 * ash - 0.14 * worn
    r = r + (0.13 - r) * wet * 0.92
    keep("pave", c, h * (1 - 0.88 * wet), np.clip(r, 0.08, 1), far=0.6)


@sheet
def soft():
    """a pale even one for plaster, paint, snow and leaves"""
    big, mid, fine = noise(4, seed=481, oct=6), noise(20, seed=482, oct=4), noise(130, seed=483, oct=4, gain=0.75)
    H, k = chisel(0.0022 * mid + 0.0007 * noise(60, seed=484, oct=3), 1600, (0.006, 0.05), 0.030, 0.02, 485, 0.4)
    cr = cracks(6, 486, 0.012, 0.05, 0.6)
    h = 0.020 * big + 10 * H * 1.2 + 0.010 * fine - 0.020 * cr
    c = flat(rgb(238, 238, 238)) * (1 + 0.07 * big + 0.05 * mid + 0.06 * fine + 0.06 * (k - 0.5))[..., None]
    c = mix(c, c * rgb(226, 220, 208), step(0.05, 0.5, noise(3, 2, seed=487, oct=5)) * 0.55)
    c = c * (1 - 0.30 * cr)[..., None]
    keep("soft", c, h, np.clip(0.86 + 0.07 * fine, 0.6, 1), far=0.8)


@sheet
def craft():
    """timber | tiles over stone | soft"""
    for m in ("color", "normal", "rough"):
        out = Image.new("L" if m == "rough" else "RGB", (SIZE * 2, SIZE * 2))
        for k, at in (("timber", (0, 0)), ("tiles", (SIZE, 0)), ("stone", (0, SIZE)), ("soft", (SIZE, SIZE))):
            out.paste(Image.open(f"{OUT}/../{k}2_{m}.png").convert(out.mode), at)
        out.save(f"{OUT}/../craft2_{m}.png")


if __name__ == "__main__":
    import time
    for name in sys.argv[1:] or ALL:
        t = time.time()
        (SHEET.get(name) or ALL[name])()
        print(name, f"{time.time() - t:.1f}s", flush=True)
