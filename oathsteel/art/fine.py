"""The heroes in full detail, for the ULTRA picture: each one is three meshes (Upper, Lower, Weapon) with a sheet of
its own, three times the triangles and nine times the texels of the single mesh of build.py.

    python fine.py Bellwarden [--fast] [--page=Upper]     writes out/<hero>_<page>.npz and the maps next to it
    ... --keep, later --again: paints the same sheets again with changed recipes"""
import math
import os
import sys
import time
import numpy as np
import build as BB
import mat as M
from build import Caster, hemi, light, mirror, seen, tidy, bary, shading, weights, cross2, _raster, BONES, TETRA
from kit import *

OUT = BB.OUT
FINE["on"] = True
PAGES = ("Upper", "Lower", "Weapon")
SIZE = dict(Upper=2048, Lower=2048, Weapon=1024)
BUDGET = 19700  # triangles of one mesh; the engine takes 20000
MOST = 6.0  # no part gets more than this many times its plain share


def area(V, T):
    return np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1).sum() / 2


def divide(parts, low):
    """weapons get a sheet of their own; everything else is cut by height into two halves that need the same room"""
    page, rest = [None] * len(parts), []
    for i, p in enumerate(parts):
        if p.name.startswith("weapon") or getattr(p, "group", ""):
            page[i] = "Weapon"
        else:
            V, T = low[i][0], low[i][1]
            rest.append((-(V[T].mean((0, 1))[1]), i, area(V, T) * p.size ** 2 * (0.7 if p.sheet is not None else 1)))
    rest.sort()
    total, so_far = sum(r[2] for r in rest), 0
    for _, i, a in rest:
        page[i] = "Upper" if so_far + a / 2 < total / 2 else "Lower"
        so_far += a
    return page


def build(hero, fast=False):
    t0 = time.time()
    say = lambda *a: print("  %5.1fs" % (time.time() - t0), *a, flush=True)
    parts = hero.parts
    group = [getattr(p, "group", "") for p in parts]
    page = divide(parts, [light(p, 1.0) for p in parts])
    share = {}
    for g in PAGES:
        n = sum(p.tris * (2 if p.twin else 1) for p, q in zip(parts, page) if q == g)
        share[g] = min(BUDGET * 1.2 / max(n, 1), MOST)
    low, done = [None] * len(parts), set()
    for go in range(9):
        for i, p in enumerate(parts):
            if page[i] not in done:
                low[i] = light(p, share[page[i]])
        Vs, Ts, tag, n = [], [], [], 0
        for i, (l, p) in enumerate(zip(low, parts)):
            for side in range(2 if p.twin else 1):
                V, T = (l[0], l[1]) if side == 0 else mirror(l[0], l[1])
                Vs.append(V)
                Ts.append(T + n)
                tag.append((i, side, len(T)))
                n += len(V)
        AV, AT = np.concatenate(Vs), np.concatenate(Ts)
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
        items, total, cut = [None] * len(parts), dict.fromkeys(PAGES, 0), [None] * len(parts)
        for i, p in enumerate(parts):
            V, T, uv, side = low[i]
            q = tidy(V, T, keep[i]) if not p.keep else np.ones(len(T), bool)
            total[page[i]] += q.sum() * (2 if p.twin else 1)
            if uv is not None:
                s = p.sheet
                st = np.stack([np.interp(uv[..., 0], np.linspace(0, 1, len(s.su)), s.su), np.interp(uv[..., 1], np.linspace(0, 1, len(s.sv)), s.sv)], -1)
                cut[i] = (V, T[q], uv[q], side[q])
                items[i] = (V, T[q], (st[q], side[q]), p.size)
            else:
                cut[i] = (V, T[q], None, None)
                items[i] = (V, T[q], None, p.size)
        heavy = [g for g in PAGES if total[g] > BUDGET]
        thin = [g for g in PAGES if total[g] < BUDGET * 0.86 and share[g] < MOST and go < 3]
        say("triangles", {g: int(v) for g, v in total.items()}, "again: " + " ".join(heavy + thin) if heavy or thin else "")
        if not heavy and not thin:
            break
        for g in heavy + thin:
            share[g] = min(min(share[g], MOST) * (BUDGET / total[g]) ** (1.25 if g in heavy else 0.95) * 0.97, MOST)
        done = {g for g in PAGES if g not in heavy and g not in thin}
    low = cut
    # everything that is seen throws shade, whatever sheet it is painted on
    shade = {}
    for g in sorted(set(group)):
        MV = []
        for i, p in enumerate(parts):
            if len(low[i][1]) and group[i] in ("", g):
                P3 = low[i][0][low[i][1]]
                MV.append(P3.reshape(-1, 3))
                if p.twin:
                    MV.append(P3[:, ::-1].reshape(-1, 3) * [-1, 1, 1])
        MV = np.concatenate(MV)
        shade[g] = Caster(MV, np.arange(len(MV)).reshape(-1, 3))
    only = [a[7:] for a in sys.argv if a.startswith("--page=")]
    for g in only or PAGES:
        bake(hero, g, [i for i in range(len(parts)) if page[i] == g and len(low[i][1])], low, items, group, shade, say, fast)
    say("done")


