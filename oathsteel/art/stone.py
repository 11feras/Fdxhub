"""Two stone textures that repeat without a seam: `stone` for walls, pillars and statues, `pave` for the floor.

    python stone.py        writes out/stone_color.png, _normal.png, _rough.png and the same for pave"""
import math
import os
import numpy as np
from PIL import Image

OUT = os.environ.get("ART_OUT", "/tmp/claude-0/s/025640417456/scratchpad/bl/out")
SIZE, TILE = 1024, 10.0  # texels, studs


def grid():
    a = (np.arange(SIZE) + 0.5) / SIZE
    return np.meshgrid(a, a)


X, Y = grid()


def fade(t):
    return t * t * t * (t * (t * 6 - 15) + 10)


def noise(fx, fy=None, seed=0, oct=1, gain=0.5, x=None, y=None):
    """smooth noise, about -1..1, with a whole number of waves over the tile"""
    x, y = X if x is None else x, Y if y is None else y
    fy = fy or fx
    out, amp, total = 0, 1.0, 0
    for o in range(oct):
        g = np.random.default_rng(seed * 97 + o).random((fy, fx)) * 2 * math.pi
        gx, gy = np.cos(g), np.sin(g)
        u, v = x * fx, y * fy
        i, j = np.floor(u).astype(int), np.floor(v).astype(int)
        a, b = u - i, v - j
        q = 0
        for di in (0, 1):
            for dj in (0, 1):
                ii, jj = (i + di) % fx, (j + dj) % fy
                w = (fade(a) if di else 1 - fade(a)) * (fade(b) if dj else 1 - fade(b))
                q = q + w * (gx[jj, ii] * (a - di) + gy[jj, ii] * (b - dj))
        out, total = out + amp * q * 1.5, total + amp
        amp, fx, fy = amp * gain, fx * 2, fy * 2
    return out / total


def cells(f, seed=0, x=None, y=None):
    """distance to the nearest and second nearest of f x f scattered points, and a number for the nearest"""
    x, y = X if x is None else x, Y if y is None else y
    r = np.random.default_rng(seed)
    px, py, no = r.random((f, f)), r.random((f, f)), r.random((f, f))
    u, v = x * f, y * f
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    a, b, n = np.full(x.shape, 9.0), np.full(x.shape, 9.0), np.zeros(x.shape)
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            ii, jj = (i + di) % f, (j + dj) % f
            d = np.hypot(i + di + px[jj, ii] - u, j + dj + py[jj, ii] - v)
            near = d < a
            b = np.where(near, a, np.minimum(b, d))
            n = np.where(near, no[jj, ii], n)
            a = np.minimum(a, d)
    return a, b, n


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (np.asarray(b) - a) * t[..., None]


def rgb(*c):
    return np.array(c, float) / 255


def blur(h, k):
    """soft copy of a height, over the edges of the tile"""
    f = np.fft.rfft2(h)
    fy, fx = np.fft.fftfreq(SIZE)[:, None], np.fft.rfftfreq(SIZE)[None]
    return np.fft.irfft2(f * np.exp(-2 * (math.pi * k) ** 2 * (fx ** 2 + fy ** 2)), s=h.shape)


def cracks(f, seed, wide, bend=0.03):
    """long thin breaks that wander and fade out"""
    x, y = X + bend * noise(5, seed=seed + 1, oct=4), Y + bend * noise(5, seed=seed + 2, oct=4)
    a, b, _ = cells(f, seed, x % 1, y % 1)
    return (1 - step(0, wide, b - a)) * step(-0.05, 0.3, noise(4, seed=seed + 3, oct=2))


def pocks(f, seed, share, size=0.32):
    """small holes of every size and shape"""
    x, y = X + 0.010 * noise(30, seed=seed + 1, oct=3), Y + 0.010 * noise(30, seed=seed + 2, oct=3)
    a, _, k = cells(f, seed, x % 1, y % 1)
    big = np.clip((k - (1 - share)) / share, 0, 1)
    return (1 - step(0.25, 1.0, a / (size * (0.25 + 0.75 * big ** 2) + 1e-6))) * (k > 1 - share) * (0.35 + 0.65 * big)


def flakes(f, seed, levels=3, edge=0.10):
    """layers that have split off: flat steps with sharp irregular edges"""
    n = (noise(f, seed=seed, oct=6, gain=0.58) * 0.9 + 0.5) * levels
    i = np.floor(n)
    return (i + step(0, edge, n - i)) / levels


def save(name, col, h, rough, deep):
    """h: height in studs"""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * TILE / SIZE)
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * TILE / SIZE)
    n = np.stack([-dx * deep, dy * deep, np.ones_like(h)], -1)  # green points up, as the engine wants it
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    for k, a in dict(color=col, normal=n * 0.5 + 0.5, rough=rough).items():
        Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/{name}_{k}.png")


