"""Cloth that really hangs: a small solver for sheets of points held at the top, pulled down and kept off the body,
and the finished sheet as a shape that can be carved, painted and baked like any other."""
import math
import numpy as np
import numba as nb
from sdf import *
from sdf import _tri


@nb.jit(nopython=True, fastmath=True, cache=True)
def _samp(G, lo, h, x, y, z):
    nx, ny, nz = G.shape
    a, b, c = (x - lo[0]) / h, (y - lo[1]) / h, (z - lo[2]) / h
    a, b, c = min(max(a, 0.0), nx - 1.001), min(max(b, 0.0), ny - 1.001), min(max(c, 0.0), nz - 1.001)
    i, j, k = int(a), int(b), int(c)
    u, v, w = a - i, b - j, c - k
    p = (G[i, j, k] * (1 - u) + G[i + 1, j, k] * u) * (1 - v) + (G[i, j + 1, k] * (1 - u) + G[i + 1, j + 1, k] * u) * v
    q = (G[i, j, k + 1] * (1 - u) + G[i + 1, j, k + 1] * u) * (1 - v) + (G[i, j + 1, k + 1] * (1 - u) + G[i + 1, j + 1, k + 1] * u) * v
    return p * (1 - w) + q * w


@nb.jit(nopython=True, fastmath=True, cache=True)
def _pull(X, W, a, b, rest, k):
    dx, dy, dz = X[b, 0] - X[a, 0], X[b, 1] - X[a, 1], X[b, 2] - X[a, 2]
    L = math.sqrt(dx * dx + dy * dy + dz * dz) + 1e-9
    w = W[a] + W[b]
    if w == 0:
        return
    s = k * (L - rest) / (L * w)
    X[a, 0] += dx * s * W[a]
    X[a, 1] += dy * s * W[a]
    X[a, 2] += dz * s * W[a]
    X[b, 0] -= dx * s * W[b]
    X[b, 1] -= dy * s * W[b]
    X[b, 2] -= dz * s * W[b]


@nb.jit(nopython=True, fastmath=True, cache=True)
def _run(X, W, Ru, Rv, Rs, closed, G, lo, h, gap, steps, sub, stiff, bend, drag, wind, gust, grav):
    nu, nv, _ = X.shape
    N = nu * nv
    P = X.reshape(N, 3).copy()
    V = np.zeros((N, 3))
    w = W.reshape(N)
    dt = 1 / 60 / sub
    for st in range(steps):
        ease = 1.0 if st < steps * 0.7 else 0.3
        for q in range(sub):
            t = (st + q / sub) / 60
            O = P.copy()
            for i in range(N):
                if w[i] == 0:
                    continue
                g = gust * math.sin(3.1 * t + P[i, 0] * 2.3 + P[i, 1] * 1.7) * ease
                V[i, 0] += (wind[0] + g) * dt
                V[i, 1] += (-grav + wind[1]) * dt
                V[i, 2] += (wind[2] + 0.6 * g) * dt
                P[i, 0] += V[i, 0] * dt
                P[i, 1] += V[i, 1] * dt
                P[i, 2] += V[i, 2] * dt
            top = nu if closed else nu - 1
            for i in range(nu):
                for j in range(nv):
                    a = i * nv + j
                    if j + 1 < nv:
                        _pull(P, w, a, a + 1, Rv[i, j], stiff)
                    if i < top:
                        b = ((i + 1) % nu) * nv + j
                        _pull(P, w, a, b, Ru[i, j], stiff)
                        if j + 1 < nv:
                            _pull(P, w, a, b + 1, Rs[i, j, 0], stiff * 0.35)
                            _pull(P, w, a + 1, b, Rs[i, j, 1], stiff * 0.35)
                    if j + 2 < nv:
                        _pull(P, w, a, a + 2, Rv[i, j] + Rv[i, j + 1], bend)
                    if closed or i + 2 < nu:
                        b = ((i + 2) % nu) * nv + j
                        _pull(P, w, a, b, Ru[i, j] + Ru[(i + 1) % nu, j], bend)
            for i in range(N):
                if w[i] == 0:
                    continue
                d = _samp(G, lo, h, P[i, 0], P[i, 1], P[i, 2]) - gap
                if d < 0:
                    e = h * 0.6
                    gx = _samp(G, lo, h, P[i, 0] + e, P[i, 1], P[i, 2]) - _samp(G, lo, h, P[i, 0] - e, P[i, 1], P[i, 2])
                    gy = _samp(G, lo, h, P[i, 0], P[i, 1] + e, P[i, 2]) - _samp(G, lo, h, P[i, 0], P[i, 1] - e, P[i, 2])
                    gz = _samp(G, lo, h, P[i, 0], P[i, 1], P[i, 2] + e) - _samp(G, lo, h, P[i, 0], P[i, 1], P[i, 2] - e)
                    L = math.sqrt(gx * gx + gy * gy + gz * gz) + 1e-9
                    d = max(d, -0.08)
                    P[i, 0] -= gx / L * d
                    P[i, 1] -= gy / L * d
                    P[i, 2] -= gz / L * d
                    for c in range(3):  # friction
                        O[i, c] += (P[i, c] - O[i, c]) * 0.35
                if P[i, 1] < 0.03:
                    P[i, 1] = 0.03
            for i in range(N):
                for c in range(3):
                    V[i, c] = (P[i, c] - O[i, c]) / dt * drag
    return P.reshape(nu, nv, 3)


