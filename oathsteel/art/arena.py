"""The duel ring as real stone: floor, walls, pillars, arches, windows, five statues, iron and cloth.

    python arena.py        writes out/arena.npz (the meshes) and out/arena.json (where everything stands)

Every piece is a plain mesh. Corners carry a picture place on the repeating stone textures (stone.py) and a
tint, which holds the shade of the corners and the colour of single stones. +Z of a wall piece looks into the ring."""
import json
import math
import os
import subprocess
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("ART_OUT", "/tmp/claude-0/s/025640417456/scratchpad/bl/out")
TILE = 10.0  # studs that one stone texture covers
R = 40.0  # radius the fighters may walk
PIER = 44.6  # the pillars stand on this circle
BAY = 26  # degrees from pillar to pillar
HALF = PIER * math.sin(math.radians(BAY / 2))
WALLS = PIER * math.cos(math.radians(BAY / 2))
STAGE = (0, 0, 420)  # Config.Stage: where the hero of the menu stands
HUES = [[1, 1, 1], [1.05, 1.0, 0.93], [0.95, 0.99, 1.06], [1.07, 0.98, 0.90], [0.92, 0.97, 0.93], [0.88, 0.88, 0.92], [1.0, 0.94, 0.86], [1.04, 1.03, 1.0]]


# ---------------------------------------------------------------- loose triangles
class Soup:
    """P, N: n x 3 x 3, U: n x 3 x 2, C: brightness n x 3, H: number of the hue, one per triangle"""

    def __init__(self, P, N, U, C=None, H=0):
        self.P, self.N, self.U = np.asarray(P, float), np.asarray(N, float), np.asarray(U, float)
        n = len(self.P)
        self.C = np.ones((n, 3)) if C is None else np.broadcast_to(np.asarray(C, float), (n, 3)).copy()
        self.H = np.broadcast_to(np.asarray(H, int), (n,)).copy()

    def at(self, x=0, y=0, z=0, ry=0, rx=0, rz=0, k=1.0):
        M = turn(rx, ry, rz)
        return Soup(self.P @ M.T * k + [x, y, z], self.N @ M.T, self.U, self.C, self.H)

    def bend(self, fn):
        """fn(points) returns the new points and a turning matrix for each of them"""
        s = self.P.shape
        p, M = fn(self.P.reshape(-1, 3))
        return Soup(p.reshape(s), np.einsum("nij,nj->ni", M, self.N.reshape(-1, 3)).reshape(s), self.U, self.C, self.H)

    def tint(self, c=1.0, h=None):
        return Soup(self.P, self.N, self.U, self.C * c, self.H if h is None else h)


def join(*s):
    s = [q for q in s if q is not None and len(q.P)]
    return Soup(*(np.concatenate([getattr(q, k) for q in s]) for k in "PNUCH"))


def turn(rx=0, ry=0, rz=0):
    x, y, z = (math.radians(a) for a in (rx, ry, rz))
    X = np.array([[1, 0, 0], [0, math.cos(x), -math.sin(x)], [0, math.sin(x), math.cos(x)]])
    Y = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    Z = np.array([[math.cos(z), -math.sin(z), 0], [math.sin(z), math.cos(z), 0], [0, 0, 1]])
    return Y @ X @ Z


def unit(v):
    return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)


def flat(P):
    return unit(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]))


def place(U, rng):
    """moves a stone to a random spot of the texture where it fits without crossing the border"""
    lo, hi = U.reshape(-1, 2).min(0), U.reshape(-1, 2).max(0)
    return U - lo + rng.random(2) * np.maximum(0.998 - (hi - lo), 0) + 0.001


def smooth(P, crease=40):
    """normals shared by neighbours that meet at less than `crease` degrees"""
    n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    f = unit(n)
    key = np.unique(np.round(P.reshape(-1, 3) * 2000).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1)
    who = np.repeat(np.arange(len(P)), 3)
    o = np.argsort(key, kind="stable")
    cut = np.flatnonzero(np.diff(key[o])) + 1
    out, lim = np.empty((len(key), 3)), math.cos(math.radians(crease))
    for g in np.split(o, cut):
        t = who[g]
        near = f[t] @ f[t].T > lim
        out[g] = near @ n[t]
    return unit(out).reshape(P.shape)


# ---------------------------------------------------------------- stones
SIGNS = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)


def block(a, b, c, rng, e=0.09, chip=0.10, back=True, tone=0.13, scale=TILE):
    """a cut stone with worn edges and here and there a broken corner; a, b, c are half sizes.
    back=False: nobody sees its -Z side"""
    h = np.array([a, b, c], float)
    cut = e * rng.uniform(0.5, 1.6, (8, 3))
    k = rng.random(8) < chip
    cut[k] *= rng.uniform(1.8, 4.5, (int(k.sum()), 1))
    if not back:
        cut[SIGNS[:, 2] < 0] = 0
    cut = np.minimum(cut, h * 0.7)
    Q = np.empty((8, 3, 3))
    for i in range(3):
        Q[:, i] = SIGNS * (h - cut)
        Q[:, i, i] = SIGNS[:, i] * h[i]
    I = np.eye(3)
    P, N, D = [], [], []

    def poly(p, n, drop, out):
        for t in ((0, 1, 2), (0, 2, 3))[:len(p) - 2]:
            q, m = [p[i] for i in t], [n[i] for i in t]
            v = np.cross(q[1] - q[0], q[2] - q[0])
            if v @ v < 1e-12:
                continue
            if v @ out < 0:
                q, m = q[::-1], m[::-1]
            P.append(q), N.append(m), D.append(drop)
    for i in range(3):
        j, k_ = (i + 1) % 3, (i + 2) % 3
        for s in (-1, 1):
            c4 = [int(np.flatnonzero((SIGNS[:, i] == s) & (SIGNS[:, j] == u) & (SIGNS[:, k_] == v))[0]) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            poly([Q[q, i] for q in c4], [I[i] * s] * 4, i, I[i] * s)
        # the worn edge between the faces i and j
        for s in (-1, 1):
            for u in (-1, 1):
                q0, q1 = (int(np.flatnonzero((SIGNS[:, i] == s) & (SIGNS[:, j] == u) & (SIGNS[:, k_] == v))[0]) for v in (-1, 1))
                poly([Q[q0, i], Q[q1, i], Q[q1, j], Q[q0, j]], [I[i] * s, I[i] * s, I[j] * u, I[j] * u], i if h[j] < h[i] else j, I[i] * s + I[j] * u)
    for q in range(8):
        poly([Q[q, 0], Q[q, 1], Q[q, 2]], [I[0] * SIGNS[q, 0], I[1] * SIGNS[q, 1], I[2] * SIGNS[q, 2]], 1, SIGNS[q])
    P, N, D = np.array(P), np.array(N), np.array(D)
    U = np.empty(P.shape[:2] + (2,))
    for i, (u, v) in enumerate(((2, 1), (0, 2), (0, 1))):
        U[D == i] = P[D == i][..., [u, v]] / scale
    for i in range(3):
        if (D == i).any():
            U[D == i] = place(U[D == i], rng)
    return Soup(P, N, U, 1 + tone * rng.uniform(-1, 0.6), rng.integers(0, len(HUES)))


def tile(poly, rng, top=0.0, depth=0.5, e=0.10, tone=0.16, scale=TILE):
    """a paving stone with any outline (x, z; seen from above it runs clockwise in x, z so that it looks up)"""
    q = np.asarray(poly, float)
    if np.sum(q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1]) > 0:
        q = q[::-1]
    n = len(q)
    d = unit(np.roll(q, -1, 0) - q)
    nin = np.stack([d[:, 1], -d[:, 0]], 1)  # points into the stone
    w = e * rng.uniform(0.6, 1.5, n)
    r = np.empty_like(q)
    for i in range(n):
        a, b = nin[i - 1], nin[i]
        A = np.array([a, b])
        if abs(np.linalg.det(A)) < 0.08:
            r[i] = q[i] + (a + b) / 2 * (w[i] + w[i - 1]) / 2
        else:
            r[i] = q[i] + np.linalg.solve(A, [w[i - 1], w[i]])
    tilt = rng.normal(0, 0.003, 2)
    c = r.mean(0)
    y = lambda p: top + (p - c) @ tilt
    P, N = [], []
    up = np.array([0, 1.0, 0])
    m = np.array([c[0], y(c), c[1]])
    v3 = lambda p, h: np.array([p[0], h, p[1]])
    for i in range(n):
        j = (i + 1) % n
        A, B = v3(r[i], y(r[i])), v3(r[j], y(r[j]))
        P.append([m, A, B]), N.append([up] * 3)
        C_, D_ = v3(q[i], y(q[i]) - e * 0.8), v3(q[j], y(q[j]) - e * 0.8)
        o = np.array([-nin[i][0], 0, -nin[i][1]])
        s = unit(o + up * 0.35)
        P.append([A, C_, D_]), N.append([up, s, s])
        P.append([A, D_, B]), N.append([up, s, up])
        E_, F_ = v3(q[i], top - depth), v3(q[j], top - depth)
        P.append([C_, E_, F_]), N.append([o] * 3)
        P.append([C_, F_, D_]), N.append([o] * 3)
    P, N = np.array(P), np.array(N)
    a = rng.random() * 2 * math.pi
    U = P[..., [0, 2]] @ np.array([[math.cos(a), -math.sin(a)], [math.sin(a), math.cos(a)]]) / scale
    U[..., 1] += P[..., 1] * 0.1
    s = Soup(P, N, place(U, rng), 1 + tone * rng.uniform(-1, 0.6), rng.integers(0, len(HUES)))
    # the joints are dark
    s.C = s.C * np.clip(1 + (P[..., 1] - top) / (depth * 0.9), 0.25, 1)
    return s


