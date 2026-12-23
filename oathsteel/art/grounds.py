"""The buildings and plants of Frosthold and the Moon Garden, one mesh each, all with the sheet of craft.py.

    python grounds.py [Piece ...]        writes out/grounds.npz and out/grounds.json; with names it makes only those anew

Shared/Maps.luau says where they stand and how large they are, Client/Grounds.luau puts them there. Every piece stands
on y = 0; +Z of a wall looks into the field. Corners carry a tint: one of the HUES and how much light reaches them."""
import json
import math
import os
import sys
import numpy as np
from arena import Soup, join, unit, smooth, block, loft, ring, sweep, rock, boxuv, tile, turn, shade, weld, GROUND, OUT
from craft import PITCH

HUES = [[1, 1, 1], [0.86, 0.16, 0.12], [1.0, 0.66, 0.74], [0.92, 0.42, 0.52], [0.26, 0.40, 0.31], [1.0, 0.93, 0.80], [0.46, 0.35, 0.29], [0.90, 0.95, 1.05]]
PLAIN, RED, PINK, ROSE, GREEN, CREAM, BARK, COLD = range(8)
WHERE = dict(timber=(0, 0), tiles=(0.5, 0), stone=(0, 0.5), soft=(0.5, 0.5))
EDGE = 5 / 512  # kept clear of the neighbour on the sheet
R = np.random.default_rng(77)


# ---------------------------------------------------------------- the sheet
def on(s, what, c=1.0, h=PLAIN, free=True):
    """puts loose triangles on one material. free: every connected stone finds its own spot; otherwise U is 0..1 already"""
    u = s.U.copy()
    if free:
        u = u - u.reshape(-1, 2).min(0)
        size = u.reshape(-1, 2).max(0)
        u = u / np.maximum(size / 0.995, 1)
        u = u + R.random(2) * np.maximum(1 - np.minimum(size, 0.995), 0)
    assert u.min() > -1e-6 and u.max() < 1 + 1e-6, (what, u.min(), u.max())
    u = np.asarray(WHERE[what]) + (EDGE + u * (1 - 2 * EDGE)) / 2
    return Soup(s.P, s.N, u, s.C * c, h)


def bend(s, fn):
    """moves points by fn(P) and finds the normals again"""
    P = fn(s.P.reshape(-1, 3)).reshape(s.P.shape)
    return Soup(P, smooth(P, 40), s.U, s.C, s.H)


def quad(a, b, c, d, out, uv=None, nu=1, nv=1):
    """a flat field a-b-c-d that looks towards out, cut into nu x nv pieces so that shade can lie on it"""
    a, b, c, d = (np.asarray(p, float) for p in (a, b, c, d))
    f = lambda s, t: (a * (1 - s) + b * s) * (1 - t) + (d * (1 - s) + c * s) * t
    lu, lv = np.linalg.norm(b - a) / 10, np.linalg.norm(d - a) / 10
    P, U = [], []
    for i in range(nu):
        for j in range(nv):
            q = [(i / nu, j / nv), ((i + 1) / nu, j / nv), ((i + 1) / nu, (j + 1) / nv), (i / nu, (j + 1) / nv)]
            for t in ((0, 1, 2), (0, 2, 3)):
                P.append([f(*q[k]) for k in t]), U.append([[q[k][0] * lu, q[k][1] * lv] for k in t])
    P, U = np.array(P), np.array(U)
    n = unit(np.cross(P[0, 1] - P[0, 0], P[0, 2] - P[0, 0]))
    if n @ np.asarray(out, float) < 0:
        P, U, n = P[:, ::-1], U[:, ::-1], -n
    return Soup(P, np.broadcast_to(n, P.shape).copy(), U)


def beam(L, w, t, what="timber", c=None, h=PLAIN, e=0.05, chip=0.0, back=True):
    """a squared timber along x: length, height (y), thickness (z)"""
    s = block(L / 2, w / 2, t / 2, R, e, chip, back, 0)
    return on(s, what, R.uniform(0.66, 0.92) if c is None else c, h)


def stave(x0, x1, y0, yl, yr, t=0.3, c=None, h=PLAIN):
    """an upright board whose top follows the roof; its face looks to +Z at z = 0"""
    g = 0.035
    x0, x1 = x0 + g, x1 - g
    f = [(x0, y0, 0), (x1, y0, 0), (x1, yr, 0), (x0, yl, 0)]
    k = [(x, y, -t) for x, y, _ in f]
    s = join(quad(*f, (0, 0, 1)), quad(f[1], k[1], k[2], f[2], (1, 0, 0)), quad(f[0], k[0], k[3], f[3], (-1, 0, 0)), quad(f[3], f[2], k[2], k[3], (0, 1, 0)))
    s.U = s.U[..., ::-1]  # the grain runs up
    return on(s, "timber", R.uniform(0.58, 0.90) if c is None else c, h)


def log(L, r, sides=8, point=0.0, c=None, wob=0.06, ends=True):
    """a trunk along y from 0 to L; point: length of the sharpened end"""
    a0 = R.uniform(0, 6)
    lob = 1 + R.uniform(-0.07, 0.07, sides)
    ys = [0, L * 0.35, L * 0.7, L - point] + ([L] if point else [])
    rows = []
    for i, y in enumerate(ys):
        k = 1 - 0.10 * y / L
        if point and i == len(ys) - 1:
            k = 0.10
        q = ring(r * k, y, sides, a0)
        q[:, [0, 2]] = q[:, [0, 2]] * lob[:, None] + R.uniform(-wob, wob, 2) * (0 < i < len(ys) - 1)
        rows.append(q)
    s = loft(rows, None, True, 50, caps=(ends, ends and not point))
    U = s.U[..., ::-1].copy()
    g = on(Soup(s.P, s.N, np.clip(U, 0, None), 1, 0), "timber", R.uniform(0.55, 0.85) if c is None else c)
    n = len(ys) - 1
    if point:  # fresh wood where the axe went
        top = g.P[..., 1].min(1) > L - point - 0.01
        g.C[top] *= 1.5
    if ends:
        lid = np.abs(g.N[:, 0, 1]) > 0.95
        g.C[lid] *= 1.35
    return g


