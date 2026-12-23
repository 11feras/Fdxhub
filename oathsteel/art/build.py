"""From parts to a finished hero: light meshes, one texture sheet, three colour schemes, bones.

    python build.py Bellwarden [--fast]      writes out/<hero>.npz and the maps next to it"""
import json
import os
import sys
import time
import numpy as np
import numba as nb
import mat as M
from kit import *

OUT = os.environ.get("ART_OUT", "/tmp/claude-0/s/025640417456/scratchpad/bl/out")
SIZE = 1024
CACHE_ = CACHE
TETRA = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F) / F(math.sqrt(3))


# ---------------------------------------------------------------- light meshes
def light(p, share=1.0):
    """the part as few triangles, corners back on the true surface"""
    import fast_simplification as fs
    want = max(60, int(p.tris * share))
    if p.sheet is not None:
        return p.sheet.tris(want)
    if not hasattr(p, "raw"):
        own = p.local or p.solid
        own = quicken(own, *p.where)
        if p.local is not None:
            p.local, p.solid = own, own.at(p.frame)
        else:
            p.solid = own
        p.raw = mesh(own, *p.where, p.step)
    own = p.local or p.solid
    V, T = p.raw
    if len(T) > want:
        for agg in (4, 5, 6, 7):  # the higher, the bolder
            V, T = fs.simplify(V.astype(F), T.astype(np.int32), target_count=want, agg=agg)
            if len(T) <= want * 1.02:
                break
    V = snap(own, V.astype(F), 3, 0.005, 0.03).astype(float)
    if p.local is not None:
        V = V @ p.frame[:3, :3].T + p.frame[:3, 3]
    a = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1)
    return V, T[a > 1e-8].astype(int), None, None


def mirror(V, T):
    return V * [-1, 1, 1], T[:, ::-1]


class Caster:
    def __init__(self, V, T):
        import trimesh
        from trimesh.ray.ray_pyembree import RayMeshIntersector
        self.m = trimesh.Trimesh(V, T, process=False)
        self.r = RayMeshIntersector(self.m, scale_to_box=False)

    def dist(self, o, d):
        out = np.empty(len(o), F)
        for i in range(0, len(o), 1 << 20):
            out[i:i + (1 << 20)] = self.r._scene.run(o[i:i + (1 << 20)].astype(F), d[i:i + (1 << 20)].astype(F), query="DISTANCE")
        return out


def hemi(n, k, seed=0):
    """k directions per normal, thicker around it"""
    r = np.random.default_rng(seed)
    N = len(n)
    u, v = r.random((k, N)), r.random((k, N))
    a = 2 * math.pi * u
    z = np.sqrt(1 - v)
    s = np.sqrt(v)
    t = np.where(np.abs(n[:, :1]) > 0.8, [[0.0, 1, 0]], [[1.0, 0, 0]])
    x = np.cross(t, n)
    x /= np.linalg.norm(x, axis=1, keepdims=True) + 1e-9
    y = np.cross(n, x)
    return (x[None] * (np.cos(a) * s)[..., None] + y[None] * (np.sin(a) * s)[..., None] + n[None] * z[..., None])


def seen(V, T, c, k=24, reach=0.55):
    """which triangles can be looked at from outside"""
    A, B_, C = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    n = np.cross(B_ - A, C - A)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    best = np.zeros(len(T), int)
    for i, w in enumerate([(1 / 3, 1 / 3, 1 / 3), (0.8, 0.1, 0.1), (0.1, 0.8, 0.1), (0.1, 0.1, 0.8)]):
        o = A * w[0] + B_ * w[1] + C * w[2] + n * 0.006
        d = hemi(n, k, i)
        for q in range(k):
            best += c.dist(o, d[q]) > reach
    return best >= 2


