"""Shared vocabulary for clothes and armour: material numbers, coordinates on the body, rolled edges, lames,
rivets, straps, folds."""
import math
import numpy as np
from sdf import *
from man import *

STEEL, TRIM, CLOTH, CLOTH2, LEATHER, MAIL, SKIN, HAIR, FUR, WOOD, BONE, ROPE, VOID, GLOW, EYE, LACE, PAPER, ICE, HORN, FEATHER, BLADE, QUILT, SCALE, DARK, WAX, STRAW, LIP, BROW = range(28)
NAMES = "STEEL TRIM CLOTH CLOTH2 LEATHER MAIL SKIN HAIR FUR WOOD BONE ROPE VOID GLOW EYE LACE PAPER ICE HORN FEATHER BLADE QUILT SCALE DARK WAX STRAW LIP BROW".split()


FINE = dict(on=False)  # fine.py turns this on: shapes and surfaces get the detail that only the large sheets can hold


def az(P, c=(0, 0)):
    """angle around the body: 0 at the front, + to the hero's right, in radians"""
    return np.arctan2(P[:, 0] - c[0], -(P[:, 2] - c[1]))


def step(a, b, x):
    return smooth((x - a) / (b - a))


def bump(x, w):
    return np.exp(-(x / w) ** 2)


def saw(t):
    """0 to 1 again and again"""
    return t - np.floor(t)


def field_of(fn, m=0):
    return S(lambda P: fn(P).astype(F), m)


def plate(base, at, t, edges, roll=0.02, w=0.03, m=STEEL, rim=TRIM, k=0.012, inner=0.02):
    """a sheet of metal lying `at` above a surface, kept where every edge function is positive.
    Its border is rolled outward and painted with `rim`"""
    def c(P):
        d = None
        for e in edges:
            q = e(P)
            d = q if d is None else np.minimum(d, q)
        return d

    def f(P):
        q = c(P)
        r = roll * np.exp(-np.maximum(q, 0) / w * 1.2) if roll else 0
        b = base(P) - at
        d = np.maximum(b - t / 2 - r, -b - t / 2 - (inner if roll else 0) * 0)
        return -smin(-d, q, k)

    s = S(f, m)
    if rim is None:
        return s
    return s.paint(lambda P, n: np.where(c(P) < w * 1.15, rim, m))


def above(y, dip=0.0, width=0.3, x0=0.0):
    """keeps what is above a height; dip lowers the line at the middle"""
    return lambda P: P[:, 1] - (y - dip * bump(P[:, 0] - x0, width))


def below(y, dip=0.0, width=0.3, x0=0.0):
    return lambda P: (y - dip * bump(P[:, 0] - x0, width)) - P[:, 1]


def outside(s):
    return lambda P: s(P)


def inside(s):
    return lambda P: -s(P)


def arc(a0, a1, r, c=(0, 0)):
    """keeps the angles from a0 to a1 (degrees) around the body; r turns angles into studs"""
    m, h = math.radians((a0 + a1) / 2), math.radians((a1 - a0) / 2)

    def f(P):
        q = az(P, c) - m
        q = (q + math.pi) % (2 * math.pi) - math.pi
        return (h - np.abs(q)) * r
    return f


def lames(y0, y1, n, lift, axis=1):
    """overlapping strips: returns how far the surface is lifted, highest at the lower edge of each strip"""
    def f(P):
        t = (y0 - P[:, axis]) / (y0 - y1) * n
        return lift * np.clip(saw(t), 0, 1) ** 1.5 * ((t > 0) & (t < n))
    return f


def rivets(base, at, points, r=0.022, m=TRIM, o=None):
    """round heads set on a surface; points lie near it and are carried onto it"""
    p = pts(points)
    p = snap(S(lambda P: base(P) - at), p, 6, far=0.4)

    def f(P):
        d = np.full(len(P), 9, F)
        for q in p:
            d = np.minimum(d, ((P - q) ** 2).sum(1))
        return np.sqrt(d) - F(r)
    return S(f, m)


def ringpts(base, at, y, n, a0=0, a1=360, c=(0, 0), far=1.4, tilt=None):
    """points around the body at a height"""
    a = np.radians(np.linspace(a0, a1, n, endpoint=abs(a1 - a0) < 359))
    d = np.stack([np.sin(a), np.zeros(n), -np.cos(a)], 1)
    yy = np.full(n, y) if tilt is None else y + tilt(a)
    o = np.stack([np.full(n, c[0]) + d[:, 0] * far, yy, np.full(n, c[1]) + d[:, 2] * far], 1)
    return hit(base, o, -d, far=far * 1.2, at=at)


def band(base, at, t, y, h, m=LEATHER, slope=None, edge=0.012, a=None):
    """a belt around a surface: middle height y, half width h"""
    def f(P):
        q = P[:, 1] - (y if slope is None else y + slope(P))
        b = np.abs(base(P) - at) - t / 2
        d = -smin(-b, -(np.abs(q) - h), edge)
        if a is not None:
            d = np.maximum(d, -a(P))
        return d
    return S(f, m)


def buckle(p, n, w=0.09, h=0.075, r=0.014, m=TRIM, up=(0, 1, 0)):
    """a square frame with a tongue, lying on a surface at p with normal n"""
    s = U(box(w, h, r, r * 0.7, m) - box(w - 2 * r, h - 2 * r, 1, 0.004), tube([(-w * 0.9, 0, r * 0.6), (w * 0.95, 0, r)], r * 0.65, m))
    return s.at(look(p, n, up))


def strap(points, w=0.05, t=0.012, m=LEATHER, normals=None):
    """a flat band through points; each point carries its own outward normal"""
    p = np.asarray(points, float)
    q = np.asarray(normals, float)
    list_ = []
    for i in range(len(p) - 1):
        d = p[i + 1] - p[i]
        L = np.linalg.norm(d)
        n = q[i] + q[i + 1]
        n -= d * (n @ d) / (L * L)
        M = np.eye(4)
        n /= np.linalg.norm(n)
        M[:3, 1], M[:3, 2] = d / L, n
        M[:3, 0] = np.cross(M[:3, 1], n)
        M[:3, 3] = (p[i] + p[i + 1]) / 2
        list_.append(box(w, L / 2 + 0.012, t, t * 0.6, m).at(M))
    return U(*list_)


def folds(P, dirx, f, amp, seed=0, sharp=1.6, warp=0.35, slow=0.35):
    """long cloth folds running along Y: dirx is the coordinate across them"""
    q = np.stack([dirx * f, P[:, 1] * slow, P[:, 2] * 0.0 + seed], 1)
    n = noise(q + warp * noise(q * 0.6, 1.0, seed + 5)[:, None], 1.0, seed)
    return amp * np.sign(n) * np.abs(n) ** (1 / sharp)


def creases(P, bones, amp=0.02, seed=0):
    """cloth bunching where a limb bends: rings around the joint, strongest on the inside"""
    out = 0
    for M, r, k in bones:
        q = (P - M[:3, 3]) @ M[:3, :3]
        a = q[:, 1] + 0.05 * noise(P * 3, 1.0, seed)
        out = out + amp * k * bump(q[:, 1], r) * np.sin(a * 46 + 2 * noise(P * 4, 1, seed + 3))
    return out