def bake(hero, name, mine, low, items, group, shade_of, say, fast):
    """paints one sheet and writes its mesh"""
    from scipy.ndimage import distance_transform_edt, gaussian_filter
    parts, N_ = hero.parts, SIZE[name]
    BB.SIZE = N_
    jobs, back = [], []
    for i in mine:
        V, T, uv, size = items[i]
        if uv is None:
            jobs.append((V, T, None, size))
            back.append((i, np.arange(len(T))))
        else:
            st, side = uv
            for s, k in ((1, 1.0), (-1, parts[i].back), (0, None)):
                w = np.flatnonzero(side == s)
                if len(w) == 0:
                    continue
                jobs.append((V, T[w], None, size * 0.6) if s == 0 else (V, T[w], st[w] * ([1, 1] if s == 1 else [-1, 1]), size * k))
                back.append((i, w))
    puv, dens = BB.unwrap(jobs)
    P3, UV, TP, TI, CU, SD = [], [], [], [], [], []
    for (V, T, _, _), (i, w), u in zip(jobs, back, puv):
        P3.append(V[T])
        UV.append(u)
        TP.append(np.full(len(T), i))
        l = low[i]
        CU.append(l[2][w] if l[2] is not None else np.zeros((len(T), 3, 2)))
        SD.append(l[3][w] if l[3] is not None else np.zeros(len(T)))
    P3, UV, TP, CU, SD = (np.concatenate(x) for x in (P3, UV, TP, CU, SD))
    FV, FT = P3.reshape(-1, 3), np.arange(len(P3) * 3).reshape(-1, 3)
    N, Tn, hand, cid = np.zeros_like(P3), np.zeros_like(P3), np.zeros(len(P3)), np.zeros((len(P3), 3), int)
    m = 0
    for i in mine:
        w = TP == i
        if w.any():
            a, b, c, d = shading(FV, FT[w], UV[w])
            N[w], Tn[w], hand[w], cid[w] = a, b, c, d + m
            m = cid[w].max() + 1
    tri = np.full((N_, N_), -1, np.int64)
    _raster(UV, N_, tri)
    d, (iy, ix) = distance_transform_edt(tri < 0, return_indices=True)
    full = np.where(d <= (5.2 if N_ > 1024 else 3.2), tri[iy, ix], -1)
    ys, xs = np.nonzero(full >= 0)
    ti = full[ys, xs]
    bc = bary(UV[ti], xs + 0.5, ys + 0.5)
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
    say(name, "texels", X, "of", N_ * N_)
    G, mat_, edge, cav, flow, loc, blush = n.copy(), np.zeros(X, int), np.zeros(X), np.zeros(X), np.zeros((X, 3)), P.copy(), np.zeros(X)
    flow[:, 1] = 1
    eye, cuv, S0, lie = np.zeros((X, 3)), np.zeros((X, 2)), P.copy(), n.copy()
    for i in mine:
        p = parts[i]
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
                Y = s.Y
                a_, b_ = np.gradient(s.su)[:, None, None], np.gradient(s.sv)[None, :, None]
                lap = np.gradient(np.gradient(Y, axis=0) / a_, axis=0) / a_ + np.gradient(np.gradient(Y, axis=1) / b_, axis=1) / b_
                k1 = -(lap * s.N).sum(-1)
                s.K1, s.K2 = gaussian_filter(k1, 1.2)[..., None], gaussian_filter(k1, 4)[..., None]
            k = (s.look(s.K1, uv[:, 0], uv[:, 1])[:, 0] * 0.6 + s.look(s.K2, uv[:, 0], uv[:, 1])[:, 0]) * sg
            wide = np.interp(uv[:, 1], np.linspace(0, 1, len(s.sv)), s.sv)
            rim = np.minimum(wide, s.sv[-1] - wide)
            edge[w] = np.clip(k * 0.075, 0, 1) + 0.8 * np.exp(-rim / 0.016)
            cav[w] = np.clip(-k * 0.085, 0, 1)
            mat_[w] = s.paint(uv[:, 0], uv[:, 1], sd >= 0)
            cuv[w] = np.stack([np.interp(uv[:, 0], np.linspace(0, 1, len(s.su)), s.su), wide], 1)
            fl = s.look(np.gradient(s.Y, axis=1), uv[:, 0], uv[:, 1])
            flow[w] = -fl / (np.linalg.norm(fl, axis=1, keepdims=True) + 1e-9)
            continue
        q = snap(p.solid, q.copy(), 2, 0.004, 0.05)
        S0[w] = q
        G[w] = grad(p.solid, q, 0.0035 if p.smooth is None else 0.02)
        mat_[w] = p.solid.dm(q)[1]
        for e, a, c in ((0.007, 0.45, 0.6), (0.016, 0.62, 0.8), (0.045, 0.5, 0.75)):
            L = -4 * p.solid(q)
            for v in TETRA:
                L = L + p.solid(q + v * F(e))
            L = L * 1.5 / e
            edge[w] = np.maximum(edge[w], np.clip((L - 0.18) * a, 0, 1))
            cav[w] = np.maximum(cav[w], np.clip((-L - 0.12) * c, 0, 1))
        loc[w] = (q - p.frame[:3, 3]) @ p.frame[:3, :3] if p.frame is not None else q
        if p.flow is not None:
            f, calm = p.flow(q), grad(p.smooth or p.solid, q, 0.05)
            f = f - calm * (f * calm).sum(1, keepdims=True)
            flow[w] = f / (np.linalg.norm(f, axis=1, keepdims=True) + 1e-9)
            lie[w] = calm
            if p.frame is not None:
                flow[w], lie[w] = flow[w] @ p.frame[:3, :3], lie[w] @ p.frame[:3, :3]
        if p.eye is not None:
            eye[w] = p.eye(q)
        if p.blush is not None:
            blush[w] = p.blush(q)
    G = np.where((G * n).sum(1, keepdims=True) < 0.05, n, G)
    say(name, "surfaces")
    # light that reaches every point, on every third or fourth texel
    step_ = 4 if N_ > 1024 else 2
    grid_ = np.zeros((N_, N_), bool)
    grid_[::step_, ::step_] = True
    sel = grid_[ys, xs]
    o, gn = S0[sel].astype(float), G[sel]
    kr = 16 if fast else 48
    D_ = hemi(gn, kr, 5).astype(F)
    acc = np.zeros(len(o))
    texel = np.array(group)[TP[ti[sel]]]
    for g in sorted(set(texel)):
        w = np.flatnonzero(texel == g)
        for q in range(kr):
            r = shade_of[g].dist(o[w] + gn[w] * 0.022, D_[q][w])
            acc[w] += np.clip(r / 0.9, 0, 1) ** 0.7
    del D_
    A = np.full((N_, N_), np.nan)
    A[ys[sel], xs[sel]] = acc / kr
    a = A[::step_, ::step_]
    ok = ~np.isnan(a)
    a = np.where(ok, a, 0)
    a, wgt = gaussian_filter(a, 0.8), gaussian_filter(ok.astype(float), 0.8)
    a = np.where(wgt > 0.02, a / np.maximum(wgt, 0.02), 1)
    ao = np.repeat(np.repeat(a, step_, 0), step_, 1)
    ao = gaussian_filter(ao, 0.45 * step_)[ys, xs]
    say(name, "light")
    c = M.Ctx(P=loc.astype(F), W=S0, n=G, edge=np.clip(edge, 0, 1), cav=np.clip(cav + 0.45 * np.clip(0.45 - ao, 0, 1), 0, 1), ao=ao, flow=flow.astype(F), lie=lie.astype(F), uv=None, eye=eye, blush=blush, N=X)
    sheetmask = np.isin(TP[ti], [i for i in mine if parts[i].sheet is not None])
    c.sheet = sheetmask
    c.uv = np.where(sheetmask[:, None], cuv, loc[:, [0, 1]] + loc[:, [2, 2]] * [1, 0])
    c.hero = hero.name
    # the slope of the sheet, for the fine relief
    e1, e2 = P3[:, 1] - P3[:, 0], P3[:, 2] - P3[:, 0]
    scale = np.sqrt(np.abs(cross2(UV[:, 1] - UV[:, 0], UV[:, 2] - UV[:, 0])) / (np.linalg.norm(np.cross(e1, e2), axis=1) + 1e-12))
    sc = np.minimum(scale[ti], dens * 1.6)
    x, y, z = (G * t).sum(1), (G * b).sum(1), np.maximum((G * n).sum(1), 0.15)
    held = dict(c=c, mat_=mat_, ys=ys, xs=xs, sc=sc, x=x / z, y=y / z)
    if "--keep" in sys.argv:
        import pickle
        pickle.dump(held, open(f"{BB.CACHE_}/{hero.name}_{name}.pkl", "wb"), protocol=5)
    paint(hero, name, held)
    say(name, "painted")
    for g in sorted({group[i] for i in mine} | {""}):
        out = export(hero, name, [i for i in mine if group[i] == g], P3, UV, N, TP, cid, g)
        if out:
            say(name, g, len(out["V"]), "vertices", len(out["T"]), "triangles")