def solid_grid(s, lo=(-1.9, -0.05, -1.7), hi=(1.9, 6.0, 1.7), h=0.045):
    """samples a shape once so that cloth can collide with it quickly"""
    lo = np.asarray(lo, float)
    n = np.ceil((np.asarray(hi) - lo) / h).astype(int) + 1
    P = np.stack(np.meshgrid(*[np.arange(k) * h + l for k, l in zip(n, lo)], indexing="ij"), -1).reshape(-1, 3).astype(F)
    G = np.concatenate([s(P[i:i + 400000]) for i in range(0, len(P), 400000)])
    return G.reshape(n).astype(np.float64), lo, h


def hang(X, rest, held, body, closed=False, gap=0.035, steps=110, sub=8, stiff=0.9, bend=0.03, drag=0.985, wind=(0, 0, 0), gust=0.0, grav=30.0, seed=1):
    """X: start grid (nu, nv, 3); rest: grid of the uncut pattern the lengths are read from; held: (nu, nv) mask"""
    r = np.random.default_rng(seed)
    X = np.asarray(X, float) + r.normal(0, 0.004, np.shape(X)) * (~np.asarray(held))[..., None]
    R = np.asarray(rest, float)
    n = lambda a, b: np.linalg.norm(a - b, axis=-1)
    N = np.roll(R, -1, 0)
    Ru, Rv = n(R, N), np.pad(n(R[:, :-1], R[:, 1:]), ((0, 0), (0, 1)), mode="edge")
    Rs = np.zeros(R.shape[:2] + (2,))
    Rs[:, :-1, 0], Rs[:, :-1, 1] = n(R[:, :-1], N[:, 1:]), n(R[:, 1:], N[:, :-1])
    W = np.where(held, 0.0, 1.0)
    return _run(X, W, Ru, Rv, Rs, closed, *body, gap, steps, sub, stiff, bend, drag, np.asarray(wind, float), gust, grav)


def finer(X, k=2, closed=False):
    """a denser, rounder copy of a sheet"""
    from scipy.interpolate import CubicSpline
    nu, nv, _ = X.shape
    if closed:
        Y = np.concatenate([X, X[:1]], 0)
        X = CubicSpline(np.arange(nu + 1), Y, axis=0, bc_type="periodic")(np.arange(nu * k) / k)
    else:
        X = CubicSpline(np.arange(nu), X, axis=0)(np.linspace(0, nu - 1, (nu - 1) * k + 1))
    return CubicSpline(np.arange(nv), X, axis=1)(np.linspace(0, nv - 1, (nv - 1) * k + 1))