def blanket(P, thick=0.55, rough=0.16, c=1.0, h=PLAIN, drop=0.35):
    """snow on a field of points (rows x columns x 3, y up): a soft skin with a thick rounded edge all round"""
    P = np.asarray(P, float)
    m, n = P.shape[:2]
    i, j = np.meshgrid(np.arange(m), np.arange(n), indexing="ij")
    rim = np.minimum(np.minimum(i, m - 1 - i), np.minimum(j, n - 1 - j))
    up = np.where(rim == 0, 0.0, np.where(rim == 1, 0.8, 1.0)) * thick * R.uniform(0.75, 1.25, (m, n)) + (rim > 0) * R.uniform(-rough, rough, (m, n))
    Q = P.copy()
    Q[..., 1] += up - (rim == 0) * drop * R.uniform(0.3, 1.2, (m, n))
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q[:, n // 2], axis=0), axis=1))]) / 10
    e = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q[m // 2], axis=0), axis=1))]) / 10
    U = np.stack(np.broadcast_arrays(e[None, :], d[:, None]), -1)
    s = loft(Q, None, False, 70, U=U)
    if s.N[..., 1].mean() < 0:
        s = Soup(s.P[:, ::-1], -s.N[:, ::-1], s.U[:, ::-1], s.C, s.H)
    s.U = s.U % 1.0 if s.U.max() <= 1 else s.U / np.maximum(s.U.reshape(-1, 2).max(0), 1)
    return on(s, "soft", c, h, free=False)


def cone(r, y0, y1, n=6, what="soft", c=1.0, h=PLAIN):
    s = loft([ring(r, y0, n, R.uniform(0, 6)), ring(r * 0.12, y1, n)], None, True, 60)
    return on(s, what, c, h)


def icicles(x0, x1, y, z, n):
    out = []
    for _ in range(n):
        L = R.uniform(0.4, 1.7)
        out.append(cone(0.11 + L * 0.05, 0, -L, 5, "soft", 1.0, COLD).at(R.uniform(x0, x1), y, z))
    return join(*out)


# ---------------------------------------------------------------- Frosthold
def palisade():
    out = []
    for i in range(6):
        L = 12.2 + R.uniform(-0.9, 0.9)
        out.append(log(L, R.uniform(0.74, 0.84), 8, 1.7, ends=False).at(-4 + (i + 0.5) * 8 / 6, -0.6, R.uniform(-0.1, 0.1), rx=R.uniform(-1.5, 1.5), rz=R.uniform(-1.5, 1.5)))
        out.append(rock(R, 0.62, 0.34, 0.1, 1).at(-4 + (i + 0.5) * 8 / 6, 0.12, 0.72))
        out[-1] = on(out[-1], "soft", 1.0)
    for y in (3.1, 8.6):
        out.append(log(8.02, 0.30, 7, 0, 0.62, 0.03, False).at(4.01, y, 0.82, rz=90))
        # rope around the rail and every second trunk
        for i in (0, 2, 4):
            x = -4 + (i + 0.5) * 8 / 6
            for k in (-0.13, 0.13):
                q = [(x + 0.42 * math.cos(t) * 0.4 + k, y + 0.42 * math.sin(t), 0.82 + 0.40 * math.cos(t)) for t in np.linspace(0, 2 * math.pi, 9)[:-1]]
                r = 0.07
                out.append(on(sweep(q, [(-r, -r), (r, -r), (r, r), (-r, r)][::-1], None, True, up=(1, 0, 0)), "soft", 0.62, CREAM))
        w = np.linspace(-4, 4, 9)
        out.append(blanket([[(x, y + 0.24, z) for x in w] for z in (0.58, 0.72, 0.92, 1.06)], 0.16, 0.04, drop=0.06))
    return join(*out)


def shield(r, h):
    """a round shield, its face to +Z"""
    P = [(0.01, 0.34), (0.26, 0.30), (0.30, 0.16), (0.7, 0.13), (1.0, 0.04), (1.0, -0.06)]
    s = loft([ring(q * r, y, 14) for q, y in P], None, True, 35).at(rx=90)
    out = [on(s, "timber", 0.95, h)]
    d = np.hypot(out[0].P[..., 0], out[0].P[..., 1]).max(1)
    out[0].H[d < 0.32 * r], out[0].H[d > 0.98 * r] = PLAIN, PLAIN
    out[0].C[d < 0.32 * r] *= 0.45
    return out[0]


def house(hx, hz, high, seed):
    """a hall with a steep roof under snow; the ridge runs along z, the gables look to both ends"""
    global R
    R = np.random.default_rng(seed)
    out = []
    wall, ridge = high * 0.36, high * 0.90
    wx, wz = hx - 1.4, hz - 1.6  # the walls stand back under the roof
    roof = lambda x: ridge - (ridge - wall) * (abs(x) / wx)
    # a foot of field stones
    for k in (-1, 1):
        for a, b, turn_ in ((wx, wz, 0), (wz, wx, 90)):
            x = -a - 0.4
            while x < a + 0.4:
                w = min(R.uniform(2.0, 3.6), a + 0.4 - x + 0.01)
                if w > 0.5:
                    s = on(block(w / 2 - 0.03, 0.85, 0.75, R, 0.16, 0.25, False, 0), "stone", R.uniform(0.7, 1.0))
                    out.append(s.at(x + w / 2, 0.55, b + 0.15).at(ry=turn_ + (180 if k < 0 else 0)))
                x += w
    # staves on the long sides and up to the roof at the ends
    n = round(2 * wz / 1.15)
    for i in range(n):
        x = -wz + i * 2 * wz / n
        for k in (-1, 1):
            out.append(stave(x, x + 2 * wz / n, 1.0, wall + 0.5, wall + 0.5).at(0, 0, wx).at(ry=90 * k))
    n = 2 * round(wx / 1.15)
    for i in range(n):
        x = -wx + i * 2 * wx / n
        x1 = x + 2 * wx / n
        for k in (-1, 1):
            if abs(x + x1) / 2 > 2.3:
                out.append(stave(x, x1, 1.0, roof(x), roof(x1)).at(0, 0, wz).at(ry=90 - 90 * k))
            else:
                out.append(stave(x, x1, 8.4, roof(x), roof(x1)).at(0, 0, wz).at(ry=90 - 90 * k))
    for a in (0, 180):
        # posts at the corners and beside the door, beams across, the door itself with iron bands
        for x in (-wx, wx, -2.7, 2.7):
            big = abs(x) > 3
            out.append(log((wall if big else 8.6) - 0.4, 0.72 if big else 0.5, 8, 0, 0.62, 0.04).at(x, 0.8, wz + 0.1).at(ry=a))
        out.append(beam(2 * wx + 1.6, 0.9, 0.7, c=0.55).at(0, wall + 0.3, wz + 0.22).at(ry=a) if wall > 9 else beam(2 * wx + 1.6, 0.8, 0.6, c=0.55).at(0, 9.0, wz + 0.22).at(ry=a))
        out.append(beam(6.6, 0.8, 0.9, c=0.7).at(0, 8.6, wz + 0.3).at(ry=a))
        for i in range(4):
            out.append(stave(-2.2 + i * 1.1, -1.1 + i * 1.1, 1.2, 8.2, 8.2, c=R.uniform(0.42, 0.55)).at(0, 0, wz - 0.25).at(ry=a))
        for y in (2.8, 6.4):
            out.append(on(block(2.1, 0.17, 0.07, R, 0.03, 0, False, 0), "stone", 0.30).at(0, y, wz - 0.15).at(ry=a))
        out.append(on(block(2.6, 0.35, 0.9, R, 0.1, 0.1, True, 0), "stone", 0.95).at(0, 0.75, wz + 1.0).at(ry=a))
        for x, h in ((-5.6, RED), (5.6, COLD)):
            if wx > 8:
                out.append(shield(1.35, h).at(x, 6.2, wz + 0.12).at(ry=a))
        # the frame of the round window
        q = [(1.25 * math.cos(t), 13.2 + 1.25 * math.sin(t), wz + 0.12) for t in np.linspace(0, 2 * math.pi, 13)[:-1]]
        out.append(on(sweep(q, [(-0.2, -0.16), (0.2, -0.16), (0.2, 0.16), (-0.2, 0.16)][::-1], None, True, up=(0, 0, 1)), "timber", 0.5).at(ry=a))
    # rafters show under the eaves
    eave = 1.9
    ang = math.degrees(math.atan2(ridge - wall, wx))
    for i in range(int(hz * 2 / 2.6)):
        z = -hz + 1.6 + i * 2.6
        for k in (-1, 1):
            out.append(beam(3.4, 0.45, 0.4, c=0.5, e=0.03).at(0, 0, 0, rz=-ang).at(wx + 0.5, wall - 0.55, 0).at(0, 0, z, ry=0 if k > 0 else 180).at() if k > 0 else beam(3.4, 0.45, 0.4, c=0.5, e=0.03).at(rz=ang).at(-wx - 0.5, wall - 0.55, z))
    # the roof: boards below, barge boards at the ends, snow above
    X = [(wx + eave) * t for t in (1, 0.8, 0.6, 0.4, 0.2, 0)]
    sag = lambda x, z: 0.45 * math.cos(z / hz * 1.5) * 0 + 0.5 * (abs(z) / hz) ** 2
    y_at = lambda x, z: roof(x) + 0.35 + sag(x, z)
    Z = np.linspace(-hz, hz, 9)
    for k in (-1, 1):
        out.append(blanket([[(k * x, y_at(x, z) + 0.38, z) for z in np.linspace(-hz - 0.2, hz + 0.2, 13)] for x in X[:-1] + [0.12]], 0.75, 0.16, 1.0, PLAIN, 0.55))
        for i in range(8):
            for j in range(3):
                a, b = X[0] * (1 - j / 3), X[0] * (1 - (j + 1) / 3)
                p = [(k * a, y_at(a, Z[i]), Z[i]), (k * a, y_at(a, Z[i + 1]), Z[i + 1]), (k * b, y_at(b, Z[i + 1]), Z[i + 1]), (k * b, y_at(b, Z[i]), Z[i])]
                out.append(on(quad(*p, (-k * 0.7, -1, 0)), "timber", 0.42))
                if j == 0:
                    lo = [(q[0], q[1] + 0.45, q[2]) for q in p[:2]]
                    out.append(on(quad(p[0], p[1], lo[1], lo[0], (k, 0, 0)), "timber", 0.6))
        for e in (-1, 1):
            L = math.hypot(X[0], y_at(0, hz) - y_at(X[0], hz)) + 0.2
            m = X[0] / 2
            out.append(beam(L, 1.15, 0.36, c=0.78).at(rz=-k * math.degrees(math.atan2(y_at(0, hz) - y_at(X[0], hz), X[0]))).at(k * m, (y_at(0, hz) + y_at(X[0], hz)) / 2 + 0.05, e * (hz + 0.1)))
            # the crossed heads above the ridge, bent like the bow of a ship
            top = y_at(0, hz)
            path = [(-k * (t * 3.0 + 0.5 * math.sin(t * 2.4)), top - 1.0 + t * 4.4, e * (hz + 0.32 + 0.1 * k)) for t in np.linspace(0, 1, 6)]
            s = sweep(path, [(-0.2, -0.55), (0.2, -0.55), (0.2, 0.55), (-0.2, 0.55)][::-1], None, up=(1, 0, 0))
            cut = np.clip((s.P[..., 1] - top - 0.8) / 2.6, 0, 1)
            mid = np.array([[np.interp(y, [p[1] for p in path], [p[0] for p in path]) for y in r] for r in s.P[..., 1]])
            s.P[..., 0] = mid + (s.P[..., 0] - mid) * (1 - 0.75 * cut)
            out.append(on(s, "timber", 0.62))
    out.append(on(sweep([(0, y_at(0, z) + 0.95, z) for z in np.linspace(-hz - 0.4, hz + 0.4, 7)], [(0.85 * math.cos(t), 0.45 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 9)[:-1]][::-1], None, up=(0, 1, 0)), "soft", 1.0))
    for k in (-1, 1):
        s = icicles(-hz + 1, hz - 1, 0, 0, 16).at(ry=90)
        out.append(s.at(k * X[0], y_at(X[0], 0) + 0.25, 0))
    return join(*out)


def longhouse():
    return house(13, 15, 23, 3).at(ry=90)


def hall():
    return house(14, 20, 26, 4)


def tower():
    global R
    R = np.random.default_rng(5)
    out, r = [], 6.1
    for j in range(11):
        n, y = 15, -0.4 + j * 1.62
        rr = r + 0.5 - j * 0.05 if j < 2 else r - (j - 2) * 0.05
        w = 2 * math.pi * rr / n
        a0 = R.uniform(0, 6)
        for i in range(n):
            if R.random() < 0.02:
                continue
            s = block(w * 0.5 * R.uniform(0.96, 1.03), 0.80, 0.6, R, 0.12, 0.2, False, 0)
            out.append(on(s, "stone", R.uniform(0.66, 1.05), COLD if R.random() < 0.3 else PLAIN).at(0, y + 0.81, rr - 0.5 + R.uniform(-0.06, 0.1)).at(ry=math.degrees(a0) + i * 360 / n))
    out.append(on(loft([ring(r - 0.25, 0, 20), ring(r - 0.6, 17.6, 20)], None, True), "stone", 0.35))
    # a platform on struts, a fence, eight posts and a pointed roof
    for i in range(16):
        out.append(beam(2.62, 0.5, 3.4, c=R.uniform(0.6, 0.85)).at(0, 17.6, 5.9).at(ry=i * 22.5))
        if i % 2 == 0:
            out.append(beam(3.0, 0.45, 0.45, c=0.5).at(rz=50).at(ry=-90).at(0, 16.4, 6.6).at(ry=i * 22.5))
            out.append(log(6.6, 0.33, 7, 0, 0.62, 0.02).at(0, 17.7, 6.7).at(ry=i * 22.5))
        out.append(stave(-1.3, 0, 18.0, 20.3 + R.uniform(-0.2, 0.2), 20.3).at(0, 0, 6.95).at(ry=i * 22.5 + 5))
        out.append(stave(0, 1.3, 18.0, 20.3 + R.uniform(-0.2, 0.2), 20.3).at(0, 0, 6.95).at(ry=i * 22.5 + 5))
    for y, k in ((20.4, 1), (24.0, 1)):
        q = [(6.9 * math.cos(t), y, 6.9 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 17)[:-1]]
        out.append(on(sweep(q, [(-0.2, -0.2), (0.2, -0.2), (0.2, 0.2), (-0.2, 0.2)][::-1], None, True, up=(0, 1, 0)), "timber", 0.58))
    a = [i / 16 * 2 * math.pi for i in range(17)]
    rows = ((8.4, 23.6), (6.6, 25.6), (4.4, 28.2), (2.2, 31.0), (0.10, 34.0))
    for i in range(16):
        for (r0, y0), (r1, y1) in zip(rows[:-1], rows[1:]):
            f = lambda r_, y_, t, d=0.0: (r_ * math.cos(t), y_ - d, r_ * math.sin(t))
            out.append(on(quad(f(r0, y0, a[i], 0.5), f(r0, y0, a[i + 1], 0.5), f(r1, y1, a[i + 1], 0.5), f(r1, y1, a[i], 0.5), (0, -1, 0)), "timber", 0.42))
    G = [[(r_ * math.cos(t), y_, r_ * math.sin(t)) for t in a[:-1]] for r_, y_ in rows]
    G = [np.array(g) + (R.uniform(-0.18, 0.18, (16, 3)) if 0 < i < 4 else [0, -0.35, 0] * R.uniform(0.2, 1.4, (16, 1)) if i == 0 else 0) for i, g in enumerate(G)]
    out.append(on(loft(G, None, True, 60), "soft", 1.0))
    out.append(join(*[cone(0.13, 0, -R.uniform(0.5, 1.6), 5, "soft", 1, COLD).at(8.3, 23.4, 0).at(ry=R.uniform(0, 360)) for _ in range(22)]))
    # an arrow slit on four sides
    for i in range(4):
        out.append(on(block(0.5, 1.7, 0.2, R, 0.05, 0, False, 0), "stone", 0.12).at(0, 10, 5.72).at(ry=i * 90 + 20))
    return join(*out)


def runestone():
    global R
    R = np.random.default_rng(6)
    G = []
    for t in np.linspace(0, 1, 9):
        w = 1.62 * (1 - 0.22 * t ** 2) * (1 if t < 0.95 else 0.80)
        d = 0.72 * (1 - 0.30 * t)
        y = -0.6 + t * 11.0
        a = np.arange(10) / 10 * 2 * math.pi
        x, z = np.cos(a), np.sin(a)
        q = np.stack([np.sign(x) * np.abs(x) ** 0.55 * w, np.full(10, y), np.sign(z) * np.abs(z) ** 0.45 * d], 1)
        q[:, [0, 2]] += R.uniform(-0.09, 0.09, (10, 2)) + [0.10 * math.sin(t * 4), 0]
        q[:, 1] += np.clip(t - 0.6, 0, 1) / 0.4 * q[:, 0] * 0.55
        G.append(q)
    s = loft(G, None, True, 24, caps=(False, True))
    out = [on(s, "stone", 0.86, COLD)]
    # a border cut around the face
    path = [(-1.02, 0.9, 0.62), (-1.0, 5.0, 0.62), (-0.86, 8.0, 0.56), (-0.4, 9.0, 0.52), (0.35, 9.4, 0.52), (0.90, 8.8, 0.54), (1.02, 5.0, 0.62), (1.04, 0.9, 0.62)]
    out.append(on(sweep(path, [(-0.07, -0.1), (0.07, -0.1), (0.07, 0.1), (-0.07, 0.1)][::-1], None, up=(0, 0, 1)), "stone", 0.5))
    out.append(on(rock(R, 1.0, 0.3, 0.1, 1), "soft", 1.0).at(rz=26).at(0.0, 10.42, 0, k=1.15))
    for i in range(7):
        k = R.uniform(0.3, 0.8)
        a = i / 7 * 6.28
        out.append(on(rock(R, k, 0.7, 0.36, 1), "stone", R.uniform(0.6, 0.9)).at(1.7 * math.cos(a), 0.1, 1.2 * math.sin(a), ry=i * 50))
    return join(*out)


def crate(a, h):
    """a box of boards with a frame; stands on y = 0"""
    out = []
    for i in range(4):
        for j in range(3):
            w = 2 * a / 3
            out.append(stave(-a + j * w, -a + (j + 1) * w, 0.05, h - 0.05, h - 0.05, 0.2).at(0, 0, a - 0.12).at(ry=i * 90))
        for y in (0.25, h - 0.25):
            out.append(beam(2 * a + 0.1, 0.42, 0.2, c=0.55, e=0.03).at(0, y, a).at(ry=i * 90))
        out.append(beam(math.hypot(2 * a, h) - 1.0, 0.34, 0.14, c=0.6, e=0.03).at(rz=math.degrees(math.atan2(h, 2 * a))).at(0, h / 2, a - 0.02).at(ry=i * 90))
        out.append(beam(h, 0.36, 0.36, c=0.5, e=0.03).at(rz=90).at(a, h / 2, a).at(ry=i * 90))
    for j in range(4):
        out.append(beam(2 * a, 0.18, a / 2 - 0.05, c=R.uniform(0.7, 0.95), e=0.03).at(0, h, -a + (j + 0.5) * a / 2))
    return join(*out)


def barrel(r=1.15, h=2.9):
    P = [(0.80, 0), (0.92, 0.18), (1.0, 0.5), (0.92, 0.82), (0.80, 1.0)]
    s = loft([ring(r * q, y * h, 12) for q, y in P], None, True, 40)
    s.U = s.U[..., ::-1]
    out = [on(s, "timber", 0.8)]
    out.append(on(loft([ring(r * 0.72, h - 0.14, 12), ring(0.02, h - 0.12, 12)], None, True), "timber", 0.66))
    for y in (0.14, 0.34, 0.66, 0.86):
        q = np.interp(y, [p[1] for p in P], [p[0] for p in P]) * r + 0.03
        out.append(on(loft([ring(q, y * h - 0.11, 12), ring(q, y * h + 0.11, 12)], None, True), "stone", 0.30))
    return join(*out)


def crates():
    global R
    R = np.random.default_rng(7)
    return join(crate(1.45, 2.7).at(-1.9, 0, 0.3, ry=6), crate(1.3, 2.4).at(1.3, 0, -0.5, ry=-11), crate(1.05, 1.9).at(-0.9, 2.85, -0.1, ry=28), barrel().at(3.1, 0, 1.0), barrel(1.0, 2.5).at(1.4, 0, 1.75, ry=20))


def logs():
    global R
    R = np.random.default_rng(8)
    out = []
    for i, (z, y) in enumerate(((-1.5, 0.72), (0, 0.72), (1.5, 0.72), (-0.75, 2.0), (0.75, 2.0), (0, 3.25))):
        L = R.uniform(8.6, 9.6)
        out.append(log(L, 0.74, 9, 0).at(L / 2 + R.uniform(-0.2, 0.2), y, z, rz=90))
    x = np.linspace(-4.2, 4.2, 9)
    out.append(blanket([[(q, 3.25 + math.sqrt(0.70 ** 2 - z * z), z) for q in x] for z in (-0.6, -0.35, 0, 0.35, 0.6)], 0.26, 0.05, drop=0.12))
    for x_ in (-3, 3):
        for z in (-2.35, 2.35):
            out.append(log(3.0, 0.2, 6, 0.4, 0.6).at(x_, -0.4, z))
    return join(*out)


def sled():
    global R
    R = np.random.default_rng(9)
    out = []
    for z in (-1.25, 1.25):
        path = [(-3.7, 0.2, z), (-1.5, 0.12, z), (1.5, 0.12, z), (3.0, 0.35, z), (3.7, 1.1, z), (3.75, 1.9, z)]
        out.append(on(sweep(path, [(-0.18, -0.2), (0.18, -0.2), (0.18, 0.2), (-0.18, 0.2)][::-1], None, up=(0, 1, 0)), "timber", 0.7))
        for x in (-2.8, -0.6, 1.6):
            out.append(beam(1.0, 0.3, 0.3, c=0.6).at(rz=90).at(x, 0.7, z))
    for i in range(6):
        out.append(beam(1.02, 0.22, 3.5, c=R.uniform(0.65, 0.95)).at(-3.0 + i * 1.08, 1.25, 0))
    # a bundle under hides, tied down
    a = np.linspace(-1, 1, 9)
    G = [[(x * 2.4, 1.3 + 2.1 * (1 - abs(z) ** 2.4) * (1 - abs(x) ** 3 * 0.55), z * 1.6) for x in a] for z in np.linspace(-1, 1, 8)]
    out.append(blanket(G, 0.1, 0.16, 0.62, BARK, 0.0).at(-0.4))
    for x in (-1.6, 0.6):
        q = [(x, 1.45 + 2.12 * (1 - abs(z) ** 2.4), z * 1.72) for z in np.linspace(-1, 1, 9)]
        out.append(on(sweep(q, [(-0.09, -0.07), (0.09, -0.07), (0.09, 0.07), (-0.09, 0.07)][::-1], None, up=(1, 0, 0)), "soft", 0.6, CREAM))
    return join(*out)


def barricade():
    global R
    R = np.random.default_rng(10)
    out = [log(7.0, 0.32, 7, 0, 0.6).at(3.5, 1.75, 0, rz=90)]
    for i in range(6):
        for k in (-1, 1):
            out.append(log(5.4, 0.22, 6, 1.1).at(0, -2.6, 0).at(rx=40 * k + R.uniform(-4, 4)).at(-2.9 + i * 1.16 + 0.12 * k, 1.75, 0))
    return join(*out)


def bridge():
    """planks over a gap, along z; the way itself is the curve y = 1.5 (1 - (z / 9)^2)"""
    global R
    R = np.random.default_rng(11)
    y = lambda z: 1.5 * (1 - (z / 9) ** 2)
    slope = lambda z: math.degrees(math.atan2(-2 * 1.5 * z / 81, 1))
    out, n = [], 20
    for i in range(n):
        z = -9 + (i + 0.5) * 18 / n
        s = beam(10 + R.uniform(-0.4, 0.4), 0.34, 18 / n - 0.07, c=R.uniform(0.62, 1.0), chip=0.1)
        out.append(s.at(rx=-slope(z)).at(R.uniform(-0.12, 0.12), y(z) - 0.12, z))
    Z = np.linspace(-9.4, 9.4, 9)
    for x in (-4.6, 4.6):
        out.append(on(sweep([(x, y(z) - 0.75, z) for z in Z], [(-0.35, -0.5), (0.35, -0.5), (0.35, 0.5), (-0.35, 0.5)][::-1], None, up=(0, 1, 0)), "timber", 0.5))
        for z in (-8.7, -4.4, 0, 4.4, 8.7):
            out.append(log(4.6, 0.28, 7, 0.35, 0.62, 0.02).at(x, y(z) - 0.9, z))
        for j in range(4):
            a, b = (-8.7, -4.4, 0, 4.4)[j], (-4.4, 0, 4.4, 8.7)[j]
            for h, dip in ((2.9, 0.35), (1.6, 0.3)):
                q = [(x, y(a) * (1 - t) + y(b) * t + h - dip * 4 * t * (1 - t), a + (b - a) * t) for t in np.linspace(0, 1, 5)]
                r = 0.11
                out.append(on(sweep(q, [(r * math.cos(t), r * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 7)[:-1]][::-1], None, up=(0, 1, 0)), "soft", 0.62, CREAM))
    return join(*out)


def paving(rows, top, joint=0.07, inner=None, turn_=0.0, depth=0.5, c=(0.72, 1.04)):
    """rings of stones: rows = [(inner radius, outer radius, how many)]"""
    out = []
    if inner:
        a = np.linspace(0, 2 * math.pi, 17)[:-1]
        out.append(on(tile(np.stack([inner * np.cos(a), inner * np.sin(a)], 1), R, top, depth, 0.08), "stone", 1.0))
    for i, (r0, r1, n) in enumerate(rows):
        for j in range(n):
            a0, a1 = (j + (i % 2) / 2) / n * 2 * math.pi + turn_, (j + 1 + (i % 2) / 2) / n * 2 * math.pi + turn_
            m = (a0 + a1) / 2
            g0, g1 = joint / r0 / 2, joint / r1 / 2
            q = [(r0 + joint / 2, a0 + g0), (r0 + joint / 2, a1 - g0), (r1 - joint / 2, a1 - g1), (r1 - joint / 2, m), (r1 - joint / 2, a0 + g1)]
            s = tile([(r * math.cos(a), r * math.sin(a)) for r, a in q], R, top + R.uniform(-0.035, 0.02), depth, 0.09, 0)
            out.append(on(s, "stone", R.uniform(*c), COLD if R.random() < 0.25 else CREAM if R.random() < 0.12 else PLAIN))
    return join(*out)


def dais():
    global R
    R = np.random.default_rng(12)
    out = [paving([(2.6, 5.2, 9), (5.2, 8.0, 15), (8.0, 8.8, 20), (8.8, 11.7, 22)], 1.24, inner=2.6)]
    for r0, r1, top, n in ((11.7, 13.3, 0.82, 26), (13.3, 15.0, 0.42, 30)):
        out.append(paving([(r0, r1, n)], top, depth=1.4))
    # a line of bronze where the step begins
    q = [(8.4 * math.cos(t), 1.27, 8.4 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 49)[:-1]]
    out.append(on(sweep(q, [(-0.12, -0.03), (0.12, -0.03), (0.12, 0.03), (-0.12, 0.03)][::-1], None, True, up=(0, 1, 0)), "soft", 0.5, CREAM))
    return join(*out)


def pine(snow, seed):
    """one tree of about 20 studs: tiers of drooping boughs"""
    global R
    R = np.random.default_rng(seed)
    out = [log(19, 0.62, 7, 6, 0.5, 0.1, False)]
    out[0].H[:] = BARK
    tiers = 12
    for t in range(tiers):
        u = t / (tiers - 1)
        y, r = 3.6 + u * 14.4, 5.4 * (1 - u) ** 0.86 + 0.55
        n = int(13 - 7 * u)
        a0 = R.uniform(0, 6)
        for i in range(n):
            a = a0 + (i + R.uniform(-0.25, 0.25)) / n * 2 * math.pi
            L, w = r * R.uniform(0.80, 1.18), r * 0.19 + 0.28
            d, side, up = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)]), np.array([0, 1.0, 0])
            drop = L * R.uniform(0.30, 0.50)
            white = snow and R.random() < 0.85
            back = lambda q, h=0.0: d * L * q + up * (y + 1.2 - 0.9 * q - drop * q ** 2 + h)
            root, m1, m2, tip = back(0), back(0.45), back(0.78), back(1.0)
            l1, r1 = m1 - side * w - up * 0.5, m1 + side * w - up * 0.5
            l2, r2 = m2 - side * w * 0.85 - up * 0.55, m2 + side * w * 0.85 - up * 0.55
            for q, tri in enumerate(((root, l1, m1), (root, m1, r1), (m1, l1, l2), (m1, l2, m2), (m1, m2, r2), (m1, r2, r1), (m2, l2, tip), (m2, tip, r2))):
                P = np.array([tri])
                nn = unit(np.cross(P[0, 1] - P[0, 0], P[0, 2] - P[0, 0]))
                if nn[1] < 0:
                    P, nn = P[:, ::-1], -nn
                N = unit(np.broadcast_to(nn * 0.5 + d * 0.4 + up * 0.4, P.shape))
                s = Soup(P, N, P[..., [0, 2]] / 10)
                far = np.linalg.norm(P[..., [0, 2]], axis=2) / L
                cold = white and (q in (3, 4) or q < 6 and R.random() < 0.55)
                g = on(s, "soft", 1.0, PLAIN if cold else GREEN)
                g.C = (0.78 + 0.22 * far if cold else 0.45 + 0.65 * far + 0.1 * u) * R.uniform(0.88, 1.08)
                out.append(g)
                if q > 1:  # the dark underside
                    out.append(on(Soup(P[:, ::-1] - [0, 0.04, 0], -N[:, ::-1], s.U[:, ::-1]), "soft", 0.36, GREEN))
    return join(*out)


