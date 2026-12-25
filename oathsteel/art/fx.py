"""Pictures for smoke, dust, fire, blood, sparks, snow and trails.

Smoke and fire are a real simulation of moving gas in a small box, lit from above on the left and photographed frame
by frame into one sheet; blood and sparks are drops that are thrown and drawn one by one. The rest is drawn from maths.

    python fx.py [Smoke Dust Flame ...]      writes out/fx/<Name>.png"""
import math
import os
import sys
import numpy as np
import numba as nb
import scipy.fft as sf
from scipy.ndimage import gaussian_filter, zoom
from PIL import Image

OUT = os.environ.get("ART_OUT", "/tmp/claude-0/s/025640417456/scratchpad/bl/out") + "/fx"
TAU = 2 * math.pi
ALL = {}


def sheet(f):
    ALL[f.__name__] = f
    return f


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def store(name, rgba):
    os.makedirs(OUT, exist_ok=True)
    rgba = np.clip(rgba, 0, 1)
    # the colour goes on under what is clear, so no dark rim appears when the picture is made smaller
    a = rgba[..., 3:4]
    if a.min() < 0.99:
        c, w = rgba[..., :3] * a, a.copy()
        for k in (1.5, 4, 12):
            soft, sw = np.stack([gaussian_filter(c[..., i], k) for i in range(3)], -1), gaussian_filter(w[..., 0], k)[..., None]
            c, w = np.where(w > 0.02, c, soft), np.where(w > 0.02, w, sw)
        rgba = np.concatenate([np.where(a > 0.02, rgba[..., :3], c / np.maximum(w, 1e-5)), a], -1)
    Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/{name}.png")


def tile(frames, n):
    s = frames[0].shape[0]
    out = np.zeros((s * n, s * n, 4))
    for i, f in enumerate(frames[:n * n]):
        # nothing may touch the edge of its frame
        e = np.minimum(np.arange(s), np.arange(s)[::-1]) / s
        f = f.copy()
        f[..., 3] *= step(0.0, 0.045, e)[:, None] * step(0.0, 0.045, e)[None]
        r, c = divmod(i, n)
        out[r * s:r * s + s, c * s:c * s + s] = f
    return out


# ---------------------------------------------------------------- moving gas
@nb.jit(nopython=True, fastmath=True, parallel=True, cache=True)
def carry(f, u, v, w, k):
    """what stands at every place after the wind has blown for k steps. Axes: y (up), x, z"""
    ny, nx, nz = f.shape
    out = np.empty_like(f)
    for j in nb.prange(ny):
        for i in range(nx):
            for l in range(nz):
                y, x, z = j - k * v[j, i, l], i - k * u[j, i, l], l - k * w[j, i, l]
                y, x, z = min(max(y, 0.0), ny - 1.001), min(max(x, 0.0), nx - 1.001), min(max(z, 0.0), nz - 1.001)
                a, b, c = int(y), int(x), int(z)
                p, q, r = y - a, x - b, z - c
                out[j, i, l] = ((f[a, b, c] * (1 - r) + f[a, b, c + 1] * r) * (1 - q) + (f[a, b + 1, c] * (1 - r) + f[a, b + 1, c + 1] * r) * q) * (1 - p) + (
                    (f[a + 1, b, c] * (1 - r) + f[a + 1, b, c + 1] * r) * (1 - q) + (f[a + 1, b + 1, c] * (1 - r) + f[a + 1, b + 1, c + 1] * r) * q) * p
    return out


@nb.jit(nopython=True, fastmath=True, parallel=True, cache=True)
def sharpen(f, one, back):
    """corrects the blur of one carrying step, without leaving the range of the values around"""
    ny, nx, nz = f.shape
    out = np.empty_like(f)
    for j in nb.prange(ny):
        for i in range(nx):
            for l in range(nz):
                g = one[j, i, l] + 0.5 * (f[j, i, l] - back[j, i, l])
                lo, hi = 1e9, -1e9
                for a in range(max(j - 1, 0), min(j + 2, ny)):
                    for b in range(max(i - 1, 0), min(i + 2, nx)):
                        t = one[a, b, l]
                        lo, hi = min(lo, t), max(hi, t)
                out[j, i, l] = min(max(g, lo), hi)
    return out