class Sheet:
    """a hanging sheet. X (nu, nv, 3); u runs along the held edge from 0 to 1, v down from 0 to 1.
    paint(u, v, side) gives material numbers, side is True on the outer face; keep(u, v) > 0 is what is left of the cloth"""

    def __init__(self, X, paint=0, closed=False, t=0.03, keep=None, out=1):
        self.X, self.closed, self.t, self.keep = np.asarray(X, float), closed, t, keep
        self.paint = paint if callable(paint) else (lambda u, v, s: np.full(len(u), paint))
        nu, nv, _ = X.shape
        Y = np.concatenate([X, X[:1]], 0) if closed else X
        du = np.gradient(Y, axis=0)
        if closed:
            du[0] = du[-1] = (X[1] - X[-1]) / 2
        dv = np.gradient(Y, axis=1)
        n = np.cross(du, dv)
        n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-12
        self.Y, self.N = Y, n * out
        self.su = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Y, axis=0), axis=-1).mean(1))])
        self.sv = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Y, axis=1), axis=-1).mean(0))])
        self.flip = out < 0

    def look(self, G, u, v):
        """bilinear value of a grid at u, v"""
        nu, nv = G.shape[:2]
        a, b = np.clip(u, 0, 1) * (nu - 1), np.clip(v, 0, 1) * (nv - 1)
        i, j = np.minimum(a.astype(int), nu - 2), np.minimum(b.astype(int), nv - 2)
        p, q = (a - i)[:, None], (b - j)[:, None]
        return (G[i, j] * (1 - p) + G[i + 1, j] * p) * (1 - q) + (G[i, j + 1] * (1 - p) + G[i + 1, j + 1] * p) * q

    def tris(self, count):
        """a light mesh: front, back and hem. Returns V, T, uv of every corner (T x 3 x 2), side of every triangle (1 front, -1 back, 0 hem)"""
        import fast_simplification as fs
        nu, nv = self.Y.shape[:2]
        k = max(1, int(round(max(nu, nv) / 170)))
        I, J = np.arange(0, nu, k), np.arange(0, nv, k)
        I, J = np.unique(np.append(I, nu - 1)), np.unique(np.append(J, nv - 1))
        V = self.Y[np.ix_(I, J)].reshape(-1, 3)
        UV = np.stack(np.meshgrid(I / (nu - 1), J / (nv - 1), indexing="ij"), -1).reshape(-1, 2)
        a = (np.arange(len(I) - 1)[:, None] * len(J) + np.arange(len(J) - 1)[None]).ravel()
        b = a + len(J)
        T = np.concatenate([np.stack([a, b, b + 1], 1), np.stack([a, b + 1, a + 1], 1)])
        # which way the outer face winds
        fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        want = self.look(self.N, *UV[T].mean(1).T)
        if ((fn * want).sum(1)).sum() < 0:
            T = T[:, ::-1]
        if self.keep is not None:
            T = T[self.keep(*UV[T].mean(1).T) > 0]
        used = np.unique(T)
        m = np.full(len(V), -1)
        m[used] = np.arange(len(used))
        V, UV, T = V[used], UV[used], m[T]
        goal = max(8, count // 2)
        if len(T) > goal:
            # u and v ride along, so every kept point knows where on the cloth it sits
            for agg in (3, 4, 5, 6, 7):
                P, Q, col = fs.simplify(V.astype(np.float32), T.astype(np.int32), target_count=goal, agg=agg, return_collapses=True)
                if len(Q) <= goal * 1.04:
                    break
            _, _, where = fs.replay_simplification(V.astype(np.float32), T.astype(np.int32), col)
            uv = np.zeros((len(P), 2))
            # nearest original point of those that melted into it
            d = np.linalg.norm(V - P[where], axis=1)
            o = np.lexsort((d, where))
            first = np.unique(where[o], return_index=True)
            uv[first[0]] = UV[o[first[1]]]
            V, T, UV = P.astype(float), Q.astype(int), uv
        # drop needles left by the simplifier
        ar = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1)
        T = T[ar > 1e-7]
        n = self.look(self.N, UV[:, 0], UV[:, 1])
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
        A, B_ = V + n * self.t / 2, V - n * self.t / 2
        e = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
        key = {}
        for x, y in e:
            key[(x, y)] = key.get((x, y), 0) + 1
        rim = [(x, y) for x, y in e if (y, x) not in key]
        k = len(V)
        hem = []
        for x, y in rim:
            if self.closed and abs(UV[x, 0] - UV[y, 0]) < 1e-6 and UV[x, 0] in (0.0, 1.0):
                continue
            hem += [(x, x + k, y + k), (x, y + k, y)]
        Vv = np.concatenate([A, B_])
        Tt = np.concatenate([T, T[:, ::-1] + k] + ([np.array(hem)] if hem else []))
        UU = np.concatenate([UV, UV])
        side = np.concatenate([np.ones(len(T)), -np.ones(len(T)), np.zeros(len(hem))])
        return Vv, Tt, UU[Tt], side


