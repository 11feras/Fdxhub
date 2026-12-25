"""Solid shapes as distance functions, for modelling armour the way a sculptor would: add, carve, bevel.

A shape is an S. s(P) gives the distance of every point in P (N x 3) and s.dm(P) also gives the number of
the material at that point. Units are studs, Y is up, -Z is the front of the body, X is the hero's right.
"""
import math
import numpy as np
import numba as nb

F = np.float32
JIT = dict(nopython=True, parallel=True, fastmath=True, cache=True)


def pts(p):
    return np.ascontiguousarray(np.asarray(p, F).reshape(-1, 3))


class S:
    def __init__(self, fn, m=0):
        self.fn, self.m = fn, m

    def __call__(self, P):
        return self.fn(P)

    def dm(self, P):
        d = self.fn(P)
        return d, np.full(len(P), self.m, np.int16)

    # placement
    def map(self, back):
        """back(P) carries world points into the shape's own space"""
        return Map(self, back)

    def move(self, x=0, y=0, z=0):
        t = np.array([x, y, z], F)
        return Map(self, lambda P: P - t)

    def rot(self, x=0, y=0, z=0):
        R = euler(x, y, z).astype(F)
        return Map(self, lambda P: np.ascontiguousarray(P @ R))

    def at(self, M):
        R, t = np.asarray(M[:3, :3], F), np.asarray(M[:3, 3], F)
        return Map(self, lambda P: np.ascontiguousarray((P - t) @ R))

    def scale(self, sx, sy=None, sz=None):
        sy, sz = sy or sx, sz or sx
        q, k = np.array([1 / sx, 1 / sy, 1 / sz], F), min(sx, sy, sz)
        return Map(self, lambda P: P * q, k)

    def mir(self):
        """the same on both sides of the body"""
        return Map(self, lambda P: np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1))

    def ring(self, n, axis=1, phase=0.0):
        """n copies around an axis; the shape is modelled around the +Z direction of the ring"""
        a, b = [(1, 2), (0, 2), (0, 1)][axis]

        def back(P):
            t = np.arctan2(P[:, a], P[:, b]) - phase
            w = 2 * math.pi / n
            t = (t + w / 2) % w - w / 2
            r = np.hypot(P[:, a], P[:, b])
            Q = P.copy()
            Q[:, a], Q[:, b] = r * np.sin(t), r * np.cos(t)
            return Q
        return Map(self, back)

    # form
    def off(self, r):
        return Fn(self, lambda d, P: d - r)

    def shell(self, t, at=0.0):
        """a skin of thickness t around the surface lifted by `at`"""
        return Fn(self, lambda d, P: np.abs(d - at) - t / 2)

    def push(self, g):
        """raises the surface by g(P)"""
        return Fn(self, lambda d, P: d - g(P).astype(F))

    def mat(self, m):
        return Tint(self, m)

    def paint(self, pick):
        """pick(P, m) returns a new material number for every point"""
        return Paint(self, pick)

    def __or__(self, o):
        return U(self, o)

    def __and__(self, o):
        return X(self, o)

    def __sub__(self, o):
        return D(self, o)


class Map(S):
    def __init__(self, s, back, k=1.0):
        self.s, self.back, self.k = s, back, k

    def __call__(self, P):
        d = self.s(self.back(P))
        return d if self.k == 1.0 else d * self.k

    def dm(self, P):
        d, m = self.s.dm(self.back(P))
        return d * self.k, m


class Fn(S):
    def __init__(self, s, g):
        self.s, self.g = s, g

    def __call__(self, P):
        return self.g(self.s(P), P)

    def dm(self, P):
        d, m = self.s.dm(P)
        return self.g(d, P), m


class Tint(S):
    def __init__(self, s, m):
        self.s, self.v = s, m

    def __call__(self, P):
        return self.s(P)

    def dm(self, P):
        return self.s(P), np.full(len(P), self.v, np.int16)


class Paint(S):
    def __init__(self, s, pick):
        self.s, self.pick = s, pick

    def __call__(self, P):
        return self.s(P)

    def dm(self, P):
        d, m = self.s.dm(P)
        return d, self.pick(P, m).astype(np.int16)


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