@nb.jit(nopython=True, fastmath=True, parallel=True, cache=True)
def swirl(u, v, w, eps):
    """keeps small eddies alive"""
    ny, nx, nz = u.shape
    a, b, c, m = np.zeros_like(u), np.zeros_like(u), np.zeros_like(u), np.zeros_like(u)
    for j in nb.prange(1, ny - 1):
        for i in range(1, nx - 1):
            for l in range(1, nz - 1):
                a[j, i, l] = 0.5 * (w[j + 1, i, l] - w[j - 1, i, l] - v[j, i, l + 1] + v[j, i, l - 1])  # about x
                b[j, i, l] = 0.5 * (u[j, i, l + 1] - u[j, i, l - 1] - w[j, i + 1, l] + w[j, i - 1, l])  # about y
                c[j, i, l] = 0.5 * (v[j, i + 1, l] - v[j, i - 1, l] - u[j + 1, i, l] + u[j - 1, i, l])  # about z
                m[j, i, l] = math.sqrt(a[j, i, l] ** 2 + b[j, i, l] ** 2 + c[j, i, l] ** 2)
    for j in nb.prange(2, ny - 2):
        for i in range(2, nx - 2):
            for l in range(2, nz - 2):
                gy, gx, gz = m[j + 1, i, l] - m[j - 1, i, l], m[j, i + 1, l] - m[j, i - 1, l], m[j, i, l + 1] - m[j, i, l - 1]
                q = eps / (math.sqrt(gx * gx + gy * gy + gz * gz) + 1e-4)
                gx, gy, gz = gx * q, gy * q, gz * q
                u[j, i, l] += gy * c[j, i, l] - gz * b[j, i, l]
                v[j, i, l] += gz * a[j, i, l] - gx * c[j, i, l]
                w[j, i, l] += gx * b[j, i, l] - gy * a[j, i, l]


class Gas:
    def __init__(self, ny, nx, nz, seed):
        self.shape = (ny, nx, nz)
        self.u, self.v, self.w = (np.zeros(self.shape, np.float32) for _ in range(3))
        self.d, self.t = np.zeros(self.shape, np.float32), np.zeros(self.shape, np.float32)
        self.r = np.random.default_rng(seed)
        ky, kx, kz = (np.fft.fftfreq(ny) * TAU)[:, None, None], (np.fft.fftfreq(nx) * TAU)[None, :, None], (np.fft.rfftfreq(nz) * TAU)[None, None]
        self.k = [np.sin(ky).astype(np.float32), np.sin(kx).astype(np.float32), np.sin(kz).astype(np.float32)]
        self.kk = self.k[0] ** 2 + self.k[1] ** 2 + self.k[2] ** 2
        self.kk = np.where(self.kk < 1e-6, 1, self.kk).astype(np.float32)
        self.Y, self.X, self.Z = np.meshgrid(np.arange(ny), np.arange(nx) - (nx - 1) / 2, np.arange(nz) - (nz - 1) / 2, indexing="ij")

    def rough(self, soft):
        n = gaussian_filter(self.r.normal(size=self.shape).astype(np.float32), soft, mode="wrap")
        return n / n.std()

    def project(self, spring=None):
        """no gas may pile up or vanish, except where it springs up"""
        f = lambda a: sf.rfftn(a, workers=2)
        V, U, W = f(self.v), f(self.u), f(self.w)
        div = 1j * (self.k[0] * V + self.k[1] * U + self.k[2] * W)
        if spring is not None:
            div = div - f(spring.astype(np.float32))
        p = -div / self.kk
        g = lambda a: sf.irfftn(a, s=self.shape, workers=2).astype(np.float32)
        self.v, self.u, self.w = g(V - 1j * self.k[0] * p), g(U - 1j * self.k[1] * p), g(W - 1j * self.k[2] * p)

    def step(self, eps, lift, spring=None, drag=0.0):
        swirl(self.u, self.v, self.w, eps)
        self.v += lift * self.t
        self.project(spring)
        u, v, w = self.u, self.v, self.w
        self.u, self.v, self.w = (carry(a, u, v, w, 1.0) * (1 - drag) for a in (u, v, w))
        for n in ("d", "t"):
            a = getattr(self, n)
            one = carry(a, u, v, w, 1.0)
            setattr(self, n, sharpen(a, one, carry(one, u, v, w, -1.0)))


@nb.jit(nopython=True, fastmath=True, parallel=True, cache=True)
def _light(d, ly, lx, lz, thick, steps, jump):
    ny, nx, nz = d.shape
    out = np.empty_like(d)
    for j in nb.prange(ny):
        for i in range(nx):
            for l in range(nz):
                if d[j, i, l] < 1e-4:
                    out[j, i, l] = 1
                    continue
                s = 0.0
                for q in range(1, steps + 1):
                    a, b, c = int(j + ly * q * jump), int(i + lx * q * jump), int(l + lz * q * jump)
                    if a < 0 or b < 0 or c < 0 or a >= ny or b >= nx or c >= nz:
                        break
                    s += d[a, b, c]
                out[j, i, l] = math.exp(-s * thick * jump)
    return out