# ---------------------------------------------------------------- patterns
def drape_ring(m, body, y0, y1, full0=1.0, full1=1.8, nu=150, nv=46, a0=None, a1=None, gap=0.05, flare=0.55, wind=(0, 0, 0), tilt=None, steps=110, bend=0.03, seed=1, hold=1, cz=0.0, folds=13):
    """a skirt from height y0 down to y1. full: cloth width as a multiple of the ring it hangs from.
    a0, a1 (degrees, 0 = front, 90 = right): only a panel of it"""
    closed = a0 is None
    a = np.linspace(0, 2 * math.pi, nu, endpoint=False) if closed else np.radians(np.linspace(a0, a1, nu))
    # the arms hang beside the hips in the modelling pose; a skirt must not notice them
    G, lo, h = body
    x = np.abs(np.arange(G.shape[0]) * h + lo[0])
    G = np.where((x > 1.10 * m.bulk)[:, None, None], np.maximum(G, (x - 1.0 * m.bulk)[:, None, None]), G)
    body = (G, lo, h)
    s = grid(G.astype(F), lo, h)
    d = np.stack([np.sin(a), np.zeros(nu), -np.cos(a)], 1)
    yy = np.full(nu, y0) + (tilt(a) if tilt else 0)
    R0 = 1.15 * m.bulk
    o = np.stack([d[:, 0] * R0, yy, d[:, 2] * R0 + cz], 1)
    top = hit(s, o, -d, R0, gap).astype(float)
    r0 = np.hypot(top[:, 0], top[:, 2] - cz)
    L = (y0 - y1)
    v = np.linspace(0, 1, nv)
    X, R = np.zeros((nu, nv, 3)), np.zeros((nu, nv, 3))
    base = np.linalg.norm(np.roll(top, -1, 0) - top, axis=1) if closed else np.append(np.linalg.norm(np.diff(top, axis=0), axis=1), 0)
    arc = np.concatenate([[0], np.cumsum(base)[:-1]]) if closed else np.concatenate([[0], np.cumsum(base[:-1])])
    span = base.sum()
    # the spare width starts as soft folds, a little uneven, that grow towards the hem
    rnd = np.random.default_rng(seed + 100)
    turns = max(1, round(folds * (1 if closed else span / 3.4)))
    ph = a * turns if closed else arc / span * turns * 2 * math.pi
    ph = ph + sum(rnd.uniform(0.25, 0.55) / q * np.sin((a if closed else arc / span * 2 * math.pi) * q + rnd.uniform(0, 6)) for q in (1, 2, 3))
    big = 1 + 0.30 * np.sin(ph / turns * 2 + rnd.uniform(0, 6)) * np.cos(ph / turns * 3 + rnd.uniform(0, 6))
    for j, t in enumerate(v):
        out = flare * L * t * 0.42
        k = full0 + (full1 - full0) * t
        lo_, hi_ = 0.0, 1.2
        ring_ = top + d * out
        flat_ = np.linalg.norm(np.diff(ring_, axis=0), axis=1).sum() + (np.linalg.norm(ring_[0] - ring_[-1]) if closed else 0)
        for _ in range(14):  # height of the folds that uses up the cloth
            A_ = (lo_ + hi_) / 2
            w_ = ring_ + d * (A_ * big * (0.5 + 0.5 * np.cos(ph)))[:, None]
            len_ = np.linalg.norm(np.diff(w_, axis=0), axis=1).sum() + (np.linalg.norm(w_[0] - w_[-1]) if closed else 0)
            lo_, hi_ = (A_, hi_) if len_ < k * span else (lo_, A_)
        X[:, j] = ring_ + d * (lo_ * big * (0.5 + 0.5 * np.cos(ph)))[:, None]
        X[:, j, 1] = yy - L * t * math.sqrt(max(0.05, 1 - (flare * 0.42) ** 2))
        if closed:  # a flat cone sector: only its lengths matter
            q = arc / span * 2 * math.pi
            rr = span * k / (2 * math.pi)
            R[:, j] = np.stack([np.sin(q) * rr, np.full(nu, -math.sqrt(max((L * t) ** 2 - (rr - span * full0 / (2 * math.pi)) ** 2, (L * t * 0.2) ** 2))), np.cos(q) * rr], 1)
        else:
            R[:, j] = np.stack([(arc - span / 2) * k, np.full(nu, -L * t), np.zeros(nu)], 1)
    held = np.zeros((nu, nv), bool)
    held[:, :hold] = True
    Y = hang(X, R, held, body, closed, gap * 0.8, steps, 8, bend=bend, wind=wind, seed=seed)
    return Y