# ---------------------------------------------------------------- the Moon Garden
def roof(O, I, y0, y1, lift, curl=0.55, nt=6, thick=0.5):
    """a roof of round tiles with swinging lines over a plan with corners O (eaves) and I (top), both (x, z) in turn"""
    O, I = np.asarray(O, float), np.asarray(I, float)
    n, out, hips = len(O), [], []
    height = lambda t: y0 + (y1 - y0) * ((1 - curl) * t + curl * t * t)

    def spot(k, s, t):
        a, b = O[k], O[(k + 1) % n]
        c, d = I[k], I[(k + 1) % n]
        e = abs(2 * s - 1) ** 4 * (1 - t) ** 2
        p = (a * (1 - s) + b * s) * (1 - t) + (c * (1 - s) + d * s) * t
        mid = (O.mean(0) + I.mean(0)) / 2
        p = p + (p - mid) * 0.045 * e
        return np.array([p[0], height(t) + lift * e, p[1]])
    for k in range(n):
        a, b = O[k], O[(k + 1) % n]
        L = np.linalg.norm(b - a)
        way = (b - a) / L
        ns = max(4, int(L / 4.6))
        S, T = np.linspace(0, 1, ns + 1), np.linspace(0, 1, nt + 1)
        G = np.array([[spot(k, s, t) for s in S] for t in T])
        along = (G[..., [0, 2]] - a) @ way
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(G[:, ns // 2], axis=0), axis=1))])
        out_ = np.array([way[1], 0, -way[0]])
        if out_ @ [(a + b)[0] / 2 - O.mean(0)[0], 0, (a + b)[1] / 2 - O.mean(0)[1]] < 0:
            out_ = -out_
        P, U, D = [], [], []
        for i in range(nt):
            for j in range(ns):
                q = [G[i, j], G[i, j + 1], G[i + 1, j + 1], G[i + 1, j]]
                x = np.array([along[i, j], along[i, j + 1], along[i + 1, j + 1], along[i + 1, j]])
                y = np.array([run[i], run[i], run[i + 1], run[i + 1]])
                x, y = x - math.floor(x.min() / PITCH) * PITCH, y - math.floor(y.min() / PITCH) * PITCH
                uv = np.stack([x, y], 1) / 10
                uv = uv / max(uv.max() / 0.999, 1)
                for t in ((0, 1, 2), (0, 2, 3)):
                    if np.linalg.norm(np.cross(q[t[1]] - q[t[0]], q[t[2]] - q[t[0]])) > 1e-6:
                        P.append([q[r] for r in t]), U.append([uv[r] for r in t])
        P, U = np.array(P), np.array(U)
        v = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
        if v[:, 1].mean() < 0:
            P, U = P[:, ::-1], U[:, ::-1]
        out.append(on(Soup(P, smooth(P, 50), U), "tiles", 1.0, PLAIN, free=False))
        # below the eave: a board on edge, then the dark underside
        for j in range(ns):
            p, q = G[0, j], G[0, j + 1]
            d = np.array([0, -thick, 0])
            out.append(on(quad(p, q, q + d, p + d, out_), "timber", 0.75, RED))
            for i in range(2):
                c1, c2, c3, c4 = G[i, j] + d, G[i, j + 1] + d, G[i + 1, j + 1] + d, G[i + 1, j] + d
                out.append(on(quad(c1, c2, c3, c4, (0, -1, 0)), "timber", 0.42, PLAIN))
        # rafters under it
        m = int(L / 2.2)
        for i in range(m):
            s = (i + 0.5) / m
            p, q = spot(k, s, 0.02), spot(k, s, 0.33)
            path = [p + [0, -thick - 0.05, 0], q + [0, -thick - 0.05, 0]]
            out.append(on(sweep(path, [(-0.16, -0.18), (0.16, -0.18), (0.16, 0.18), (-0.16, 0.18)][::-1], None, up=(0, 1, 0)), "timber", 0.62, RED))
        # the ridge that runs down the corner, with a horn at its end
        path = [spot(k, 0, t) + [0, 0.25, 0] for t in np.linspace(1, 0, 8)]
        tip = path[-1] - path[-2]
        path.append(path[-1] + tip * 0.35 + [0, 0.8, 0])
        hips.append(path)
        out.append(on(sweep(path, [(0.34 * math.cos(t), 0.42 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 7)[:-1]][::-1], None, up=(0, 1, 0)), "stone", 0.62, GREEN if False else COLD))
    return join(*out)


def rect(hx, hz):
    return [(-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz)]


def column(x, z, y0, y1, r=0.58):
    s = loft([ring(r, y0 + 0.5, 12), ring(r * 0.94, y1, 12)], None, True)
    s.U = s.U[..., ::-1]
    return join(on(s, "timber", 0.95, RED).at(x, 0, z), on(loft([ring(r * 1.75, y0, 12), ring(r * 1.7, y0 + 0.28, 12), ring(r * 1.2, y0 + 0.6, 12)], None, True), "stone", 1.0, CREAM).at(x, 0, z))


def bracket(x, z, y, ry):
    """the stacked arms between a column and the roof"""
    out = []
    for i, w in enumerate((1.5, 2.6)):
        out.append(beam(w, 0.42, 0.42, c=0.8, h=GREEN if i else RED, e=0.03).at(0, 0.3 + i * 0.62, 0))
        out.append(beam(w, 0.42, 0.42, c=0.7, h=RED if i else GREEN, e=0.03).at(ry=90).at(0, 0.3 + i * 0.62, 0))
    return join(*out).at(x, y, z, ry=ry)


def screen(x0, x1, y0, y1):
    """a lattice of thin bars before paper; the paper is a glowing part the game adds"""
    out, w = [], x1 - x0
    for x in (x0, x1):
        out.append(beam(y1 - y0, 0.4, 0.4, c=0.8, h=RED, e=0.03).at(rz=90).at(x, (y0 + y1) / 2, 0))
    for y in (y0, y0 + (y1 - y0) * 0.28, y1):
        out.append(beam(w, 0.36, 0.34, c=0.8, h=RED, e=0.03).at((x0 + x1) / 2, y, 0))
    a, b = y0 + (y1 - y0) * 0.28, y1
    for i in range(1, 6):
        out.append(beam(b - a, 0.12, 0.12, c=0.55, h=RED, e=0.01).at(rz=90).at(x0 + w * i / 6, (a + b) / 2, 0))
    for i in range(1, 6):
        out.append(beam(w, 0.12, 0.12, c=0.55, h=RED, e=0.01).at((x0 + x1) / 2, a + (b - a) * i / 6, 0))
    out.append(on(quad((x0, y0, -0.06), (x1, y0, -0.06), (x1, a, -0.06), (x0, a, -0.06), (0, 0, 1)), "timber", 0.7, RED))
    return join(*out)


def temple():
    global R
    R = np.random.default_rng(21)
    hx, hz, out = 22, 12, []
    # the terrace of cut stone, with steps to the front and the back
    for k in (0, 180):
        for a, b, t in ((hx, hz, 0), (hz, hx, 90)):
            for y, h_ in ((0.45, 0.9), (1.42, 1.0)):
                x = -a
                while x < a - 0.01:
                    w = min(R.uniform(3, 5.2), a - x)
                    out.append(on(block(w / 2 - 0.02, h_ / 2, 0.8, R, 0.08, 0.1, False, 0), "stone", R.uniform(0.85, 1.12), CREAM if R.random() < 0.4 else PLAIN).at(x + w / 2, y, b - 0.75 - (0 if y < 1 else 0.12)).at(ry=t + k))
                    x += w
        for i in range(3):
            out.append(on(block(4.6, 0.32, 0.55, R, 0.08, 0.1, True, 0), "stone", 1.0).at(0, 0.32 + 0.62 * i, hz + 1.0 - i * 0.75).at(ry=k))
    for i in range(5):
        for j in range(3):
            x, z = -hx + 0.6 + (i + 0.5) * (2 * hx - 1.2) / 5, -hz + 0.6 + (j + 0.5) * (2 * hz - 1.2) / 3
            a, b = (2 * hx - 1.2) / 10 - 0.04, (2 * hz - 1.2) / 6 - 0.04
            out.append(on(tile([(x - a, z - b), (x + a, z - b), (x + a, z + b), (x - a, z + b)], R, 1.95, 0.4, 0.06, 0), "stone", R.uniform(0.85, 1.05)))
    X = np.linspace(-hx + 1.7, hx - 1.7, 7)
    for k in (0, 180):
        for x in X:
            out.append(column(x, hz - 1.5, 1.95, 10.4).at(ry=k)), out.append(bracket(x, hz - 1.5, 10.4, 0).at(ry=k))
        for z in (-3.5, 3.5):
            out.append(column(hx - 1.7, z, 1.95, 10.4).at(ry=k)), out.append(bracket(hx - 1.7, z, 10.4, 0).at(ry=k))
        out.append(beam(2 * hx - 3, 0.8, 0.6, c=0.85, h=GREEN).at(0, 9.7, hz - 1.5).at(ry=k)), out.append(beam(2 * hx - 2, 0.6, 0.8, c=0.9, h=RED).at(0, 11.7, hz - 1.5).at(ry=k))
        out.append(beam(2 * hz - 3, 0.8, 0.6, c=0.85, h=GREEN).at(0, 9.7, hx - 1.7).at(ry=90 + k)), out.append(beam(2 * hz - 2, 0.6, 0.8, c=0.9, h=RED).at(0, 11.7, hx - 1.7).at(ry=90 + k))
        # walls and lattice doors behind the columns
        for i in (-2, -1, 0, 1, 2):
            c = i * 6.3
            if abs(i) < 2:
                out.append(screen(c - 2.5, c + 2.5, 2.1, 9.2).at(0, 0, hz - 3.6).at(ry=k))
            else:
                out.append(on(quad((c - 3, 2, 0), (c + 3, 2, 0), (c + 3, 10.6, 0), (c - 3, 10.6, 0), (0, 0, 1), nu=2, nv=4), "soft", 0.92, CREAM).at(0, 0, hz - 3.7).at(ry=k))
        for i in range(6):
            out.append(beam(8.6, 0.6, 0.6, c=0.85, h=RED).at(rz=90).at(-15.75 + i * 6.3, 6.3, hz - 3.6).at(ry=k))
        out.append(beam(38, 1.3, 0.4, c=0.8, h=RED).at(0, 10.1, hz - 3.6).at(ry=k))
        out.append(on(quad((-hz + 3.6, 2, 0), (hz - 3.6, 2, 0), (hz - 3.6, 10.6, 0), (-hz + 3.6, 10.6, 0), (0, 0, 1), nu=5, nv=4), "soft", 0.92, CREAM).at(0, 0, hx - 3.7).at(ry=90 + k))
    out.append(roof(rect(hx + 1.6, hz + 1.6), rect(hx * 0.60, hz * 0.52), 11.9, 17.6, 1.9))
    # the upper storey
    a, b = hx * 0.58, hz * 0.50
    for k in (0, 180):
        out.append(on(quad((-a, 17, 0), (a, 17, 0), (a, 20.6, 0), (-a, 20.6, 0), (0, 0, 1), nu=4), "soft", 0.9, CREAM).at(0, 0, b).at(ry=k)), out.append(on(quad((-b, 17, 0), (b, 17, 0), (b, 20.6, 0), (-b, 20.6, 0), (0, 0, 1), nu=2), "soft", 0.9, CREAM).at(0, 0, a).at(ry=90 + k))
        for i in range(7):
            out.append(beam(3.4, 0.5, 0.4, c=0.85, h=RED).at(rz=90).at(-a + 0.2 + i * (2 * a - 0.4) / 6, 18.9, b + 0.08).at(ry=k))
        out.append(beam(2 * a + 0.8, 0.6, 0.5, c=0.85, h=GREEN).at(0, 20.5, b + 0.1).at(ry=k)), out.append(beam(2 * b + 0.8, 0.6, 0.5, c=0.85, h=GREEN).at(0, 20.5, a + 0.1).at(ry=90 + k))
    out.append(roof(rect(a + 3.0, b + 3.0), rect(a * 0.80, 0.25), 20.6, 26.8, 1.7))
    out.append(ridge(a * 0.80 + 0.5, 26.9))
    return join(*out)


def ridge(half, y):
    path = [(x * half, y + 0.35 + 0.9 * abs(x) ** 5, 0) for x in np.linspace(-1, 1, 13)]
    out = [on(sweep(path, [(-0.42, -0.55), (0.42, -0.55), (0.42, 0.4), (0.2, 0.62), (-0.2, 0.62), (-0.42, 0.4)][::-1], None, up=(0, 1, 0)), "stone", 0.62, COLD)]
    for k in (-1, 1):  # a fish tail at each end
        q = [(k * (half - 0.2 + 0.5 * math.sin(t * 2.6)), y + 0.6 + t * 2.4, 0) for t in np.linspace(0, 1, 6)]
        s = sweep(q, [(-0.24, -0.5), (0.24, -0.5), (0.24, 0.5), (-0.24, 0.5)][::-1], None, up=(1, 0, 0))
        out.append(on(s, "stone", 0.6, COLD))
    return join(*out)


def standard():
    """the pole of a zone's standard: a stone foot, a cross bar and a spear head. The game hangs the cloth on it"""
    global R
    R = np.random.default_rng(28)
    out = [on(loft([ring(r, y, 8) for r, y in ((1.35, -0.2), (1.35, 0.35), (1.1, 0.55), (0.75, 0.62), (0.6, 1.25), (0.4, 1.35))], None, True, 30), "stone", 0.95)]
    out.append(on(loft([ring(r, y, 8) for r, y in ((0.2, 1.2), (0.17, 14.3))], None, True), "timber", 0.6))
    for y in (1.6, 8.0, 13.6):
        out.append(on(loft([ring(r, y + d, 8) for r, d in ((0.2, 0), (0.29, 0.06), (0.29, 0.3), (0.2, 0.36))], None, True, 40), "soft", 0.52, CREAM))
    out.append(on(loft([ring(r, y, 4) * [1, 1, 0.45] for r, y in ((0.16, 14.3), (0.46, 14.8), (0.02, 16.2))], None, True, 20), "stone", 0.75, COLD))
    out.append(log(4.9, 0.15, 7, 0, 0.62, 0.0).at(2.45, 13.95, 0.12, rz=90))
    for k in (-1, 1):
        out.append(on(rock(R, 0.27, 1, 0.05, 1), "soft", 0.55, CREAM).at(2.5 * k, 13.95, 0.12))
        out.append(on(sweep([(1.9 * k, 13.95, 0.12), (0.9 * k, 14.25, 0.08), (0, 14.45, 0)], [(-0.04, -0.04), (0.04, -0.04), (0.04, 0.04), (-0.04, 0.04)][::-1], None, up=(0, 0, 1)), "soft", 0.6, CREAM))
    return join(*out)


def boulder(seed):
    """a rock of about one stud, with moss or snow left to the game's colours"""
    global R
    R = np.random.default_rng(seed)
    out = [on(rock(R, 1.0, 0.78, 0.32, 2), "stone", 0.9)]
    for i in range(4):
        a = i * 1.6 + R.uniform(0, 1)
        out.append(on(rock(R, R.uniform(0.2, 0.42), 0.7, 0.36, 1), "stone", R.uniform(0.7, 0.95)).at(1.02 * math.cos(a), -0.32, 1.02 * math.sin(a), ry=i * 70))
    return join(*out)


def pavilion():
    global R
    R = np.random.default_rng(22)
    out = [paving([(2.4, 4.6, 8), (4.6, 7.0, 14)], 1.4, inner=2.4, depth=1.0)]
    for i in range(12):
        out.append(on(block(1.85, 0.5, 0.6, R, 0.1, 0.15, False, 0), "stone", R.uniform(0.8, 1.05)).at(0, 0.45, 6.75).at(ry=i * 30))
    P = [(5.6 * math.cos(math.radians(60 * i)), 5.6 * math.sin(math.radians(60 * i))) for i in range(6)]
    for i, (x, z) in enumerate(P):
        out.append(column(x, z, 1.4, 8.6, 0.46)), out.append(bracket(x, z, 8.6, -60 * i))
        q = P[(i + 1) % 6]
        m, L, a = ((x + q[0]) / 2, (z + q[1]) / 2), math.hypot(q[0] - x, q[1] - z), -math.degrees(math.atan2(q[1] - z, q[0] - x))
        out.append(beam(L, 0.6, 0.45, c=0.85, h=GREEN).at(ry=a).at(m[0], 8.2, m[1])), out.append(beam(L + 0.6, 0.55, 0.6, c=0.9, h=RED).at(ry=a).at(m[0], 9.9, m[1]))
        if i % 3 != 1:  # a low bench rail, open on two sides
            out.append(beam(L - 0.8, 0.3, 0.7, c=0.8, h=RED).at(ry=a).at(m[0], 3.0, m[1]))
            for t in (0.25, 0.5, 0.75):
                out.append(beam(1.5, 0.22, 0.22, c=0.7, h=RED, e=0.02).at(rz=90).at(x + (q[0] - x) * t, 2.2, z + (q[1] - z) * t))
    c6 = lambda r: [(r * math.cos(math.radians(60 * i)), r * math.sin(math.radians(60 * i))) for i in range(6)]
    out.append(roof(c6(8.3), c6(0.35), 10.1, 16.0, 1.3, 0.62))
    s = loft([ring(r, y, 10) for r, y in ((0.7, 15.7), (0.8, 16.2), (0.35, 16.6), (0.7, 17.2), (0.5, 17.9), (0.05, 18.8))], None, True, 50)
    out.append(on(s, "soft", 0.72, CREAM))
    # the bell
    s = loft([ring(r, y, 16) for r, y in ((1.42, 4.0), (1.36, 4.2), (1.22, 5.0), (1.16, 6.2), (1.0, 6.9), (0.5, 7.25), (0.05, 7.3))], None, True, 40)
    out.append(on(s, "stone", 0.62, BARK))
    for y, r in ((4.35, 1.4), (6.0, 1.22)):
        out.append(on(loft([ring(r, y, 16), ring(r + 0.06, y + 0.1, 16), ring(r, y + 0.2, 16)], None, True, 50), "stone", 0.9, BARK))
    out.append(beam(10.6, 0.5, 0.5, c=0.7, h=RED).at(0, 8.2, 0)), out.append(on(loft([ring(0.12, 7.2, 6), ring(0.12, 8.1, 6)], None, True), "stone", 0.3))
    return join(*out)


def wall():
    """8 studs of garden wall, 11 high"""
    global R
    R = np.random.default_rng(23)
    out = []
    for k in (0, 180):
        x = -4
        for w in (2.6, 3.1, 2.3):
            out.append(on(block(w / 2 - 0.02, 0.85, 0.7, R, 0.12, 0.2, False, 0), "stone", R.uniform(0.8, 1.05)).at(x + w / 2, 0.75, 0.55).at(ry=k))
            x += w
        s = on(quad((-4, 1.5, 0.75), (4, 1.5, 0.75), (4, 8.6, 0.75), (-4, 8.6, 0.75), (0, 0, 1), nu=4, nv=5), "soft", 0.95, CREAM)
        y = s.P[..., 1]
        s.C *= np.clip(0.70 + 0.30 * (y - 1.5) / 2.2, 0, 1)  # rain has darkened the foot
        out.append(s.at(ry=k))
        out.append(beam(8.0, 0.45, 0.5, c=0.7, h=RED).at(0, 8.55, 0.9).at(ry=k))
        out.append(beam(7.1, 0.3, 0.12, c=0.5, h=RED, e=0.02).at(rz=90).at(-4 + 0.15, 5.0, 0.8).at(ry=k))
        for i in range(6):
            out.append(beam(1.3, 0.24, 0.24, c=0.6, h=RED, e=0.02).at(ry=90).at(-3.35 + i * 1.34, 8.95, 1.35).at(ry=k))
    # the small roof along the top
    yy = [(2.15, 9.05), (1.5, 9.5), (0.85, 10.05), (0.18, 10.75)]
    for k in (0, 180):
        P, U = [], []
        run = 0
        for (z0, y0), (z1, y1) in zip(yy[:-1], yy[1:]):
            d = math.hypot(z1 - z0, y1 - y0)
            v0 = run / 10
            for i in range(2):
                x0, x1 = -4 + i * 4, i * 4
                q = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)]
                f = (lambda x: 0.0625 + (x - x0) * 1.0 / 10 * (1.25 * 6 / 8) * 1.0 + 0)
                uv = [(f(x0), v0), (f(x1), v0), (f(x1), v0 + d / 10), (f(x0), v0 + d / 10)]
                uv = [(0.0625 + (i * 0.375) + (0 if a in (0, 3) else 0.375), b) for a, (_, b) in enumerate(uv)]
                for t in ((0, 2, 1), (0, 3, 2)):
                    P.append([q[r] for r in t]), U.append([uv[r] for r in t])
            run += d
        P, U = np.array(P, float), np.array(U, float)
        if np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])[:, 1].mean() < 0:
            P, U = P[:, ::-1], U[:, ::-1]
        out.append(on(Soup(P, smooth(P, 60), U), "tiles", 1.05, PLAIN, free=False).at(ry=k))
        out.append(on(quad((-4, 9.05, 2.15), (4, 9.05, 2.15), (4, 8.8, 2.1), (-4, 8.8, 2.1), (0, 0, 1)), "tiles", 0.7, PLAIN).at(ry=k)), out.append(on(quad((-4, 8.8, 2.1), (4, 8.8, 2.1), (4, 9.0, 0.7), (-4, 9.0, 0.7), (0, -1, 0)), "timber", 0.4).at(ry=k))
        for i in range(6):  # the round ends of the tiles
            out.append(on(loft([ring(0.26, 0, 8), ring(0.26, 0.12, 8)], None, True, caps=(False, True)), "stone", 0.7, COLD).at(rx=90).at(-4 + (i + 0.5) * 8 / 6, 9.05, 2.12).at(ry=k))
    out.append(on(sweep([(-4.02, 10.8, 0), (0, 10.8, 0), (4.02, 10.8, 0)], [(0.34 * math.cos(t), 0.36 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 9)[:-1]][::-1], None, up=(0, 1, 0), caps=True), "stone", 0.66, COLD))
    return join(*out)