class U(S):
    """all shapes together; k rounds the seams"""

    def __init__(self, *s, k=0.0):
        self.list, self.k = [x for x in s if x is not None], k

    def __call__(self, P):
        d = self.list[0](P)
        for s in self.list[1:]:
            e = s(P)
            d = smin(d, e, self.k) if self.k else np.minimum(d, e)
        return d

    def dm(self, P):
        d, m = self.list[0].dm(P)
        best = d
        for s in self.list[1:]:
            e, n = s.dm(P)
            m = np.where(e < best, n, m)
            best = np.minimum(best, e)
            d = smin(d, e, self.k) if self.k else np.minimum(d, e)
        return d, m


class X(S):
    """only where every shape is; k bevels the edge"""

    def __init__(self, a, *b, k=0.0):
        self.a, self.b, self.k = a, b, k

    def __call__(self, P):
        d = self.a(P)
        for s in self.b:
            e = s(P)
            d = -smin(-d, -e, self.k) if self.k else np.maximum(d, e)
        return d

    def dm(self, P):
        return self(P), self.a.dm(P)[1]


class D(S):
    """a without b; m paints the walls of the cut"""

    def __init__(self, a, *b, k=0.0, m=None):
        self.a, self.b, self.k, self.cut = a, b, k, m

    def __call__(self, P):
        d = self.a(P)
        for s in self.b:
            e = -s(P)
            d = -smin(-d, -e, self.k) if self.k else np.maximum(d, e)
        return d

    def dm(self, P):
        d, m = self.a.dm(P)
        for s in self.b:
            e = -s(P)
            if self.cut is not None:
                m = np.where(e > d - 0.004, self.cut, m)
            d = -smin(-d, -e, self.k) if self.k else np.maximum(d, e)
        return d, m


class Quick(S):
    """a union that only asks the shapes that are close to a point; good inside a box"""

    def __init__(self, list_, k, lo, hi, n=24):
        self.list, self.k = list_, k
        lo, hi = np.asarray(lo, F) - 0.12, np.asarray(hi, F) + 0.12
        self.h = float((hi - lo).max() / n)
        self.lo, self.n = lo, np.ceil((hi - lo) / self.h).astype(int) + 1
        C = np.stack(np.meshgrid(*[(np.arange(c) + 0.5) * self.h + l for c, l in zip(self.n, lo)], indexing="ij"), -1).reshape(-1, 3).astype(F)
        E = np.stack([s(C) for s in list_], 1)
        self.act = E <= E.min(1, keepdims=True) + self.h * math.sqrt(3) * 1.5 + k + 0.03

    def cell(self, P):
        i = np.clip(((P - self.lo) / F(self.h)).astype(int), 0, self.n - 1)
        out = ((P < self.lo) | (P > self.lo + self.n * F(self.h))).any(1)
        A = self.act[(i[:, 0] * self.n[1] + i[:, 1]) * self.n[2] + i[:, 2]]
        return A | out[:, None] if out.any() else A

    def __call__(self, P):
        A, d = self.cell(P), np.full(len(P), 1e3, F)
        for i, s in enumerate(self.list):
            w = np.flatnonzero(A[:, i])
            if len(w):
                e = s(P[w])
                d[w] = smin(d[w], e, self.k) if self.k else np.minimum(d[w], e)
        return d

    def dm(self, P):
        A, d, best, m = self.cell(P), np.full(len(P), 1e3, F), np.full(len(P), 1e3, F), np.zeros(len(P), np.int16)
        for i, s in enumerate(self.list):
            w = np.flatnonzero(A[:, i])
            if len(w):
                e, k = s.dm(P[w])
                m[w] = np.where(e < best[w], k, m[w])
                best[w] = np.minimum(best[w], e)
                d[w] = smin(d[w], e, self.k) if self.k else np.minimum(d[w], e)
        return d, m


def quicken(s, lo, hi):
    """the same shape with its unions sped up for a box"""
    if isinstance(s, U):
        flat = []

        def add(u):
            for q in u.list:
                if isinstance(q, U) and q.k == 0 and s.k == 0:
                    add(q)
                else:
                    flat.append(q)
        add(s)
        flat = [quicken(q, lo, hi) if isinstance(q, (Paint, Tint, Fn, X, D)) else q for q in flat]
        return Quick(flat, s.k, lo, hi) if len(flat) > 2 else U(*flat, k=s.k)
    if isinstance(s, (Paint, Tint, Fn)):
        s.s = quicken(s.s, lo, hi)
    elif isinstance(s, (X, D)):
        s.a = quicken(s.a, lo, hi)
    return s