def photo(d, size, thick, sky=0.34, cut=None):
    """a picture of the cloud from the front: how bright, and how much it covers"""
    L = np.array([0.74, -0.48, 0.47])  # up, left, towards the camera
    lit = _light(d, *L, thick, 16, 2.0)
    up = _light(d, 1.0, 0.0, 0.0, thick * 0.6, 12, 2.6)
    a = 1 - np.exp(-d * thick)
    T = np.cumprod(1 - a[:, :, ::-1], 2)
    T = np.concatenate([np.ones_like(T[:, :, :1]), T[:, :, :-1]], 2)
    w = T * a[:, :, ::-1]
    c = (w * (sky * (0.35 + 0.65 * up[:, :, ::-1]) + (1 - sky) * lit[:, :, ::-1])).sum(2)
    cover = w.sum(2)
    c = c / np.maximum(cover, 1e-4)
    f = lambda q: np.clip(zoom(q[::-1], (size / q.shape[0], size / q.shape[1]), order=3, mode="nearest", grid_mode=True), 0, 1)
    return f(c), f(cover)


def burst(seed, n=104, frames=64, sub=3, flat_=1.0, push=1.5, radius=0.085, lift=0.0, eps=0.55, wild=1.4, thick=0.11, at=0.5, late=0.62, eat=0.0045):
    """a cloud that is thrown out from one place, curls up and thins out"""
    g = Gas(n, n, n, seed)
    Y = (g.Y - n * at) * flat_
    way = np.sqrt(g.X ** 2 + Y ** 2 + g.Z ** 2) / n
    lump = g.rough(4) * 0.6 + g.rough(1.8) * 0.4
    body = step(radius * 1.3, radius * 0.5, way + 0.022 * lump).astype(np.float32)
    g.d[:] = body
    g.t[:] = body
    veil = g.rough(2.6) * 0.6 + g.rough(1.2) * 0.4  # some of it is thicker, and lasts longer
    out = []
    for f in range(frames):
        for q in range(sub):
            i = f * sub + q
            k = i / (frames * sub)
            blow = push * math.exp(-i / 15)
            if i < 60 and i % 6 == 0:
                here = g.d.clip(0, 1) * wild * math.exp(-i / 26)
                g.u += here * g.rough(4.5)
                g.w += here * g.rough(4.5)
                g.v += here * g.rough(4.5) / flat_
            g.step(eps * math.exp(-1.6 * k), lift, body * blow * (1 + 0.6 * lump).clip(0, 3), 0.010)
            g.t *= 0.985
            g.d[:] = np.maximum(g.d - eat * k ** 0.7 * (1 + 0.9 * veil).clip(0.1, 3), 0)
        c, a = photo(g.d, 128, thick)
        out.append((c, a * step(1.0, late, f / (frames - 1))))
    return out


def grey(pics, dark=0.30, light=1.0, gain=1.25):
    out = []
    for c, a in pics:
        c = dark + (light - dark) * np.clip(c * gain, 0, 1) ** 0.8
        out.append(np.concatenate([np.repeat(c[..., None], 3, -1), a[..., None]], -1))
    return out


@sheet
def Smoke():
    store("Smoke", tile(grey(burst(3, lift=0.012), 0.24), 8))


@sheet
def Dust():
    """thrown up from the ground: wide and low, thin at the rim"""
    store("Dust", tile(grey(burst(8, flat_=2.6, push=2.2, radius=0.115, lift=0.003, wild=2.0, thick=0.075, at=0.36, late=0.45, eat=0.0075), 0.40), 8))


FIRE = np.array([[0, 0.02, 0.0, 0.0], [0.10, 0.35, 0.03, 0.004], [0.28, 0.85, 0.16, 0.02], [0.50, 1.0, 0.42, 0.07], [0.74, 1.0, 0.74, 0.26], [1.0, 1.0, 0.95, 0.72]])


def heat(e):
    return np.stack([np.interp(e, FIRE[:, 0], FIRE[:, i]) for i in (1, 2, 3)], -1)


@sheet
def Flame():
    """a fire that burns on and on: the end runs into the beginning"""
    frames, over_ = 64, 14
    g = Gas(144, 88, 88, 5)
    r = np.sqrt(g.X ** 2 + g.Z ** 2) / 88
    pics = []
    for f in range(-34, frames + over_):
        for q in range(3):
            bed = step(0.24, 0.10, r + 0.05 * g.rough(5)) * ((g.Y > 7) & (g.Y < 13))
            g.t[:] = np.maximum(g.t, bed * (0.85 + 0.25 * g.rough(4)).clip(0.2, 1.2))
            g.u += 0.05 * g.rough(7) * bed
            g.w += 0.05 * g.rough(7) * bed
            g.step(0.42, 0.115, bed * 0.030, 0.010)
            g.t[:] = np.maximum(g.t - 0.0125 - 0.016 * g.t ** 3, 0)
            g.v *= 0.990
        if f >= 0:
            e = (1 - np.exp(-0.30 * np.clip(g.t - 0.05, 0, 2) ** 1.5 * 1.25)).astype(np.float32)
            pics.append(e.sum(2))
    np.save(OUT + "/flame.npy", np.array(pics))  # so the pictures can be cut again without a new fire
    burn()