def paint(hero, name, held):
    """the colours, the shine and the fine relief of one sheet"""
    from PIL import Image
    N_ = SIZE[name]
    c, mat_, ys, xs, sc = (held[k] for k in ("c", "mat_", "ys", "xs", "sc"))
    X, ao = len(ys), c.ao
    maps = []
    for k, pal in enumerate(hero.skins):
        M.TAPE.start("read" if k else "write")
        K, R, Me, H = M.cook(c, mat_, {q: M.lin(v) for q, v in pal.items()}, hero.look)
        maps.append(K)
    # the same clothes in undyed cloth, with a mask of what a dye reaches
    plain = dict(hero.skins[0], cloth=(236, 232, 224), cloth2=hero.skins[0]["cloth2"])
    M.TAPE.start("read")
    K, R, Me, H = M.cook(c, mat_, {q: M.lin(v) for q, v in plain.items()}, hero.look)
    M.TAPE.start(None)
    dye = M.dyed(c, mat_)
    dark = 0.30 + 0.70 * np.clip(ao * 1.25, 0, 1)
    Hm = np.zeros((N_, N_), F)
    Hm[ys, xs] = H
    dx = (np.roll(Hm, -1, 1) - np.roll(Hm, 1, 1)) / 2
    dy = (np.roll(Hm, -1, 0) - np.roll(Hm, 1, 0)) / 2
    has = np.zeros((N_, N_), bool)
    has[ys, xs] = True
    good = has & np.roll(has, 1, 0) & np.roll(has, -1, 0) & np.roll(has, 1, 1) & np.roll(has, -1, 1)
    hx, hy = np.where(good, dx, 0)[ys, xs] * sc, np.where(good, dy, 0)[ys, xs] * sc
    x, y = held["x"] - np.clip(hx, -1.4, 1.4), held["y"] + np.clip(hy, -1.4, 1.4)
    nm = np.stack([x, y, np.ones(X)], 1)
    nm /= np.linalg.norm(nm, axis=1, keepdims=True)

    def image(v, fill):
        v = np.asarray(v)
        im = np.tile(np.asarray(fill, float), (N_, N_, 1)) if v.ndim == 2 else np.full((N_, N_), float(fill))
        im[ys, xs] = v
        return np.clip(im * 255 + 0.5, 0, 255).astype(np.uint8)
    os.makedirs(OUT, exist_ok=True)
    save = lambda im, k: Image.fromarray(im).save(f"{OUT}/{hero.name}_{name}_{k}.png", compress_level=2)
    srgb = lambda K: np.clip(K * dark[:, None], 0, 1) ** (1 / 2.2)
    for k, K_ in enumerate(maps):
        save(image(srgb(K_), np.clip(K_.mean(0), 0, 1) ** (1 / 2.2)), f"color{k + 1}")
    rgb = image(srgb(K), np.clip(K.mean(0), 0, 1) ** (1 / 2.2))
    save(np.dstack([rgb, image(dye, 0)]), "color4")
    save(image(nm * 0.5 + 0.5, (0.5, 0.5, 1.0)), "normal")
    save(image(R, 0.8), "rough")
    save(image(Me, 0), "metal")
    glow = image((mat_ == GLOW).astype(float), 0)
    path = f"{OUT}/{hero.name}_{name}_glow.png"
    if glow.max() > 40 and (glow > 40).sum() > 60:
        save(glow, "glow")
    elif os.path.exists(path):
        os.remove(path)