def split(poly, rng):
    """breaks a paving stone along a crooked line"""
    q = np.asarray(poly, float)
    n = len(q)
    i = int(rng.integers(n))
    j = (i + max(2, n // 2 + int(rng.integers(-1, 2)))) % n
    if (j - i) % n < 2 or (i - j) % n < 2:
        return [q]
    a, b = q[i] + (q[(i + 1) % n] - q[i]) * rng.uniform(0.3, 0.7), q[j] + (q[(j + 1) % n] - q[j]) * rng.uniform(0.3, 0.7)
    d = b - a
    o = np.array([-d[1], d[0]]) / np.linalg.norm(d)
    m = (a + b) / 2 + o * rng.uniform(-0.10, 0.10) * np.linalg.norm(d)
    g = o * 0.025
    one, two = [a, m, b], [b, m, a]
    k = (j + 1) % n
    while True:
        one.append(q[k])
        if k == i:
            break
        k = (k + 1) % n
    k = (i + 1) % n
    while True:
        two.append(q[k])
        if k == j:
            break
        k = (k + 1) % n
    side = np.sign((np.mean(one, 0) - m) @ o)
    return [np.array([p + g * side if t < 3 else p for t, p in enumerate(one)]), np.array([p - g * side if t < 3 else p for t, p in enumerate(two)])]


def loft(G, rng=None, around=True, crease=40, U=None, scale=TILE, tone=0.0, caps=(False, False)):
    """a skin over rows of points G (rows x points x 3). Closed rows make a tube, which always looks outward"""
    G = np.asarray(G, float)
    m, n = G.shape[:2]
    if U is None:
        ring = np.concatenate([G, G[:, :1]], 1) if around else G
        a = np.concatenate([np.zeros((m, 1)), np.cumsum(np.linalg.norm(np.diff(ring, axis=1), axis=2), 1)], 1)
        a = a / np.maximum(a[:, -1:], 1e-6) * a[:, -1].max()
        up = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(G, axis=0), axis=2).mean(1))])
        U = np.stack([a / scale, np.repeat(up[:, None], a.shape[1], 1) / scale], -1)
        if rng is not None:
            U = U + rng.random(2)
    P, Q = [], []
    for i in range(m - 1):
        for j in range(n if around else n - 1):
            k = (j + 1) % n
            a, b, c, d = G[i, j], G[i, k], G[i + 1, k], G[i + 1, j]
            ua, ub, uc, ud = U[i, j], U[i, j + 1], U[i + 1, j + 1], U[i + 1, j]
            s = np.floor(np.minimum(np.minimum(ua, ub), np.minimum(uc, ud)))
            P += [[a, c, b], [a, d, c]]
            Q += [[ua - s, uc - s, ub - s], [ua - s, ud - s, uc - s]]
    for end, on in ((0, caps[0]), (m - 1, caps[1])):
        if on:
            c = G[end].mean(0)
            for j in range(n):
                k = (j + 1) % n
                t = [c, G[end, j], G[end, k]] if end == 0 else [c, G[end, k], G[end, j]]
                P.append(t), Q.append([(p[[0, 2]] - c[[0, 2]]) / scale + 0.5 for p in t])
    P, Q = np.array(P), np.array(Q)
    v = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    if around:
        mid = np.repeat((G[:-1].mean(1) + G[1:].mean(1)) / 2, 2 * n, 0)
        t = len(mid)
        if ((P[:t].mean(1) - mid) * v[:t]).sum() < 0:
            P[:t], Q[:t], v[:t] = P[:t, ::-1].copy(), Q[:t, ::-1].copy(), -v[:t]
        # the lids look away from the tube
        way = np.sign(np.concatenate([np.full(n, -1) if caps[0] else [], np.full(n, 1) if caps[1] else []]))
        axis = G[-1].mean(0) - G[0].mean(0)
        turned = np.zeros(len(P), bool)
        turned[t:] = (v[t:] @ axis) * way < 0
        P[turned], Q[turned] = P[turned][:, ::-1], Q[turned][:, ::-1]
    ok = (v * v).sum(1) > 1e-12
    P, Q = P[ok], Q[ok]
    return Soup(P, smooth(P, crease), Q, 1 if rng is None else 1 + tone * rng.uniform(-1, 1), 0)


def ring(r, y, n, a0=0.0, lobes=None):
    """one row of points around the Y axis"""
    a = a0 - np.arange(n) / n * 2 * math.pi
    q = np.full(n, float(r)) if lobes is None else lobes(a) * r
    return np.stack([np.cos(a) * q, np.full(n, float(y)), np.sin(a) * q], 1)


def sweep(path, prof, rng=None, closed=False, up=(0, 0, 1), crease=40, caps=True, tone=0.0):
    """a bar along a path; prof: points (across, up) counter-clockwise when looking against the direction of travel"""
    p = np.asarray(path, float)
    n = len(p)
    d = np.roll(p, -1, 0) - np.roll(p, 1, 0) if closed else np.gradient(p, axis=0)
    d = unit(d)
    z = np.repeat(np.asarray(up, float)[None], n, 0)
    z = unit(z - (z * d).sum(1, keepdims=True) * d)
    x = np.cross(z, d)
    G = p[:, None] + x[:, None] * np.asarray(prof)[None, :, :1] + z[:, None] * np.asarray(prof)[None, :, 1:]
    if closed:
        G = np.concatenate([G, G[:1]], 0)
    s = loft(G, rng, True, crease, caps=(caps and not closed, caps and not closed), tone=tone)
    return s


def rock(rng, r=1.0, flat_=0.7, rough=0.34, sub=1):
    """a broken lump: few flat faces with soft edges"""
    t = (1 + math.sqrt(5)) / 2
    V = unit(np.array([[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]], float))
    T = np.array([[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]])
    for _ in range(sub):
        mid, W, S = {}, list(V), []

        def half(a, b):
            k = (min(a, b), max(a, b))
            if k not in mid:
                W.append(unit(W[a] + W[b]))
                mid[k] = len(W) - 1
            return mid[k]
        for a, b, c in T:
            x, y, z = half(a, b), half(b, c), half(c, a)
            S += [[a, x, z], [x, b, y], [z, y, c], [x, y, z]]
        V, T = np.array(W), np.array(S)
    # cut by random planes, which leaves the flat faces of split stone
    for _ in range(9):
        n = unit(rng.normal(size=3))
        d = rng.uniform(1 - rough * 1.5, 0.98)
        over = np.maximum(V @ n - d, 0)
        V = V - over[:, None] * n
    V = V * np.array([1, flat_, rng.uniform(0.75, 1.1)]) * r * (1 + rng.normal(0, 0.02, (len(V), 1)))
    P = V[T]
    return boxuv(Soup(P, smooth(P, 32), np.zeros(P.shape[:2] + (2,)), 1, 0), rng)


