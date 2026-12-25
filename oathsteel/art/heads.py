"""Heads: faces, hair, helmets, masks. H is the middle of the skull of a hero."""
from kit import *
from plates import *
from garments import *


def skull(m):
    """middle of the head and the eyes, read from the body"""
    P = m.P
    out = {}
    for s in ("r", "l"):
        ids = sorted({c[0] for q in B.GROUPS[f"helper-{s}-eye"] for c in q})
        out[s] = P[ids].mean(0), (np.ptp(P[ids], 0).max() / 2)
    e = out["r"][0]
    return dict(eye=e, r=out["r"][1], c=np.array([0, NECK + 0.50, e[2] + 0.27]), top=float(P[(np.abs(P[:, 0]) < 0.3) & (P[:, 1] > NECK + 0.6) & (P[:, 1] < 6.5)][:, 1].max()))


def face(m, tris=1700, hide=None, iris=(92, 66, 44), brow=1.0, beard=None, neck=-0.16, paint=None, ears=True):
    """the bare head with eyes. hide(P) > 0 marks skin that is covered anyway"""
    k = skull(m)
    big, fine = m.field("head"), m.field("face")
    lo, hi = m.g["face"][1], m.g["face"][1] + (np.array(m.g["face"][0].shape) - 1) * m.g["face"][2]
    c = (lo + hi) / 2
    h = (hi - lo) / 2

    def one(P):
        q = np.abs(P - c) - h
        t = step(0.0, -0.05, q.max(1))
        a = big(P)
        i = t > 0
        if i.any():
            a = a.copy()
            a[i] = a[i] * (1 - t[i]) + fine(P[i]) * t[i]
        return a
    e, r = k["eye"], k["r"]
    ball_ = ball(r * 0.965, EYE).move(*e).mir()
    s = U(S(one, SKIN), ball_)

    def color(P, n):
        x, y, z = np.abs(P[:, 0]), P[:, 1] - e[1], P[:, 2] - e[2]
        n = np.where((n == SKIN) & (np.abs(y - 0.075 - 0.10 * (x - 0.06) * (x < 0.13) + 0.32 * np.maximum(x - 0.15, 0)) < 0.020 * brow) & (x > 0.028) & (x < 0.205) & (z < 0.06), BROW, n)
        my = P[:, 1] - (e[1] - 0.262)
        n = np.where((n == SKIN) & (np.abs(my) < 0.034 * np.clip(1 - (x / 0.115) ** 2, 0, 1) ** 0.5) & (z < 0.05), LIP, n)
        if paint is not None:
            n = paint(P, n, k)
        return n
    s = s.paint(color)

    def look_(P):
        x = np.abs(P[:, 0]) - e[0]
        y = P[:, 1] - e[1]
        d = np.hypot(x * 1.0 + 0.004, y + 0.002) / r
        white = np.array([0.62, 0.58, 0.54]) * (1 - 0.25 * step(0.5, 1.0, d))[:, None]
        ir = lin_(iris) * (0.6 + 0.9 * step(0.18, 0.40, d))[:, None]
        out = np.where((d < 0.47)[:, None], ir, white)
        out = np.where((np.abs(d - 0.47) < 0.05)[:, None], out * 0.35, out)
        out = np.where((d < 0.20)[:, None], 0.008, out)
        return np.where((np.hypot(x + 0.018, y - 0.020) < 0.011)[:, None], 0.9, out)

    def blush(P):
        x, y, z = np.abs(P[:, 0]), P[:, 1] - e[1], P[:, 2] - e[2]
        cheek = bump(np.hypot(x - 0.17, y + 0.12), 0.09) * (z < 0.1)
        nose = bump(np.hypot(x, y + 0.13), 0.06) * (z < -0.05)
        return 0.22 * cheek + 0.25 * nose
    top = 6.55
    return Part("face", X(s, half((0, -1, 0), -(NECK + neck))), ((-0.5, NECK + neck - 0.02, -0.85), (0.5, top, 0.45)), tris, neckskin, step=0.0125, size=1.7, seed=1, eye=look_, blush=blush)


def neckskin(P):
    t = smooth((P[:, 1] - (NECK - 0.12)) / 0.30)
    return {"Head": t, "Chest": 1 - t}


def lin_(c):
    return (np.asarray(c, float) / 255.0) ** 2.2


def hairflow(k):
    """hair falls away from the crown"""
    c = k["c"] + [0, 0.42, 0.10]

    def f(P):
        d = P - c
        d = d * [1, 0.35, 1] + [0, -0.55, 0.05]
        return d / (np.linalg.norm(d, axis=1, keepdims=True) + 1e-9)
    return f


def hair(m, thick=0.05, front=0.09, back=-0.40, side=-0.10, part=0.0, tris=900, seed=0, extra=(), volume=0.0, band=None, wild=0.02):
    """a cap of hair over the skull. front, side, back: height of its edge over the eyes at brow, ear and nape"""
    k = skull(m)
    big, e = m.field("head", 0.03), k["eye"]

    def low(P):
        a = np.abs(np.arctan2(P[:, 0], -(P[:, 2] - k["c"][2])))
        t = np.interp(a, [0, 0.55, 1.15, 1.75, 2.4, 3.15], [front, front - 0.02, (front + side) / 2 + 0.02, side, (side + back) / 2, back])
        return P[:, 1] - e[1] - t - 0.02 * noise(P * 14, 1, seed + 5)

    def f(P):
        a = np.arctan2(P[:, 0], -(P[:, 2] - k["c"][2]))
        d = big(P) - thick - volume * step(0.0, 0.3, P[:, 1] - e[1]) * (1 - 0.6 * bump(P[:, 0] - part, 0.04))
        d = d - wild * noise(np.stack([a * 7, P[:, 1] * 2.2, P[:, 2] * 2], 1), 1, seed, 2) - 0.010 * noise(np.stack([a * 26, P[:, 1] * 3.0, P[:, 2] * 5], 1), 1, seed + 2)
        return -smin(-d, low(P), 0.05)
    s = U(S(f, HAIR), *extra, k=0.03) if extra else S(f, HAIR)
    if band is not None:
        s = U(s, band)
    return Part("hair", s, ((-0.75, NECK - 0.5, -0.95), (0.75, 6.75, 0.85)), tris, "Head", step=0.0135, size=1.3, flow=hairflow(k), seed=seed)


def lock(points, r0, r1, m=HAIR, flat=0.65, n=6, bias=0.45):
    """a strand of hair through points, thickest near its middle"""
    q = curve(points, n, False)
    t = np.linspace(0, 1, len(q))
    r = r0 * np.clip(np.minimum(t / 0.18 + 0.5, 1), 0, 1) * (1 - t ** 1.7) + r1 * t
    return tube(q, r, m)