@nb.jit(**JIT)
def nearest(P, Q):
    """index of the closest point of Q for every point of P"""
    out = np.empty(len(P), np.int32)
    for i in nb.prange(len(P)):
        b, w = 1e9, 0
        for j in range(len(Q)):
            d = (P[i, 0] - Q[j, 0]) ** 2 + (P[i, 1] - Q[j, 1]) ** 2 + (P[i, 2] - Q[j, 2]) ** 2
            if d < b:
                b, w = d, j
        out[i] = w
    return out


def euler(x=0, y=0, z=0):
    """degrees; the same order as CFrame.Angles(x, y, z)"""
    a, b, c = (math.radians(v) for v in (x, y, z))
    X_ = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    Y_ = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    Z_ = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return X_ @ Y_ @ Z_


def frame(x=0, y=0, z=0, rx=0, ry=0, rz=0):
    M = np.eye(4)
    M[:3, :3], M[:3, 3] = euler(rx, ry, rz), (x, y, z)
    return M


def look(p, n, up=(0, 1, 0)):
    """a frame at p whose Z axis points along n"""
    n = np.asarray(n, float) / np.linalg.norm(n)
    x = np.cross(up, n)
    if np.linalg.norm(x) < 1e-3:
        x = np.cross((0, 0, 1), n)
    x /= np.linalg.norm(x)
    M = np.eye(4)
    M[:3, 0], M[:3, 1], M[:3, 2], M[:3, 3] = x, np.cross(n, x), n, p
    return M


# ---------------------------------------------------------------- basic solids
def ball(r, m=0):
    return S(lambda P: np.sqrt((P * P).sum(1)) - F(r), m)


def egg(a, b, c, m=0):
    """ellipsoid"""
    q = np.array([1 / a, 1 / b, 1 / c], F)

    def f(P):
        k = np.sqrt(((P * q) ** 2).sum(1))
        g = np.sqrt(((P * q * q) ** 2).sum(1)) + 1e-6
        return k * (k - 1) / g
    return S(f, m)


def box(a, b, c, r=0.0, m=0):
    """half sizes, edges rounded by r"""
    h = np.array([a - r, b - r, c - r], F)

    def f(P):
        q = np.abs(P) - h
        return np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0) - F(r)
    return S(f, m)


def cyl(r, h, e=0.0, m=0):
    """upright cylinder, half height h, edges rounded by e"""
    def f(P):
        a, b = np.hypot(P[:, 0], P[:, 2]) - (r - e), np.abs(P[:, 1]) - (h - e)
        return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - F(e)
    return S(f, m)


def torus(R, r, m=0):
    return S(lambda P: np.hypot(np.hypot(P[:, 0], P[:, 2]) - R, P[:, 1]) - F(r), m)


def half(n, w=0.0, m=0):
    """everything behind a plane: n . p < w"""
    n = np.asarray(n, F) / F(np.linalg.norm(n))
    return S(lambda P: P @ n - F(w), m)


@nb.jit(**JIT)
def _chain(P, A, B, ra, rb):
    n, k = len(P), len(A)
    out = np.empty(n, np.float32)
    for i in nb.prange(n):
        best = 1e9
        for j in range(k):
            abx, aby, abz = B[j, 0] - A[j, 0], B[j, 1] - A[j, 1], B[j, 2] - A[j, 2]
            apx, apy, apz = P[i, 0] - A[j, 0], P[i, 1] - A[j, 1], P[i, 2] - A[j, 2]
            t = (apx * abx + apy * aby + apz * abz) / (abx * abx + aby * aby + abz * abz + 1e-9)
            t = min(1.0, max(0.0, t))
            dx, dy, dz = apx - abx * t, apy - aby * t, apz - abz * t
            d = math.sqrt(dx * dx + dy * dy + dz * dz) - (ra[j] + (rb[j] - ra[j]) * t)
            if d < best:
                best = d
        out[i] = best
    return out


def tube(points, r, m=0):
    """a round rope through points; r is one radius or one for each point"""
    p = np.asarray(points, F)
    r = np.full(len(p), r, F) if np.isscalar(r) else np.asarray(r, F)
    A, B, ra, rb = p[:-1].copy(), p[1:].copy(), r[:-1].copy(), r[1:].copy()
    return S(lambda P: _chain(P, A, B, ra, rb), m)