def burn(frames=64, over_=14):
    pics = np.load(OUT + "/flame.npy")
    for i in range(over_):  # the last pictures become the ones before the first
        k = (i + 0.5) / over_
        pics[i] = pics[frames + i] * (1 - k) + pics[i] * k
    pics = pics[:frames]
    top = np.percentile(pics, 99.7)
    out = []
    for p in pics:
        p = p[3:107]
        e = np.clip(np.pad(p, ((0, 0), (8, 8)))[::-1] / top, 0, 1)
        e = zoom(e, 128 / 104, order=3).clip(0, 1)
        up = np.linspace(1, 0, 128)[:, None]
        e = e * step(0.0, 0.13, up)  # it grows out of the coals without a hard line
        a = step(0.012, 0.40, e)
        out.append(np.concatenate([heat(e ** 0.92), a[..., None]], -1))
    store("Flame", tile(out, 8))


# ---------------------------------------------------------------- drops and sparks
@nb.jit(nopython=True, fastmath=True, parallel=True, cache=True)
def _drops(n, P, Q, R, melt):
    """a skin around drops (and the threads they pull), drawn as one body. Returns depth, how much, and the slope"""
    a, gx, gy, z = np.zeros((n, n)), np.zeros((n, n)), np.zeros((n, n)), np.zeros((n, n))
    for j in nb.prange(n):
        for i in range(n):
            s, sx, sy = 0.0, 0.0, 0.0
            for q in range(len(P)):
                px, py = i + 0.5 - P[q, 0], j + 0.5 - P[q, 1]
                dx, dy = Q[q, 0] - P[q, 0], Q[q, 1] - P[q, 1]
                L = dx * dx + dy * dy
                t = min(max((px * dx + py * dy) / (L + 1e-9), 0.0), 1.0)
                r = R[q] * (1 - 0.72 * t)  # thinner towards the tail
                ex, ey = px - t * dx, py - t * dy
                d2 = (ex * ex + ey * ey) / (r * r + 1e-9)
                if d2 < 5.3:
                    v = math.exp(-d2 * melt)
                    s += v
                    sx -= 2 * melt * v * ex / (r * r) * r
                    sy -= 2 * melt * v * ey / (r * r) * r
            a[j, i], gx[j, i], gy[j, i], z[j, i] = s, sx, sy, s
    return a, gx, gy


@sheet
def Blood():
    """a splash that tears into threads and drops. 16 pictures"""
    r = np.random.default_rng(12)
    S, frames = 256, 16
    out = []
    n = 150
    a = r.normal(-math.pi / 2, 0.62, n)  # mostly upwards: the way the blow went
    sp = (0.25 + 0.9 * r.random(n) ** 1.5) * S * 0.62
    R = S * (0.0045 + 0.026 * r.random(n) ** 3.2)
    start = r.normal(0, 0.012 * S, (n, 2))
    V = np.stack([np.cos(a), np.sin(a)], 1) * sp[:, None]
    wob = r.normal(0, 0.20, (n, 2)) * sp[:, None]
    for f in range(frames):
        t = (f + 0.6) / frames
        way = (1 - math.exp(-2.6 * t)) / 2.6 * 2.4
        P = np.array([S * 0.5, S * 0.66]) + start + V * way + wob * t * t * 0.6 + np.array([0, 0.30 * S * t * t])
        old = max(t - 0.10 * (1 - 0.4 * t), 0)
        wold = (1 - math.exp(-2.6 * old)) / 2.6 * 2.4
        Q = np.array([S * 0.5, S * 0.66]) + start + V * wold + wob * old * old * 0.6 + np.array([0, 0.30 * S * old * old])
        rr = R * (1 - 0.35 * t) * min(1, 0.5 + 3 * t)
        s, gx, gy = _drops(S, P, Q, rr, 0.75)
        cover = step(0.30, 0.52, s)
        nz = 1 / np.sqrt(1 + 0.55 * (gx ** 2 + gy ** 2))
        nx, ny = -gx * 0.74 * nz, -gy * 0.74 * nz
        lit = np.clip(-0.50 * nx - 0.62 * ny + 0.60 * nz, 0, 1)
        shine = np.clip(-0.42 * nx - 0.52 * ny + 0.74 * nz, 0, 1) ** 26
        c = (0.30 + 0.62 * lit)[..., None] * np.array([1.0, 0.93, 0.92]) + 0.8 * shine[..., None]
        out.append(np.concatenate([c, (cover * step(1.02, 0.62, t))[..., None]], -1))
    store("Blood", tile(out, 4))


def streaks(S, P, Q, power, wide, soft=0.0):
    """glowing lines from P to Q, added up"""
    return _streaks(S, P.astype(np.float64), Q.astype(np.float64), np.asarray(power, np.float64), np.asarray(wide, np.float64))