def tidy(V, T, vis):
    """closes small gaps in what is kept and drops crumbs"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    n = len(T)
    e = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1)
    who = np.tile(np.arange(n), 3)
    o = np.lexsort((e[:, 1], e[:, 0]))
    e, who = e[o], who[o]
    same = (e[1:] == e[:-1]).all(1)
    a, b = who[:-1][same], who[1:][same]
    vis = vis.copy()
    for _ in range(3):
        k = np.bincount(a, vis[b], n) + np.bincount(b, vis[a], n)
        vis |= k >= 2
    area = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1) / 2
    for flag, small in ((False, 0.012), (True, 0.006)):
        w = vis[a] == vis[b]
        w &= vis[a] == flag
        _, c = connected_components(coo_matrix((np.ones(w.sum()), (a[w], b[w])), (n, n)), directed=False)
        size = np.bincount(c, area)[c]
        # holes inside what is seen are filled, crumbs that lie on hidden faces go; loose things like rivets stay
        touch = np.zeros(c.max() + 1, bool)
        d = vis[a] != vis[b]
        touch[c[a[d]]] = True
        touch[c[b[d]]] = True
        vis = np.where((vis == flag) & (size < small) & touch[c], not flag, vis)
    return vis


# ---------------------------------------------------------------- texture sheet
def cross2(a, b):
    return a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]


def unwrap(items):
    """items: (V, T, corner uv in studs or None, size). Returns for each: corner uv (T x 3 x 2) in texels"""
    import xatlas
    charts = []
    for V, T, uv, size in items:
        if uv is not None:
            f = (uv * size).reshape(-1, 2)
            u, idx = np.unique(np.round(f, 6), axis=0, return_inverse=True)
            charts.append((u, idx.reshape(-1, 3)))
            continue
        a = xatlas.Atlas()
        a.add_mesh(V.astype(F), T.astype(np.uint32))
        co, po = xatlas.ChartOptions(), xatlas.PackOptions()
        co.max_iterations, co.max_cost, co.normal_deviation_weight, co.normal_seam_weight = 2, 5.0, 1.3, 2.0
        po.texels_per_unit, po.padding, po.bruteForce = 256, 2, False
        a.generate(co, po)
        m, f, u = a[0]
        charts.append((u * [a.width, a.height] / 256.0 * size, f.astype(int)))
    total = sum(np.abs(cross2(u[f[:, 1]] - u[f[:, 0]], u[f[:, 2]] - u[f[:, 0]])).sum() / 2 for u, f in charts)
    lo, hi, best, dens = 0.20, 0.95, None, 0
    for _ in range(7):
        fill = (lo + hi) / 2
        k = SIZE * math.sqrt(fill / total)
        a = xatlas.Atlas()
        for u, f in charts:
            a.add_uv_mesh((u * k).astype(F), f.astype(np.uint32))
        po = xatlas.PackOptions()
        po.texels_per_unit, po.padding, po.resolution, po.bilinear, po.rotate_charts = 1.0, 3, SIZE, False, True
        a.generate(xatlas.ChartOptions(), po)
        if "--say" in sys.argv:
            print("   try", round(fill, 3), a.atlas_count, a.width, a.height, a.chart_count, round(float(a.utilization), 3))
        if a.atlas_count == 1 and a.width <= SIZE and a.height <= SIZE:
            best = []
            for i in range(len(charts)):
                m, f, u = a[i]
                best.append((u * [a.width, a.height])[f])
            lo, dens = fill, k
        else:
            hi = fill
    print("   sheet filled %.0f%%, %.0f texels per stud" % (lo * 100, dens))
    return best, dens


@nb.jit(nopython=True, cache=True)
def _raster(UV, size, tri):
    for t in range(len(UV)):
        ax, ay, bx, by, cx, cy = UV[t, 0, 0], UV[t, 0, 1], UV[t, 1, 0], UV[t, 1, 1], UV[t, 2, 0], UV[t, 2, 1]
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-12:
            continue
        x0, x1 = max(0, int(min(ax, bx, cx) - 0.5)), min(size - 1, int(max(ax, bx, cx) + 0.5))
        y0, y1 = max(0, int(min(ay, by, cy) - 0.5)), min(size - 1, int(max(ay, by, cy) + 0.5))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px, py = x + 0.5, y + 0.5
                a = ((by - cy) * (px - cx) + (cx - bx) * (py - cy)) / den
                b = ((cy - ay) * (px - cx) + (ax - cx) * (py - cy)) / den
                if a >= -1e-4 and b >= -1e-4 and a + b <= 1.0001:
                    tri[y, x] = t


def bary(UV, x, y):
    a, b, c = UV[:, 0], UV[:, 1], UV[:, 2]
    den = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1])
    den = np.where(np.abs(den) < 1e-12, 1e-12, den)
    u = ((b[:, 1] - c[:, 1]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (y - c[:, 1])) / den
    v = ((c[:, 1] - a[:, 1]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (y - c[:, 1])) / den
    return np.stack([u, v, 1 - u - v], 1)


def shading(V, T, UV, crease=62):
    """normals and tangents for every corner; hard only across seams of the sheet that are also sharp"""
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    ar = np.linalg.norm(fn, axis=1, keepdims=True) + 1e-15
    fu = fn / ar
    e = [V[T[:, (i + 1) % 3]] - V[T[:, i]] for i in range(3)]
    L = [x / (np.linalg.norm(x, axis=1, keepdims=True) + 1e-12) for x in e]
    ang = np.stack([np.arccos(np.clip(-(L[i] * L[(i + 2) % 3]).sum(1), -1, 1)) for i in range(3)], 1)
    # points in the same place on the same piece of the sheet share a normal
    _, vid = np.unique(np.round(V, 5), axis=0, return_inverse=True)
    vid = vid.ravel()[T]
    key = np.concatenate([vid.reshape(-1, 1), np.round(UV.reshape(-1, 2) * 8).astype(np.int64)], 1)
    _, cid = np.unique(key, axis=0, return_inverse=True)
    cid = cid.ravel()
    N = np.zeros((cid.max() + 1, 3))
    np.add.at(N, cid, (fu[:, None] * ang[..., None]).reshape(-1, 3))
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-12
    # join across seams that are not sharp
    g = np.zeros((vid.max() + 1, 3))
    own = np.zeros(cid.max() + 1, int)
    own[cid] = vid.ravel()
    np.add.at(g, own, N)
    cnt = np.bincount(own, minlength=len(g))
    gn = g / (np.linalg.norm(g, axis=1, keepdims=True) + 1e-12)
    soft = (N * gn[own]).sum(1) > math.cos(math.radians(crease / 2))
    worst = np.ones(len(g))
    np.minimum.at(worst, own, (N * gn[own]).sum(1))
    N = np.where((soft & (worst[own] > math.cos(math.radians(crease / 2))))[:, None], gn[own], N)
    d1, d2 = UV[:, 1] - UV[:, 0], UV[:, 2] - UV[:, 0]
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    s = np.sign(det)[:, None]
    tg = (e[0] * d2[:, 1:] - (V[T[:, 2]] - V[T[:, 0]]) * d1[:, 1:]) * s
    tg /= np.linalg.norm(tg, axis=1, keepdims=True) + 1e-15
    Tn = np.zeros_like(N)
    np.add.at(Tn, cid, (tg[:, None] * ang[..., None]).reshape(-1, 3))
    Tn -= N * (Tn * N).sum(1, keepdims=True)
    Tn /= np.linalg.norm(Tn, axis=1, keepdims=True) + 1e-12
    # image rows run down, green points up; turned pieces of the sheet flip it
    hand = np.sign(det)
    return N[cid].reshape(-1, 3, 3), Tn[cid].reshape(-1, 3, 3), -hand, cid.reshape(-1, 3)


# ---------------------------------------------------------------- the hero
class Hero:
    def __init__(self, name, man, look, skins, parts, budget=19600, glows=()):
        self.name, self.man, self.look, self.skins, self.parts, self.budget, self.glows = name, man, look, skins, parts, budget, glows


def bent(X, closed):
    """curvature of a sheet on two scales, above 0 on ridges of the outer side"""
    from scipy.ndimage import gaussian_filter
    out = []
    return out


def build(hero, fast=False):
    t0 = time.time()
    say = lambda *a: print("  %5.1fs" % (time.time() - t0), *a, flush=True)
    parts = hero.parts
    share = 1.0
    group = [getattr(p, "group", "") for p in parts]
    for go in range(7):
        low = [light(p, share) for p in parts]
        say("meshes", sum(len(l[1]) * (2 if p.twin else 1) for l, p in zip(low, parts)))
        # what nobody can see is thrown away
        Vs, Ts, tag, n = [], [], [], 0
        for i, (l, p) in enumerate(zip(low, parts)):
            for side in range(2 if p.twin else 1):
                V, T = (l[0], l[1]) if side == 0 else mirror(l[0], l[1])
                Vs.append(V)
                Ts.append(T + n)
                tag.append((i, side, len(T)))
                n += len(V)
        AV, AT = np.concatenate(Vs), np.concatenate(Ts)
        # pieces that come and go never hide the rest of the hero
        of = np.repeat([group[i] for i, _, _ in tag], [m for _, _, m in tag])
        vis = np.zeros(len(AT), bool)
        for g in sorted(set(group)):
            w = of == g
            vis[w] = seen(AV, AT[w], Caster(AV, AT[(of == g) | (of == "")]))
        keep, k = [None] * len(parts), 0
        for i, side, m in tag:
            v = vis[k:k + m]
            keep[i] = v if keep[i] is None else (keep[i] | v)
            k += m
        items, total = [], 0
        for i, p in enumerate(parts):
            V, T, uv, side = low[i]
            q = tidy(V, T, keep[i]) if not p.keep else np.ones(len(T), bool)
            total += q.sum() * (2 if p.twin else 1)
            if uv is not None:
                s = p.sheet
                st = np.stack([np.interp(uv[..., 0], np.linspace(0, 1, len(s.su)), s.su), np.interp(uv[..., 1], np.linspace(0, 1, len(s.sv)), s.sv)], -1)
                low[i] = (V, T[q], uv[q], side[q])
                items.append((V, T[q], (st[q], side[q]), p.size))
            else:
                low[i] = (V, T[q], None, None)
                items.append((V, T[q], None, p.size))
        if total <= hero.budget:
            break
        say("too heavy:", total)
        share *= (hero.budget / total) ** 1.35 * 0.985
    say("seen", sum(len(l[1]) * (2 if p.twin else 1) for l, p in zip(low, parts)), "triangles")
    # sheets bring their own pattern: the front, the back at half size, the hem as a strip
    jobs, back = [], []
    for i, (V, T, uv, size) in enumerate(items):
        if len(T) == 0:
            continue
        if uv is None:
            jobs.append((V, T, None, size))
            back.append((i, np.arange(len(T))))
        else:
            st, side = uv
            for s, k in ((1, 1.0), (-1, parts[i].back), (0, None)):
                w = np.flatnonzero(side == s)
                if len(w) == 0:
                    continue
                if s == 0:
                    jobs.append((V, T[w], None, size * 0.6))
                else:
                    jobs.append((V, T[w], st[w] * ([1, 1] if s == 1 else [-1, 1]), size * k))
                back.append((i, w))
    jobs = [j for j in jobs]
    if '--say' in sys.argv:
        import pickle
        pickle.dump(jobs, open(CACHE_ + '/jobs.pkl', 'wb'))
    puv, dens = unwrap(jobs)
    # one big mesh of corners
    P3, UV, TP, TI, CU, SD = [], [], [], [], [], []
    for (V, T, _, _), (i, w), u in zip(jobs, back, puv):
        P3.append(V[T])
        UV.append(u)
        TP.append(np.full(len(T), i))
        l = low[i]
        CU.append(l[2][w] if l[2] is not None else np.zeros((len(T), 3, 2)))
        SD.append(l[3][w] if l[3] is not None else np.zeros(len(T)))
    P3, UV, TP, CU, SD = (np.concatenate(x) for x in (P3, UV, TP, CU, SD))
    say("sheet of", len(P3), "triangles")
    FV, FT = P3.reshape(-1, 3), np.arange(len(P3) * 3).reshape(-1, 3)
    N, Tn, hand, cid = np.zeros_like(P3), np.zeros_like(P3), np.zeros(len(P3)), np.zeros((len(P3), 3), int)
    m = 0
    for i in range(len(parts)):
        w = TP == i
        if w.any():
            a, b, c, d = shading(FV, FT[w], UV[w])
            N[w], Tn[w], hand[w], cid[w] = a, b, c, d + m
            m = cid[w].max() + 1
    # texels
    tri = np.full((SIZE, SIZE), -1, np.int64)
    _raster(UV, SIZE, tri)
    from scipy.ndimage import distance_transform_edt
    d, (iy, ix) = distance_transform_edt(tri < 0, return_indices=True)
    full = np.where(d <= 3.2, tri[iy, ix], -1)
    ys, xs = np.nonzero(full >= 0)
    ti = full[ys, xs]
    bc = bary(UV[ti], xs + 0.5, ys + 0.5)
    inside = tri[ys, xs] >= 0
    bs = np.clip(bc, 0, 1)
    bs /= bs.sum(1, keepdims=True)
    lerp = lambda A, b=bc: (A[ti] * b[..., None]).sum(1)
    P = lerp(P3).astype(F)
    n = lerp(N, bs)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    t = lerp(Tn, bs)
    t -= n * (t * n).sum(1, keepdims=True)
    t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-12
    b = np.cross(n, t) * hand[ti][:, None]
    X = len(P)
    say("texels", X)
    G, mat_, edge, cav, flow, loc, blush = n.copy(), np.zeros(X, int), np.zeros(X), np.zeros(X), np.zeros((X, 3)), P.copy(), np.zeros(X)
    flow[:, 1] = 1
    eye, cuv, S0 = np.zeros((X, 3)), np.zeros((X, 2)), P.copy()
    for i, p in enumerate(parts):
        w = np.flatnonzero(TP[ti] == i)
        if len(w) == 0:
            continue
        q = P[w]
        if p.sheet is not None:
            s, uv = p.sheet, (CU[ti[w]] * bc[w][..., None]).sum(1)
            sd = SD[ti[w]]
            nn = s.look(s.N, uv[:, 0], uv[:, 1])
            nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-12
            sg = np.where(sd >= 0, 1.0, -1.0)
            g = nn * sg[:, None]
            hem = sd == 0
            g[hem] = n[w][hem]
            G[w] = g
            if not hasattr(s, "K1"):
                from scipy.ndimage import gaussian_filter, map_coordinates
                Y = s.Y
                a_, b_ = np.gradient(s.su)[:, None, None], np.gradient(s.sv)[None, :, None]
                lap = np.gradient(np.gradient(Y, axis=0) / a_, axis=0) / a_ + np.gradient(np.gradient(Y, axis=1) / b_, axis=1) / b_
                k1 = -(lap * s.N).sum(-1)
                s.K1, s.K2 = gaussian_filter(k1, 1.2)[..., None], gaussian_filter(k1, 4)[..., None]
            k = (s.look(s.K1, uv[:, 0], uv[:, 1])[:, 0] * 0.6 + s.look(s.K2, uv[:, 0], uv[:, 1])[:, 0]) * sg
            wide = np.interp(uv[:, 1], np.linspace(0, 1, len(s.sv)), s.sv)
            rim = np.minimum(wide, s.sv[-1] - wide)
            edge[w] = np.clip(k * 0.075, 0, 1) + 0.8 * np.exp(-rim / 0.02)
            cav[w] = np.clip(-k * 0.085, 0, 1)
            mat_[w] = s.paint(uv[:, 0], uv[:, 1], sd >= 0)
            cuv[w] = np.stack([np.interp(uv[:, 0], np.linspace(0, 1, len(s.su)), s.su), wide], 1)
            fl = s.look(np.gradient(s.Y, axis=1), uv[:, 0], uv[:, 1])
            flow[w] = -fl / (np.linalg.norm(fl, axis=1, keepdims=True) + 1e-9)
            continue
        q = snap(p.solid, q.copy(), 2, 0.005, 0.05)
        S0[w] = q
        G[w] = grad(p.solid, q, 0.0055)
        mat_[w] = p.solid.dm(q)[1]
        for e, a, c in ((0.014, 0.62, 0.8), (0.045, 0.5, 0.75)):
            L = -4 * p.solid(q)
            for v in TETRA:
                L = L + p.solid(q + v * F(e))
            L = L * 1.5 / e
            edge[w] = np.maximum(edge[w], np.clip((L - 0.18) * a, 0, 1))
            cav[w] = np.maximum(cav[w], np.clip((-L - 0.12) * c, 0, 1))
        if p.frame is not None:
            loc[w] = (q - p.frame[:3, 3]) @ p.frame[:3, :3]
        else:
            loc[w] = q
        if p.flow is not None:
            f = p.flow(q)
            f = f - G[w] * (f * G[w]).sum(1, keepdims=True)
            flow[w] = f / (np.linalg.norm(f, axis=1, keepdims=True) + 1e-9)
            if p.frame is not None:
                flow[w] = flow[w] @ p.frame[:3, :3]
        if p.eye is not None:
            eye[w] = p.eye(q)
        if p.blush is not None:
            blush[w] = p.blush(q)
    G = np.where((G * n).sum(1, keepdims=True) < 0.05, n, G)
    say("surfaces")
    # light that reaches every point, at half resolution
    half_ = np.zeros((SIZE, SIZE), bool)
    half_[::2, ::2] = True
    sel = half_[ys, xs]
    o, gn = S0[sel].astype(float), G[sel]
    kr = 12 if fast else 36
    D_ = hemi(gn, kr, 5)
    acc = np.zeros(len(o))
    # the finished mesh is what throws shadows
    texel = np.array(group)[TP[ti[sel]]]
    for g in sorted(set(group)):
        MV = []
        for i, p in enumerate(parts):
            w = TP == i
            if not w.any() or group[i] not in ("", g):
                continue
            MV.append(P3[w].reshape(-1, 3))
            if p.twin:
                MV.append(P3[w][:, ::-1].reshape(-1, 3) * [-1, 1, 1])
        MV = np.concatenate(MV)
        cast = Caster(MV, np.arange(len(MV)).reshape(-1, 3))
        w = np.flatnonzero(texel == g)
        for q in range(kr):
            r = cast.dist(o[w] + gn[w] * 0.022, D_[q][w])
            acc[w] += np.clip(r / 0.9, 0, 1) ** 0.7
    A = np.full((SIZE, SIZE), np.nan)
    A[ys[sel], xs[sel]] = acc / kr
    ok = ~np.isnan(A[::2, ::2])
    a = np.where(ok, A[::2, ::2], 0)
    from scipy.ndimage import gaussian_filter, zoom
    a, wgt = gaussian_filter(a, 0.8), gaussian_filter(ok.astype(float), 0.8)
    a = np.where(wgt > 0.02, a / np.maximum(wgt, 0.02), 1)
    ao = np.repeat(np.repeat(a, 2, 0), 2, 1)
    ao = gaussian_filter(ao, 0.7)[ys, xs]
    say("light")
    c = M.Ctx(P=loc.astype(F), W=S0, n=G, edge=np.clip(edge, 0, 1), cav=np.clip(cav + 0.45 * np.clip(0.45 - ao, 0, 1), 0, 1), ao=ao, flow=flow.astype(F), uv=None, eye=eye, blush=blush, N=X)
    sheetmask = np.isin(TP[ti], [i for i, p in enumerate(parts) if p.sheet is not None])
    # sheets weave along their own pattern
    c.uv = np.where(sheetmask[:, None], cuv, loc[:, [0, 1]] + loc[:, [2, 2]] * [1, 0])
    maps = []
    for k, pal in enumerate(hero.skins):
        K, R, Me, H = M.cook(c, mat_, {q: M.lin(v) for q, v in pal.items()}, hero.look)
        maps.append(K)
    say("colours")
    shade = 0.30 + 0.70 * np.clip(ao * 1.25, 0, 1)
    # fine relief: slope of the height over the sheet
    Hm = np.zeros((SIZE, SIZE))
    Hm[ys, xs] = H
    dx = (np.roll(Hm, -1, 1) - np.roll(Hm, 1, 1)) / 2
    dy = (np.roll(Hm, -1, 0) - np.roll(Hm, 1, 0)) / 2
    has = np.zeros((SIZE, SIZE), bool)
    has[ys, xs] = True
    good = has & np.roll(has, 1, 0) & np.roll(has, -1, 0) & np.roll(has, 1, 1) & np.roll(has, -1, 1)
    scale = np.zeros(len(P3))
    e1, e2 = P3[:, 1] - P3[:, 0], P3[:, 2] - P3[:, 0]
    scale = np.sqrt(np.abs(cross2(UV[:, 1] - UV[:, 0], UV[:, 2] - UV[:, 0])) / (np.linalg.norm(np.cross(e1, e2), axis=1) + 1e-12))
    sc = np.minimum(scale[ti], dens * 1.6)
    hx, hy = np.where(good, dx, 0)[ys, xs] * sc, np.where(good, dy, 0)[ys, xs] * sc
    x, y, z = (G * t).sum(1), (G * b).sum(1), np.maximum((G * n).sum(1), 0.15)
    x, y = x / z - np.clip(hx, -1.2, 1.2), y / z + np.clip(hy, -1.2, 1.2)
    nm = np.stack([x, y, np.ones(X)], 1)
    nm /= np.linalg.norm(nm, axis=1, keepdims=True)

    def image(v, fill):
        v = np.asarray(v)
        im = np.tile(np.asarray(fill, float), (SIZE, SIZE, 1)) if v.ndim == 2 else np.full((SIZE, SIZE), float(fill))
        im[ys, xs] = v
        return np.clip(im * 255 + 0.5, 0, 255).astype(np.uint8)
    os.makedirs(OUT, exist_ok=True)
    from PIL import Image
    save = lambda im, k: Image.fromarray(im).save(f"{OUT}/{hero.name}_{k}.png")
    for k, K in enumerate(maps):
        save(image(np.clip(K * shade[:, None], 0, 1) ** (1 / 2.2), np.clip(K.mean(0), 0, 1) ** (1 / 2.2)), f"color{k + 1}")
    save(image(nm * 0.5 + 0.5, (0.5, 0.5, 1.0)), "normal")
    save(image(R, 0.8), "rough")
    save(image(Me, 0), "metal")
    save(image((mat_ == GLOW).astype(float), 0), "glow")
    say("maps saved")
    # corners that agree in place, normal and texture become one vertex
    out = export(hero, P3, UV, N, Tn, TP, cid)
    for g in sorted(set(group) - {""}):
        export(hero, P3, UV, N, Tn, TP, cid, g)
    say("done:", len(out["V"]), "vertices", len(out["T"]), "triangles")
    return out


def weights(p, P, left=False):
    s = p.skin
    Q = P * [-1, 1, 1] if left else P
    w = {s: np.ones(len(P))} if isinstance(s, str) else s(Q.astype(F))
    if left:
        w = {(k[:-1] + "L" if k.endswith("R") else k[:-1] + "R" if k.endswith("L") else k): v for k, v in w.items()}
    return w


BONES = B.BONES + ["WeapR", "WeapL"]


def export(hero, P3, UV, N, Tn, TP, cid, group=""):
    V, T, U, NN, W = [], [], [], [], []
    n = 0
    for i, p in enumerate(hero.parts):
        w = TP == i
        if not w.any() or getattr(p, "group", "") != group:
            continue
        c = cid[w].ravel()
        _, first, inv = np.unique(c, return_index=True, return_inverse=True)
        inv = inv.reshape(-1, 3)
        v, u, nn = P3[w].reshape(-1, 3)[first], UV[w].reshape(-1, 2)[first] / SIZE, N[w].reshape(-1, 3)[first]
        for side in range(2 if p.twin else 1):
            vv = v if side == 0 else v * [-1, 1, 1]
            ws = np.zeros((len(vv), len(BONES)))
            for k, q in weights(p, vv, side == 1).items():
                ws[:, BONES.index(k)] += q
            top = np.argsort(-ws, 1)[:, 4:]
            np.put_along_axis(ws, top, 0, 1)
            ws /= ws.sum(1, keepdims=True) + 1e-12
            V.append(vv)
            U.append(u)
            NN.append(nn if side == 0 else nn * [-1, 1, 1])
            T.append((inv if side == 0 else inv[:, ::-1]) + n)
            W.append(ws)
            n += len(vv)
    out = dict(V=np.concatenate(V).astype(F), T=np.concatenate(T).astype(np.int32), UV=np.concatenate(U).astype(F), N=np.concatenate(NN).astype(F), W=np.concatenate(W).astype(F))
    K = dict(hero.man.K)
    K["WeapR"], K["WeapL"] = K["HandR"], K["HandL"]
    out["K"] = np.stack([K[b] for b in BONES])
    np.savez_compressed(f"{OUT}/{hero.name}{group and '_' + group}.npz", **out)
    return out


if __name__ == "__main__":
    import heroes
    for name in [a for a in sys.argv[1:] if not a.startswith("-")]:
        print(name)
        build(heroes.make(name), "--fast" in sys.argv)