@nb.jit(**JIT)
def _poly(U_, V_, Q):
    n, k = len(U_), len(Q)
    out = np.empty(n, np.float32)
    for i in nb.prange(n):
        x, y = U_[i], V_[i]
        d, s = 1e18, 1.0
        b = k - 1
        for a in range(k):
            ex, ey = Q[b, 0] - Q[a, 0], Q[b, 1] - Q[a, 1]
            wx, wy = x - Q[a, 0], y - Q[a, 1]
            t = min(1.0, max(0.0, (wx * ex + wy * ey) / (ex * ex + ey * ey + 1e-12)))
            bx, by = wx - ex * t, wy - ey * t
            d = min(d, bx * bx + by * by)
            c1, c2, c3 = y >= Q[a, 1], y < Q[b, 1], ex * wy > ey * wx
            if (c1 and c2 and c3) or (not c1 and not c2 and not c3):
                s = -s
            b = a
        out[i] = s * math.sqrt(d)
    return out


def poly(u, v, Q):
    """distance in the plane to a closed outline"""
    return _poly(np.ascontiguousarray(u.astype(F)), np.ascontiguousarray(v.astype(F)), np.asarray(Q, F))


def curve(Q, n=6, closed=True):
    """rounds an outline: Catmull-Rom through its points"""
    Q = np.asarray(Q, float)
    k, out = len(Q), []
    for i in range(k if closed else k - 1):
        g = (lambda j: Q[j % k]) if closed else (lambda j: Q[min(max(j, 0), k - 1)])
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed:
        out.append(Q[-1])
    return np.array(out)


def spin(Q, m=0):
    """turned on a lathe around Y; Q is the outline as (radius, height)"""
    Q = np.asarray(Q, F)
    return S(lambda P: poly(np.hypot(P[:, 0], P[:, 2]), P[:, 1], Q), m)


def slab(Q, h, r=0.0, m=0):
    """a flat outline in XY, half thickness h along Z, edges rounded by r"""
    Q = np.asarray(Q, F)

    def f(P):
        a, b = poly(P[:, 0], P[:, 1], Q) + F(r), np.abs(P[:, 2]) - F(h - r)
        return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - F(r)
    return S(f, m)


def blade(Q, h, edge, m=0):
    """a flat outline whose thickness falls to nothing over `edge` studs before the border: a ground edge"""
    Q = np.asarray(Q, F)

    def f(P):
        a = poly(P[:, 0], P[:, 1], Q)
        t = h * np.clip(-a / edge, 0, 1) ** 0.8 + 0.004
        return np.maximum(a, (np.abs(P[:, 2]) - t) * 0.9)
    return S(f, m)


# ---------------------------------------------------------------- noise
@nb.jit(nopython=True, inline="always")
def _h(i, j, k, s):
    n = (i * 374761393 + j * 668265263 + k * 1274126177 + s * 144665) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n = n ^ (n >> 16)
    return (n & 0xFFFFFF) / 16777215.0


@nb.jit(**JIT)
def _noise(P, f, seed):
    n = len(P)
    out = np.empty(n, np.float32)
    for q in nb.prange(n):
        x, y, z = P[q, 0] * f[0], P[q, 1] * f[1], P[q, 2] * f[2]
        i, j, k = int(math.floor(x)), int(math.floor(y)), int(math.floor(z))
        u, v, w = x - i, y - j, z - k
        u, v, w = u * u * u * (u * (u * 6 - 15) + 10), v * v * v * (v * (v * 6 - 15) + 10), w * w * w * (w * (w * 6 - 15) + 10)
        t = 0.0
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    t += _h(i + a, j + b, k + c, seed) * (u if a else 1 - u) * (v if b else 1 - v) * (w if c else 1 - w)
        out[q] = t * 2 - 1
    return out


def noise(P, f=1.0, seed=0, oct=1):
    """smooth noise from -1 to 1; f is one frequency or one for each axis"""
    f = np.full(3, f, F) if np.isscalar(f) else np.asarray(f, F)
    P, t, a, s = pts(P), 0, 1.0, 0
    for o in range(oct):
        t = t + a * _noise(P, f * F(2 ** o), seed + o * 17)
        s += a
        a *= 0.5
    return t / s