@nb.jit(nopython=True, fastmath=True, parallel=True, cache=True)
def _streaks(n, P, Q, power, wide):
    a = np.zeros((n, n))
    for j in nb.prange(n):
        for i in range(n):
            s = 0.0
            for q in range(len(P)):
                px, py = i + 0.5 - P[q, 0], j + 0.5 - P[q, 1]
                dx, dy = Q[q, 0] - P[q, 0], Q[q, 1] - P[q, 1]
                t = min(max((px * dx + py * dy) / (dx * dx + dy * dy + 1e-9), 0.0), 1.0)
                ex, ey = px - t * dx, py - t * dy
                d2 = (ex * ex + ey * ey) / (wide[q] * wide[q])
                if d2 < 40:
                    s += power[q] * (1 - 0.88 * t) * (math.exp(-d2) + 0.10 * math.exp(-d2 * 0.12))
            a[j, i] = s
    return a


@sheet
def Clash():
    """steel on steel: a white heart, needles of light and a shower of sparks that falls. 16 pictures"""
    r = np.random.default_rng(21)
    S, frames, n = 256, 16, 170
    a = r.random(n) * TAU
    sp = (0.12 + 0.88 * r.random(n) ** 1.4) * S * 0.50
    V = np.stack([np.cos(a), np.sin(a)], 1) * sp[:, None]
    life = 0.35 + 0.65 * r.random(n) ** 0.8
    y, x = np.mgrid[0:S, 0:S] + 0.5
    x, y = (x - S / 2) / (S / 2), (y - S / 2) / (S / 2)
    rad, ang = np.hypot(x, y), np.arctan2(y, x)
    rays = np.zeros((S, S))
    for k in range(26):
        at, w, l = r.random() * TAU, 0.012 + 0.03 * r.random() ** 2, 0.35 + 0.6 * r.random() ** 1.5
        d = np.abs((ang - at + math.pi) % TAU - math.pi)
        rays += np.exp(-(d * rad / (w * (1 - np.clip(rad / l, 0, 1)) + 1e-3)) ** 2) * np.clip(1 - rad / l, 0, 1) ** 1.2
    out = []
    pos = lambda t: np.array([S / 2, S / 2]) + V * ((1 - math.exp(-3.4 * t)) / 3.4 * 3.3) + np.array([0, 0.34 * S * t * t])
    for f in range(frames):
        t = (f + 0.35) / frames
        k = np.clip(1 - t / life, 0, 1)
        e = streaks(S, pos(t), pos(max(t - 0.085, 0)), 1.5 * k ** 0.8, 0.75 + 1.1 * k * (r.random(n) * 0 + 0.7))
        core = math.exp(-t * 15)
        e = e + rays * 1.8 * math.exp(-t * 13) + 2.6 * core * np.exp(-(rad / (0.10 + 0.25 * t)) ** 2) + 0.5 * core * np.exp(-(rad / 0.42) ** 2)
        q = 1 - np.exp(-e)
        col = np.stack([np.clip(q * 1.6, 0, 1), np.clip(q * 1.25, 0, 1) ** 1.35, np.clip(q * 1.1, 0, 1) ** 2.6], -1)
        out.append(np.concatenate([col / np.maximum(col.max(-1, keepdims=True), 1e-3), np.clip(q * 1.35, 0, 1)[..., None]], -1))
    store("Clash", tile(out, 4))


# ---------------------------------------------------------------- single pictures
def plane(h, w=None):
    w = w or h
    y, x = np.mgrid[0:h, 0:w]
    return (x + 0.5) / w * 2 - 1, 1 - (y + 0.5) / h * 2


@sheet
def Spark():
    """one hot needle, pointing up"""
    x, y = plane(256, 256)
    v = (y + 1) / 2
    w = 0.020 + 0.075 * v ** 2.2 * (1 - step(0.90, 1.0, v))
    body = np.exp(-(x / w) ** 2) * step(0.02, 0.75, v) * step(0.995, 0.93, v)
    halo = np.exp(-(x / (w * 3.2 + 0.02)) ** 2) * step(0.1, 0.9, v) * step(1.0, 0.85, v)
    e = body * 1.4 + halo * 0.35
    c = np.stack([np.ones_like(e), 0.55 + 0.45 * np.clip(body * 1.3, 0, 1), 0.22 + 0.72 * np.clip(body * 1.2, 0, 1) ** 2], -1)
    store("Spark", np.concatenate([c, np.clip(e, 0, 1)[..., None]], -1))


def four(draw, S=256):
    return np.vstack([np.hstack([draw(0), draw(1)]), np.hstack([draw(2), draw(3)])])


@sheet
def Flakes():
    """four snowflakes as they fall: clumps of crystals, a little out of focus"""
    def one(k):
        r = np.random.default_rng(31 + k)
        S = 256
        P, Q, w = [], [], []
        for q in range(3 + k):
            c = S / 2 + r.normal(0, 0.10 * S, 2)
            a0, L = r.random() * TAU, S * r.uniform(0.10, 0.24)
            for arm in range(6):
                a = a0 + arm * TAU / 6
                d = np.array([math.cos(a), math.sin(a) * r.uniform(0.6, 1)])
                P.append(c), Q.append(c + d * L), w.append(3.2)
                for s in (0.45, 0.7):
                    for e in (-1, 1):
                        b = a + e * 1.05
                        P.append(c + d * L * s), Q.append(c + d * L * s + np.array([math.cos(b), math.sin(b)]) * L * 0.32 * (1.2 - s)), w.append(2.4)
        e = streaks(S, np.array(P), np.array(Q), np.full(len(P), 0.75), np.array(w))
        e = gaussian_filter(e, 1.6)
        q = 1 - np.exp(-e * 1.3)
        return np.concatenate([np.ones((S, S, 3)) * (0.86 + 0.14 * q)[..., None], q[..., None]], -1)
    store("Flakes", four(one))