def drape_cape(m, body, top, L, full=1.6, nu=110, nv=80, out=(0, -0.25, 1.0), gap=0.05, wind=(0, 0, 3.0), steps=150, bend=0.03, gather=1.08, seed=2, gust=0.0, narrow=0.0, folds=None):
    """top: points of the held edge; L: length; full: width at the bottom as a multiple of the top"""
    from scipy.interpolate import CubicSpline
    top = np.asarray(top, float)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(top, axis=0), axis=1))])
    q = np.linspace(0, s[-1], nu)
    T = CubicSpline(s, top, axis=0)(q)
    o = np.asarray(out, float) / np.linalg.norm(out)
    X, R = np.zeros((nu, nv, 3)), np.zeros((nu, nv, 3))
    mid = T.mean(0)
    rnd = np.random.default_rng(seed + 50)
    u = q / s[-1]
    turns = folds or max(2, round(s[-1] / 0.27))
    ph = (u * turns + 0.5) * 2 * math.pi + sum(rnd.uniform(0.3, 0.8) / f * np.sin(u * 2 * math.pi * f + rnd.uniform(0, 6)) for f in (1, 2, 3))
    big = (1 + 0.35 * np.sin(u * 7 + rnd.uniform(0, 6))) * np.clip(np.minimum(u, 1 - u) * 14, 0.15, 1)
    away = np.stack([(T[:, 0] - mid[0]) * 0.5, np.zeros(nu), np.abs(T[:, 2]) * 0 + 0.55], 1)
    away /= np.linalg.norm(away, axis=1, keepdims=True)
    for j, t in enumerate(np.linspace(0, 1, nv)):
        k = (gather + (full - gather) * t) * (1 - narrow * t)
        B_ = T + o * L * t
        B_[:, 0] = mid[0] + (T[:, 0] - mid[0]) * (1 + (k - 1) * 0.25)
        lo_, hi_ = 0.0, 0.8
        for _ in range(12):  # as deep as the folds must be to use up the cloth
            A_ = (lo_ + hi_) / 2
            w_ = B_ + away * (A_ * big * (0.5 + 0.5 * np.cos(ph)))[:, None]
            lo_, hi_ = (A_, hi_) if np.linalg.norm(np.diff(w_, axis=0), axis=1).sum() < k * s[-1] else (lo_, A_)
        X[:, j] = B_ + away * (lo_ * big * (0.5 + 0.5 * np.cos(ph)))[:, None] * min(1.0, t * 12)
        R[:, j] = np.stack([(q - s[-1] / 2) * k, np.full(nu, -L * t), np.zeros(nu)], 1)
    held = np.zeros((nu, nv), bool)
    held[:, 0] = True
    return hang(X, R, held, body, False, gap, steps, 8, bend=bend, wind=wind, gust=gust, seed=seed)