@nb.jit(**JIT)
def _cells(P, f, seed):
    n = len(P)
    out = np.empty((n, 3), np.float32)
    for q in nb.prange(n):
        x, y, z = P[q, 0] * f, P[q, 1] * f, P[q, 2] * f
        i, j, k = int(math.floor(x)), int(math.floor(y)), int(math.floor(z))
        d1, d2, who = 9.0, 9.0, 0.0
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                for c in (-1, 0, 1):
                    I, J, K = i + a, j + b, k + c
                    dx, dy, dz = I + _h(I, J, K, seed) - x, J + _h(I, J, K, seed + 1) - y, K + _h(I, J, K, seed + 2) - z
                    d = dx * dx + dy * dy + dz * dz
                    if d < d1:
                        d2, d1, who = d1, d, _h(I, J, K, seed + 3)
                    elif d < d2:
                        d2 = d
        out[q, 0], out[q, 1], out[q, 2] = math.sqrt(d1), math.sqrt(d2), who
    return out


def cells(P, f=1.0, seed=0):
    """distance to the nearest and second nearest cell centre, and a number for the cell"""
    return _cells(pts(P), F(f), seed)


@nb.jit(**JIT)
def _locks(P, D, n_, s, long, wild, seed):
    n = len(P)
    out = np.empty((n, 4), np.float32)
    g, L, W = s * 0.80, s * long, s * 0.62
    reach = int(math.ceil((L * 0.5 + g * 0.5) / g))
    for q in nb.prange(n):
        dx, dy, dz = D[q, 0], D[q, 1], D[q, 2]
        l = math.sqrt(dx * dx + dy * dy + dz * dz) + 1e-9
        dx, dy, dz = dx / l, dy / l, dz / l
        best, bt, ba, bw = -9.0, 0.0, 0.0, 0.0
        li, lj, lk = 999999, 0, 0
        for m in range(-reach, reach + 1):
            mi, mj, mk = int(math.floor((P[q, 0] + dx * g * m) / g)), int(math.floor((P[q, 1] + dy * g * m) / g)), int(math.floor((P[q, 2] + dz * g * m) / g))
            if mi == li and mj == lj and mk == lk:
                continue
            li, lj, lk = mi, mj, mk
            for a in (-1, 0, 1):
                for b in (-1, 0, 1):
                    for c in (-1, 0, 1):
                        I, J, K = mi + a, mj + b, mk + c
                        r0, r1, r2 = _h(I, J, K, seed), _h(I, J, K, seed + 1), _h(I, J, K, seed + 2)
                        x, y, z = P[q, 0] - (I + r0) * g, P[q, 1] - (J + r1) * g, P[q, 2] - (K + r2) * g
                        # every lock grows a little askew
                        ex, ey, ez = dx + wild * (r1 - 0.5), dy + wild * (r2 - 0.5), dz + wild * (r0 - 0.5)
                        e = math.sqrt(ex * ex + ey * ey + ez * ez)
                        ex, ey, ez = ex / e, ey / e, ez / e
                        r3 = _h(I, J, K, seed + 3)
                        size = 0.72 + 0.56 * r3
                        u = x * ex + y * ey + z * ez
                        t = u / (L * size) + 0.5
                        if t <= 0.0 or t >= 1.0:
                            continue
                        w = W * size * min(1.0, 2.4 * t + 0.35) * (1.0 - t ** 2.6)
                        d2 = x * x + y * y + z * z - u * u
                        if d2 >= w * w:
                            continue
                        # to the side of the lock, along the surface
                        nx, ny, nz = n_[q, 0], n_[q, 1], n_[q, 2]
                        sx, sy, sz = ny * ez - nz * ey, nz * ex - nx * ez, nx * ey - ny * ex
                        sl = math.sqrt(sx * sx + sy * sy + sz * sz) + 1e-6
                        v = (x * sx + y * sy + z * sz) / sl
                        deep = max(d2 - v * v, 0.0)
                        v = v / math.sqrt(max(w * w - deep, 1e-9))
                        top = t + 0.55 * r3 - 0.22 * v * v
                        if top > best:
                            best, bt, ba, bw = top, t, min(max(v, -1.0), 1.0), _h(I, J, K, seed + 4)
        out[q, 0], out[q, 1], out[q, 2], out[q, 3] = bt, ba, bw, 1.0 if best > -8 else 0.0
    return out


def locks(P, D, N, s=0.1, long=3.5, wild=0.5, seed=0):
    """fur and hair in locks that lie over each other along the directions D. For every point the lock on top:
    how far along it (0 root, 1 tip), how far to its side (-1 to 1), its own random number, and 0 where there is none"""
    return _locks(pts(P), pts(D), pts(N), F(s), F(long), F(wild), seed)