@sheet
def Embers():
    """four bits of burning ash"""
    def one(k):
        r = np.random.default_rng(41 + k)
        x, y = plane(256)
        a = r.random() * TAU
        x, y = x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
        rad, ang = np.hypot(x, y * r.uniform(1.4, 2.4)), np.arctan2(y, x)
        edge = 0.30 + 0.07 * np.sin(2 * ang + r.random() * 6) + 0.05 * np.sin(5 * ang + r.random() * 6) + 0.03 * np.sin(9 * ang + r.random() * 6)
        n = gaussian_filter(r.normal(size=(256, 256)), 7)
        n = n / n.std()
        body = step(edge * 1.12, edge * 0.80, rad)
        hot = np.clip(body * (0.72 + 0.30 * n), 0, 1)
        halo = np.exp(-(np.hypot(*plane(256)) / 0.40) ** 2) * 0.34
        c = heat(np.clip(0.30 + 0.62 * hot, 0, 1))
        return np.concatenate([c, np.clip(body + halo * (1 - body), 0, 1)[..., None]], -1)
    store("Embers", four(one))


@sheet
def Leaves():
    """four leaves of the red maple"""
    def one(k):
        r = np.random.default_rng(51 + k)
        x, y = plane(256)
        turn, flat_ = r.random() * TAU, r.uniform(0.62, 1.0)
        x, y = (x * math.cos(turn) - y * math.sin(turn)) / flat_, x * math.sin(turn) + y * math.cos(turn)
        rad, ang = np.hypot(x, y), np.arctan2(x, y + 0.25)
        rad = np.hypot(x, y + 0.25)
        best, vein = np.zeros_like(x), np.zeros_like(x)
        for lobe, L in zip(np.radians([-128, -78, -38, 0, 38, 78, 128]), (0.42, 0.72, 0.95, 1.08, 0.95, 0.72, 0.42)):
            d = (ang - lobe + math.pi) % TAU - math.pi
            u, v = rad * np.cos(d) / L, rad * np.sin(d)
            w = 0.155 * L * np.sin(np.clip(u, 0, 1) * math.pi) ** 0.85 * (1 - 0.35 * u) * (1 + 0.16 * np.abs(((u * 9) % 1) * 2 - 1))
            best = np.maximum(best, step(0.0, 0.018, w - np.abs(v)) * ((u > 0) & (u < 1)))
            vein = np.maximum(vein, np.exp(-(v / 0.010) ** 2) * ((u > 0) & (u < 0.92)))
        stem = np.exp(-((x + 0.03 * np.sin(y * 5)) / 0.012) ** 2) * ((y > -0.86) & (y < -0.24))
        n = gaussian_filter(r.normal(size=(256, 256)), 12)
        n = n / n.std()
        c = np.stack([0.80 + 0.10 * n, 0.24 + 0.08 * n + 0.14 * (rad > 0.6), 0.08 + 0.02 * n], -1)
        c = c * (0.86 + 0.20 * step(0, 0.9, rad))[..., None]
        c = c * (1 - 0.35 * vein)[..., None] + np.array([0.9, 0.55, 0.25]) * (0.25 * vein)[..., None]
        return np.concatenate([np.clip(c, 0, 1), np.clip(best + stem, 0, 1)[..., None]], -1)
    store("Leaves", four(one))


@sheet
def Petals():
    """four petals of the cherry, seen from the front, from the side and curled"""
    def one(k):
        r = np.random.default_rng(151 + k)
        x, y = plane(256)
        turn, lean, curl = r.random() * TAU, (1.0, 0.72, 0.46, 0.86)[k], (0.10, 0.30, 0.42, 0.55)[k]
        x, y = x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn)
        x = x / lean + curl * (y * y - 0.2)
        u = np.clip((y + 0.62) / 1.24, 0, 1)  # from the root to the tip
        w = 0.50 * np.sin(np.clip(u, 0, 1) ** 1.45 * math.pi) ** 0.80
        notch = 0.17 * np.exp(-(x / 0.085) ** 2)
        body = step(0.0, 0.022, w - np.abs(x)) * step(-0.62, -0.58, y) * step(0.62 - notch, 0.58 - notch, y)
        vein = np.clip(sum(np.exp(-((x - q * w * 0.8 * u) / 0.008) ** 2) for q in (-0.75, -0.45, -0.15, 0.15, 0.45, 0.75)), 0, 1) * step(0.05, 0.3, u) * step(1.0, 0.7, u)
        n = gaussian_filter(r.normal(size=(256, 256)), 9)
        n = n / n.std()
        fold = 0.90 + 0.13 * np.clip(x / 0.5, -1, 1) * (1 if k % 2 else -1)
        c = np.array([0.985, 0.80, 0.86]) * (1 - (0.28 * (1 - u) ** 2)[..., None] * np.array([0.05, 0.75, 0.42])) * (fold + 0.025 * n)[..., None]
        c = c * (1 - 0.07 * vein)[..., None]
        return np.concatenate([np.clip(c, 0, 1), body[..., None]], -1)
    store("Petals", four(one))