def railing():
    """6 studs of white stone rail with a post in the middle"""
    global R
    R = np.random.default_rng(24)
    out = [on(block(0.42, 1.75, 0.42, R, 0.07, 0.05, True, 0), "soft", 0.88, CREAM).at(0, 1.65, 0)]
    s = loft([ring(r, y, 10) for r, y in ((0.28, 3.35), (0.36, 3.45), (0.22, 3.6), (0.40, 3.85), (0.42, 4.1), (0.25, 4.4), (0.02, 4.55))], None, True, 50)
    out.append(on(s, "soft", 0.9, CREAM))
    for k in (0, 180):
        out.append(on(block(1.29, 0.2, 0.26, R, 0.06, 0.05, True, 0), "soft", 0.86, CREAM).at(1.71, 3.0, 0).at(ry=k)), out.append(on(block(1.29, 0.26, 0.34, R, 0.06, 0.05, True, 0), "soft", 0.80, CREAM).at(1.71, 0.3, 0).at(ry=k)), out.append(on(block(1.29, 0.7, 0.14, R, 0.05, 0.0, True, 0), "soft", 0.86, CREAM).at(1.71, 1.2, 0).at(ry=k))
        for x in (0.95, 1.9, 2.85):
            out.append(on(loft([ring(r, y, 7) for r, y in ((0.14, 1.85), (0.22, 2.3), (0.14, 2.82))], None, True, 60), "soft", 0.86, CREAM).at(x, 0, 0).at(ry=k))
        # a raised cloud on the panel
        for z in (-1, 1):
            out.append(on(sweep([(1.0, 1.0, 0.16 * z), (1.3, 1.35, 0.16 * z), (1.7, 1.1, 0.16 * z), (2.1, 1.4, 0.16 * z), (2.5, 1.05, 0.16 * z)], [(-0.06, -0.04), (0.06, -0.04), (0.06, 0.04), (-0.06, 0.04)][::-1], None, up=(0, 0, 1)), "soft", 0.95, CREAM).at(ry=k))
    return join(*out)