def stone():
    big, mid, fine = noise(3, seed=1, oct=6), noise(9, seed=2, oct=5), noise(120, seed=3, oct=3, gain=0.7)
    # tooling: short strokes of a chisel that change direction from patch to patch
    _, _, patch = cells(7, 21)
    t = patch * math.pi
    along = np.abs(noise(16, 90, seed=5, oct=2)) * (patch < 0.5) + np.abs(noise(90, 16, seed=6, oct=2)) * (patch >= 0.5)
    tool = along * step(-0.1, 0.35, noise(5, seed=7, oct=3))
    pits = np.maximum(pocks(46, 9, 0.30) * step(-0.25, 0.25, noise(5, seed=8, oct=3)), pocks(16, 12, 0.12, 0.42))
    chips = 1 - flakes(5, 13)
    cr = cracks(4, 31, 0.030)
    h = 0.055 * big + 0.030 * mid + 0.010 * fine + 0.034 * tool - 0.040 * pits - 0.060 * chips - 0.060 * cr
    low = np.clip((blur(h, 14) - h) * 16, 0, 1)
    c = np.broadcast_to(rgb(139, 132, 124), X.shape + (3,)) * (1 + 0.20 * big + 0.13 * mid + 0.10 * fine)[..., None]
    c = mix(c, c * rgb(228, 210, 186), step(0.0, 0.5, noise(4, seed=14, oct=4)) * 0.7)
    c = mix(c, c * rgb(196, 210, 226), step(0.05, 0.5, noise(4, seed=15, oct=4)) * 0.6)
    # soot and rain draw darker veils, lichen sits in pale spots
    c = mix(c, c * 0.55, step(0.05, 0.55, noise(6, 2, seed=16, oct=5)) * 0.65)
    l1, _, lk = cells(13, 41, (X + 0.02 * noise(24, seed=17, oct=3)) % 1, (Y + 0.02 * noise(24, seed=18, oct=3)) % 1)
    lich = (1 - step(0.10, 0.36, l1 + 0.22 * np.abs(noise(40, seed=19, oct=2)))) * (lk > 0.70) * step(-0.05, 0.25, noise(3, seed=20, oct=3))
    c = mix(c, np.where((lk > 0.88)[..., None], rgb(168, 126, 62), rgb(150, 154, 132)), lich * 0.62)
    c = c * (1 - 0.62 * low)[..., None] * (1 - 0.55 * np.maximum(cr, pits * 0.8))[..., None]
    c = mix(c, np.minimum(c * 1.35, 1), np.clip((h - blur(h, 14)) * 12, 0, 1) * 0.5)
    r = 0.80 + 0.08 * mid + 0.05 * fine + 0.10 * low - 0.05 * lich
    save("stone", c, h, r, 1.0)


def pave():
    big, mid, fine = noise(3, seed=51, oct=6), noise(8, seed=52, oct=5), noise(110, seed=53, oct=3, gain=0.7)
    pits = np.maximum(pocks(50, 59, 0.30) * step(-0.25, 0.3, noise(5, seed=58, oct=3)), pocks(14, 62, 0.12, 0.42))
    chips = 1 - flakes(4, 63, 3, 0.12)
    cr = cracks(3, 81, 0.022, 0.045)
    # feet have polished the high places
    h = 0.050 * big + 0.026 * mid + 0.008 * fine - 0.030 * pits - 0.048 * chips - 0.055 * cr
    top = np.quantile(h, 0.62)
    h = np.minimum(h, top + 0.3 * (h - top)) - top
    low = np.clip((blur(h, 16) - h) * 18, 0, 1)
    c = np.broadcast_to(rgb(124, 121, 122), X.shape + (3,)) * (1 + 0.16 * big + 0.12 * mid + 0.09 * fine)[..., None]
    c = mix(c, c * rgb(226, 208, 190), step(0.05, 0.5, noise(4, seed=64, oct=4)) * 0.6)
    c = mix(c, c * rgb(190, 204, 226), step(0.05, 0.5, noise(4, seed=65, oct=4)) * 0.6)
    # ash has settled in the hollows
    ash = np.clip(low * 1.1 + step(0.12, 0.6, noise(5, seed=66, oct=5)) * 0.5, 0, 1)
    c = mix(c, rgb(66, 60, 60) * (1 + 0.25 * fine)[..., None], ash * 0.62)
    # rain stands in the deepest places: dark, flat and shining
    wet = step(0.16, 0.34, noise(3, seed=67, oct=4) - 5.0 * np.maximum(h, -0.05))
    c = mix(c, c * 0.52, wet * 0.85)
    c = c * (1 - 0.6 * cr)[..., None]
    r = 0.74 + 0.08 * mid + 0.06 * fine + 0.10 * ash
    r = r + (0.16 - r) * wet * 0.92
    h = h * (1 - 0.85 * wet)
    save("pave", c, h, r, 1.0)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    stone()
    pave()