def cloudy(S, seed, base=3, oct=6, gain=0.55):
    r = np.random.default_rng(seed)
    f = np.hypot(np.fft.fftfreq(S)[:, None], np.fft.rfftfreq(S)[None]) * S
    p = np.fft.rfft2(r.normal(size=(S, S))) / np.maximum(f, base) ** 1.75 * (f > 0.5)
    n = np.fft.irfft2(p, s=(S, S))
    return n / n.std()


@sheet
def Wisp():
    """four shreds of fog"""
    def one(k):
        S = 512
        x, y = plane(S)
        n, m = cloudy(S, 61 + k), cloudy(S, 71 + k)
        warp = 0.16
        d = np.hypot((x + warp * m) * 0.95, (y + warp * n) * 1.7)
        a = step(0.95, 0.05, d) * np.clip(0.66 + 0.22 * n, 0, 1)
        a = a * step(1.0, 0.72, np.maximum(np.abs(x), np.abs(y)))
        return np.concatenate([np.ones((S, S, 3)) * np.clip(0.90 + 0.05 * m, 0, 1)[..., None], np.clip(a, 0, 1)[..., None]], -1)
    store("Wisp", four(one))


@sheet
def Trail():
    """what a blade leaves in the air: bright at the edge, streaked, thinning out behind. Time runs to the right"""
    H, W = 256, 512
    x, y = plane(H, W)
    t, v = (x + 1) / 2, (1 - y) / 2  # v: 0 at the point of the blade
    r = np.random.default_rng(81)
    lines = gaussian_filter(r.normal(size=(H, W)), (1.6, 90), mode="nearest")
    lines = lines / lines.std()
    edge = np.exp(-(v / 0.045) ** 2) + 0.45 * np.exp(-(v / 0.16) ** 2)
    a = (0.16 + 0.20 * np.clip(lines, -0.5, 2)) * (1 - v) ** 1.6 + 0.75 * edge
    a = a * (1 - t) ** 1.25 * step(0.0, 0.015, v + 0.004)
    store("Trail", np.concatenate([np.ones((H, W, 3)) * np.clip(0.80 + 0.35 * edge, 0, 1)[..., None], np.clip(a, 0, 1)[..., None]], -1))


@sheet
def Ring():
    """a wave of dust that runs outwards over the ground"""
    S = 512
    x, y = plane(S)
    r_, a = np.hypot(x, y), np.arctan2(y, x)
    n = cloudy(S, 91, 7)
    q = r_ + 0.016 * n
    front = np.exp(-((q - 0.84) / 0.045) ** 2) + 0.55 * step(0.42, 0.84, q) * step(0.92, 0.84, q)
    rays = gaussian_filter(np.random.default_rng(92).normal(size=1440), 5, mode="wrap")
    rays = rays / rays.std()
    front = front * (0.72 + 0.26 * rays[((a / TAU + 0.5) * 1439).astype(int)])
    store("Ring", np.concatenate([np.ones((S, S, 3)), np.clip(front * step(0.995, 0.93, r_), 0, 1)[..., None]], -1))


@sheet
def Shade():
    """the soft dark under a pair of feet"""
    x, y = plane(256)
    d = np.hypot(x, y)
    a = np.exp(-(d / 0.52) ** 2) * step(1.0, 0.7, d)
    store("Shade", np.concatenate([np.zeros((256, 256, 3)), a[..., None]], -1))


@sheet
def Splat():
    """four stains on the ground"""
    def one(k):
        S = 256
        r = np.random.default_rng(101 + k)
        c = np.array([S / 2, S / 2])
        P, R = [c + r.normal(0, 0.05 * S, 2) for _ in range(7)], [S * r.uniform(0.05, 0.12) for _ in range(7)]
        lean = r.random() * TAU
        for _ in range(60):
            a, d = r.normal(lean, 1.0), r.random() ** 0.7 * 0.42 * S
            P.append(c + np.array([math.cos(a), math.sin(a)]) * d)
            R.append(S * (0.006 + 0.030 * r.random() ** 2.5) * (1.2 - d / (0.42 * S) * 0.6))
        P, R = np.array(P), np.array(R)
        Q = P + (P - c) * r.uniform(0, 0.22, (len(P), 1))
        s, gx, gy = _drops(S, P, Q, R, 0.8)
        cover = step(0.30, 0.50, s)
        rim = step(0.30, 0.45, s) * step(0.95, 0.5, s)
        tone = 0.80 - 0.22 * rim + 0.03 * cloudy(S, 111 + k)
        return np.concatenate([np.repeat(tone[..., None], 3, -1), (cover * (0.80 + 0.15 * rim))[..., None]], -1)
    store("Splat", four(one))