def lantern():
    global R
    R = np.random.default_rng(25)
    hexa = lambda r, y: ring(r, y, 6, math.radians(30))
    out = []
    for P in (((1.55, -0.3), (1.55, 0.35), (1.15, 0.75), (0.8, 0.9)), ((0.56, 0.85), (0.5, 2.4), (0.62, 2.6), (0.62, 2.8), (0.5, 3.0), (0.54, 4.5)), ((0.7, 4.4), (1.45, 4.95), (1.5, 5.3), (1.1, 5.4))):
        out.append(on(loft([hexa(r, y) for r, y in P], None, True, 30, caps=(False, True)), "stone", 1.0))
    for i in range(6):
        out.append(on(block(0.15, 0.95, 0.15, R, 0.03, 0, True, 0), "stone", 0.95).at(1.0, 6.35, 0).at(ry=30 + i * 60))
    out.append(on(loft([hexa(1.2, 7.2), hexa(1.25, 7.45)], None, True, 30), "stone", 0.9))
    # the hat, its corners turned up
    G = []
    for r, y, up in ((1.3, 7.3, 0), (2.25, 7.35, 0.42), (2.2, 7.62, 0.42), (1.4, 8.05, 0.1), (0.7, 8.6, 0), (0.3, 8.85, 0)):
        a = math.radians(30) - np.arange(12) / 12 * 2 * math.pi
        c = np.arange(12) % 2 == 0
        q = np.where(c, r, r * 0.88)
        G.append(np.stack([np.cos(a) * q, y + up * c, np.sin(a) * q], 1))
    out.append(on(loft(G, None, True, 34), "stone", 1.0))
    out.append(on(loft([ring(r, y, 8) for r, y in ((0.2, 8.8), (0.42, 9.1), (0.36, 9.4), (0.02, 9.9))], None, True, 60), "stone", 1.0))
    return join(*out)