def boxuv(s, rng=None, scale=TILE):
    """picture places by looking at every triangle from the side it faces most"""
    f = np.abs(s.N.mean(1))
    ax = np.argmax(f * [1, 1.05, 1], 1)
    U = np.empty(s.U.shape)
    for i, (u, v) in enumerate(((2, 1), (0, 2), (0, 1))):
        U[ax == i] = s.P[ax == i][..., [u, v]] / scale
    if rng is not None:
        U = U + rng.random(2)
    U = U - np.floor(U.min(1, keepdims=True))
    return Soup(s.P, s.N, U, s.C, s.H)


# ---------------------------------------------------------------- the floor
def floor(rng):
    """a quarter of the ring; four of them make the floor"""
    out = []
    rows = [(5.62, 8.5, 12), (8.56, 12.2, 16), (12.8, 17.3, 20), (17.36, 22.2, 24), (22.26, 27.5, 28), (27.56, 33.0, 36), (33.06, 38.2, 40), (38.26, 43.4, 44)]
    for r0, r1, n in rows:
        w = np.cumsum(rng.uniform(0.8, 1.2, n // 4))
        w = np.concatenate([[0], w / w[-1]]) * math.pi / 2
        for a0, a1 in zip(w[:-1], w[1:]):
            g = 0.035
            k = max(2, int((a1 - a0) / math.radians(9)) + 1)
            o = [((r1 - g) * math.cos(a), (r1 - g) * math.sin(a)) for a in np.linspace(a0 + g / r1, a1 - g / r1, k + 1)]
            i = [((r0 + g) * math.cos(a), (r0 + g) * math.sin(a)) for a in np.linspace(a1 - g / r0, a0 + g / r0, max(2, k // 2 + 1))]
            q = np.array(o + i)
            for p in split(q, rng) if rng.random() < 0.34 else [q]:
                out.append(tile(p, rng, rng.uniform(0.005, 0.045), 0.4, rng.uniform(0.05, 0.10)))
    # dirt under the joints
    a = np.linspace(0, math.pi / 2, 13)
    rr = [5, 12.5, 20, 28, 36, 43.6]
    G = np.array([[[math.cos(t) * r, -0.13, math.sin(t) * r] for r in rr] for t in a])
    s = loft(G, rng, False)
    if s.N[0, 0, 1] < 0:
        s = Soup(s.P[:, ::-1], -s.N[:, ::-1], s.U[:, ::-1], s.C, s.H)
    out.append(s.tint(0.30, 5))
    return join(*out)


def seal(rng):
    """the disc in the middle: eight stones around one, sunk a little"""
    out = []
    n = 8
    for i in range(n):
        a = np.linspace(i / n, (i + 1) / n, 5) * 2 * math.pi
        o = [(5.55 * math.cos(t), 5.55 * math.sin(t)) for t in a[[0, 1, 2, 3, 4]]]
        q = np.array(o + [(1.62 * math.cos(t), 1.62 * math.sin(t)) for t in a[[4, 2, 0]]])
        c = q.mean(0)
        out.append(tile(c + (q - c) * 0.992, rng, 0.02, 0.4, 0.05, 0.05).tint(0.92, 5))
    out.append(tile([(1.58 * math.cos(t), 1.58 * math.sin(t)) for t in np.arange(16) / 8 * math.pi], rng, 0.02, 0.4, 0.05, 0.05).tint(0.92, 5))
    return join(*out)


def step(rng):
    """the ring of stones around the dais in the hall; the seal lies on top"""
    out, n = [], 18
    for i in range(n):
        a = np.linspace(i / n, (i + 1) / n, 4) * 2 * math.pi
        g = 0.02
        q = [(7.3 * math.cos(t), 7.3 * math.sin(t)) for t in np.clip(a, a[0] + g / 7.3, a[-1] - g / 7.3)] + [(5.3 * math.cos(t), 5.3 * math.sin(t)) for t in (a[-1] - g / 5.3, a[0] + g / 5.3)]
        for p in split(q, rng) if rng.random() < 0.2 else [np.array(q)]:
            out.append(tile(p, rng, 0.5 + rng.uniform(-0.02, 0.02), 0.6, 0.09, 0.10))
    n = 24
    a = np.arange(n) / n * 2 * math.pi
    out.append(loft([ring(5.60, 0.40, 40), ring(5.60, 0.86, 40)], rng, True, 40).tint(0.7, 5))
    return join(*out)


def strokes(sign, k, w, h, y=0.0):
    """an emblem as raised bars lying on the ground (x, z)"""
    out = []
    for i, (x1, y1, x2, y2, f) in enumerate(sign):
        a, b = np.array([x1 * k, y1 * k]), np.array([x2 * k, y2 * k])
        d = b - a
        L = np.linalg.norm(d)
        s = bar(L / 2 + w * f * 0.45, w * f / 2, h * (1 + 0.09 * i))  # crossing bars must not lie in one plane
        out.append(s.at((a[0] + b[0]) / 2, y, -(a[1] + b[1]) / 2, ry=math.degrees(math.atan2(d[1], d[0]))))
    return join(*out)


def bar(a, c, h):
    """a low bar with sloping sides; the top is at h"""
    e = min(c * 0.5, h * 0.9)
    G = np.array([[(-a, 0, -c), (-a, 0, c), (a, 0, c), (a, 0, -c)], [(-a, h - e * 0.6, -c), (-a, h - e * 0.6, c), (a, h - e * 0.6, c), (a, h - e * 0.6, -c)],
                  [(-a + e, h, -c + e), (-a + e, h, c - e), (a - e, h, c - e), (a - e, h, -c + e)]], float)[:, ::-1]
    return up_right(loft(G, None, True, 30, caps=(False, True)))


def up_right(s):
    """turns triangles that look the wrong way: for shapes around their own middle"""
    c = s.P.reshape(-1, 3).mean(0)
    f = flat(s.P)
    if ((s.P.mean(1) - c) * f).sum() < 0:
        return Soup(s.P[:, ::-1], -s.N[:, ::-1], s.U[:, ::-1], s.C[:, ::-1], s.H)
    return s


def inlay(r, w, sign=None):
    """bronze in the floor: a ring, and the sign of the oath inside"""
    out = [strokes(sign, 3.9, 0.46, 0.055)] if sign else []
    if r:
        n = 72 if r > 9 else 40
        a = -np.arange(n) / n * 2 * math.pi
        G = [[(math.cos(t) * q, y, math.sin(t) * q) for t in a] for q, y in ((r + w / 2, -0.1), (r + w / 2, 0.035), (r + w / 2 - 0.05, 0.058), (r - w / 2 + 0.05, 0.058), (r - w / 2, 0.035), (r - w / 2, -0.1))]
        s = loft(G, None, True, 30)
        f = flat(s.P)
        if f[np.argmax(np.abs(f[:, 1])), 1] < 0:
            s = Soup(s.P[:, ::-1], -s.N[:, ::-1], s.U[:, ::-1], s.C, s.H)
        out.append(s)
    return join(*out)


# ---------------------------------------------------------------- walls
def core(a, b):
    """the dark mortar behind the worn edges of a stone, so nobody sees through the wall"""
    q = np.array([(-a, -b, 0), (a, -b, 0), (a, b, 0), (-a, b, 0)], float)
    P = q[[[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]]
    return Soup(P, np.repeat(flat(P)[:, None], 3, 1), (P[..., :2] + [a, b]) / TILE, 0.16, 5)


def courses(x0, x1, y0, y1, z, rng, h=1.45, depth=1.1, top=None, hole=None, length=(1.9, 3.2), e=0.08, loose=0.0):
    """rows of cut stone from x0 to x1. top(x): how high the wall still stands; hole(y): half width of an opening"""
    out, y, row = [], y0, 0
    while y < y1 - 0.2:
        hh = min(h * rng.uniform(0.86, 1.14), y1 - y)
        if y1 - (y + hh) < 0.5:
            hh = y1 - y
        spans = [(x0, x1)]
        if hole is not None:
            w = max(hole(y + 0.15), hole(y + hh * 0.5), hole(y + hh - 0.15))
            if w > 0:
                spans = [(x0, -w), (w, x1)]
        for a, b in spans:
            x = a
            first = True
            while x < b - 0.05:
                L = rng.uniform(*length) * (0.55 if first and row % 2 else 1)
                first = False
                if b - (x + L) < 0.8:
                    L = b - x
                m = x + L / 2
                if L > 0.25 and (top is None or y + hh * 0.55 < top(m)):
                    s = block(L / 2 - 0.012, hh / 2 - 0.012, depth + rng.uniform(-0.05, 0.06), rng, e, 0.12, back=False)
                    if loose and rng.random() < loose:
                        s = s.at(rx=rng.uniform(-3, 3), ry=rng.uniform(-4, 4), rz=rng.uniform(-2, 2))
                    out.append(s.at(m, y + hh / 2, z))
                    out.append(core(L / 2 + 0.02, hh / 2 + 0.02).at(m, y + hh / 2, z + depth * 0.45))
                x += L
        y += hh
        row += 1
    return join(*out)


SPRING, ARC = 13.2, 12.4  # where the arch begins to bend, radius of its two halves
OPEN = HALF - 1.75  # half width of the opening


def intrados(y, grow=0.0):
    """half width of the opening at a height"""
    if y <= SPRING:
        return OPEN + grow
    r = ARC + grow
    d = y - SPRING
    return 0.0 if d >= r else max(0.0, math.sqrt(r * r - d * d) - (ARC - OPEN))


def arch(rng, left=1.0, right=1.0):
    """two rows of wedge stones; left and right say how much of each half still stands"""
    out = []
    end = math.acos((ARC - OPEN) / ARC)
    for side, share in ((-1, left), (1, right)):
        for r0, thick, zmid, half_z, n in ((ARC, 1.35, 0, 1.25, 7), (ARC - 0.42, 0.62, 0.25, 0.62, 9)):
            for i in range(n):
                if (i + 0.6) / n > share:
                    continue
                a0, a1 = i / n * end, (i + 1) / n * end
                L = (a1 - a0) * (r0 + thick / 2)
                s = block(L / 2 - 0.015, thick / 2, half_z, rng, 0.08, 0.10, back=False)

                def f(P, r0=r0, thick=thick, a=(a0 + a1) / 2, L=L):
                    t = a + P[:, 0] / (r0 + thick / 2)
                    q = r0 + thick / 2 + P[:, 1]
                    # travelling up the right half: x runs along the bow, y away from the opening
                    p = np.stack([np.cos(t) * q - (ARC - OPEN), SPRING + np.sin(t) * q, P[:, 2]], 1)
                    M = np.zeros((len(P), 3, 3))
                    M[:, 0, 0], M[:, 1, 0] = -np.sin(t), np.cos(t)
                    M[:, 0, 1], M[:, 1, 1] = np.cos(t), np.sin(t)
                    M[:, 2, 2] = 1
                    return p, M
                # x along the bow and y outward make a left handed pair with z, so the stone is mirrored first
                m = mirror(s).bend(f)
                out.append((m if side == 1 else mirror(m)).at(0, 0, zmid))
        # the stones on which the bow stands
        s = block(0.95, 0.42, 1.45, rng, 0.10, 0.1, back=False)
        out.append(s.at(side * (OPEN + 0.55), SPRING - 0.42, 0.1))
    return join(*out)


def mirror(s):
    f = np.array([-1.0, 1, 1])
    return Soup((s.P * f)[:, ::-1], (s.N * f)[:, ::-1], s.U[:, ::-1], s.C[:, ::-1], s.H)


def ragged(rng, lo, hi, x0=-HALF, x1=HALF, n=7):
    """the broken line on top of a ruin"""
    x, y = np.linspace(x0, x1, n), rng.uniform(lo, hi, n)
    return lambda q: float(np.interp(q, x, y))


def bay(kind, seed):
    """one field between two pillars. kind: statue, window or broken"""
    rng = np.random.default_rng(seed)
    out = []
    lo, hi = {"statue": (25.6, 28.6), "window": (26, 29), "broken": (15, 24)}[kind]
    top = ragged(rng, lo, hi)
    left, right = (1, 1) if kind != "broken" else (1.0, 0.45)
    if kind == "broken":
        line = np.interp
        xs, ys = [-HALF, -6, -2.5, 0.5, 3.5, 6, HALF], [26.5, 25.8, 26.6, 24.0, 18.5, 16.5, 18.2]
        top = lambda q: float(line(q, xs, ys))
    out.append(arch(rng, left, right))
    out.append(courses(-HALF, HALF, SPRING, 29, 0, rng, top=top, hole=lambda y: intrados(y, 1.30), h=1.5, depth=0.95, loose=0.05))
    # jambs beside the opening
    out.append(courses(-HALF, HALF, 0, SPRING - 0.84, 0, rng, hole=lambda y: OPEN + 0.12, h=1.6, depth=0.95, length=(1.6, 1.7)))
    # the low wall between them
    if kind == "statue":
        w, wall = 2.2, 4.6
        out.append(courses(-OPEN - 0.1, OPEN + 0.1, 0, wall, -0.1, rng, hole=lambda y: w, h=1.5, depth=0.85))
        for s in (-1, 1):
            x = 3.0
            while x < OPEN - 0.4:
                L = min(rng.uniform(2.2, 3.0), OPEN - x)
                out.append(block(L / 2 - 0.02, 0.32, 1.12, rng, 0.12, 0.2, back=False).at(s * (x + L / 2), wall + 0.32, -0.1))
                x += L
        # the stand of the statue
        z = -0.9
        out += [block(3.05, 0.55, 2.35, rng, 0.16, 0.2).at(0, 0.55, z), block(2.65, 0.28, 2.0, rng, 0.14, 0.1).at(0, 1.38, z)]
        for i in (-1, 1):
            out += [block(1.18, 1.30, 1.72, rng, 0.07, 0.1).at(i * 1.19, 2.95, z)]
        out += [block(2.62, 0.24, 1.98, rng, 0.10, 0.1).at(0, 4.48, z), block(2.9, 0.34, 2.22, rng, 0.16, 0.25).at(0, 5.05, z)]
    else:
        wall = 6.4
        t = ragged(rng, 5.6, 8) if kind == "window" else ragged(rng, 2.6, 7.2)
        out.append(courses(-OPEN - 0.1, OPEN + 0.1, 0, wall, -0.1, rng, h=1.5, depth=0.95, top=t, loose=0.04))
        x = -OPEN
        while x < OPEN - 0.4:
            L = min(rng.uniform(2.2, 3.2), OPEN - x)
            if min(t(x + 0.3), t(x + L / 2), t(x + L - 0.3)) > 6.2:
                out.append(block(L / 2 - 0.02, 0.36, 1.25, rng, 0.13, 0.2, back=False).at(x + L / 2, wall + 0.36, -0.05))
            x += L
        out.append(tracery(rng, kind == "broken").at(0, 0, -0.25))
    return join(*out)


def tracery(rng, broken):
    """slim stone bars that divide the opening: three lancets under a wheel with the three blades of the oath"""
    prof = [(0.0, 0.42), (-0.24, 0.12), (-0.24, -0.30), (0.24, -0.30), (0.24, 0.12)]
    thin = [(a * 0.72, b * 0.72) for a, b in prof]
    out = []
    m, w, y0, y1 = OPEN / 3, OPEN / 3, 7.1, 14.6
    side = 2 * OPEN / 3

    def put(p, f=prof, closed=False):
        out.append(sweep(p, f, rng, closed, crease=30, caps=False))
    for x in (-m, m):
        stop = y1 if not (broken and x > 0) else 10.4
        put([(x, y, 0) for y in np.linspace(y0, stop, 5)])
        out.append(loft([ring(0.52, y0 - 0.02, 8), ring(0.52, y0 + 0.5, 8), ring(0.34, y0 + 0.75, 8)], rng, True, 25).at())
    # pointed heads of the lancets
    r = side * 0.95
    for i, c in enumerate((-side, 0, side)):
        if broken and i == 2:
            continue
        for s in (-1, 1):
            if broken and i == 1 and s == 1:
                continue
            e = math.acos((r - side / 2) / r)
            t = np.linspace(0, e, 7)
            put(np.stack([c + s * (np.cos(t) * r - (r - side / 2)), y1 + np.sin(t) * r, 0 * t], 1))
    if not broken:
        cy, cr = 20.65, 2.75
        t = np.arange(28) / 28 * 2 * math.pi
        put(np.stack([np.cos(t) * cr, cy + np.sin(t) * cr, 0 * t], 1), closed=True)
        for k in range(3):
            a = math.pi / 2 + k * 2 * math.pi / 3
            c = np.array([math.cos(a), math.sin(a)]) * cr * 0.52
            t = np.arange(16) / 16 * 2 * math.pi
            put(np.stack([c[0] + np.cos(t) * cr * 0.42, cy + c[1] + np.sin(t) * cr * 0.42, 0 * t], 1), thin, True)
    return join(*out)


def pier(rng, height, broken):
    """eight round shafts around a core"""
    out = [block(2.0, 0.6, 2.0, rng, 0.16, 0.25).at(0, 0.6, 0)]
    n = 48
    lob = lambda a: 1 + 0.11 * np.abs(np.cos(a * 4)) ** 0.6 - 0.04
    r = 1.42
    rows = [ring(1.95, 1.2, n), ring(1.95, 1.45, n), ring(1.85, 1.62, n), ring(1.66, 1.70, n), ring(1.62, 1.84, n), ring(1.74, 1.98, n), ring(1.72, 2.12, n), ring(1.56, 2.22, n), ring(r, 2.34, n, 0, lob)]
    y, d = 2.34, 0
    while y < height - 0.6:
        L = min(rng.uniform(2.6, 3.6), height - y)
        if height - (y + L) < 1.0:
            L = height - y
        k = r * rng.uniform(0.985, 1.012)
        rows += [ring(k, y + 0.07, n, 0, lob), ring(k, y + L - 0.07, n, 0, lob), ring(k * 0.965, y + L - 0.03, n, 0, lob), ring(k * 0.965, y + L, n, 0, lob)]
        y += L
    if broken:
        # snapped: the last rows lean and lose their edge
        t = rows[-1].copy()
        a = np.arctan2(t[:, 2], t[:, 0])
        t[:, 1] += 0.5 + 0.8 * np.cos(a - 1.1) + 0.25 * np.sin(3 * a)
        q = t.copy()
        q[:, [0, 2]] *= 0.55
        q[:, 1] += 0.25 + 0.2 * np.sin(2 * a)
        out.append(loft(np.array(rows[:-2] + [t, q]), rng, True, 38, caps=(False, True)))
        return join(*out)
    top = height
    rows += [ring(r * 1.04, top + 0.05, n), ring(r * 1.10, top + 0.16, n), ring(r * 1.02, top + 0.30, n)]
    for i in range(6):
        u = i / 5
        rows.append(ring(r * (1.02 + 0.52 * u ** 1.7), top + 0.34 + 1.35 * u, n, 0, lambda a, u=u: 1 + 0.05 * (1 - u) * np.cos(a * 8)))
    out.append(loft(np.array(rows), rng, True, 38))
    out += [block(2.30, 0.30, 2.30, rng, 0.14, 0.2).at(0, top + 1.98, 0), block(2.05, 0.26, 2.05, rng, 0.12, 0.1).at(0, top + 2.54, 0)]
    # the stub of wall above, with a small gable
    y = top + 2.8
    for i, (w, h) in enumerate(((1.8, 1.5), (1.72, 1.5), (1.66, 1.5), (1.6, 1.5), (1.55, 1.5))):
        out.append(block(w, h / 2 - 0.01, w, rng, 0.10, 0.2).at(0, y + h / 2, 0, ry=rng.uniform(-1, 1)))
        y += h
    out.append(block(1.95, 0.25, 1.95, rng, 0.12, 0.25).at(0, y + 0.25, 0))
    G = [np.array([(-1.6, y + 0.5, -1.6), (-1.6, y + 0.5, 1.6), (1.6, y + 0.5, 1.6), (1.6, y + 0.5, -1.6)])[::-1], np.array([(-0.1, y + 4.6, -0.1), (-0.1, y + 4.6, 0.1), (0.1, y + 4.6, 0.1), (0.1, y + 4.6, -0.1)])[::-1]]
    out.append(up_right(loft(G, rng, True, 20)))
    out.append(rock(rng, 0.42, 1.1, 0.2, 0).at(0, y + 4.8, 0))
    return join(*out)


# ---------------------------------------------------------------- statues
def statue(hero, pose, scale, tris):
    import fast_simplification as fs
    z = np.load(f"{OUT}/{hero}.npz")
    K = z["K"]
    B = "Hips Chest Head UArmR LArmR HandR UArmL LArmL HandL ThighR ShinR FootR ThighL ShinL FootL Cape1 Cape2 Cape3 WeapR WeapL".split()
    M = np.stack([np.array(pose[b]).reshape(4, 4) for b in B]) @ np.linalg.inv(K)
    V = np.concatenate([z["V"].astype(float), np.ones((len(z["V"]), 1))], 1)
    V = np.einsum("vb,bij,vj->vi", z["W"], M, V)[:, :3]
    v, k = np.unique(np.round(V * 5000).astype(np.int64), axis=0, return_inverse=True)
    T = k.reshape(-1)[z["T"]]
    T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 2] != T[:, 0])]
    V = v / 5000
    for agg in (5, 7, 9):
        W, S = fs.simplify(V.astype(np.float32), T.astype(np.int32), target_count=tris, agg=agg)
        if len(S) <= tris * 1.05:
            break
    P = W.astype(float)[S]
    q = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    P = P[(q * q).sum(1) > 1e-14]
    P[..., 1] -= P[..., 1].min()
    s = Soup(P, smooth(P, 55), np.zeros(P.shape[:2] + (2,)), 1, 1)
    s = s.at(ry=180, k=scale)  # heroes look at -Z, wall pieces at +Z
    return boxuv(s, None, TILE * 0.8)


# ---------------------------------------------------------------- iron and cloth
def brazier():
    out = []
    P = [(0.0, 3.55), (0.35, 3.0), (0.62, 2.98), (0.98, 3.12), (1.26, 3.42), (1.40, 3.80), (1.52, 3.86), (1.52, 3.98), (1.38, 4.0), (1.24, 3.84), (0.0, 3.80)]
    out.append(loft([ring(max(r, 0.01), y, 20) for r, y in P[1:]], None, True, 35))
    out.append(loft([ring(r, y, 10) for r, y in ((0.30, 0.55), (0.16, 0.9), (0.13, 1.6), (0.26, 1.75), (0.13, 1.9), (0.13, 2.5), (0.40, 3.0))], None, True, 40))
    sq = [(-0.09, -0.07), (0.09, -0.07), (0.09, 0.07), (-0.09, 0.07)][::-1]
    for i in range(3):
        a = i / 3 * 2 * math.pi + 0.4
        d = np.array([math.cos(a), 0, math.sin(a)])
        side = np.array([-math.sin(a), 0, math.cos(a)])
        leg = [d * r + np.array([0, y, 0]) for r, y in ((0.10, 1.75), (0.42, 1.25), (0.78, 0.62), (1.12, 0.22), (1.34, 0.07), (1.46, 0.20), (1.38, 0.34))]
        out.append(sweep(leg, sq, None, up=side))
        horn = [d * r + np.array([0, y, 0]) for r, y in ((1.10, 3.10), (1.52, 3.36), (1.74, 3.86), (1.70, 4.42), (1.56, 4.86))]
        s = sweep(horn, sq, None, up=side)
        out.append(s)
    for i in range(6):
        a = (i + 0.5) / 6 * 2 * math.pi
        out.append(rock(np.random.default_rng(i), 0.40, 0.7, 0.3, 0).at(math.cos(a) * 0.72, 3.95, math.sin(a) * 0.72).tint(0.4))
    out.append(rock(np.random.default_rng(9), 0.55, 0.7, 0.3, 0).at(0, 4.05, 0).tint(0.4))
    return join(*out)


def banner():
    """cloth with a swallow tail; hangs from y = 0 down, 6 wide, 13 long"""
    nx, ny = 13, 20
    x = np.linspace(-3, 3, nx)
    G = np.empty((ny, nx, 3))
    for i in range(ny):
        t = 1 - i / (ny - 1)  # 1 at the bottom, rows climb
        tail = 13 - 2.4 * (1 - np.abs(x) / 3) ** 1.0
        f = 0.07 + 0.30 * t
        G[i, :, 0] = x * (1 - 0.03 * np.sin(t * 3))
        G[i, :, 1] = -t * tail
        G[i, :, 2] = f * np.sin(x * 2.3 + 0.8 * t + 0.4) * 0.55 + 0.22 * np.sin(t * 5.2) * t + 0.10 * np.sin(x * 5.1 + t * 4) * t
    s = loft(G, None, False, 80, scale=6.0)
    if s.N[..., 2].mean() < 0:
        s = Soup(s.P[:, ::-1], -s.N[:, ::-1], s.U[:, ::-1], s.C, s.H)
    # the valleys of the folds lie in shade
    s.C = 0.80 + 0.35 * np.clip(s.P[..., 2] * 1.6 + 0.1, -0.6, 0.55)
    return s, G


def trim(G):
    """rod, knobs and the golden border of a banner"""
    out = [loft([ring(0.13, -3.7, 8), ring(0.13, 3.7, 8)], None, True, 60).at(rz=90)]
    for s in (-1, 1):
        out.append(rock(np.random.default_rng(3), 0.30, 1, 0.05, 1).at(s * 3.8, 0, 0))
        out.append(sweep([(s * 3.2, 0, 0), (s * 3.2, 0.4, -0.7), (s * 3.2, 0.3, -1.6)], [(-0.07, -0.07), (0.07, -0.07), (0.07, 0.07), (-0.07, 0.07)][::-1], None, up=(1, 0, 0)))
    ny, nx = G.shape[:2]
    edge = [G[i, 0] for i in range(ny - 1, -1, -1)] + [G[0, j] for j in range(1, nx)] + [G[i, -1] for i in range(1, ny)]
    q = [(-0.17, -0.02), (0.17, -0.02), (0.17, 0.05), (-0.17, 0.05)][::-1]
    out.append(sweep(np.array(edge) + [0, 0, 0.03], q, None, up=(0, 0, 1), crease=80))
    return join(*out)


def emblem(sign):
    """a raised sign, two studs wide and high, looking at +Z"""
    s = strokes(sign, 0.9, 0.17, 0.09)
    return s.at(rx=90)


# ---------------------------------------------------------------- what lies outside
def rim(rng):
    """the broken lip over the drop, on one open side (+X)"""
    out = []
    a = math.radians(-27)
    while a < math.radians(27):
        w = rng.uniform(0.055, 0.095)
        L = rng.uniform(1.2, 4.4) * (1 - 0.25 * abs(math.degrees(a)) / 27)
        s = block(L / 2 + 0.6, rng.uniform(0.35, 0.7), w * 43 / 2 - 0.03, rng, 0.14, 0.4)
        r = 43.0 + L / 2
        d = rng.uniform(0, 1) ** 2
        out.append(s.at(rz=-d * 9, rx=rng.uniform(-3, 3)).at(r * math.cos(a + w / 2), -0.52 - 0.5 * d, r * math.sin(a + w / 2), ry=-math.degrees(a + w / 2) + rng.uniform(-3, 3)))
        if rng.random() < 0.35:
            out.append(rock(rng, rng.uniform(0.3, 0.8), 0.7).at(43.2 * math.cos(a), 0.1, 43.2 * math.sin(a)))
        a += w
    return join(*out)


def cliff(rng):
    """the rock that carries the ring"""
    n, m = 64, 13
    G = np.empty((m, n, 3))
    p = rng.random((8, 4)) * 2 * math.pi
    a = -np.arange(n) / n * 2 * math.pi
    for i in range(m):
        t = i / (m - 1)
        y = -72 + 71.4 * t
        r = 31 + 14.6 * t ** 1.5 + 9 * (1 - t) ** 3
        for k, (f, g) in enumerate(((3, 1.5), (5, 2.5), (9, 4), (14, 7))):
            r = r + (2.3, 1.7, 1.25, 0.8)[k] * np.sin(a * f + p[k, 0] + 1.8 * np.sin(t * g + p[k, 1])) * (1 - t ** 7)
        if i == m - 1:
            r = np.full(n, 44.6)
        G[i] = np.stack([np.cos(a) * r, y + (1 - t ** 4) * 1.6 * np.sin(a * 11 + i * 1.7), np.sin(a) * r], 1)
    return loft(G, rng, True, 24, scale=22).tint(0.72, 5)


def bridge(rng):
    """one span of the causeway beyond the gap: deck, low walls and the bow that carries it. Runs along X, 20 long"""
    out = []
    for i in range(6):
        x = -10 + i * 20 / 6
        for s in (-1, 1):
            q = np.array([(x + 0.03, s * 0.03), (x + 20 / 6 - 0.03, s * 0.03), (x + 20 / 6 - 0.03, s * 3.4), (x + 0.03, s * 3.4)])
            out.append(tile(q, rng, rng.uniform(-0.05, 0.03), 0.6, 0.12))
        for s in (-1, 1):
            h = rng.uniform(0.9, 1.9)
            out.append(block(20 / 12 - 0.03, h / 2, 0.55, rng, 0.14, 0.35).at(x + 20 / 12, h / 2 - 0.1, s * 3.95))
    for s in (-1, 1):
        top = -0.55
        n = 11
        for i in range(n):
            t = (i + 0.5) / n * math.pi
            c = np.array([-math.cos(t) * 8.6, top - 9.4 + math.sin(t) * 8.0])
            out.append(block(1.18, 0.72, 0.6, rng, 0.1, 0.2).at(c[0], c[1], s * 3.6, rz=90 - math.degrees(t)))
        hole = lambda y: math.sqrt(max(0, 1 - ((y - (top - 9.4)) / 8.7) ** 2)) * 9.3 if y < top - 0.7 else 0
        out.append(courses(-10, 10, top - 9.4, top, 0, rng, h=1.5, depth=0.5, hole=hole).at(0, 0, s * 3.5, ry=0 if s > 0 else 180))
    for s in (-1, 1):
        G = [ring(1, -46 + (top + 36.4) * t, 4, math.pi / 4) * [2.2 - 0.5 * t, 1, 6.4 - 0.7 * t] for t in np.linspace(0, 1, 7)]
        out.append(up_right(loft(G, rng, True, 20)).at(s * 9.6, 0, 0))
    return join(*out)


def keep(rng):
    """a far castle on its rock, about 130 high: seen as a shape against the light"""
    out, glow = [], []
    sc = 30.0

    def tower(x, z, r, y0, h, roof):
        rows = [ring(r * 1.12, y0, 14), ring(r, y0 + h * 0.12, 14), ring(r * 0.97, y0 + h, 14), ring(r * 1.16, y0 + h + r * 0.35, 14), ring(r * 1.16, y0 + h + r * 0.8, 14)]
        out.append(loft(rows, rng, True, 40, scale=sc, caps=(False, True)).at(x, 0, z))
        if roof:
            out.append(loft([ring(r * 1.25, y0 + h + r * 0.78, 14), ring(0.05, y0 + h + r * roof, 14)], rng, True, 50, scale=sc).tint(0.55, 5).at(x, 0, z))
        else:
            for i in range(7):
                a = i / 7 * 2 * math.pi
                out.append(block(r * 0.24, r * 0.25, r * 0.13, rng, 0.05, 0, scale=sc).at(x + math.cos(a) * r * 1.03, y0 + h + r * 1.0, z + math.sin(a) * r * 1.03, ry=90 - math.degrees(a)))
        for i in range(3):
            a = rng.uniform(0, 2 * math.pi)
            yy = y0 + h * rng.uniform(0.45, 0.9)
            glow.append(block(0.55, 1.35, 0.12, rng, 0.02, 0).at(x + math.cos(a) * r, yy, z + math.sin(a) * r, ry=90 - math.degrees(a)))
    tower(0, 0, 9, 40, 62, 3.4)
    tower(17, 6, 5.5, 34, 52, 3.8)
    tower(-16, 5, 6, 34, 44, 0)
    tower(30, -4, 5, 26, 34, 0)
    tower(-31, -2, 5, 26, 36, 3.6)
    tower(6, -12, 4, 60, 40, 4.6)
    for x0, z0, x1, z1, y0, h in ((-31, -2, -16, 5, 24, 30), (-16, 5, 0, 8, 30, 34), (0, 8, 17, 6, 30, 36), (17, 6, 30, -4, 24, 28), (-31, -2, 0, -20, 20, 26), (0, -20, 30, -4, 20, 26)):
        L = math.hypot(x1 - x0, z1 - z0)
        out.append(block(L / 2, h / 2, 1.6, rng, 0.2, 0, scale=sc).at((x0 + x1) / 2, y0 + h / 2, (z0 + z1) / 2, ry=-math.degrees(math.atan2(z1 - z0, x1 - x0))))
        for i in range(int(L / 3)):
            u = (i + 0.5) / int(L / 3)
            out.append(block(0.8, 0.9, 1.5, rng, 0.1, 0, scale=sc).at(x0 + (x1 - x0) * u, y0 + h + 0.9, z0 + (z1 - z0) * u, ry=-math.degrees(math.atan2(z1 - z0, x1 - x0))))
    # the hall with its steep roof
    G = [np.array([(-9, 44, -16), (-9, 44, 2), (9, 44, 2), (9, 44, -16)])[::-1], np.array([(-9, 74, -16), (-9, 74, 2), (9, 74, 2), (9, 74, -16)])[::-1]]
    out.append(up_right(loft(G, rng, True, 20, scale=sc)))
    G = [np.array([(-10, 74, -17), (-10, 74, 3), (10, 74, 3), (10, 74, -17)])[::-1], np.array([(-0.2, 92, -17), (-0.2, 92, 3), (0.2, 92, 3), (0.2, 92, -17)])[::-1]]
    out.append(up_right(loft(G, rng, True, 20, scale=sc)).tint(0.55, 5))
    # the rock
    n, m = 40, 9
    a = -np.arange(n) / n * 2 * math.pi
    p = rng.random((4, 2)) * 6.28
    G = []
    for i in range(m):
        t = i / (m - 1)
        r = 78 * (1 - t) ** 1.35 + 26 + sum(k * np.sin(a * f + q[0] + 2 * np.sin(t * 5 + q[1])) for (f, k), q in zip(((3, 7), (5, 5), (8, 3.6), (13, 2.2)), p)) * (1 - 0.6 * t)
        y = -75 + 118 * t ** 0.9
        G.append(np.stack([np.cos(a) * r * 1.15, np.full(n, y) + 4 * np.sin(a * 7 + i) * (1 - t), np.sin(a) * r * 0.8 - 2], 1))
    out.append(loft(np.array(G), rng, True, 22, scale=46, caps=(False, True)).tint(0.62, 5))
    return join(*out), join(*glow)


# ---------------------------------------------------------------- finish
def rays():
    import trimesh
    from trimesh.ray.ray_pyembree import RayMeshIntersector
    return trimesh, RayMeshIntersector


def shade(s, around=None, reach=5.0, k=40, power=1.15, least=0.30):
    """darkens the corners of a piece where little sky is seen. around: more triangles that stand in the way"""
    trimesh, Inter = rays()
    P = np.concatenate([s.P] + ([around] if around is not None else []))
    V = P.reshape(-1, 3)
    r = Inter(trimesh.Trimesh(V, np.arange(len(V)).reshape(-1, 3), process=False), scale_to_box=False)
    c = s.P.mean(1, keepdims=True)
    o = (s.P + (c - s.P) * 0.04 + s.N * 0.03).reshape(-1, 3)
    n = s.N.reshape(-1, 3)
    from build import hemi
    d = hemi(n, k, 5)
    hit = np.zeros(len(o))
    for q in range(k):
        t = r._scene.run(o.astype(np.float32), d[q].astype(np.float32), query="DISTANCE")
        hit += np.clip(1 - t / reach, 0, 1) ** 0.7
    open_ = 1 - hit / k
    s.C = s.C * (least + (1 - least) * open_.reshape(-1, 3) ** power)
    return s


GROUND = np.array([[(-90, 0, -90), (90, 0, 90), (90, 0, -90)], [(-90, 0, -90), (-90, 0, 90), (90, 0, 90)]], float)


def weld(s):
    """corners that are the same become one"""
    n = len(s.P)
    s.U = s.U - np.floor(s.U.min(1, keepdims=True) + 1e-9)
    lev = np.clip(np.round(s.C * 24), 0, 31).astype(int) + s.H[:, None] * 32
    a = np.concatenate([np.round(s.P.reshape(-1, 3) * 2000), np.round(s.N.reshape(-1, 3) * 60), np.round(s.U.reshape(-1, 2) * 4000), lev.reshape(-1, 1)], 1).astype(np.int64)
    _, first, k = np.unique(a, axis=0, return_index=True, return_inverse=True)
    T = k.reshape(n, 3)
    ok = (T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 2] != T[:, 0])
    return dict(V=s.P.reshape(-1, 3)[first], N=unit(s.N.reshape(-1, 3)[first]), UV=s.U.reshape(-1, 2)[first], C=lev.reshape(-1)[first], T=T[ok])


def lune(code):
    """runs a few lines of Luau with the game's own tables and returns what they print as JSON"""
    f = os.path.join(OUT, "ask.luau")
    open(f, "w").write(code)
    return json.loads(subprocess.run(["lune", "run", f], cwd=os.path.join(HERE, "..", "tests"), capture_output=True, text=True, check=True).stdout)


def main():
    signs = lune('local s = require("@lune/serde") local l = require("@lune/luau") print(s.encode("json", l.load(require("@lune/fs").readFile("../src/ReplicatedStorage/Oathsteel/Shared/Emblems.luau"))()))')
    heroes = [("Crown", "Bellwarden", 2.42), ("Rime", "Floebreaker", 2.42), ("Lantern", "GaleReaper", 2.46), ("Jade", "BullKing", 2.2), ("Tide", "SamoomFaris", 2.5)]
    f = os.path.join(OUT, "statues.json")
    subprocess.run(["lune", "run", "pose.luau", f] + [h + "/idle/hero" for _, h, _ in heroes], cwd=os.path.join(HERE, "..", "tests"), check=True, capture_output=True)
    poses = json.load(open(f))
    rng = np.random.default_rng(2024)
    kit, look = {}, {}

    def add(name, s, mat, **o):
        kit[name], look[name] = s, dict(mat=mat, **o)
    add("Floor", floor(rng), "pave")
    add("Seal", seal(rng), "pave")
    add("Sigil", inlay(5.02, 0.30, signs["Oath"]), "bronze")
    add("Circle", inlay(12.5, 0.36), "bronze")
    add("Step", step(rng), "pave")
    add("BayStatue", bay("statue", 11), "stone")
    add("BayWindow", bay("window", 12), "stone")
    add("BayBroken", bay("broken", 13), "stone")
    add("Pier", pier(rng, 12.4, False), "stone")
    add("PierBroken", pier(rng, 9.6, True), "stone")
    for (f_, h, k), p in zip(heroes, poses):
        add("Statue" + f_, statue(h, p, k, 5200), "stone")
        add("Sign" + f_, emblem(signs[f_]), "bronze")
    add("Brazier", brazier(), "iron")
    b, G = banner()
    add("Banner", b, "cloth")
    add("Trim", trim(G), "bronze")
    add("Rim", rim(rng), "stone")
    add("Cliff", cliff(rng), "stone")
    add("Bridge", bridge(rng), "stone")
    k, g = keep(rng)
    add("Keep", k, "stone")
    add("KeepLight", g, "light")
    for i in range(3):
        add(f"Rock{i + 1}", rock(rng, 1.0, 0.66, 0.36), "stone")

    # -------------------------------------------------------- where everything stands
    sets = dict(ring=[], hall=[])
    at = sets["ring"]

    def put(name, x, y, z, ry=0.0, rx=0.0, rz=0.0, k=1.0, c=None):
        at.append([name, round(x, 3), round(y, 3), round(z, 3), round(rx, 2), round(ry, 2), round(rz, 2), round(k, 3)] + ([c] if c else []))

    def facing(a):
        """turn that lets +Z look from the angle a to the middle"""
        return math.degrees(math.atan2(-math.cos(a), -math.sin(a)))
    for i in range(4):
        put("Floor", 0, 0, 0, ry=90 * i)
    put("Seal", 0, 0, 0), put("Sigil", 0, 0, 0), put("Circle", 0, 0, 0)
    def arcade(mid, kinds, faith, X=0.0, Z=0.0, snapped=()):
        """six pillars and what stands between them, on a bow around X, Z"""
        def there(d, a, side=0.0):
            return X + d * math.cos(a), Z + d * math.sin(a)
        for j in range(6):
            a = math.radians(mid - 65 + j * BAY)
            x, z = there(PIER, a)
            put("PierBroken" if j in snapped else "Pier", x, 0, z, ry=facing(a))
        for j, kind in enumerate(kinds):
            a = math.radians(mid - 52 + j * BAY)
            t, f_ = facing(a), faith[j]
            x, z = there(WALLS, a)
            put("Bay" + kind.capitalize(), x, 0, z, ry=t)
            if kind == "statue":
                x, z = there(WALLS + 0.9, a)
                put("Statue" + f_, x, 5.36, z, ry=t)
                x, z = there(WALLS + 0.9 - 1.78, a)
                put("Sign" + f_, x, 2.95, z, ry=t, k=1.05)
            elif f_:
                x, z = there(WALLS - 1.55, a)
                put("Banner", x, 17.4, z, ry=t, k=0.86, c=f_), put("Trim", x, 17.4, z, ry=t, k=0.86)
                x, z = there(WALLS - 1.55 - 0.40, a)
                put("Sign" + f_, x, 13.1, z, ry=t, k=1.65, c="gold")
    faith = ["Crown", "Jade", "Lantern", "Tide", "Rime"]
    arcade(90, ["statue", "window", "statue", "window", "statue"], faith, snapped=(5,))
    arcade(270, ["window", "statue", "broken", "statue", "window"], faith, snapped=(0,))
    for d in (51, 77, 103, 129, 231, 257, 283, 309):
        a = math.radians(d)
        put("Brazier", (R + 0.75) * math.cos(a), 0, (R + 0.75) * math.sin(a), ry=facing(a), k=1.1)
    for i in (0, 180):
        put("Rim", 0, 0, 0, ry=i)
    put("Cliff", 0, 0, 0)
    for s in (1, -1):
        for i in range(2):
            put("Bridge", s * (R + 21 + i * 20.5), -3.4 - i * 1.2, 0, ry=rng.uniform(-3, 3) + (0 if s > 0 else 180), rz=rng.uniform(-2.5, 2.5), rx=rng.uniform(-3, 3))
    put("Keep", -205, -6, -18, ry=80), put("KeepLight", -205, -6, -18, ry=80)
    put("Keep", 190, -14, 60, ry=-70, k=0.86), put("KeepLight", 190, -14, 60, ry=-70, k=0.86)
    put("Keep", 60, -20, -270, ry=10, k=0.8), put("KeepLight", 60, -20, -270, ry=10, k=0.8)
    # fallen stones at the foot of the walls
    for mid in (90, 270):
        for _ in range(26):
            a = math.radians(mid + rng.uniform(-64, 64))
            d = WALLS + rng.uniform(-1.9, -1.2)
            k_ = rng.uniform(0.16, 0.5)
            put(f"Rock{rng.integers(1, 4)}", d * math.cos(a), k_ * 0.35, d * math.sin(a), ry=rng.uniform(0, 360), rx=rng.uniform(-15, 15), rz=rng.uniform(-15, 15), k=k_)
    # the hall of the menu: the same stones around a dais, seen from in front of it
    at = sets["hall"]
    back = STAGE[2] + 21
    for i in range(4):
        put("Floor", 0, 0, back, ry=90 * i)
    put("Step", 0, 0, STAGE[2], ry=8), put("Seal", 0, 0.92, STAGE[2]), put("Sigil", 0, 0.92, STAGE[2])
    arcade(270, ["window", "statue", "window", "statue", "window"], ["Lantern", "Crown", None, "Tide", "Jade"], 0, back)
    for x, z, k_ in ((-9.6, -4.4, 1.1), (9.6, -4.4, 1.1), (-23.5, -11.5, 1.1), (23.5, -11.5, 1.1)):
        put("Brazier", x, 0, STAGE[2] + z, ry=20 * x, k=k_)
    for _ in range(14):
        a = math.radians(270 + rng.uniform(-50, 50))
        d = WALLS + rng.uniform(-2.0, -1.2)
        k_ = rng.uniform(0.16, 0.5)
        put(f"Rock{rng.integers(1, 4)}", d * math.cos(a), k_ * 0.35, back + d * math.sin(a), ry=rng.uniform(0, 360), rx=rng.uniform(-15, 15), rz=rng.uniform(-15, 15), k=k_)

    # -------------------------------------------------------- shade
    def world(names):
        out = []
        for p in sets["ring"]:
            if p[0] in names:
                s = kit[p[0]]
                out.append(s.P @ turn(p[4], p[5], p[6]).T * p[7] + p[1:4])
        return np.concatenate(out)
    big = world({"BayStatue", "BayWindow", "BayBroken", "Pier", "PierBroken", "Brazier"})
    shade(kit["Floor"], np.concatenate([big, world({"Sigil", "Circle"})]), 7.0, 48, 1.1, 0.34)
    side = np.concatenate([(kit["Pier"].P + [x, 0, WALLS - PIER * math.cos(math.radians(BAY / 2))]) for x in (-HALF, HALF)] + [GROUND])
    for n_ in ("BayStatue", "BayWindow", "BayBroken"):
        shade(kit[n_], side, 5.0, 48)
    for n_ in ("Pier", "PierBroken", "Brazier", "Bridge", "Rock1", "Rock2", "Rock3"):
        shade(kit[n_], GROUND - ([0, 60, 0] if n_ == "Bridge" else [0, 0.25, 0] if n_[0] == "R" else [0, 0, 0]), 4.0, 48)
    for f_, _, _ in heroes:
        shade(kit["Statue" + f_], GROUND, 3.0, 64, 1.3, 0.22)
    shade(kit["Keep"], None, 30, 40)
    shade(kit["Cliff"], None, 14, 40)
    done, total = {}, 0
    for n_, s in kit.items():
        m = weld(s)
        many = sum(p[0] == n_ for p in sets["ring"])
        total += len(m["T"]) * many
        look[n_]["size"] = [round(float(x), 3) for x in m["V"].max(0) - m["V"].min(0)]
        print(f"{n_:14s} {len(m['V']):6d} corners {len(m['T']):6d} triangles x {many:3d}  uv to {m['UV'].max():.2f}  size {look[n_]['size']}")
        assert len(m["T"]) <= 20000 and m["UV"].min() > -1e-6 and m["UV"].max() < 3.99, n_
        for k_, v in m.items():
            done[f"{n_}.{k_}"] = v
    print("own triangles", sum(len(v) for k_, v in done.items() if k_.endswith(".T")), "drawn in the ring", total, "pieces", {k: len(v) for k, v in sets.items()})
    np.savez_compressed(os.path.join(OUT, "arena.npz"), **done)
    json.dump(dict(look=look, place=sets, hues=HUES), open(os.path.join(OUT, "arena.json"), "w"))


if __name__ == "__main__":
    sys.path.insert(0, HERE)
    main()