def export(hero, name, mine, P3, UV, N, TP, cid, group):
    V, T, U, NN, W = [], [], [], [], []
    n = 0
    for i in mine:
        p, w = hero.parts[i], TP == i
        if not w.any():
            continue
        _, first, inv = np.unique(cid[w].ravel(), return_index=True, return_inverse=True)
        inv = inv.reshape(-1, 3)
        v, u, nn = P3[w].reshape(-1, 3)[first], UV[w].reshape(-1, 2)[first] / SIZE[name], N[w].reshape(-1, 3)[first]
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
    if not V:
        return None
    out = dict(V=np.concatenate(V).astype(F), T=np.concatenate(T).astype(np.int32), UV=np.concatenate(U).astype(F), N=np.concatenate(NN).astype(F), W=np.concatenate(W).astype(F))
    K = dict(hero.man.K)
    K["WeapR"], K["WeapL"] = K["HandR"], K["HandL"]
    out["K"] = np.stack([K[b] for b in BONES])
    np.savez_compressed(f"{OUT}/{hero.name}_{name}{group and '_' + group}.npz", **out)
    return out


if __name__ == "__main__":
    import heroes
    for h in [a for a in sys.argv[1:] if not a.startswith("-")]:
        print(h, flush=True)
        if "--again" in sys.argv:  # only the paint, from what --keep left
            import pickle
            hero = heroes.make(h)
            for g in [a[7:] for a in sys.argv if a.startswith("--page=")] or PAGES:
                paint(hero, g, pickle.load(open(f"{BB.CACHE_}/{h}_{g}.pkl", "rb")))
        else:
            build(heroes.make(h), "--fast" in sys.argv)