def blossom(n=16, seed=36):
    """an old cherry: a bent trunk and clouds of petals"""
    global R
    R = np.random.default_rng(seed)
    out, ends = [], []
    prof = lambda r: [(r * math.cos(t), r * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 8)[:-1]][::-1]

    def bough(p, d, L, r, deep):
        k = 6
        path, rr = [np.array(p, float)], [r]
        d = unit(np.array(d, float))
        for i in range(k):
            d = unit(d + R.normal(0, 0.15, 3) + np.array([0, 0.04 if deep else -0.03, 0]))
            path.append(path[-1] + d * L / k)
            rr.append(r * (1 - 0.55 * (i + 1) / k))
        q = np.array(path)
        s = sweep(q, prof(1.0), None, up=(0.3, 0.2, 1), crease=60, caps=False)
        # sweep gives a tube of one thickness; draw it in towards the end
        near = np.linalg.norm(s.P[..., None, :] - q[None, None], axis=3)
        j = near.argmin(2)
        s.P = q[j] + (s.P - q[j]) * np.array(rr)[j][..., None]
        g = on(Soup(s.P, smooth(s.P, 60), s.U[..., ::-1]), "timber", 1.25, BARK)
        out.append(g)
        if deep == 0:
            ends.append(q[-1]), ends.append(q[-4])
            return
        for i in range(4 if deep == 2 else 2):
            a = R.uniform(0, 2 * math.pi) if deep < 2 else i * 1.57 + R.uniform(-0.3, 0.3)
            side = np.array([math.cos(a), 0.42 if deep == 2 else 0.2, math.sin(a)])
            way = unit(q[-1] * [1, 0, 1] + 1e-6) if deep < 2 else 0
            bough(q[-1 - (i % 2)], d * 0.25 + side + way * 0.7, L * (0.78 if deep == 2 else 0.6), rr[-1] * 0.85, deep - 1)
    bough((0, -0.5, 0), (0.14, 1, 0.06), 11.0, 1.35, 2)
    for i in range(6):  # roots
        a = i * 1.05 + 0.3
        path = [(math.cos(a) * r, y, math.sin(a) * r) for r, y in ((0.5, 1.5), (1.1, 0.5), (1.9, 0.05), (2.7, -0.3))]
        out.append(on(sweep(path, prof(0.34), None, up=(0, 1, 0), crease=60), "timber", 1.2, BARK))
    E = np.array(ends)
    mid = E.mean(0)
    # clouds: the ends of the boughs, thinned to n
    pick = [int(np.argmax(np.linalg.norm(E - mid, axis=1)))]
    while len(pick) < min(n, len(E)):
        d = np.min(np.linalg.norm(E[:, None] - E[pick][None], axis=2), 1)
        pick.append(int(d.argmax()))
    for c in E[pick]:
        r = R.uniform(3.2, 4.6)
        size = np.array([r, r * 0.62, r])
        c = c + [0, 0.5, 0]
        core = rock(R, 1.0, 1.0, 0.1, 1)
        core.P = core.P * size * 0.74 + c
        out.append(on(core, "soft", 0.50, ROSE))
        m = 260
        v = unit(R.normal(size=(m, 3)))
        v[:, 1] = np.where(v[:, 1] < -0.45, -v[:, 1], v[:, 1])
        p = c + v * size * R.uniform(0.80, 1.06, (m, 1))
        t1 = unit(np.cross(v, R.normal(size=(m, 3))))
        t2 = np.cross(v, t1)
        lean = R.normal(0, 0.45, (m, 1))
        t1 = unit(t1 + v * lean)
        w = R.uniform(0.34, 0.66, (m, 1))
        for tri in ((-t1 * w, t2 * w * 0.8, t1 * w), (-t1 * w, t1 * w, -t2 * w * 0.8)):
            P = np.stack([p + q for q in tri], 1)
            nn = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
            back = (nn * v).sum(1) < 0
            P[back] = P[back][:, ::-1]
            N = np.repeat(unit(v * 0.7 + unit(p - mid) * 0.5)[:, None], 3, 1)
            light = np.clip(0.72 + 0.34 * (v[:, 1:2] * 0.8 + (p[:, 1:2] - mid[1]) / 9), 0.42, 1.2)
            s = Soup(P, N, np.repeat(R.random((m, 1, 2)) * 0.9, 3, 1) + R.random((1, 3, 2)) * 0.05, 1, 0)
            g = on(s, "soft", 1.0, 0, free=False)
            g.C = np.repeat((light * R.uniform(0.85, 1.1, (m, 1))), 3, 1)[..., None].repeat(1, 2)[..., 0]
            g.H = np.where(R.random(m) < 0.24, ROSE, np.where(R.random(m) < 0.16, PLAIN, PINK))
            out.append(g)
    return join(*out)