def braid(points, r=0.07, m=HAIR, tie=ROPE, n=8, f=7.0):
    """three strands plaited along points"""
    q = curve(points, n, False)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    t = np.gradient(q, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    side = np.cross(t, np.roll(t, 1, 0) + [0.3, 0.1, 0.9])
    side /= np.linalg.norm(side, axis=1, keepdims=True) + 1e-9
    up = np.cross(t, side)
    out = []
    w = np.interp(L / L[-1], [0, 0.1, 0.8, 1], [1, 1, 0.8, 0.45])
    for i in range(3):
        a = L * f / 0.5 + i * TAU / 3
        out.append(tube(q + (side * (np.sin(a) * 0.62)[:, None] + up * (np.sin(2 * a) * 0.30)[:, None]) * (r * w)[:, None], r * 0.62 * w, m))
    end = q[-1]
    d = t[-1]
    return U(*out, tube([end - d * 0.04, end + d * 0.03], r * 0.62, tie), tube([end + d * 0.02, end + d * r * 2.2], [r * 0.6, 0.008], m))


def beard(m, long=0.25, wide=1.0, tris=700, seed=3, mustache=True, extra=(), split=0.0):
    k = skull(m)
    big, e, c = m.field("head", 0.02), k["eye"], k["c"]
    chin = e[1] - 0.42

    def f(P):
        a = np.arctan2(P[:, 0], -(P[:, 2] - c[2]))
        up = np.interp(np.abs(a), [0, 0.18, 0.42, 0.9, 1.35, 1.7], [e[1] - 0.315, e[1] - 0.29, e[1] - 0.20, e[1] - 0.12, e[1] - 0.02, e[1] + 0.04])
        n = 0.018 * noise(np.stack([a * 9, P[:, 1] * 2.4, P[:, 2]], 1), 1, seed, 2) + 0.010 * noise(np.stack([a * 30, P[:, 1] * 3.2, P[:, 2] * 3], 1), 1, seed + 2)
        d = big(P) - 0.035 * wide - n
        # the hanging part
        y = chin - P[:, 1]
        t = np.clip(y / max(long, 0.02), -0.4, 1.2)
        r = 0.20 * wide * np.sqrt(np.clip(1 - np.maximum(t, 0) ** 1.6, 0, 1)) + 0.004
        z0 = e[2] + 0.17 - 0.05 * t
        hang = (np.hypot(np.abs(P[:, 0]) - split * np.clip(t, 0, 1), (P[:, 2] - z0) * 1.15) - r - n * 1.4) * 0.8
        hang = np.maximum(hang, np.maximum((t - 1.12) * long, P[:, 1] - chin - 0.13))
        d = smin(np.maximum(d, P[:, 1] - up), hang, 0.07)
        d = np.maximum(d, (np.abs(a) - 1.62) * 0.3)
        mouth = np.hypot(P[:, 0] / 0.105, (P[:, 1] - e[1] + 0.268) / 0.034) - 1
        return -smin(-d, mouth * 0.034, 0.012)
    parts = [S(f, HAIR)]
    if mustache:
        for s in (1, -1):
            parts.append(tube(curve([(0.012 * s, e[1] - 0.205, e[2] - 0.132), (0.07 * s, e[1] - 0.225, e[2] - 0.108), (0.125 * s, e[1] - 0.275, e[2] - 0.045), (0.150 * s, e[1] - 0.36, e[2] + 0.0)], 5, False), np.interp(np.linspace(0, 1, 16), [0, 0.4, 1], [0.026, 0.036, 0.010]), HAIR))
    s = U(*parts, *extra, k=0.02)
    fl = lambda P: np.stack([P[:, 0] * 0.6, np.full(len(P), -1.0), -(P[:, 2] - c[2]) * 0.15], 1)
    return Part("beard", s, ((-0.5, NECK - 0.75, -0.95), (0.5, e[1] + 0.12, 0.25)), tris, lambda P: {"Head": np.full(len(P), 0.9), "Chest": np.full(len(P), 0.1)}, step=0.012, size=1.4, flow=fl, seed=seed)


def on(m, s):
    """a shape modelled around the middle of the skull"""
    return s.move(*skull(m)["c"])


def hat(m, s, lo, hi, tris, name="helm", step_=0.0135, **o):
    c = skull(m)["c"]
    return Part(name, on(m, s), (c + np.asarray(lo, float), c + np.asarray(hi, float)), tris, "Head", step=step_, size=o.pop("size", 1.25), **o)


def oval(P, y, rx, zf, zb):
    """distance from an oval column: half width rx(y), reach to the front zf(y) and to the back zb(y)"""
    x, z = P[:, 0], P[:, 2]
    a, f, b = rx(y), zf(y), zb(y)
    r = np.where(z < 0, f, b)
    q = np.sqrt((x / a) ** 2 + (z / r) ** 2)
    g = np.sqrt((x / a / a) ** 2 + (z / r / r) ** 2) + 1e-6
    return q * (q - 1) / g


def holes(points, r, deep=0.3, axis=2):
    """a set of round bores"""
    p = pts(points)

    def f(P):
        d = np.full(len(P), 9, F)
        for q in p:
            e = P - q
            d = np.minimum(d, np.hypot(e[:, 0], e[:, 1]) if axis == 2 else np.hypot(e[:, 1], e[:, 2]))
        return d - F(r)
    return S(f)


# ---------------------------------------------------------------- knights
def bellhelm(m, tris=1500):
    e = skull(m)["eye"] - skull(m)["c"]
    ys = [-0.52, -0.46, -0.40, -0.30, -0.12, 0.10, 0.30, 0.44, 0.53, 0.585, 0.61]
    rx = lambda y: np.interp(y, ys, [0.565, 0.560, 0.525, 0.478, 0.432, 0.405, 0.372, 0.318, 0.235, 0.120, 0.004])
    zf = lambda y: rx(y) * 1.12
    base = S(lambda P: np.maximum(oval(P, P[:, 1], rx, zf, zf) * 0.92, P[:, 1] - 0.612).astype(F))
    s = X(base.shell(0.05), half((0, -1, 0), 0.515))
    g = lambda P: 0.014 * (bump(P[:, 1] + 0.40, 0.014) + bump(P[:, 1] + 0.345, 0.010) + bump(P[:, 1] - 0.36, 0.013) + bump(P[:, 1] - 0.415, 0.009)) + 0.010 * step(0.05, 0.25, noise(np.stack([np.arctan2(P[:, 0], P[:, 2]) * 8, P[:, 1] * 30, P[:, 0] * 0], 1), 1, 9)) * (np.abs(P[:, 1] + 0.255) < 0.045)
    s = s.push(lambda P: g(P) * (base(P) > 0))
    ey = e[1] + 0.005
    # the brass cross around the sight
    cross = lambda P: np.minimum(np.maximum(np.abs(P[:, 1] - ey) - 0.060, np.abs(P[:, 0]) - 0.33), np.maximum(np.abs(P[:, 0]) - 0.050, np.maximum(P[:, 1] - 0.33, -0.39 - P[:, 1])))
    plate_ = S(lambda P: np.maximum(np.maximum(np.abs(base(P) - 0.036) - 0.016, cross(P)), P[:, 2] + 0.05).astype(F), TRIM)
    s = U(s, plate_)
    slit = S(lambda P: np.maximum(np.maximum(np.abs(P[:, 1] - ey) - 0.021, np.abs(np.abs(P[:, 0]) - 0.155) - 0.125), P[:, 2] + 0.1).astype(F))
    br = holes([(x * sx, y, -0.4) for sx in (1, -1) for x, y in [(0.115, -0.09), (0.115, -0.16), (0.175, -0.125), (0.175, -0.195), (0.235, -0.09), (0.235, -0.16)]], 0.014)
    s = D(s, slit, X(br, half((0, 0, 1), -0.1)), m=VOID)
    s = s.paint(lambda P, n: np.where((P[:, 1] < -0.445) | (np.abs(P[:, 1] - 0.385) < 0.045) | (np.abs(P[:, 1] + 0.372) < 0.040), np.where(n == VOID, n, TRIM), n))
    inside = S(lambda P: np.maximum(base(P) + 0.07, -0.46 - P[:, 1]).astype(F), VOID)
    riv = U(*[ball(0.020, TRIM).move(x, y, z) for x, y, z in snap(S(lambda P: base(P) - 0.05), pts([(sx * a, b, -0.45) for sx in (1, -1) for a, b in ((0.30, ey), (0.09, ey + 0.045), (0.09, ey - 0.045), (0.0, 0.29), (0.0, -0.33), (0.0, -0.15), (0.0, 0.16))]), 8, far=0.5)])
    crown = U(cyl(0.10, 0.05, 0.02, TRIM).move(0, 0.63, 0), *[tube(curve([(0.085, 0.64, 0), (0.115, 0.74, 0), (0.06, 0.83, 0), (0, 0.85, 0)], 5, False), 0.030, TRIM).ring(6, 1) if False else torus(0.095, 0.030, TRIM).scale(1, 1, 1.15).rot(90, a, 0).move(0, 0.72, 0) for a in (0, 90)], ball(0.045, TRIM).move(0, 0.84, 0))
    return hat(m, U(s, inside, riv, crown), (-0.68, -0.60, -0.75), (0.68, 0.95, 0.75), tris)



def skinned(m, soft=0.03):
    """the head's own surface, around the middle of the skull"""
    c = skull(m)["c"].astype(F)
    H_ = m.field("head", soft)
    return S(lambda P: H_(P + c))


def flame(h=0.13, r=0.034):
    return spin([(0.0, 0.0), (r * 0.8, 0.02), (r, h * 0.28), (r * 0.62, h * 0.6), (r * 0.2, h * 0.86), (0.0, h)], GLOW)


def hood(m, mat=CLOTH, open_=(0.25, 0.32), y=-0.06, peak=0.10, long=0.62, tris=1100, rim=None, inner=None, fur=None, amp=0.018, seed=0, deep=0.02, wide=0.0, t=0.045):
    """a cloth hood that falls onto the shoulders. open_: half width and half height of the face opening"""
    ys = [-0.95, -0.80, -0.66, -0.50, -0.36, -0.15, 0.10, 0.32, 0.47, 0.565, 0.60]
    rx = lambda q: np.interp(q, ys, [0.86, 0.74, 0.60, 0.47, 0.435, 0.445, 0.435, 0.365, 0.255, 0.12, 0.01]) + wide
    zf = lambda q: np.interp(q, ys, [0.62, 0.56, 0.47, 0.42, 0.43, 0.455, 0.445, 0.37, 0.25, 0.12, 0.01]) + deep
    zb = lambda q: np.interp(q, ys, [0.66, 0.60, 0.53, 0.47, 0.46, 0.50, 0.51, 0.45 + peak * 0.5, 0.36 + peak, 0.22 + peak, 0.05 + peak])

    def f(P):
        d = oval(P, P[:, 1], rx, zf, zb) * 0.85
        a = np.arctan2(P[:, 0], -P[:, 2])
        g = noise(np.stack([a * 2.4, P[:, 1] * 1.6 + np.abs(a) * 1.3, P[:, 0] * 0 + seed], 1), 1, seed, 2)
        low = step(-0.35, -0.75, P[:, 1])
        return d - amp * 1.5 * g - amp * 1.4 * low * np.sin(a * 11 + 3 * noise(P * 2, 1, seed + 2)) + 0.010 * np.sin(P[:, 1] * 30 + 4 * noise(P * 2, 1, seed + 4)) * bump(P[:, 1] + 0.42, 0.10)
    base = S(f)
    hole = lambda P: np.where(P[:, 2] < 0.1, (np.hypot(P[:, 0] / open_[0], (P[:, 1] - y) / open_[1]) - 1) * min(open_), 1.0)
    ed = [hole, lambda P: P[:, 1] + long + 0.16 * bump(np.arctan2(P[:, 0], -P[:, 2]), 0.7) * 0 + 0.02 * noise(P * 6, 1, seed + 3)]
    s = plate(base, 0.0, t, ed, 0.018, 0.035, mat, rim)
    if inner is not None:
        s = s.paint(lambda P, n: np.where((base(P) < -0.008) & (n == mat), inner, n))
    x, z = max(rx(-long), 0.55) + 0.14, max(zb(-long), 0.62) + 0.16
    out = [hat(m, s, (-x, -long - 0.08, -z), (x, 0.78, z + 0.05), tris, "hood", step_=0.0145)]
    out[0].skin = neckskin
    if fur is not None:
        def ruff(P):
            q = np.hypot(P[:, 0] / open_[0], (P[:, 1] - y) / open_[1])
            e = (q - 1.10) * min(open_)
            n = noise(np.stack([np.arctan2(P[:, 0], P[:, 1] - y) * 7, q * 3, P[:, 2] * 3], 1), 1, 3, 2)
            return (np.hypot(e, (base(P) - 0.02) * 0.9) - 0.092 - 0.035 * n) * 0.8
        r = X(S(ruff, fur), half((0, 0, 1), 0.1))
        fl = lambda P: np.stack([P[:, 0], P[:, 1] - skull(m)["c"][1] - y, -0.55 * np.ones(len(P))], 1)
        out.append(hat(m, r, (-0.58, -0.62, -0.85), (0.58, 0.55, 0.15), 520, "ruff", flow=fl))
    return out


def mane(m, long=1.1, wide=0.33, thick=0.13, tris=620, seed=0, wave=0.02, top=0.12, z0=0.27, tip=0.5, back=0.50):
    """loose hair down the back"""
    c = skull(m)["c"]
    ys = [-long, -long * 0.8, -0.72, -0.45, -0.2, top]
    zc = lambda y: np.interp(y, ys, [back + 0.05, back + 0.05, back, 0.40, 0.31, z0])

    def f(P):
        y = P[:, 1]
        t = np.clip((top - y) / (top + long), 0, 1)
        w = wide * (0.85 + 0.35 * np.sin(np.clip(t * 1.25, 0, 1) * math.pi) ** 1) * (1 - (1 - tip) * step(0.6, 1.0, t))
        d = thick * (1 - 0.55 * step(0.55, 1.0, t))
        x = P[:, 0] + wave * np.sin(y * 7 + seed) * t
        q = np.hypot(x / w, (P[:, 2] - zc(y)) / d)
        s = noise(np.stack([x * 16, y * 1.6 + seed, P[:, 2] * 9], 1), 1, seed, 2)
        e = (q - 1) * np.minimum(d, w) * 0.8 - 0.022 * s
        return np.maximum(e, np.maximum(y - top, -long - y + 0.10 * noise(np.stack([x * 13, P[:, 2] * 5, y * 0], 1), 1, seed + 3, 2) + 0.06 * (x / wide) ** 2))
    p = hat(m, S(f, HAIR), (-wide * 1.45, -long - 0.12, z0 - thick - 0.14), (wide * 1.45, top + 0.05, back + thick + 0.18), tris, "mane", flow=lambda P: np.tile([[0, -1.0, 0.05]], (len(P), 1)), seed=seed)

    def skin(P):
        y = P[:, 1] - c[1]
        t = smooth((y + 0.75) / 0.6)
        return {"Head": t, "Chest": 1 - t}
    p.skin = skin
    return p


def bun(m, at, r=(0.17, 0.15, 0.16), tie=None, tris=220, twist=1.0, seed=0, axis=(0, 1, 0)):
    """a wound knot of hair"""
    c = skull(m)["c"] + np.asarray(at, float)
    ax = np.asarray(axis, float) / np.linalg.norm(axis)
    M = look(np.zeros(3), ax, (0.1, 0.2, 1))

    def f(P):
        a = np.arctan2(P[:, 1], P[:, 0])
        e = egg(r[0], r[2], r[1])(P)
        return e - 0.012 * np.sin(a * 3 * twist + P[:, 2] * 22 + seed) - 0.008 * noise(np.stack([a * 6, P[:, 2] * 9, P[:, 0] * 0], 1), 1, seed)
    s = S(f, HAIR).at(M).move(*np.asarray(at, float))
    parts = [s]
    if tie is not None:
        parts.append(torus(r[0] * 0.78, 0.028, tie).at(look(np.asarray(at, float) - ax * r[1] * 0.72, ax) @ frame(rx=90)))
    R = max(r) + 0.08

    def fl(P):
        d = P - c
        return np.cross(d, ax) + 0.5 * ax * (twist)
    return hat(m, U(*parts), np.asarray(at) - R, np.asarray(at) + R, tris, "bun", flow=fl, seed=seed)


def feather(points, w=0.09, t=0.012, mat=FEATHER, n=7, curl=0.0, quill=BONE, side=None, notch=0):
    """a feather along a curve; side: direction across the vane"""
    q = curve(points, n, False)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    T = np.gradient(q, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    sd = np.asarray(side if side is not None else [1, 0, 0], float)
    q32 = q.astype(F)

    def f(P):
        # nearest point of the quill
        i = nearest(pts(P), q32)
        e = P - q[i]
        a = (e * T[i]).sum(1)
        s = (L[i] + a) / L[-1]
        e = e - T[i] * a[:, None]
        x = e @ sd
        nrm = np.linalg.norm(e - x[:, None] * sd, axis=1)
        prof = w * np.clip(np.sin(np.clip(s, 0, 1) ** 0.75 * math.pi), 0, 1) ** 0.55
        prof = prof * (1 - 0.16 * (notch > 0) * (saw(s * notch + 0.3 * np.abs(x) / w) < 0.12))
        d = np.maximum(np.abs(x) - prof, nrm - t * (1.0 - 0.6 * np.abs(x) / w))
        d = np.maximum(d, np.maximum(-s, s - 1) * L[-1])
        stem = np.maximum(np.linalg.norm(e, axis=1) - 0.013 * (1.2 - s), np.maximum(-s, s - 1) * L[-1])
        return np.minimum(d * 0.8, stem)
    s = S(f, mat)
    return s


# ---------------------------------------------------------------- knights
def candlecrown(m):
    """a nun of war: white coif, dark veil, a crown of burning candles"""
    e = skull(m)["eye"] - skull(m)["c"]
    H_ = skinned(m, 0.05)
    y0 = e[1] - 0.04
    hole = lambda P: np.where(P[:, 2] < 0, (np.hypot(P[:, 0] / 0.235, (P[:, 1] - y0) / 0.285) - 1) * 0.23, 1.0)
    cone = lambda P: np.hypot(P[:, 0] * 0.92, P[:, 2] - 0.05) - np.interp(P[:, 1], [-0.86, -0.66, -0.46, -0.30], [0.56, 0.42, 0.30, 0.29])
    base = S(lambda P: smin(H_(P), cone(P), 0.10) - 0.010 * np.sin(np.arctan2(P[:, 0], P[:, 2]) * 9) * step(-0.3, -0.6, P[:, 1]))
    coif = plate(base, 0.045, 0.04, [hole, lambda P: P[:, 1] + 0.80, lambda P: 0.42 - P[:, 1]], 0.008, 0.022, PAPER, None)
    out = [face(m, iris=(96, 110, 90), brow=0.75), hat(m, coif, (-0.68, -0.88, -0.68), (0.68, 0.48, 0.75), 620, "coif")]
    out[1].skin = neckskin
    out += hood(m, CLOTH2, (0.315, 0.40), 0.04, 0.02, 0.70, 900, TRIM, None, deep=-0.015, wide=0.012, seed=3)
    # the crown
    R, y1 = 0.455, 0.27
    q = lambda P: np.hypot(P[:, 0], (P[:, 2] - 0.02) * 0.95)
    ringy = S(lambda P: np.maximum(np.abs(q(P) - R) - 0.020 - 0.010 * bump(np.abs(P[:, 1] - y1) - 0.05, 0.014), np.abs(P[:, 1] - y1) - 0.062), TRIM)
    parts = [ringy]
    r = np.random.default_rng(4)
    for i, a in enumerate(np.radians([-150, -112, -76, -44, -14, 14, 44, 76, 112, 150])):
        h = [0.16, 0.20, 0.17, 0.25, 0.31, 0.27, 0.22, 0.18, 0.21, 0.15][i]
        p = np.array([math.sin(a) * (R + 0.012), y1 + 0.075, -math.cos(a) * (R + 0.012) / 0.95 + 0.02])
        parts += [cyl(0.074, 0.012, 0.006, TRIM).move(*p), cyl(0.044, h / 2, 0.012, WAX).push(lambda P: 0.008 * noise(P * [22, 5, 22], 1, i)).move(p[0], p[1] + h / 2, p[2])]
        for k in range(3):
            b = r.uniform(0, TAU)
            d = np.array([math.cos(b), 0, math.sin(b)]) * 0.042
            parts.append(tube([p + d + [0, h - 0.01, 0], p + d * 1.12 + [0, h * r.uniform(0.25, 0.7), 0]], [0.013, 0.019], WAX))
        parts.append(flame().move(p[0], p[1] + h + 0.010, p[2]))
    parts += [egg(0.045, 0.06, 0.03, TRIM).move(0, y1 + 0.03, -R / 0.95 - 0.02)]
    out.append(hat(m, U(*parts), (-0.60, 0.16, -0.62), (0.60, 0.84, 0.62), 1500, "crown", step_=0.0115, keep=False))
    return out


def gatehelm(m):
    """a helmet like a gatehouse: battlements on top, a portcullis for a visor"""
    a, b, y0, y1 = 0.415, 0.475, -0.50, 0.46

    def sq(P, ra, rb, n=4.0):
        q = (np.abs(P[:, 0] / ra) ** n + np.abs((P[:, 2] - 0.0) / rb) ** n) ** (1 / n)
        return (q - 1) * np.minimum(ra, rb)
    wall = lambda P: sq(P, a + 0.03 * step(-0.3, y0, P[:, 1]), b + 0.03 * step(-0.3, y0, P[:, 1]))
    top = lambda P: P[:, 1] - y1 - 0.075 * (np.sin(np.arctan2(P[:, 0], P[:, 2]) * 8 + 0.35) > 0)
    s = S(lambda P: np.maximum(np.abs(wall(P) + 0.03) - 0.032, np.maximum(top(P), y0 - P[:, 1])).astype(F), STEEL)
    s = U(s, S(lambda P: np.maximum(wall(P) + 0.03, np.abs(P[:, 1] - y1 + 0.06) - 0.03).astype(F), STEEL))
    gate = S(lambda P: np.maximum(np.maximum(np.abs(P[:, 0]) - 0.245, np.maximum(P[:, 1] - 0.10 - 0.10 * np.sqrt(np.clip(1 - (P[:, 0] / 0.245) ** 2, 0, 1)), -0.36 - P[:, 1])), P[:, 2] + 0.12).astype(F))
    s = D(s, gate, m=STEEL)
    rim_ = S(lambda P: np.maximum(np.abs(wall(P)) - 0.022, np.maximum(np.abs(gate.fn(P) - 0.028) - 0.028, P[:, 2] + 0.15)).astype(F), TRIM)
    bars = [tube([(x, 0.22, -b + 0.012), (x, -0.355, -b + 0.012), (x, -0.42, -b + 0.012)], [0.020, 0.020, 0.004], DARK) for x in (-0.19, -0.095, 0, 0.095, 0.19)]
    bars += [tube([(-0.25, y, -b - 0.004), (0.25, y, -b - 0.004)], 0.017, DARK) for y in (0.10, -0.03, -0.16, -0.29)]
    nail = [ball(0.021, TRIM).move(x, y, -b - 0.016) for x in (-0.19, -0.095, 0, 0.095, 0.19) for y in (0.10, -0.03, -0.16, -0.29)]
    dark = S(lambda P: np.maximum(wall(P) + 0.075, np.abs(P[:, 1]) - 0.42).astype(F), VOID)
    bands = S(lambda P: np.maximum(np.abs(wall(P) - 0.008) - 0.014, np.minimum(np.abs(P[:, 1] - y1 + 0.10) - 0.040, np.abs(P[:, 1] - y0 - 0.045) - 0.045)).astype(F), TRIM)
    ang = np.radians([28, 52, 76, 104, 128, 152, 180, 208, 232, 256, 284, 308, 332])
    pin = [(math.sin(t) * 0.9, y, -math.cos(t) * 0.9) for t in ang for y in (y1 - 0.10, y0 + 0.045)]
    o = np.array(pin)
    pv = hit(S(lambda P: wall(P).astype(F)), o, -o * [1, 0, 1], 1.0, 0.02)
    riv = U(*[ball(0.022, STEEL).move(*q) for q in pv])
    s = U(s, rim_, *bars, *nail, dark, D(bands, gate), riv)
    s = s.push(lambda P: 0.003 * noise(P * 9, 1, 3))
    return [hat(m, s, (-0.55, -0.56, -0.62), (0.55, 0.60, 0.60), 1700, step_=0.0125)]


def barbute(m, crest=True):
    """an open duelist's helmet with a T-shaped sight and tall plumes"""
    e = skull(m)["eye"] - skull(m)["c"]
    ys = [-0.60, -0.50, -0.38, -0.20, 0.05, 0.25, 0.40, 0.50, 0.565, 0.59]
    rx = lambda y: np.interp(y, ys, [0.47, 0.43, 0.405, 0.405, 0.40, 0.375, 0.305, 0.205, 0.09, 0.004])
    zf = lambda y: np.interp(y, ys, [0.42, 0.43, 0.46, 0.485, 0.46, 0.415, 0.33, 0.22, 0.10, 0.004])
    zb = lambda y: np.interp(y, ys, [0.56, 0.49, 0.45, 0.45, 0.47, 0.44, 0.355, 0.24, 0.11, 0.004])
    base = S(lambda P: oval(P, P[:, 1], rx, zf, zb) * 0.9 - 0.022 * bump(P[:, 0], 0.035) * step(-0.1, 0.2, P[:, 1]))

    def tee(P):
        x, y = np.abs(P[:, 0]), P[:, 1] - e[1]
        eyes = np.maximum(np.abs(y - 0.005 - 0.10 * x) - 0.085 + 0.10 * np.maximum(x - 0.12, 0), x - 0.265)
        slot = np.maximum(x - 0.055 - 0.12 * np.clip(-y - 0.05, 0, 0.5), y)
        return np.where(P[:, 2] < 0, smin(eyes, slot, 0.03), 1.0)
    s = plate(base, 0.0, 0.05, [tee, lambda P: P[:, 1] + 0.55 - 0.08 * bump(P[:, 0], 0.2) * (P[:, 2] < 0) + 0.05 * (P[:, 2] > 0.2), lambda P: 0.60 - P[:, 1]], 0.016, 0.030, STEEL, TRIM)
    s = s.paint(lambda P, n: np.where((np.abs(P[:, 1] - 0.23) < 0.030) & (base(P) > 0), TRIM, n))
    ring_ = [ball(0.020, TRIM).move(*q) for q in ringpts(base, 0.03, 0.23, 14, 20, 340)]
    comb = X(S(lambda P: np.maximum(np.abs(P[:, 0]) - 0.012, np.abs(base(P) - 0.03) - 0.055).astype(F), TRIM), half((0, -1, 0), -0.12))
    comb = comb.push(lambda P: 0.010 * np.cos(np.arctan2(P[:, 1], P[:, 2]) * 34))
    out = [face(m, iris=(70, 92, 110), brow=1.1), hat(m, U(s, comb, *ring_, tube([(0, 0.42, 0.34), (0, 0.60, 0.42)], [0.045, 0.055], TRIM)), (-0.58, -0.66, -0.62), (0.58, 0.74, 0.66), 1250)]
    if crest:
        out.append(beard(m, 0.12, 0.8, 420, mustache=True))
        F_ = []
        for i, (x, l, up, mt) in enumerate([(-0.10, 0.95, 0.30, CLOTH), (0.10, 0.95, 0.28, CLOTH), (-0.05, 1.15, 0.42, CLOTH2), (0.06, 1.10, 0.46, CLOTH2), (0.0, 1.30, 0.52, CLOTH)]):
            F_.append(feather([(x * 0.2, 0.58, 0.41), (x * 0.9, 0.62 + up, 0.52), (x * 1.8, 0.62 + up * 0.95, 0.52 + l * 0.45), (x * 2.4, 0.42 + up * 0.35, 0.52 + l * 0.80), (x * 2.8, 0.05 + up * 0.1, 0.52 + l * 0.95)], 0.125, 0.030, mt, side=(1, 0.05 * i, 0), notch=13))
        fl = lambda P: np.stack([np.sign(P[:, 0]) * 0.8 + P[:, 0], -(P[:, 2] - 0.8) * 0.8, np.ones(len(P)) * 0.9], 1)
        out.append(hat(m, U(*F_), (-0.52, -0.10, 0.28), (0.52, 1.28, 1.90), 900, "plume", step_=0.016, flow=fl, size=0.9))
    return out


# ---------------------------------------------------------------- north
def icehelm(m):
    """a boarding helmet with an eye guard, walrus tusks and a comb of ice; thick braids"""
    k = skull(m)
    e = k["eye"] - k["c"]
    H_ = skinned(m, 0.06)
    dome = egg(0.405, 0.47, 0.455).move(0, 0.06, 0.0)
    base = S(lambda P: smin(H_(P) - 0.02, dome(P), 0.04))
    yb = e[1] + 0.115
    cap = plate(base, 0.02, 0.045, [lambda P: P[:, 1] - yb + 0.10 * step(0.0, 0.3, P[:, 2])], 0.018, 0.045, STEEL, TRIM)
    cap = cap.push(lambda P: 0.016 * np.minimum(bump(P[:, 0], 0.045) + bump(P[:, 2], 0.045), 1) * (P[:, 1] > yb))
    cap = cap.paint(lambda P, n: np.where((P[:, 1] > yb + 0.05) & ((np.abs(P[:, 0]) < 0.05) | (np.abs(P[:, 2]) < 0.05)), TRIM, n))
    # spectacle guard and nasal
    spec = []
    for s_ in (1, -1):
        a = np.linspace(0, TAU, 17)[:-1]
        spec.append(tube(np.array([(s_ * (0.118 + 0.118 * math.cos(t)), e[1] + 0.004 + 0.095 * math.sin(t), -0.40 + 0.16 * (0.118 + 0.118 * math.cos(t)) ** 1.4 * 2.0) for t in np.append(a, a[0])]), 0.026, STEEL))
    spec.append(tube([(0, yb + 0.02, -0.43), (0, e[1] - 0.02, -0.475), (0, e[1] - 0.17, -0.505)], [0.034, 0.030, 0.040], TRIM))
    cheeks = X(S(lambda P: np.abs(base(P) - 0.02) - 0.020, STEEL), S(lambda P: (np.hypot((np.abs(P[:, 0]) - 0.42) / 0.30, (P[:, 1] + 0.12) / 0.30) - 1) * 0.3), S(lambda P: P[:, 2] - 0.06 - 0.3 * np.maximum(0, P[:, 1])), k=0.012)
    tusks = [tube(curve([(s_ * 0.33, -0.10, -0.20), (s_ * 0.36, -0.22, -0.33), (s_ * 0.31, -0.40, -0.44), (s_ * 0.22, -0.60, -0.46)], 6, False), np.linspace(0.055, 0.006, 19), BONE) for s_ in (1, -1)]
    cups = [torus(0.060, 0.022, TRIM).at(look(np.array([s_ * 0.335, -0.115, -0.215]), np.array([s_ * 0.2, -0.75, -0.75])) @ frame(rx=90)) for s_ in (1, -1)]
    shards = []
    r = np.random.default_rng(3)
    for i, z in enumerate(np.linspace(-0.30, 0.36, 8)):
        y = 0.06 + 0.47 * math.sqrt(max(0.02, 1 - (z / 0.47) ** 2))
        h = [0.15, 0.26, 0.38, 0.34, 0.42, 0.30, 0.24, 0.14][i]
        tl = z * 60 + r.uniform(-8, 8)
        shards.append(spin([(0.0, -0.06), (0.06, -0.04), (0.055, h * 0.45), (0.0, h)], ICE).map(lambda P, a=r.uniform(0, 6): np.stack([(np.abs(P[:, 0]) + np.abs(P[:, 2])) * 0.80, P[:, 1], P[:, 0] * 0], 1)).rot(0, 40 * i, 0).rot(tl, 0, r.uniform(-10, 10)).move(0, y - 0.02, z))
    out = [face(m, iris=(120, 160, 190), brow=0.9), hat(m, U(cap, *spec, cheeks, *tusks, *cups, *shards), (-0.60, -0.68, -0.66), (0.60, 1.04, 0.62), 1700)]
    out.append(hair(m, 0.05, 0.10, -0.46, -0.30, tris=500, seed=5))
    for s_ in (1, -1):
        out.append(hat(m, braid([(s_ * 0.34, -0.22, 0.02), (s_ * 0.40, -0.50, -0.08), (s_ * 0.36, -0.80, -0.42), (s_ * 0.32, -1.15, -0.56), (s_ * 0.33, -1.50, -0.58)], 0.085, tie=TRIM), (min(s_ * 0.2, s_ * 0.56), -1.76, -0.80), (max(s_ * 0.2, s_ * 0.56), -0.10, 0.18), 380, "braid", flow=lambda P: np.tile([[0.15, -1, 0]], (len(P), 1))))
        out[-1].skin = lambda P: (lambda t: {"Head": t, "Chest": 1 - t})(smooth((P[:, 1] - k["c"][1] + 0.62) / 0.35))
    return out


def snowhood(m):
    """fur-lined hood, bone snow goggles, scarf over the mouth"""
    k = skull(m)
    e = k["eye"] - k["c"]
    H_ = skinned(m, 0.03)
    out = [face(m, iris=(70, 50, 34), brow=1.1, tris=1100)]
    out += hood(m, CLOTH, (0.285, 0.36), 0.0, 0.05, 0.66, 1000, None, None, fur=FUR, seed=2, deep=0.03, wide=0.015)
    a = lambda P: np.arctan2(P[:, 0], -P[:, 2])
    y = lambda P: P[:, 1] - e[1]
    bar = S(lambda P: -smin(-(np.abs(H_(P) - 0.050) - 0.030), -np.maximum(np.abs(y(P) - 0.01 + 0.05 * bump(P[:, 0], 0.05)) - 0.085 + 0.02 * np.abs(P[:, 0]), np.abs(P[:, 0]) - 0.262), 0.03), BONE)
    slit = S(lambda P: np.maximum(np.abs(y(P) + 0.004) - 0.014, np.abs(np.abs(P[:, 0]) - 0.125) - 0.080).astype(F))
    bar = D(X(bar, half((0, 0, 1), 0.0)), slit, m=VOID)
    bar = bar.push(lambda P: -0.006 * (np.abs(np.abs(y(P) - 0.01) - 0.058) < 0.007) * (np.abs(P[:, 0]) < 0.24))
    strap_ = S(lambda P: np.maximum(np.maximum(np.abs(H_(P) - 0.045) - 0.012, np.abs(y(P) - 0.01) - 0.026), 0.25 - np.abs(P[:, 0])).astype(F), LEATHER)
    f = lambda P: H_(P) - 0.045 - 0.020 * np.sin(P[:, 1] * 38 + 2 * np.abs(P[:, 0]) * 6 + 2 * noise(P * 3, 1, 4)) - 0.012 * noise(P * 8, 1, 2)
    wrap_ = S(lambda P: -smin(-(np.abs(f(P)) - 0.028), -np.maximum(P[:, 1] - e[1] + 0.165 + 0.10 * bump(P[:, 0], 0.09) * -0.4, -0.62 - P[:, 1]), 0.02), CLOTH2)
    out.append(hat(m, U(bar, strap_, wrap_), (-0.50, -0.66, -0.62), (0.50, 0.22, 0.52), 760, "goggles"))
    return out


def antlercrown(m):
    """a seer: antlers, a brow band of rune stones, war paint, long red hair"""
    k = skull(m)
    e = k["eye"] - k["c"]

    def warpaint(P, n, _):
        y, x = P[:, 1] - k["eye"][1], np.abs(P[:, 0])
        return np.where((n == SKIN) & (P[:, 2] < k["c"][2]) & (((np.abs(y - 0.01) < 0.052 - 0.06 * np.maximum(x - 0.15, 0)) & (x > 0.02)) | ((x < 0.013) & (y < -0.30) & (y > -0.47)) | ((np.abs(x - 0.10) < 0.010) & (y < -0.04) & (y > -0.20))), DARK, n)
    out = [face(m, iris=(110, 200, 205), brow=0.8, paint=warpaint)]
    out.append(hair(m, 0.055, 0.17, -0.44, -0.30, tris=760, seed=8, volume=0.03, part=0.0))
    H_ = skinned(m, 0.05)
    yb = e[1] + 0.205
    slope = lambda P: P[:, 1] - yb - 0.10 * (P[:, 2] + 0.35) * -0.35
    band_ = S(lambda P: np.maximum(np.abs(H_(P) - 0.085) - 0.020, np.abs(slope(P)) - 0.042).astype(F), LEATHER)
    stones = []
    for a in (-52, -26, 0, 26, 52):
        t = math.radians(a)
        p = hit(S(lambda P: H_(P)), [[math.sin(t), yb - 0.012, -math.cos(t)]], [[-math.sin(t), 0, math.cos(t)]], 1.0, 0.105)[0]
        M = look(p, np.array([math.sin(t), 0.1, -math.cos(t)]))
        stones += [box(0.048, 0.060, 0.016, 0.014, BONE).at(M), tube([(0, -0.036, 0.016), (0, 0.036, 0.016)], 0.007, GLOW).at(M), tube([(0, 0.010, 0.016), (0.022, 0.034 if a % 52 else -0.02, 0.016)], 0.007, GLOW).at(M)]
    antl = []
    for s_ in (1, -1):
        main = curve([(s_ * 0.27, 0.30, 0.02), (s_ * 0.40, 0.52, 0.10), (s_ * 0.62, 0.74, 0.14), (s_ * 0.70, 1.02, 0.02), (s_ * 0.62, 1.30, -0.14)], 7, False)
        antl.append(tube(main, np.linspace(0.050, 0.008, len(main)), HORN))
        for u, d, l in ((0.16, (0.05, 0.75, -0.75), 0.24), (0.38, (0.9, 0.55, -0.25), 0.26), (0.58, (0.25, 0.7, -0.8), 0.30), (0.76, (0.95, 0.55, 0.15), 0.22)):
            p = main[int(u * (len(main) - 1))]
            d = np.array([d[0] * s_, d[1], d[2]])
            d = d / np.linalg.norm(d)
            antl.append(tube(curve([p, p + d * l * 0.6, p + d * l + [0, 0.07, 0]], 5, False), np.linspace(0.034, 0.005, 11), HORN))
        antl.append(torus(0.055, 0.022, ROPE).at(look(np.array([s_ * 0.285, 0.33, 0.03]), np.array([s_ * 0.45, 0.85, 0.2])) @ frame(rx=90)))
        for i, y in enumerate((-0.06, -0.20)):  # charms that hang from the band
            antl.append(egg(0.024, 0.040, 0.024, BONE if i else TRIM).move(s_ * 0.415, yb + y - 0.03, -0.10))
        antl.append(tube([(s_ * 0.40, yb - 0.02, -0.10), (s_ * 0.415, yb - 0.26, -0.10)], 0.008, ROPE))
    out.append(hat(m, U(band_, *stones, U(*antl, k=0.012)), (-0.98, -0.12, -0.66), (0.98, 1.42, 0.56), 1500, "antlers", step_=0.0135))
    out.append(mane(m, 1.25, 0.34, 0.14, 700, 3, 0.03))
    for s_ in (1, -1):
        out.append(hat(m, braid([(s_ * 0.31, -0.12, -0.10), (s_ * 0.36, -0.42, -0.20), (s_ * 0.33, -0.78, -0.44), (s_ * 0.28, -1.20, -0.60)], 0.055, tie=TRIM), (min(s_ * 0.18, s_ * 0.48), -1.40, -0.76), (max(s_ * 0.18, s_ * 0.48), -0.02, 0.04), 260, "braid", flow=lambda P: np.tile([[0.15, -1, 0]], (len(P), 1))))
        out[-1].skin = lambda P: (lambda t: {"Head": t, "Chest": 1 - t})(smooth((P[:, 1] - k["c"][1] + 0.62) / 0.35))
    return out


def whalecap(m):
    """a leather cap under the jaw bones of a whale; a big sea beard"""
    k = skull(m)
    e = k["eye"] - k["c"]
    H_ = skinned(m, 0.05)
    yb = e[1] + 0.14
    base = S(lambda P: H_(P) - 0.012 * noise(P * 7, 1, 3) - 0.010 * bump(P[:, 0], 0.02))
    cap = plate(base, 0.045, 0.045, [lambda P: P[:, 1] - np.interp(P[:, 2], [-0.2, 0.05, 0.12, 0.5], [yb, yb - 0.10, -0.34, -0.44])], 0.014, 0.035, LEATHER, FUR)
    jaws = []
    for s_ in (1, -1):
        q = curve([(s_ * 0.05, 0.30, -0.56), (s_ * 0.20, 0.33, -0.44), (s_ * 0.38, 0.30, -0.16), (s_ * 0.44, 0.20, 0.16), (s_ * 0.36, 0.06, 0.42)], 7, False)
        jaws.append(tube(q, np.interp(np.linspace(0, 1, len(q)), [0, 0.5, 1], [0.030, 0.062, 0.050]), BONE))
        for u in np.linspace(0.08, 0.80, 9):
            p = q[int(u * (len(q) - 1))]
            o = np.array([p[0], 0, p[2]]) / np.linalg.norm([p[0], p[2]])
            jaws.append(tube(curve([p + [0, 0.03, 0], p + [0, 0.12, 0] + o * 0.03, p + [0, 0.19 + 0.03 * math.sin(u * 9), 0] - o * 0.01], 4, False), np.linspace(0.030, 0.005, 9), BONE))
        jaws.append(torus(0.066, 0.016, ROPE).at(look(q[len(q) // 2], q[len(q) // 2 + 1] - q[len(q) // 2]) @ frame(rx=90)))
        jaws.append(torus(0.060, 0.016, ROPE).at(look(q[-5], q[-4] - q[-5]) @ frame(rx=90)))
    ridge = [egg(0.030, 0.050, 0.045, BONE).move(0, 0.06 + 0.475 * math.cos(a), 0.47 * math.sin(a)) for a in np.linspace(-0.55, 1.1, 8)]
    out = [face(m, iris=(80, 120, 140), brow=1.3), hat(m, U(cap, *jaws, *ridge), (-0.60, -0.50, -0.70), (0.60, 0.70, 0.62), 1300, flow=lambda P: np.stack([P[:, 0], -np.ones(len(P)), P[:, 2]], 1))]
    out.append(beard(m, 0.46, 1.15, 900, seed=4, split=0.0))
    out.append(hair(m, 0.04, 0.10, -0.50, -0.28, tris=420, seed=6))
    out.append(hat(m, braid([(0, -0.78, -0.24), (0.01, -0.95, -0.42), (0.0, -1.16, -0.52)], 0.075, tie=TRIM), (-0.14, -1.38, -0.68), (0.14, -0.66, -0.10), 260, "beardbraid", flow=lambda P: np.tile([[0.1, -1, 0]], (len(P), 1))))
    out[-1].skin = mix(Head=0.35, Chest=0.65)
    return out


# ---------------------------------------------------------------- japan
def mempo(m, mat=DARK, rim=TRIM, teeth=True, stache=HAIR, tris=700):
    """a lacquered half mask with a snarl, and strips that guard the throat"""
    k = skull(m)
    e = k["eye"] - k["c"]
    H_ = skinned(m, 0.02)
    y = lambda P: P[:, 1] - e[1]
    x = lambda P: np.abs(P[:, 0])

    def form(P):
        d = H_(P) - 0.035
        d = d - 0.045 * bump(y(P) + 0.40, 0.09) * bump(x(P), 0.13)            # chin
        d = d - 0.034 * bump(np.hypot((x(P) - 0.205) * 1.0, y(P) + 0.16), 0.075)   # cheekbones
        w = np.abs(y(P) + 0.235 + 0.35 * x(P) * (x(P) - 0.10)) * 1.0
        d = d - 0.026 * bump(x(P) - 0.150 - 0.05 * np.sin(y(P) * 20), 0.030) * step(-0.05, -0.12, y(P))
        return d
    base = S(form)
    top = lambda P: np.interp(x(P), [0, 0.05, 0.10, 0.20, 0.34], [-0.035, -0.07, -0.115, -0.085, 0.03]) - y(P)
    s = plate(base, 0.0, 0.035, [top, lambda P: 0.06 - P[:, 2], lambda P: y(P) + 0.49], 0.010, 0.022, mat, rim)
    mouth = S(lambda P: ((np.hypot(P[:, 0] / 0.115, (y(P) + 0.272 + 0.9 * P[:, 0] ** 2) / 0.040) - 1) * 0.04).astype(F))
    s = D(s, X(mouth, half((0, 0, 1), -0.1)), m=VOID)
    dark = X(S(lambda P: np.abs(form(P) + 0.03) - 0.012, VOID), S(lambda P: mouth(P) - 0.03), half((0, 0, 1), -0.1))
    parts = [s, dark]
    if teeth:
        for i, tx in enumerate(np.linspace(-0.080, 0.080, 7)):
            p = hit(base, [[tx, e[1] - 0.245 - 0.9 * tx * tx, -1.0]], [[0, 0, 1]], 1.0, 0.0)[0]
            parts.append(tube([p, p + [0, -0.034 if abs(tx) < 0.07 else -0.055, 0]], [0.013, 0.006], TRIM))
    gorgy = lambda P: np.hypot(P[:, 0] * 0.95, P[:, 2] + 0.02) - np.interp(P[:, 1], [-0.86, -0.46], [0.47, 0.335]) - 0.016 * saw((-0.44 - P[:, 1]) / 0.095)
    g = plate(S(gorgy), 0.0, 0.03, [lambda P: -0.45 - P[:, 1], lambda P: P[:, 1] + 0.82, lambda P: math.radians(108) * 0.4 - np.abs(np.arctan2(P[:, 0], -P[:, 2])) * 0.4], 0.0, 0.02, mat, None)
    g = g.paint(lambda P, n: np.where((np.abs(saw(np.arctan2(P[:, 0], -P[:, 2]) * 5.5) - 0.5) < 0.16) & (saw((-0.44 - P[:, 1]) / 0.095) > 0.45), LACE, np.where(saw((-0.44 - P[:, 1]) / 0.095) > 0.90, rim, n)))
    parts.append(g)
    out = [hat(m, U(*parts), (-0.56, -0.88, -0.66), (0.56, 0.12, 0.30), tris, "mempo", step_=0.0115)]
    out[0].skin = neckskin
    if stache is not None:
        st = []
        for s_ in (1, -1):
            for i in range(4):
                st.append(tube(curve([(s_ * 0.02, e[1] - 0.185, -0.505), (s_ * (0.10 + 0.01 * i), e[1] - 0.20 + 0.006 * i, -0.485), (s_ * (0.19 + 0.015 * i), e[1] - 0.245 + 0.014 * i, -0.41)], 5, False), np.linspace(0.016, 0.004, 11), stache))
        out.append(hat(m, U(*st), (-0.32, e[1] - 0.32, -0.60), (0.32, e[1] - 0.10, -0.30), 160, "stache", flow=lambda P: np.stack([np.sign(P[:, 0]), -0.3 * np.ones(len(P)), 0.4 * np.ones(len(P))], 1)))
    return out


def kasa(m):
    """a wide straw hat over a lacquered half mask; long tied hair"""
    out = [face(m, iris=(150, 90, 40), brow=1.1, tris=1000)]
    out += mempo(m, DARK, TRIM, stache=None)
    R, h, y0 = 0.86, 0.40, 0.16
    r = lambda P: np.hypot(P[:, 0], P[:, 2] - 0.02)
    ang = lambda P: np.arctan2(P[:, 0], P[:, 2] - 0.02)

    def cone(P):
        q = r(P)
        t = np.clip(q / R, 0, 1)
        prof = y0 + h * (1 - t ** 1.15) - 0.03 * t ** 4
        weave_ = 0.008 * np.sign(np.sin(ang(P) * 26 + np.floor(q / 0.075) * math.pi)) * np.abs(np.sin(q / 0.075 * math.pi)) + 0.010 * saw(q / 0.15)
        return (P[:, 1] - prof - weave_ * (P[:, 1] > prof - 0.02)) * 0.86
    s = S(lambda P: np.maximum(np.abs(cone(P)) - 0.018, r(P) - R - 0.012 * noise(P * 9, 1, 2)).astype(F), STRAW)
    s = s.paint(lambda P, n: np.where(cone(P) < -0.006, WOOD, n))
    rim_ = coil([(math.sin(a) * R, y0 - 0.03, 0.02 + math.cos(a) * R) for a in np.linspace(0, TAU, 28)[:-1]], 0.026, ROPE, closed=True, n=2)
    knob = U(cyl(0.05, 0.035, 0.015, TRIM).move(0, y0 + h + 0.02, 0.02), S(lambda P: np.maximum(np.abs(cone(P) - 0.02) - 0.014, np.abs(r(P) - 0.36) - 0.022).astype(F), CLOTH))
    pad = torus(0.33, 0.06, CLOTH2).scale(1, 0.8, 1.15).move(0, 0.24, 0.02)
    cord = [tube(curve([(s_ * 0.35, 0.18, -0.10), (s_ * 0.36, -0.15, -0.16), (s_ * 0.22, -0.42, -0.34), (0.0, -0.52, -0.42)], 5, False), 0.018, LACE) for s_ in (1, -1)]
    tag_ = U(tube([(0, -0.52, -0.43), (0.01, -0.72, -0.46)], 0.016, LACE), egg(0.035, 0.05, 0.035, LACE).move(0.01, -0.76, -0.47))
    out.append(hat(m, U(s, rim_, knob, pad, *cord, tag_), (-0.96, -0.86, -0.96), (0.96, 0.70, 1.0), 1500, step_=0.0145, size=1.0))
    out.append(hair(m, 0.035, 0.12, -0.40, -0.22, tris=360, seed=3))
    out.append(mane(m, 1.05, 0.20, 0.12, 420, 6, 0.02, tip=0.35))
    return out


def origami(P0, k=1.0, mat=PAPER, red=CLOTH2):
    """a folded paper crane facing -Z"""
    def leaf_(pts_, t=0.007):
        a = np.array(pts_, float) * k
        n = np.cross(a[1] - a[0], a[2] - a[0])
        n /= np.linalg.norm(n)
        x = (a[1] - a[0]) / np.linalg.norm(a[1] - a[0])
        y = np.cross(n, x)
        q = np.stack([(a - a[0]) @ x, (a - a[0]) @ y], 1)
        if len(q) > 2 and ((q[1, 0] - q[0, 0]) * (q[2, 1] - q[0, 1]) - (q[2, 0] - q[0, 0]) * (q[1, 1] - q[0, 1])) < 0:
            q = q[::-1]
        M = np.eye(4)
        M[:3, 0], M[:3, 1], M[:3, 2], M[:3, 3] = x, y, n, a[0]
        return slab(q, t, 0.002, mat).at(M)
    parts = []
    for s_ in (1, -1):
        parts += [leaf_([(0, 0.02, -0.12), (0, 0.02, 0.12), (s_ * 0.06, -0.09, 0.0)]),
                  leaf_([(s_ * 0.01, 0.0, -0.11), (s_ * 0.01, 0.0, 0.11), (s_ * 0.34, 0.24, 0.10)]),
                  leaf_([(s_ * 0.01, 0.0, -0.11), (s_ * 0.34, 0.24, 0.10), (s_ * 0.30, 0.22, -0.02)]),
                  leaf_([(s_ * 0.022, -0.02, -0.08), (0, 0.05, -0.06), (0, 0.26, -0.30)]),
                  leaf_([(s_ * 0.022, -0.02, 0.08), (0, 0.05, 0.06), (0, 0.24, 0.36)]),
                  leaf_([(0, 0.27, -0.29), (s_ * 0.020, 0.21, -0.27), (0, 0.17, -0.43)])]
    return U(*parts).paint(lambda P, n: np.where((P[:, 1] > 0.19 * k) & (P[:, 2] < -0.2 * k), red, n)).move(*P0)


def cranehair(m):
    """high dark hair, paper cranes and red cords; a white half mask pushed over one eye is left out: the face is painted"""
    k = skull(m)
    e = k["eye"] - k["c"]

    def makeup(P, n, _):
        x, y, z = np.abs(P[:, 0]), P[:, 1] - k["eye"][1], P[:, 2] - k["c"][2]
        red = ((np.hypot((x - 0.17) / 0.075, (y - 0.02 - 0.35 * (x - 0.12)) / 0.030) < 1) & (x > 0.135)) | ((np.hypot(x / 0.020, (y - 0.225) / 0.036) < 1))
        return np.where((n == SKIN) & red & (z < 0), CLOTH2, n)
    out = [face(m, iris=(60, 44, 40), brow=0.6, paint=makeup)]
    out.append(hair(m, 0.05, 0.14, -0.40, -0.16, tris=900, seed=4, volume=0.05, wild=0.012))
    fr = [lock([(s_ * 0.24, e[1] + 0.22, -0.40), (s_ * 0.335, e[1] - 0.02, -0.36), (s_ * 0.345, e[1] - 0.30, -0.30), (s_ * 0.31, e[1] - 0.52, -0.28)], 0.052, 0.008) for s_ in (1, -1)]
    fr += [lock([(x, e[1] + 0.26, -0.40), (x * 1.15, e[1] + 0.14, -0.485), (x * 1.2, e[1] + 0.065, -0.475)], 0.045, 0.010) for x in (-0.13, -0.045, 0.045, 0.13)]
    out.append(hat(m, U(*fr, k=0.02), (-0.46, e[1] - 0.60, -0.60), (0.46, e[1] + 0.36, -0.16), 420, "locks", flow=lambda P: np.tile([[0, -1.0, 0]], (len(P), 1))))
    out.append(bun(m, (0, 0.60, 0.14), (0.20, 0.15, 0.20), CLOTH2, 260, 1.0, 2, (0, 0.9, 0.35)))
    for s_ in (1, -1):
        out.append(bun(m, (s_ * 0.17, 0.42, 0.34), (0.13, 0.11, 0.13), None, 160, 1.0, 5, (s_ * 0.5, 0.4, 0.75)))
    pins = [tube([(s_ * 0.36, 0.78, 0.10), (-s_ * 0.20, 0.52, 0.20)], [0.018, 0.012], TRIM) for s_ in (1, -1)] + [ball(0.036, CLOTH2).move(s_ * 0.37, 0.785, 0.10) for s_ in (1, -1)]
    cr = [origami((0.0, 0.76, 0.02), 1.15), origami((0.0, 0.0, 0.0), 0.52).rot(0, 60, -18).move(-0.40, 0.33, 0.10), origami((0, 0, 0), 0.44).rot(0, -50, 20).move(0.41, 0.26, 0.16)]
    cords = [tube(curve([(s_ * 0.20, 0.52, 0.36), (s_ * 0.34, 0.20, 0.46), (s_ * 0.36, -0.20, 0.44), (s_ * 0.38, -0.52, 0.46)], 6, False), 0.018, CLOTH2) for s_ in (1, -1)] + [spin([(0, 0.05), (0.030, 0.03), (0.045, -0.14), (0, -0.15)], CLOTH2).move(s_ * 0.38, -0.56, 0.46) for s_ in (1, -1)]
    out.append(hat(m, U(*pins, *cr, *cords), (-0.66, -0.78, -0.52), (0.66, 1.14, 0.60), 1100, "cranes", step_=0.0105))
    return out


def ironcage(m):
    """a jailer with his own head in a cage"""
    k = skull(m)
    e = k["eye"] - k["c"]
    out = [face(m, iris=(70, 54, 40), brow=1.5, tris=1500), beard(m, 0.10, 0.9, 420, seed=5), hair(m, 0.012, 0.20, -0.34, 0.06, tris=300, seed=2, wild=0.004)]
    out.append(bun(m, (0, 0.50, 0.12), (0.10, 0.11, 0.10), LEATHER, 160, 1, 3))
    a_, b_ = 0.475, 0.545
    wall = lambda P: ((np.abs(P[:, 0] / a_) ** 2.6 + np.abs(P[:, 2] / b_) ** 2.6) ** (1 / 2.6) - 1) * a_
    bars = []
    for i in range(16):
        t = i / 16 * TAU
        c_, s_ = math.cos(t), math.sin(t)
        r = (abs(s_ / a_) ** 2.6 + abs(c_ / b_) ** 2.6) ** (-1 / 2.6)
        x, z = s_ * r, -c_ * r
        q = [(x, -0.52, z), (x, 0.24, z), (x * 0.82, 0.48, z * 0.82), (x * 0.42, 0.64, z * 0.42), (x * 0.13, 0.69, z * 0.13)]
        bars.append(tube(curve(q, 4, False), 0.021, DARK))
    hoops = [S(lambda P, y=y, h=h: np.maximum(np.abs(wall(P)) - 0.030, np.abs(P[:, 1] - y) - h).astype(F), mt) for y, h, mt in ((-0.50, 0.055, STEEL), (e[1] - 0.12, 0.026, DARK), (0.26, 0.045, STEEL))]
    ang = np.radians(np.arange(0, 360, 22.5) + 11.25)
    riv = [ball(0.022, TRIM).move(*p) for p in hit(S(lambda P: wall(P).astype(F)), np.array([(math.sin(t), y, -math.cos(t)) for t in ang for y in (-0.50, 0.26)]), np.array([(-math.sin(t), 0, math.cos(t)) for t in ang for y in (-0.50, 0.26)]), 1.0, 0.032)]
    lock_ = U(box(0.085, 0.075, 0.035, 0.02, TRIM), torus(0.052, 0.016, STEEL).rot(90, 0, 0).move(0, 0.085, 0), cyl(0.018, 0.04, 0, VOID).rot(90, 0, 0).move(0, 0.012, 0.01), box(0.007, 0.022, 0.04, 0, VOID).move(0, -0.018, 0.01)).rot(0, 180, 0).move(0.0, -0.60, -b_ - 0.045)
    top_ = U(torus(0.075, 0.024, STEEL).rot(90, 90, 0).move(0, 0.78, 0), cyl(0.085, 0.022, 0.01, TRIM).move(0, 0.69, 0))
    out.append(hat(m, U(*bars, *hoops, *riv, lock_, top_), (-0.56, -0.74, -0.68), (0.56, 0.90, 0.64), 2000, "cage", step_=0.0105))
    return out


def galehelm(m):
    """a ridged samurai bowl, neck guard, and a crest like a whirl of wind; a scowling mask"""
    k = skull(m)
    e = k["eye"] - k["c"]
    out = [face(m, iris=(70, 120, 110), brow=1.0, tris=1000)]
    out += mempo(m, DARK, TRIM, stache=HAIR)
    yb = e[1] + 0.10
    dome = egg(0.44, 0.46, 0.50).move(0, 0.16, 0.0)
    a = lambda P: np.arctan2(P[:, 0], -P[:, 2])
    ribs = S(lambda P: dome(P) - 0.018 * np.abs(np.cos(a(P) * 14)) ** 14 * step(0.62, 0.50, P[:, 1]))
    bowl = plate(ribs, 0.0, 0.05, [lambda P: P[:, 1] - yb], 0.016, 0.045, STEEL, TRIM)
    peak_ = S(lambda P: np.maximum(np.maximum(np.abs(P[:, 1] - yb + 0.030 + 0.30 * (np.hypot(P[:, 0], P[:, 2]) - 0.46)) - 0.018, np.abs(np.hypot(P[:, 0] * 1.10, P[:, 2]) - 0.53) - 0.105), (np.abs(a(P)) - 1.02) * 0.5).astype(F), STEEL)
    peak_ = peak_.paint(lambda P, n: np.where(np.hypot(P[:, 0] * 1.10, P[:, 2]) > 0.605, TRIM, n))
    n_, Hs = 4, 0.46
    sk = lambda P: np.hypot(P[:, 0], P[:, 2] * 0.95) - np.interp(yb - P[:, 1], [0, Hs], [0.50, 0.78]) - 0.020 * saw((yb - P[:, 1]) / (Hs / n_))
    shik = plate(S(lambda P: sk(P) * 0.85), 0.0, 0.032, [lambda P: yb + 0.01 - P[:, 1], lambda P: P[:, 1] - yb + Hs, lambda P: (np.abs(a(P)) - math.radians(72)) * 0.55], 0.0, 0.02, STEEL, None)
    shik = shik.paint(lambda P, n: np.where((np.abs(saw(a(P) * 6.5) - 0.5) < 0.17) & (saw((yb - P[:, 1]) / (Hs / n_)) > 0.40), LACE, np.where(saw((yb - P[:, 1]) / (Hs / n_)) > 0.90, TRIM, n)))
    fuki = [slab(curve([(0, -0.02), (0.20, 0.0), (0.24, 0.12), (0.10, 0.20), (0.0, 0.17)], 5), 0.016, 0.006, STEEL).paint(lambda P, n: np.where((P[:, 0] > 0.19) | (P[:, 1] > 0.165), TRIM, n)).rot(0, 28, 0).move(0.36, yb - 0.10, -0.36).mir()]
    # whirl crest: three hooked blades of wind
    cr = []
    for s_, L_ in ((1, 1.0), (-1, 1.0)):
        q = curve([(s_ * 0.03, 0.40, -0.52), (s_ * 0.20, 0.52, -0.56), (s_ * 0.40, 0.78, -0.55), (s_ * 0.44, 1.06, -0.50), (s_ * 0.30, 1.22, -0.46), (s_ * 0.17, 1.12, -0.47)], 7, False)
        cr.append(tube(q, np.interp(np.linspace(0, 1, len(q)), [0, 0.35, 0.8, 1], [0.045, 0.060, 0.030, 0.006]), TRIM).map(lambda P: P))
    disc_ = U(cyl(0.105, 0.020, 0.01, TRIM).rot(90, 0, 0), S(lambda P: np.maximum(np.abs(np.hypot(P[:, 0], P[:, 1]) - 0.028 - 0.020 * (np.arctan2(P[:, 1], P[:, 0]) + math.pi)  * 0.35) - 0.008, np.abs(P[:, 2]) - 0.032).astype(F), STEEL)).move(0, 0.41, -0.52)
    knob = U(cyl(0.055, 0.02, 0.01, TRIM).move(0, 0.625, 0), cyl(0.032, 0.05, 0.01, TRIM).move(0, 0.65, 0))
    out.append(hat(m, U(bowl, peak_, shik, *fuki, *cr, disc_, knob), (-0.86, -0.46, -0.74), (0.86, 1.32, 0.92), 2000, step_=0.0135))
    out.append(mane(m, 1.15, 0.24, 0.12, 460, 7, 0.02, tip=0.4))
    return out


# ---------------------------------------------------------------- china
def monkeyhead(m):
    """the Monkey King: a carved ape face, golden circlet, two long pheasant feathers"""
    k = skull(m)
    c = k["c"]
    ex, ey, ez = 0.112, 0.045, -0.315
    sk = egg(0.37, 0.44, 0.42).move(0, 0.06, 0.03)
    x = lambda P: np.abs(P[:, 0])
    jaw = egg(0.215, 0.185, 0.22).move(0, -0.245, -0.235)
    muz = egg(0.165, 0.120, 0.16).move(0, -0.185, -0.335)
    brow_ = S(lambda P: (np.hypot((P[:, 1] - ey - 0.105 + 0.35 * (x(P) - 0.10) ** 2 * 4 * 0.5) * 1.0, (P[:, 2] + 0.335 - 1.2 * x(P) ** 2) * 0.9) - 0.050) * 0.8)
    cheek = egg(0.085, 0.085, 0.07).move(0.205, -0.055, -0.265).mir()
    nose = U(egg(0.036, 0.075, 0.045).move(0, -0.055, -0.40), egg(0.034, 0.026, 0.03).move(0.030, -0.112, -0.455).mir(), k=0.03)
    ears = D(egg(0.055, 0.105, 0.085).move(0.40, 0.03, 0.02).mir(), egg(0.030, 0.070, 0.055).move(0.440, 0.03, -0.01).mir())
    h = U(sk, jaw, muz, brow_, cheek, nose, k=0.055)
    h = D(h, egg(0.075, 0.062, 0.060).move(ex, ey, ez - 0.075).mir(), k=0.03)
    smile = lambda P: P[:, 1] + 0.232 - 1.35 * np.maximum(x(P) - 0.02, 0) ** 1.55 * 1.2
    h = h.push(lambda P: -0.020 * bump(smile(P), 0.010) * (P[:, 2] < -0.18) * step(0.215, 0.17, x(P)) - 0.012 * bump(x(P), 0.006) * (P[:, 1] < -0.125) * (P[:, 1] > -0.20) * (P[:, 2] < -0.3))
    lids = S(lambda P: np.abs(np.hypot(np.hypot((x(P) - ex), P[:, 1] - ey), P[:, 2] - ez - 0.012) - 0.070) - 0.010)
    lids = X(lids, S(lambda P: (0.026 - 0.25 * (x(P) - ex) * -1 * 0.4 - np.abs(P[:, 1] - ey)).astype(F)), half((0, 0, 1), -0.26))
    eyes = ball(0.062, EYE).move(ex, ey, ez + 0.012).mir()
    # heart-shaped bare face, fur around it
    heart = lambda P: 0.30 - np.hypot(np.maximum(x(P) - 0.075, 0) * 1.05, (P[:, 1] + 0.035) * 0.80 - 0.05 * bump(x(P), 0.06)) - 0.018 * noise(P * 16, 1, 3)
    furry = S(lambda P: smin(h(P), ears(P), 0.03) - (0.030 + 0.020 * noise(P * [15, 7, 15], 1, 5, 2)) * step(0.02, -0.05, np.where(P[:, 2] < -0.05, heart(P), -1)) - (0.105 + 0.05 * noise(P * [26, 9, 26], 1, 9)) * step(-0.01, -0.10, np.where(P[:, 2] < 0.12, heart(P), 0)) * bump(x(P) - 0.34, 0.17) * bump(P[:, 1] + 0.14, 0.27)
                     - (0.040 + 0.03 * noise(P * [30, 8, 30], 1, 4)) * bump(heart(P) + 0.045, 0.04) * (P[:, 2] < -0.05))
    head = U(furry, lids, k=0.010)
    head = X(head, half((0, -1, 0), 0.60))
    neck_ = S(lambda P: (np.hypot(P[:, 0], P[:, 2] - 0.02) - 0.255 - 0.02 * noise(P * [9, 4, 9], 1, 2)) * 0.95)
    head = U(head, X(neck_, half((0, 1, 0), -0.2), half((0, -1, 0), 0.70)), k=0.08)
    head = head.paint(lambda P, n: np.where((P[:, 2] < -0.05) & (heart(P) > 0), np.where((np.abs(smile(P)) < 0.013) & (x(P) < 0.19) & (P[:, 2] < -0.2), LIP, SKIN), FUR))
    fl = lambda P: (lambda q: np.stack([q[:, 0] * 1.6, q[:, 1] * 0.5 - 0.35, q[:, 2] + 0.55], 1))(P - c)

    def look_(P):
        q = P - c
        dx, dy = np.abs(q[:, 0]) - ex + 0.006, q[:, 1] - ey - 0.002
        d = np.hypot(dx, dy) / 0.062
        out = np.where((d < 0.60)[:, None], lin_((255, 176, 30)) * (0.5 + 1.1 * step(0.15, 0.55, d))[:, None], np.array([0.72, 0.62, 0.40]))
        out = np.where((np.abs(d - 0.60) < 0.06)[:, None], 0.03, out)
        out = np.where((d < 0.24)[:, None], 0.006, out)
        return np.where((np.hypot(dx + 0.018, dy - 0.020) < 0.012)[:, None], 0.95, out)
    red = lambda P: (lambda q: 0.55 * bump(np.hypot(np.abs(q[:, 0]) - 0.12, q[:, 1] - ey - 0.01), 0.075) + 0.3 * bump(np.hypot(q[:, 0], q[:, 1] + 0.10), 0.06))(P - c)
    out = [hat(m, U(head, eyes), (-0.60, -0.70, -0.62), (0.60, 0.62, 0.62), 2300, "monkey", step_=0.0115, flow=fl, eye=look_, blush=red, size=1.7)]
    out[0].skin = neckskin
    # the golden circlet
    H_ = S(lambda P: furry(P))
    yb = 0.235
    b = S(lambda P: np.maximum(np.abs(sk(P) - 0.052) - 0.024 - 0.010 * bump(P[:, 1] - yb - 0.10 * bump(P[:, 0], 0.10) * (P[:, 2] < 0), 0.016), np.abs(P[:, 1] - yb - 0.05 * bump(P[:, 0], 0.10) * (P[:, 2] < 0)) - 0.034).astype(F), TRIM)
    curls = [tube([(s_ * (0.045 + 0.055 * (1 - math.exp(-t / 3)) * math.cos(t) * 1.0 - 0.0), yb + 0.08 + 0.055 * (1 - t / 9) * math.sin(t), -0.475 + 0.004 * t) for t in np.linspace(-1.5, 5.2, 16)], np.linspace(0.026, 0.014, 16), TRIM) for s_ in (1, -1)]
    gem = egg(0.040, 0.052, 0.030, GLOW).move(0, yb + 0.045, -0.475)
    crown = [slab(curve([(0, 0.0), (0.075, 0.05), (0.055, 0.16), (0.0, 0.27), (-0.055, 0.16), (-0.075, 0.05)], 5), 0.014, 0.006, TRIM).push(lambda P: 0.010 * bump(P[:, 0], 0.014)).rot(14, 0, 0).move(0, yb + 0.03, -0.475 + 0.0).rot(0, a_, 0) for a_ in (-62, -34, 34, 62)]
    cups = [spin([(0, -0.05), (0.045, -0.04), (0.060, 0.08), (0.03, 0.10), (0, 0.10)], TRIM).rot(-20, 0, s_ * -24).move(s_ * 0.20, 0.42, -0.10) for s_ in (1, -1)]
    out.append(hat(m, U(b, *curls, gem, *crown, *cups), (-0.60, 0.05, -0.68), (0.60, 0.74, 0.60), 1000, "circlet", step_=0.0105))
    fe = []
    for s_ in (1, -1):
        fe.append(feather([(s_ * 0.225, 0.50, -0.13), (s_ * 0.38, 0.98, -0.16), (s_ * 0.56, 1.36, 0.10), (s_ * 0.72, 1.46, 0.62), (s_ * 0.84, 1.20, 1.12), (s_ * 0.90, 0.80, 1.42)], 0.070, 0.022, FEATHER, 8, side=(1, 0, 0), notch=26))
    ff = U(*fe).paint(lambda P, n: np.where(saw(np.hypot(P[:, 1] * 1.0, P[:, 2]) * 7.5) < 0.24, DARK, n))
    out.append(hat(m, ff, (-1.05, 0.42, -0.34), (1.05, 1.62, 1.58), 700, "pheasant", step_=0.0135, flow=lambda P: np.stack([np.sign(P[:, 0]) * 0.8, 0.2 * np.ones(len(P)), np.ones(len(P)) * 0.6], 1), size=0.9))
    return out


def lotushair(m):
    """a young god: two bound knots of hair with red cords, a flame on the brow"""
    k = skull(m)
    e = k["eye"] - k["c"]

    def mark(P, n, _):
        x, y = np.abs(P[:, 0]), P[:, 1] - k["eye"][1] - 0.155
        fl = (np.hypot(x / (0.026 * np.clip(1.1 - (y + 0.03) / 0.085, 0, 1.2) + 1e-4), np.minimum(y + 0.03, 0) / 0.02) < 1) & (y < 0.062)
        return np.where((n == SKIN) & fl & (P[:, 2] < k["c"][2]), CLOTH, n)
    out = [face(m, iris=(60, 40, 34), brow=1.0, paint=mark)]
    out.append(hair(m, 0.05, 0.13, -0.40, -0.12, tris=900, seed=6, volume=0.03))
    fr = [lock([(x, e[1] + 0.30, -0.36), (x * 1.25, e[1] + 0.17, -0.47), (x * 1.35, e[1] + 0.05 + 0.05 * (abs(x) < 0.05), -0.45)], 0.048, 0.008) for x in (-0.19, -0.115, -0.04, 0.04, 0.115, 0.19)]
    fr += [lock([(s_ * 0.29, e[1] + 0.12, -0.28), (s_ * 0.355, e[1] - 0.10, -0.24), (s_ * 0.345, e[1] - 0.36, -0.20), (s_ * 0.30, e[1] - 0.52, -0.22)], 0.050, 0.008) for s_ in (1, -1)]
    out.append(hat(m, U(*fr, k=0.02), (-0.46, e[1] - 0.60, -0.60), (0.46, e[1] + 0.42, -0.08), 480, "locks", flow=lambda P: np.tile([[0, -1.0, 0]], (len(P), 1))))
    tie = []
    for s_ in (1, -1):
        out.append(bun(m, (s_ * 0.30, 0.44, 0.06), (0.165, 0.16, 0.165), None, 260, 1.0, 3, (s_ * 0.65, 0.76, 0.0)))
        M = look(np.array([s_ * 0.215, 0.335, 0.05]), np.array([s_ * 0.65, 0.76, 0.0]))
        tie += [torus(0.125, 0.034, CLOTH).at(M @ frame(rx=90)), torus(0.130, 0.014, TRIM).at(M @ frame(0, 0, 0.034, rx=90))]
        for j, (dx, L_) in enumerate(((0.05, 0.62), (0.13, 0.50))):
            q = curve([(s_ * 0.33, 0.32, 0.14), (s_ * (0.42 + dx), 0.14, 0.22), (s_ * (0.44 + dx), -0.12, 0.26), (s_ * (0.40 + dx * 1.6), 0.32 - L_ - 0.05, 0.24)], 6, False)
            tie.append(tube(q, np.interp(np.linspace(0, 1, len(q)), [0, 0.8, 1], [0.020, 0.036, 0.024]), CLOTH).map(lambda P: P))
        petals = [leaf(0.17, 0.060, 0.010, 0.55, CLOTH2, TRIM, CLOTH2, 0.008).rot(0, 0, 148).rot(0, a_, 0) for a_ in range(0, 360, 60)]
        tie.append(U(*petals, ball(0.030, TRIM)).at(M @ frame(0, 0.02, 0.10, rx=90) if False else look(np.array([s_ * 0.40, 0.56, -0.02]), np.array([s_ * 0.65, 0.76, 0.0])) @ frame(rx=90)))
    hb = S(lambda P: np.maximum(np.abs(skinned(m, 0.05)(P) - 0.075) - 0.016, np.abs(P[:, 1] - e[1] - 0.215 - 0.06 * bump(P[:, 0], 0.09)) - 0.026).astype(F), TRIM)
    hb = X(hb, half((0, 0, 1), 0.02))
    out.append(hat(m, U(*tie, hb, egg(0.034, 0.046, 0.024, GLOW).move(0, e[1] + 0.265, -0.485)), (-0.74, -0.50, -0.62), (0.74, 0.92, 0.40), 1200, "ties", step_=0.0115))
    return out


def phoenixhair(m):
    """a princess: high coils of hair under a golden phoenix, pins and drops"""
    k = skull(m)
    e = k["eye"] - k["c"]

    def mark(P, n, _):
        x, y = np.abs(P[:, 0]), P[:, 1] - k["eye"][1]
        fl = np.zeros(len(P), bool)
        for a_ in (-0.6, 0.0, 0.6):
            u, v = P[:, 0] * math.cos(a_) - (y - 0.165) * math.sin(a_), P[:, 0] * math.sin(a_) + (y - 0.165) * math.cos(a_)
            fl |= np.hypot(u / 0.013, (v - 0.032) / 0.030) < 1
        lid = (np.hypot((x - 0.185) / 0.06, (y - 0.035 - 0.5 * (x - 0.15)) / 0.018) < 1)
        return np.where((n == SKIN) & (fl | lid) & (P[:, 2] < k["c"][2]), CLOTH if False else LIP, n)
    out = [face(m, iris=(64, 48, 40), brow=0.65, paint=mark)]
    out.append(hair(m, 0.055, 0.16, -0.42, -0.18, tris=900, seed=9, volume=0.07, wild=0.010, part=0.0))
    for at, r_, ax in (((0, 0.62, 0.10), (0.22, 0.16, 0.20), (0, 1, 0.25)), ((0.10, 0.84, 0.10), (0.15, 0.13, 0.15), (0.35, 1, 0)), ((-0.12, 0.80, 0.13), (0.15, 0.13, 0.15), (-0.45, 1, 0.1)), ((0, 0.30, 0.40), (0.20, 0.16, 0.22), (0, 0.2, 1))):
        out.append(bun(m, at, r_, None, 200, 1.0, 4, ax))
    fr = [lock([(s_ * 0.27, e[1] + 0.16, -0.33), (s_ * 0.350, e[1] - 0.08, -0.30), (s_ * 0.335, e[1] - 0.36, -0.26), (s_ * 0.325, e[1] - 0.72, -0.30)], 0.045, 0.006) for s_ in (1, -1)]
    out.append(hat(m, U(*fr), (-0.46, e[1] - 0.80, -0.50), (0.46, e[1] + 0.24, -0.14), 240, "locks", flow=lambda P: np.tile([[0, -1.0, 0]], (len(P), 1))))
    ph = [U(egg(0.055, 0.075, 0.10, TRIM).move(0, 0.42, -0.44), tube(curve([(0, 0.46, -0.50), (0, 0.56, -0.56), (0, 0.65, -0.545), (0, 0.67, -0.585)], 5, False), np.interp(np.linspace(0, 1, 16), [0, 0.6, 0.8, 1], [0.040, 0.026, 0.034, 0.008]), TRIM), k=0.02)]
    for s_ in (1, -1):
        for i, (a_, L_, w_) in enumerate(((20, 0.34, 0.062), (44, 0.42, 0.066), (68, 0.44, 0.064), (92, 0.38, 0.056))):
            lf = leaf(L_, w_, 0.011, 0.10, TRIM, TRIM, STEEL, 0.010).rot(0, -90, 0).rot(0, 0, 180 - s_ * a_ * -1 if False else 180).rot(0, 0, -s_ * a_)
            ph.append(lf.rot(-8, -s_ * 26, 0).move(s_ * 0.045, 0.42, -0.42 + 0.02 * i))
        ph += [tube([(s_ * 0.52, 0.66, 0.06), (-s_ * 0.10, 0.60, 0.16)], [0.016, 0.010], TRIM), U(*[leaf(0.10, 0.035, 0.008, 0.3, TRIM, TRIM, TRIM, 0.004).rot(0, 0, 150).rot(0, q, 0) for q in range(0, 360, 72)], ball(0.028, GLOW)).rot(0, 0, -s_ * 70).move(s_ * 0.54, 0.67, 0.06)]
        for j in range(3):  # drops
            x0 = s_ * (0.46 + 0.045 * j)
            ph += [tube([(x0, 0.64, 0.06), (x0, 0.36 - 0.05 * j, 0.05)], 0.007, TRIM), egg(0.017, 0.028, 0.017, GLOW if j == 1 else TRIM).move(x0, 0.33 - 0.05 * j, 0.05)]
        ph += [tube([(s_ * 0.375, e[1] - 0.24, -0.02), (s_ * 0.385, e[1] - 0.42, -0.02)], 0.007, TRIM), egg(0.022, 0.036, 0.022, GLOW).move(s_ * 0.385, e[1] - 0.45, -0.02)]
    ph.append(egg(0.028, 0.040, 0.020, GLOW).move(0, 0.40, -0.545))
    out.append(hat(m, U(*ph), (-0.70, -0.46, -0.68), (0.70, 0.98, 0.34), 1500, "phoenix", step_=0.0100))
    return out


def bullhead(m):
    """the Bull Demon King"""
    k = skull(m)
    c = k["c"]
    x = lambda P: np.abs(P[:, 0])
    sk = egg(0.40, 0.42, 0.44).move(0, 0.10, 0.02)
    muzz = tube([(0, 0.06, -0.20), (0, -0.14, -0.50), (0, -0.27, -0.68)], [0.30, 0.225, 0.205])
    lipz = egg(0.175, 0.095, 0.16).move(0, -0.40, -0.58)
    brow_ = egg(0.17, 0.065, 0.13).rot(0, 0, 18).move(0.185, 0.215, -0.30).mir()
    neck_ = X(S(lambda P: (np.hypot(P[:, 0], P[:, 2] - 0.06) - np.interp(P[:, 1], [-0.75, -0.3, 0.1], [0.46, 0.38, 0.33])) * 0.9), half((0, 1, 0), 0.1), half((0, -1, 0), 0.72))
    h = U(sk, muzz, lipz, brow_, neck_, k=0.09)
    h = D(h, U(egg(0.052, 0.040, 0.06).rot(0, 0, 25).move(0.095, -0.235, -0.875).mir(), k=0), k=0.03, m=VOID)
    h = h.push(lambda P: -0.026 * bump(P[:, 1] + 0.375 + 0.12 * x(P), 0.012) * (P[:, 2] < -0.42) + 0.018 * bump(x(P) - 0.10, 0.045) * bump(P[:, 1] + 0.215, 0.05) * (P[:, 2] < -0.7) + 0.012 * np.sin(P[:, 1] * 60) * bump(P[:, 1] - 0.05, 0.10) * bump(x(P), 0.10) * (P[:, 2] < -0.35))
    ears_ = D(egg(0.21, 0.085, 0.075).rot(0, 0, -24).move(0.52, 0.10, 0.06).mir(), egg(0.15, 0.045, 0.06).rot(0, 0, -24).move(0.54, 0.10, -0.005).mir())
    h = U(h, ears_, k=0.03)
    furn = lambda P: 0.014 * noise(P * [17, 8, 17], 1, 5, 2)
    h2 = h.push(lambda P: furn(P) * (P[:, 2] > -0.62))
    soft_ = lambda P: (P[:, 2] < -0.70 + 0.3 * x(P)) | ((P[:, 1] < -0.33) & (P[:, 2] < -0.50))
    h2 = h2.paint(lambda P, n: np.where(n == VOID, n, np.where(soft_(P), SKIN, HAIR)))
    eyes = [ball(0.055, GLOW).move(0.215, 0.115, -0.335).mir()]
    horn = []
    for s_ in (1, -1):
        q = curve([(s_ * 0.28, 0.40, -0.02), (s_ * 0.58, 0.50, 0.02), (s_ * 0.88, 0.62, -0.06), (s_ * 1.00, 0.90, -0.22), (s_ * 0.90, 1.18, -0.36)], 8, False)
        horn.append(tube(q, np.interp(np.linspace(0, 1, len(q)), [0, 0.5, 1], [0.135, 0.105, 0.008]), HORN).push(lambda P: 0.008 * np.sin(np.linalg.norm(P - q[0], axis=1) * 42) * (np.linalg.norm(P - q[0], axis=1) < 0.55)))
        for u in (0.10, 0.46):
            i = int(u * (len(q) - 1))
            R_ = np.interp(u, [0, 0.5, 1], [0.135, 0.105, 0.008]) + 0.012
            horn.append(cyl(R_, 0.045, 0.012, TRIM).at(look(q[i], q[i + 1] - q[i]) @ frame(rx=90)))
        horn.append(tube([q[-1], q[-1] + (q[-1] - q[-3]) * 0.6], [0.030, 0.006], TRIM))
    ring_ = torus(0.095, 0.022, TRIM).rot(82, 0, 0).move(0, -0.395, -0.90)
    plate_ = X(S(lambda P: np.abs(h(P) - 0.028) - 0.020, TRIM), S(lambda P: -np.minimum(0.17 - 0.30 * np.abs(P[:, 1] - 0.24) - x(P) * 0.9, np.minimum(P[:, 1] + 0.05, 0.62 - P[:, 1])).astype(F)), half((0, 0, 1), -0.05), k=0.012)
    gem = egg(0.05, 0.07, 0.04, GLOW).move(0, 0.27, -0.475)
    tuft = U(*[lock([(xx, 0.50, -0.02), (xx * 1.4, 0.62, -0.24), (xx * 1.8, 0.48, -0.44), (xx * 2.0, 0.34, -0.46)], 0.075, 0.012) for xx in (-0.13, -0.05, 0.05, 0.13)], k=0.03)
    fl = lambda P: (lambda q: np.stack([q[:, 0] * 1.2, -0.7 * np.ones(len(q)), q[:, 2] + 0.9], 1))(P - c)
    out = [hat(m, U(h2, *eyes, tuft), (-0.86, -0.74, -1.02), (0.86, 0.78, 0.62), 2300, "bull", step_=0.0135, flow=fl, size=1.45)]
    out[0].skin = neckskin
    out.append(hat(m, U(*horn, ring_, plate_, gem), (-1.18, -0.56, -1.08), (1.18, 1.34, 0.30), 1200, "horns", step_=0.0135))
    out.append(mane(m, 0.95, 0.42, 0.17, 620, 5, 0.03, 0.30, 0.34, 0.7, 0.58))
    return out


# ---------------------------------------------------------------- outlaws
def tricorn(m):
    """a captain's hat with crow feathers, red hair, a scar and a patch"""
    k = skull(m)
    e = k["eye"] - k["c"]

    def scar(P, n, _):
        x, y = P[:, 0], P[:, 1] - k["eye"][1]
        return np.where((n == SKIN) & (np.abs(x + 0.20 + 0.25 * (y + 0.15)) < 0.008) & (y < -0.06) & (y > -0.26) & (P[:, 2] < k["c"][2]), LIP, n)
    out = [face(m, iris=(70, 130, 120), brow=0.85, paint=scar)]
    H_ = skinned(m, 0.05)
    patch = U(X(S(lambda P: np.abs(H_(P) - 0.045) - 0.014, LEATHER), S(lambda P: ((np.hypot((P[:, 0] - 0.12) / 0.085, (P[:, 1] - e[1] + 0.012) / 0.080) - 1) * 0.08).astype(F)), half((0, 0, 1), 0)), S(lambda P: np.maximum(np.abs(H_(P) - 0.052) - 0.010, np.abs(P[:, 1] - e[1] - 0.045 + 0.55 * (P[:, 0] - 0.12) * np.where(P[:, 2] < 0, 1, -1)) - 0.014).astype(F), LEATHER))
    out.append(hair(m, 0.055, 0.17, -0.44, -0.24, tris=800, seed=11, volume=0.03, wild=0.03))
    out.append(mane(m, 1.10, 0.37, 0.15, 760, 9, 0.05, tip=0.65))
    lk = [braid([(s_ * 0.29, e[1] + 0.10, -0.29), (s_ * 0.36, e[1] - 0.16, -0.27), (s_ * 0.34, e[1] - 0.46, -0.31), (s_ * 0.38, e[1] - 0.74, -0.43), (s_ * 0.35, e[1] - 0.96, -0.50)], 0.052) for s_ in (1, -1)]
    lk += [lock([(s_ * 0.35, e[1] + 0.06, -0.10 + 0.13 * i), (s_ * (0.43 + 0.02 * i), e[1] - 0.20, -0.09 + 0.12 * i), (s_ * (0.39 + 0.03 * i), e[1] - 0.44, -0.12 + 0.11 * i), (s_ * (0.46 + 0.01 * i), e[1] - 0.70 + 0.08 * i, -0.20 + 0.12 * i)], 0.066, 0.012) for s_ in (1, -1) for i in range(3)]
    lk += [torus(0.050, 0.014, TRIM).move(s_ * 0.355, e[1] - 0.86, -0.468) for s_ in (1, -1)]
    out.append(hat(m, U(*lk, k=0.02), (-0.64, e[1] - 1.14, -0.64), (0.64, e[1] + 0.22, 0.34), 760, "locks", flow=lambda P: np.tile([[0.1, -1.0, 0]], (len(P), 1))))
    out[-1].skin = neckskin
    # the hat: a round crown, a brim folded up on three sides
    y0 = e[1] + 0.20
    r = lambda P: np.hypot(P[:, 0], P[:, 2] - 0.02)
    a = lambda P: np.arctan2(P[:, 0], -(P[:, 2] - 0.02))
    crown = X(egg(0.425, 0.42, 0.455, LEATHER).move(0, y0 + 0.02, 0.02), half((0, -1, 0), -y0 + 0.02), half((0, 1, 0), y0 + 0.36), k=0.05)
    tri = lambda P: 0.5 + 0.5 * np.cos(3 * a(P))  # 1 at the three corners, one in front

    def brim(P):
        t = np.clip((r(P) - 0.40) / 0.36, 0, 1.3)
        fold_ = (1 - tri(P)) ** 0.8
        rise = 0.03 * t + fold_ * 0.52 * t ** 0.80
        return (P[:, 1] - y0 - rise) * (0.55 + 0.4 * tri(P))
    edge_ = lambda P: 0.40 + 0.46 * tri(P) ** 1.2 + 0.105 * (1 - tri(P)) - r(P)
    b_ = S(lambda P: -smin(-(np.abs(brim(P)) - 0.022), np.minimum(edge_(P), r(P) - 0.36), 0.015).astype(F), LEATHER)
    b_ = b_.paint(lambda P, n: np.where(edge_(P) < 0.040, TRIM, n))
    band_ = S(lambda P: np.maximum(np.abs(egg(0.425, 0.42, 0.455).move(0, y0 + 0.02, 0.02)(P) - 0.004) - 0.016, np.abs(P[:, 1] - y0 - 0.055) - 0.045).astype(F), CLOTH)
    fe = [feather([(0.38, y0 + 0.08, 0.06), (0.47 + 0.02 * i, y0 + 0.36 + 0.05 * i, 0.10 + 0.10 * i), (0.50 + 0.02 * i, y0 + 0.60 + 0.04 * i, 0.26 + 0.16 * i), (0.46, y0 + 0.70 - 0.06 * i, 0.50 + 0.18 * i)], 0.075, 0.016, FEATHER, 6, side=(0.25, 0.3, 0.9), notch=9) for i in range(3)]
    pin = U(cyl(0.075, 0.014, 0.008, TRIM).rot(0, 0, 90), ball(0.032, GLOW).move(0.014, 0, 0)).move(0.415, y0 + 0.12, 0.05)
    out.append(hat(m, U(crown, b_, band_, *fe, pin, patch), (-0.86, -0.30, -0.94), (0.86, y0 + 0.98, 0.98), 1700, step_=0.0135))
    return out


def farishelm(m):
    """a fluted turban helmet with a spike, wound cloth, mail to the shoulders"""
    k = skull(m)
    e = k["eye"] - k["c"]
    out = [face(m, iris=(66, 44, 28), brow=1.35), beard(m, 0.13, 0.85, 620, seed=7)]
    H_ = skinned(m, 0.05)
    hole = lambda P: np.where(P[:, 2] < 0, (np.hypot(P[:, 0] / 0.245, (P[:, 1] - e[1] + 0.06) / 0.33) - 1) * 0.24, 1.0)
    cone = lambda P: np.hypot(P[:, 0] * 0.88, P[:, 2] - 0.04) - np.interp(P[:, 1], [-0.95, -0.70, -0.46, -0.26], [0.68, 0.50, 0.35, 0.32])
    base = S(lambda P: smin(H_(P), cone(P), 0.10) - 0.012 * np.sin(np.arctan2(P[:, 0], P[:, 2]) * 11) * step(-0.35, -0.7, P[:, 1]))
    mail_ = plate(base, 0.05, 0.035, [hole, lambda P: P[:, 1] + 0.84 + 0.05 * np.abs(np.sin(np.arctan2(P[:, 0], P[:, 2]) * 6)), lambda P: 0.22 - P[:, 1]], 0.008, 0.020, MAIL, TRIM)
    out.append(hat(m, mail_, (-0.84, -0.96, -0.80), (0.84, 0.28, 0.84), 760, "aventail"))
    out[-1].skin = neckskin
    y0 = e[1] + 0.16
    ys = np.array([0, 0.10, 0.24, 0.38, 0.52, 0.64, 0.74, 0.80]) + y0
    rx = lambda y: np.interp(y, ys, [0.405, 0.405, 0.375, 0.310, 0.215, 0.115, 0.045, 0.030])
    body_ = lambda P: oval(P, P[:, 1], rx, lambda y: rx(y) * 1.10, lambda y: rx(y) * 1.10) * 0.8
    a = lambda P: np.arctan2(P[:, 0], P[:, 2])
    fl = S(lambda P: body_(P) - 0.016 * np.cos(a(P) * 16 + (P[:, 1] - y0) * 7) * step(y0 + 0.12, y0 + 0.26, P[:, 1]) * step(y0 + 0.66, y0 + 0.5, P[:, 1]))
    dome = X(fl, half((0, -1, 0), -y0), half((0, 1, 0), y0 + 0.80)).mat(BLADE)
    dome = dome.paint(lambda P, n: np.where((np.abs(P[:, 1] - y0 - 0.625) < 0.035), TRIM, n))
    spike = spin([(0, 0.72), (0.045, 0.74), (0.060, 0.79), (0.030, 0.83), (0.034, 0.88), (0.014, 0.93), (0.0, 1.18)], TRIM).move(0, y0, 0)
    wrap_ = []
    for i in range(5):  # turns of the turban cross at the front
        tl = [0.10, -0.12, 0.05, -0.04, 0.13][i]
        yy = [0.02, 0.07, 0.12, 0.16, 0.10][i]
        wrap_.append(S(lambda P, tl=tl, yy=yy, i=i: (np.hypot((body_(P) - 0.045 - 0.012 * (i % 2)) * 1.0, (P[:, 1] - y0 - yy - tl * P[:, 0] - 0.06 * (P[:, 2] + 0.2)) * 0.62) - 0.052 - 0.010 * np.sin((P[:, 1] - tl * P[:, 0]) * 75 + 2 * noise(P * 3, 1, i))) * 0.85, CLOTH))
    nasal = U(tube([(0, y0 + 0.16, -0.50), (0, y0 - 0.02, -0.505), (0, e[1] - 0.12, -0.535)], [0.022, 0.018, 0.020], TRIM), slab(curve([(0, 0.05), (0.045, 0), (0, -0.05), (-0.045, 0)], 4), 0.012, 0.005, TRIM).move(0, e[1] - 0.14, -0.538))
    jewel = U(egg(0.060, 0.075, 0.024, TRIM), egg(0.034, 0.046, 0.034, GLOW)).move(0, y0 + 0.16, -0.525)
    fe = feather([(0.02, y0 + 0.20, -0.51), (0.06, y0 + 0.46, -0.52), (0.16, y0 + 0.66, -0.44), (0.27, y0 + 0.70, -0.30)], 0.06, 0.016, CLOTH2, 6, side=(0.9, -0.3, 0.2), notch=9)
    out.append(hat(m, U(dome, spike, *wrap_, nasal, jewel, fe), (-0.60, e[1] - 0.24, -0.64), (0.60, y0 + 1.22, 0.62), 1700, step_=0.0125))
    return out


def veilhood(m):
    """hood and face veil; only the eyes are seen"""
    k = skull(m)
    e = k["eye"] - k["c"]

    def kohl(P, n, _):
        x, y = np.abs(P[:, 0]), P[:, 1] - k["eye"][1]
        return np.where((n == SKIN) & (P[:, 2] < k["c"][2]) & (np.abs(np.hypot((x - 0.115) / 0.088, (y - 0.004 - 0.18 * (x - 0.115)) / 0.050) - 1.02) < 0.22) | ((n == SKIN) & (np.hypot((x - 0.205) / 0.04, (y - 0.020 - 0.5 * (x - 0.2)) / 0.011) < 1) & (P[:, 2] < k["c"][2])), DARK, n)
    out = [face(m, iris=(110, 190, 120), brow=0.9, paint=kohl)]
    out += hood(m, CLOTH, (0.265, 0.33), 0.05, 0.12, 0.74, 1150, TRIM, None, seed=6, deep=0.015)
    H_ = skinned(m, 0.045)

    def veil(P):
        q = e[1] - 0.085 - P[:, 1]
        d = H_(P) - 0.035 - 0.05 * np.clip(q / 0.5, 0, 1) - 0.016 * np.sin(P[:, 0] * 17 + 3 * noise(P * 2, 1, 2)) * np.clip(q / 0.2, 0, 1)
        cone_ = np.hypot(P[:, 0] * 0.95, P[:, 2] + 0.02) - np.interp(P[:, 1], [-0.86, -0.46, -0.2], [0.43, 0.37, 0.34]) - 0.014 * np.sin(np.arctan2(P[:, 0], -P[:, 2]) * 11)
        return smin(d, cone_, 0.06)
    v = S(lambda P: -smin(-(np.abs(veil(P)) - 0.018), np.minimum(np.minimum(e[1] - 0.075 - 0.10 * np.abs(P[:, 0]) * -0.5 - P[:, 1], P[:, 1] + 0.84 - 0.35 * np.abs(P[:, 0])), 0.20 - P[:, 2]), 0.012), CLOTH2)
    v = v.paint(lambda P, n: np.where((e[1] - 0.075 + 0.05 * np.abs(P[:, 0]) - P[:, 1] < 0.030) | (P[:, 1] + 0.84 - 0.35 * np.abs(P[:, 0]) < 0.040), TRIM, n))
    coins = []
    y1 = e[1] + 0.245
    for i, x in enumerate(np.linspace(-0.21, 0.21, 9)):
        p = hit(S(lambda P: H_(P)), [[x, y1 - 0.55 * (0.21 ** 2 - x * x) * 0.6, -1.0]], [[0, 0, 1]], 1.0, 0.030)[0]
        coins += [ball(0.012, TRIM).move(*p), cyl(0.026 if i != 4 else 0.036, 0.006, 0.002, TRIM).rot(80, 0, 0).move(p[0], p[1] - 0.036 - 0.012 * (i == 4), p[2] - 0.006)]
    coins.append(tube([tuple(hit(S(lambda P: H_(P)), [[x, y1 - 0.55 * (0.21 ** 2 - x * x) * 0.6, -1.0]], [[0, 0, 1]], 1.0, 0.026)[0]) for x in np.linspace(-0.24, 0.24, 13)], 0.009, TRIM))
    out.append(hat(m, U(v, *coins), (-0.58, -0.92, -0.66), (0.58, e[1] + 0.32, 0.26), 900, "veil", step_=0.0115))
    out[-1].skin = neckskin
    return out


def oldsalt(m):
    """an old sailor: knitted cap, earring, a great white beard"""
    k = skull(m)
    e = k["eye"] - k["c"]
    out = [face(m, iris=(90, 130, 150), brow=1.7), beard(m, 0.62, 1.25, 1100, seed=9)]
    H_ = skinned(m, 0.05)
    yb = e[1] + 0.13
    line_ = lambda P: P[:, 1] - yb + 0.10 * step(-0.2, 0.35, P[:, 2])
    a = lambda P: np.arctan2(P[:, 0], P[:, 2])
    rib = lambda P: 0.010 * np.abs(np.sin(a(P) * 26))
    cap = S(lambda P: smin(H_(P), egg(0.37, 0.52, 0.42).move(0, 0.10, 0.05)(P), 0.05) - 0.030 - rib(P) - 0.014 * noise(P * 5, 1, 3) - 0.042 * step(0.125, 0.115, line_(P)))
    s = plate(cap, 0.0, 0.05, [line_], 0.0, 0.02, CLOTH2, None)
    s = s.paint(lambda P, n: np.where((line_(P) < 0.12) & (cap(P) > -0.01), CLOTH, n))
    ring_ = torus(0.042, 0.011, TRIM).rot(90, 90, 0).move(-0.372, e[1] - 0.30, 0.02)
    out.append(hat(m, U(s, ring_), (-0.56, -0.40, -0.62), (0.56, 0.72, 0.62), 700, "cap"))
    out.append(hair(m, 0.05, 0.08, -0.46, -0.30, tris=420, seed=5))
    out.append(hat(m, U(braid([(-0.08, -0.92, -0.32), (-0.10, -1.10, -0.44), (-0.10, -1.32, -0.52)], 0.062, tie=TRIM), braid([(0.09, -0.92, -0.32), (0.11, -1.08, -0.44), (0.12, -1.26, -0.52)], 0.058, tie=TRIM)), (-0.24, -1.52, -0.68), (0.24, -0.80, -0.16), 320, "beardbraid", flow=lambda P: np.tile([[0.1, -1, 0]], (len(P), 1))))
    out[-1].skin = mix(Head=0.35, Chest=0.65)
    return out