# ---------------------------------------------------------------- shapes read from a grid
@nb.jit(**JIT)
def _tri(P, G, lo, h):
    n = len(P)
    nx, ny, nz = G.shape
    out = np.empty(n, np.float32)
    for q in nb.prange(n):
        x, y, z = (P[q, 0] - lo[0]) / h, (P[q, 1] - lo[1]) / h, (P[q, 2] - lo[2]) / h
        cx, cy, cz = min(max(x, 0.0), nx - 1.001), min(max(y, 0.0), ny - 1.001), min(max(z, 0.0), nz - 1.001)
        i, j, k = int(cx), int(cy), int(cz)
        u, v, w = cx - i, cy - j, cz - k
        a = (G[i, j, k] * (1 - u) + G[i + 1, j, k] * u) * (1 - v) + (G[i, j + 1, k] * (1 - u) + G[i + 1, j + 1, k] * u) * v
        b = (G[i, j, k + 1] * (1 - u) + G[i + 1, j, k + 1] * u) * (1 - v) + (G[i, j + 1, k + 1] * (1 - u) + G[i + 1, j + 1, k + 1] * u) * v
        far = math.sqrt((x - cx) ** 2 + (y - cy) ** 2 + (z - cz) ** 2) * h
        out[q] = a * (1 - w) + b * w + far
    return out


def grid(G, lo, h, m=0):
    G, lo = np.ascontiguousarray(G.astype(F)), np.asarray(lo, F)
    return S(lambda P: _tri(P, G, lo, F(h)), m)


# ---------------------------------------------------------------- surface tools
def grad(s, P, e=0.004):
    """unit normals of the surface through P"""
    k = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F)
    n = 0
    for v in k:
        n = n + s(P + v * F(e))[:, None] * v
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)


def snap(s, P, times=3, e=0.006, far=0.08):
    """moves points onto the surface"""
    P0 = P.copy()
    for _ in range(times):
        d = s(P)
        P = P - grad(s, P, e) * np.clip(d, -far, far)[:, None] * F(0.9)
    bad = np.linalg.norm(P - P0, axis=1) > far * 1.6
    P[bad] = P0[bad]
    return P.astype(F)


def hit(s, o, d, far=3.0, at=0.0, n=80):
    """walks from o along d to the surface; returns the points (one for each ray)"""
    o, d = pts(o), pts(d)
    d = d / np.linalg.norm(d, axis=1, keepdims=True)
    t = np.zeros(len(o), F)
    for _ in range(n):
        t = np.clip(t + (s(o + d * t[:, None]) - at) * 0.7, 0, far).astype(F)
    return o + d * t[:, None]


def mesh(s, lo, hi, h, chunk=400000):
    """triangles of the surface inside a box, found on a grid with step h"""
    from skimage.measure import marching_cubes
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / h).astype(int) + 1
    B = 6
    c = [(np.arange(0, k, B) + B / 2) * h + l for k, l in zip(n, lo)]
    C = np.stack(np.meshgrid(*c, indexing="ij"), -1).reshape(-1, 3).astype(F)
    near = np.abs(np.concatenate([s(C[i:i + chunk]) for i in range(0, len(C), chunk)])) < B * h * 1.55
    shape = [len(x) for x in c]
    cd = np.concatenate([s(C[i:i + chunk]) for i in range(0, len(C), chunk)]).reshape(shape)
    mask = near.reshape(shape).repeat(B, 0).repeat(B, 1).repeat(B, 2)[:n[0], :n[1], :n[2]]
    G = cd.repeat(B, 0).repeat(B, 1).repeat(B, 2)[:n[0], :n[1], :n[2]].copy()
    # one more layer, so cells at the border of a block see real values
    m2 = mask.copy()
    m2[1:] |= mask[:-1]
    m2[:, 1:] |= mask[:, :-1]
    m2[:, :, 1:] |= mask[:, :, :-1]
    idx = np.argwhere(m2)
    P = (idx * h + lo).astype(F)
    val = np.concatenate([s(P[i:i + chunk]) for i in range(0, len(P), chunk)]) if len(P) else np.zeros(0, F)
    G[m2] = val
    # close the shape at the walls of the box
    for ax in range(3):
        for side in (0, -1):
            sl = [slice(None)] * 3
            sl[ax] = side
            G[tuple(sl)] = np.maximum(G[tuple(sl)], h * 0.5)
    if G.min() >= 0:
        raise ValueError("nothing inside the box")
    V, Fc, _, _ = marching_cubes(G, 0.0, allow_degenerate=False)
    return (V * h + lo).astype(F), Fc.astype(np.int32)