def court():
    """the round place in the middle of the garden"""
    global R
    R = np.random.default_rng(26)
    out = [paving([(3.0, 3.7, 12), (3.7, 6.6, 12), (6.6, 9.6, 18), (9.6, 12.8, 24), (12.8, 13.5, 30), (14.5, 15.2, 34), (15.2, 19.0, 30)], 0.12, inner=3.0), paving([(13.5, 14.5, 36)], 0.10, c=(0.45, 0.6))]
    return join(*out)


def slabs(x0, x1, z0, z1, top, rng_w=(3.2, 5.6), deep=3.6, skip=None, c=(0.70, 1.02)):
    out, z, row = [], z0, 0
    while z < z1 - 0.01:
        d = min(deep, z1 - z)
        if z1 - z - d < 1.2:
            d = z1 - z
        x = x0
        while x < x1 - 0.01:
            w = min(R.uniform(*rng_w), x1 - x)
            if x1 - x - w < 1.4:
                w = x1 - x
            m = (x + w / 2, z + d / 2)
            if not (skip and skip(m[0], m[1], w / 2, d / 2)):
                g = 0.04
                q = [(x + g, z + g), (x + w - g, z + g), (x + w - g, z + d - g), (x + g, z + d - g)]
                out.append(on(tile(q, R, top + R.uniform(-0.03, 0.02), 0.5, 0.09, 0), "stone", R.uniform(*c), COLD if R.random() < 0.25 else CREAM if R.random() < 0.1 else PLAIN))
            x += w
        z += d
        row += 1
    return out