@sheet
def Crack():
    """broken ground around a heavy blow"""
    S = 512
    r = np.random.default_rng(121)
    P, Q, w = [], [], []

    def run(at, a, L, wide, depth):
        k = max(2, int(L / 24))
        for i in range(k):
            a2 = a + r.normal(0, 0.42)
            b = at + np.array([math.cos(a2), math.sin(a2)]) * L / k
            f = 1 - i / k
            P.append(at), Q.append(b), w.append(max(wide * f, 0.7))
            if depth and r.random() < 0.26:
                run(b, a2 + r.choice([-1, 1]) * r.uniform(0.5, 1.1), L * 0.40 * f + 8, wide * 0.6 * f, depth - 1)
            at = b
    for i in range(11):
        a = (i + r.random() * 0.7) / 11 * TAU
        run(np.array([S / 2, S / 2]) + 12 * np.array([math.cos(a), math.sin(a)]), a, S * r.uniform(0.28, 0.43), 3.6, 2)
    P, Q, w = np.array(P), np.array(Q), np.array(w)
    d = _far(S, P, Q, w)
    x, y = plane(S)
    rad = np.hypot(x, y)
    line = step(1.0, 0.45, d)
    lip = step(2.8, 1.0, d) * (1 - line)
    dust = np.exp(-(rad / 0.42) ** 2) * np.clip(0.42 + 0.22 * cloudy(S, 122), 0, 1) * 0.75
    a = np.clip(line * 0.95 + lip * 0.42 + dust * (1 - line), 0, 1) * step(0.99, 0.80, rad)
    c = np.where(line > 0.3, 0.05, np.where(lip > 0.2, 0.86, 0.62))
    store("Crack", np.concatenate([np.repeat(gaussian_filter(c, 0.7)[..., None], 3, -1), a[..., None]], -1))


@nb.jit(nopython=True, fastmath=True, parallel=True, cache=True)
def _far(n, P, Q, w):
    out = np.empty((n, n))
    for j in nb.prange(n):
        for i in range(n):
            best = 99.0
            for q in range(len(P)):
                px, py = i + 0.5 - P[q, 0], j + 0.5 - P[q, 1]
                dx, dy = Q[q, 0] - P[q, 0], Q[q, 1] - P[q, 1]
                t = min(max((px * dx + py * dy) / (dx * dx + dy * dy + 1e-9), 0.0), 1.0)
                best = min(best, math.hypot(px - t * dx, py - t * dy) / w[q])
            out[j, i] = best
    return out


@sheet
def Print():
    """a footprint in snow or mud: the sole and the heel, with a lip that was pressed out. The toe points up"""
    H, W = 256, 128
    x, y = plane(H, W)
    x = x * 0.5
    sole = np.hypot(x / (0.235 + 0.04 * y), (y - 0.30) / 0.52) - 1
    heel = np.hypot(x / 0.185, (y + 0.58) / 0.27) - 1
    d = np.minimum(sole, heel) + 0.05 * cloudy(H, 131)[:, :W] * 0.4
    pit = step(0.06, -0.10, d)
    lip = step(0.34, 0.06, d) * (1 - pit)
    lee = step(-0.45, 0.1, d) * pit  # darker under the edge
    c = np.where(pit > 0.5, 0.30 - 0.12 * lee, 0.92)
    a = np.clip(pit * (0.42 + 0.34 * lee) + lip * 0.30, 0, 1) * step(1.0, 0.92, np.maximum(np.abs(x) * 2, np.abs(y)))
    store("Print", np.concatenate([np.repeat(gaussian_filter(c, 1.0)[..., None], 3, -1), a[..., None]], -1))


@sheet
def Shaft():
    """light that falls through a gap"""
    H, W = 512, 256
    x, y = plane(H, W)
    r = np.random.default_rng(141)
    n = gaussian_filter(r.normal(size=W), 7, mode="nearest")
    n = n / n.std()
    a = (np.exp(-(x / 0.46) ** 2) * (0.70 + 0.22 * n)[None]) * step(-1.0, 0.1, y) * step(1.0, 0.80, y) * step(1.0, 0.75, np.abs(x))
    store("Shaft", np.concatenate([np.ones((H, W, 3)), np.clip(a, 0, 1)[..., None]], -1))


if __name__ == "__main__":
    import time
    for name in sys.argv[1:] or ALL:
        t = time.time()
        ALL[name]()
        print(name, f"{time.time() - t:.1f}s", flush=True)