def terrace():
    """the floor of the duel over the lake: 52 x 88 with two bays cut out, and a moon in the middle"""
    global R
    R = np.random.default_rng(27)
    hole = [(30, -11), (-30, 11)]  # Maps: pits of 14 x 26 around these

    def skip(x, z, a, b):
        if math.hypot(x, z) + 0.3 < 10.4:
            return True
        return any(abs(x - px) < 7 + 0.1 and abs(z - pz) < 13 + 0.1 for px, pz in hole)
    out = []
    # the field in blocks so that no slab crosses the edge of a bay
    for z0, z1, x0, x1 in ((-44, -24, -26, 26), (-24, -10.4, -26, 23), (-10.4, -2, -26, 23), (-2, 2, -23, 23), (2, 10.4, -23, 26), (10.4, 24, -23, 26), (24, 44, -26, 26)):
        if abs(z0) <= 10.4 and abs(z1) <= 10.4:
            for a, b in ((x0, -10.4), (10.4, x1)):
                out += slabs(a, b, z0, z1, 0.10)
        else:
            out += slabs(x0, x1, z0, z1, 0.10)
    # the corners between the square and the round stone
    n = 44
    for q in range(4):
        for i in range(6):
            a0, a1 = (q + i / 6) * math.pi / 2, (q + (i + 1) / 6) * math.pi / 2
            f = lambda a: 10.4 / max(abs(math.cos(a)), abs(math.sin(a)))
            p = [(9.75 * math.cos(a0 + 0.004), 9.75 * math.sin(a0 + 0.004)), (9.75 * math.cos(a1 - 0.004), 9.75 * math.sin(a1 - 0.004)), ((f(a1) - 0.05) * math.cos(a1 - 0.004), (f(a1) - 0.05) * math.sin(a1 - 0.004)), ((f(a0) - 0.05) * math.cos(a0 + 0.004), (f(a0) - 0.05) * math.sin(a0 + 0.004))]
            m = math.pi / 4 + q * math.pi / 2
            if a0 < m - 0.01 < a1 - 0.02:
                p.insert(3, (10.35 * math.sqrt(2) * math.cos(m), 10.35 * math.sqrt(2) * math.sin(m)))
            out.append(on(tile(p, R, 0.10, 0.5, 0.08, 0), "stone", R.uniform(0.6, 0.8)))
    out.append(paving([(4.4, 5.1, 16), (5.1, 8.4, 16), (8.4, 9.7, 24)], 0.12, inner=4.4))
    # a crescent of pale stone set into the middle
    t = np.linspace(-1.9, 1.9, 15)
    outer = [(3.6 * math.cos(a), 3.6 * math.sin(a)) for a in t]
    inner = [(1.15 + 2.75 * math.cos(a), 2.75 * math.sin(a) * 1.02) for a in np.linspace(2.32, -2.32, 15) * -1]
    A, B = np.array(outer), np.array([(1.5 + 2.9 * math.cos(a), 2.9 * math.sin(a)) for a in np.linspace(-2.15, 2.15, 15)])
    A[0], A[-1] = B[0], B[-1]
    A = A * [-1, 1]
    B = np.stack([-(3.0 * 0 + np.interp(np.linspace(0, 1, 15), [0, 0.5, 1], [A[0][0], A[7][0] + 2.0, A[-1][0]])), A[:, 1] * 0.96], 1) * [-1, 1]
    for i in range(14):
        a, b, c, d = A[i], A[i + 1], B[i + 1], B[i]
        out.append(on(quad((a[0], 0.17, a[1]), (b[0], 0.17, b[1]), (c[0], 0.17, c[1]), (d[0], 0.17, d[1]), (0, 1, 0)), "soft", 1.0, CREAM))
    # a wall of dressed stone all round with a raised lip; along the bays the lip lies on this side of the drop
    def curb(x0, z0, x1, z1, wide=1.1, wall_=True):
        L = math.hypot(x1 - x0, z1 - z0)
        k = max(1, round(L / 4))
        a = -math.degrees(math.atan2(z1 - z0, x1 - x0))
        for i in range(k):
            t_ = (i + 0.5) / k
            at = (x0 + (x1 - x0) * t_, z0 + (z1 - z0) * t_)
            c, h = R.uniform(0.85, 1.1), CREAM if R.random() < 0.3 else PLAIN
            out.append(on(block(L / k / 2 - 0.03, 0.5, wide, R, 0.1, 0.12, True, 0), "stone", c, h).at(ry=a).at(at[0], -0.22, at[1]))
            for j in range(2):
                out.append(on(block(L / k / 2 - 0.03, 0.95, wide - 0.25, R, 0.1, 0.12, True, 0), "stone", c * R.uniform(0.7, 0.95)).at(ry=a).at(at[0], -1.7 - j * 1.92, at[1]))
    for k in (1, -1):
        curb(-28.1 * k, 45.0 * k, 28.1 * k, 45.0 * k), curb(27.0 * k, 44 * k, 27.0 * k, 2.6 * k)
        curb(28 * k, 2.6 * k, 22 * k, 2.6 * k, 0.6), curb(22.4 * k, 2.6 * k, 22.4 * k, -24.6 * k, 0.6), curb(22 * k, -24.6 * k, 28 * k, -24.6 * k, 0.6), curb(27.0 * k, -24.6 * k, 27.0 * k, -44 * k)
    return join(*out)


KIT = dict(
    Palisade=palisade, Longhouse=longhouse, Hall=hall, Tower=tower, Runestone=runestone, Crates=crates, Logs=logs, Sled=sled, Barricade=barricade, BridgeWood=bridge, Dais=dais,
    PineSnow=lambda: pine(True, 13), Pine=lambda: pine(False, 14), Temple=temple, Pavilion=pavilion, GardenWall=wall, Railing=railing, Lantern=lantern, Tree=blossom, Court=court, Terrace=terrace, Standard=standard, Rock1=lambda: boulder(41), Rock2=lambda: boulder(42), Rock3=lambda: boulder(43))
OPEN = dict(PineSnow=0, Pine=0, Tree=0)  # their shade is painted by hand


def main():
    names = sys.argv[1:] or list(KIT)
    path = os.path.join(OUT, "grounds.npz")
    done = {k: v for k, v in np.load(path).items()} if len(sys.argv) > 1 and os.path.exists(path) else {}
    for n in names:
        s = KIT[n]()
        assert s.U.min() > 0 and s.U.max() < 1, n
        if n not in OPEN:
            big = np.ptp(s.P.reshape(-1, 3), axis=0).max()
            shade(s, None if n in ("Court", "Terrace", "BridgeWood") else GROUND, min(7.0, max(2.5, big * 0.25)), 40, 1.1, 0.32)
        m = weld(s)
        print(f"{n:12s} {len(m['V']):6d} corners {len(m['T']):6d} triangles  size {np.round(np.ptp(m['V'], axis=0), 2)} from {np.round(m['V'].min(0), 2)}", flush=True)
        assert len(m["T"]) <= 20000 and len(m["V"]) < 60000, n
        for k in [k for k in done if k.startswith(n + ".")]:
            del done[k]
        for k, v in m.items():
            done[f"{n}.{k}"] = v
    np.savez_compressed(path, **done)
    json.dump(dict(hues=HUES), open(os.path.join(OUT, "grounds.json"), "w"))


if __name__ == "__main__":
    main()
