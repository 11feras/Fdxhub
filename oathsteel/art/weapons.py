"""All weapons. Modelled with the main hand on the origin, +Y to the tip, -Z the cutting edge.
Each function returns a list of (hand, solid, (low, high), triangles)."""
from kit import *

TAU = 2 * math.pi


# ---------------------------------------------------------------- helpers
def edge2(y0, y1, w, t, bend=None, prof="diamond", fuller=0.0, fend=0.6, tip=0.5, m=BLADE, body=STEEL):
    """a blade between two heights. w(u), t(u): half width and half thickness along it (u from 0 to 1); bend(u): how far the
    middle line leans to the back. prof: diamond (two edges) or single (back, flat and one edge at -Z)"""
    W, Tn = (w if callable(w) else lambda u: np.full(len(u), w)), (t if callable(t) else lambda u: np.full(len(u), t))
    C = bend or (lambda u: np.zeros(len(u)))
    L = y1 - y0

    def parts(P):
        u = np.clip((P[:, 1] - y0) / L, 0, 1)
        ww = np.maximum(W(u), 0.004)
        q = (P[:, 2] - C(u)) / ww
        return u, ww, q

    def f(P):
        u, ww, q = parts(P)
        a = np.abs(q)
        th = Tn(u)
        if prof == "diamond":
            h = th * np.clip(1 - a, 0, 1) ** 0.72
            if fuller:
                h = h - fuller * np.clip(1 - (q / 0.30) ** 2, 0, 1) * step(fend, fend - 0.08, u) * step(0.0, 0.03, u)
        else:
            # back at +1, ridge at 0.15, edge at -1
            h = th * np.where(q > 0.15, 1 - 0.28 * np.clip((q - 0.15) / 0.85, 0, 1), np.clip((q + 1) / 1.15, 0, 1) ** 0.85)
            if fuller:
                h = h - fuller * np.clip(1 - ((q - 0.60) / 0.22) ** 2, 0, 1) * step(fend, fend - 0.08, u) * step(0.0, 0.03, u)
        h = np.maximum(h, 0.0035)
        d = np.maximum((np.abs(P[:, 0]) - h) * 0.94, (a - 1) * ww * 0.9)
        return np.maximum(d, np.maximum(y0 - P[:, 1], P[:, 1] - y1)).astype(F)

    def paint(P, k):
        u, ww, q = parts(P)
        if prof == "diamond":
            return np.where(np.abs(q) > tip, m, body)
        wave = 0.10 * np.sin(u * 60) + 0.05 * np.sin(u * 141)
        return np.where(q < -0.42 + wave, m, body)
    return S(f, body).paint(paint)


def taper(a, b, e=0.12, p=1.0):
    """width a at the guard, b before the point, then a pointed tip over the last part e"""
    def f(u):
        w = a + (b - a) * u ** p
        return w * np.where(u > 1 - e, np.sqrt(np.clip((1 - u) / e, 0, 1) * (2 - np.clip((1 - u) / e, 0, 1))) * 0.75 + 0.25 * (1 - u) / e, 1)
    return f


def shaft(y0, y1, r, m=WOOD, wave=0.0, seed=0):
    if not wave:
        return cyl(r, (y1 - y0) / 2, 0.012, m).move(0, (y0 + y1) / 2, 0)
    y = np.linspace(y0, y1, 24)
    n = noise(np.stack([y * 0.9, y * 0, y * 0], 1), 1, seed), noise(np.stack([y * 0.9, y * 0 + 5, y * 0], 1), 1, seed)
    return tube(np.stack([n[0] * wave, y, n[1] * wave], 1), r, m)


def grip(y0, y1, r, m=LEATHER, pitch=0.085, amp=0.010, turns=1, swell=0.0):
    """leather or cord wound around a handle"""
    def f(P):
        a = np.arctan2(P[:, 2], P[:, 0]) / TAU
        t = saw(P[:, 1] / pitch + a * turns)
        u = np.clip((P[:, 1] - y0) / (y1 - y0), 0, 1)
        R = r + amp * np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1)) + swell * np.sin(u * math.pi)
        d = np.hypot(P[:, 0], P[:, 2]) - R
        return np.maximum(d, np.abs(P[:, 1] - (y0 + y1) / 2) - (y1 - y0) / 2).astype(F)
    return S(f, m)


def diamondgrip(y0, y1, rx, rz, m=LACE, under=PAPER, n=9):
    """the crossed cord of a Japanese handle, pale skin showing between"""
    def rr(P):
        return np.hypot(P[:, 0] / rx, P[:, 2] / rz)

    def cord(P):
        a = np.arctan2(P[:, 2] / rz, P[:, 0] / rx) / math.pi
        v = (P[:, 1] - y0) / (y1 - y0) * n
        return np.minimum(np.abs(saw(v + a) - 0.5), np.abs(saw(v - a) - 0.5))

    def f(P):
        k = step(0.30, 0.20, cord(P))
        return np.maximum((rr(P) - 1) * min(rx, rz) - 0.011 * k, np.abs(P[:, 1] - (y0 + y1) / 2) - (y1 - y0) / 2).astype(F)
    return S(f, m).paint(lambda P, k: np.where(cord(P) < 0.27, m, under))


def ringat(y, R, r, m=TRIM):
    return torus(R, r, m).move(0, y, 0)


def beads(y, R, n, r, m=TRIM):
    return ball(r, m).move(0, 0, R).ring(n).move(0, y, 0)


def links(a, b, n, r=0.055, w=0.018, m=STEEL, sag=0.0):
    """a chain of n links from a to b"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = np.linspace(0, 1, n + 1)
    Q = a + (b - a) * t[:, None]
    Q[:, 1] -= sag * 4 * t * (1 - t)
    out = []
    for i in range(n):
        d = Q[i + 1] - Q[i]
        L = np.linalg.norm(d)
        M = look((Q[i] + Q[i + 1]) / 2, np.cross(d, [1, 0.01, 0.3]), d)
        h = L * 0.5 + w * 0.4
        s = S(lambda P, h=h: np.hypot(np.hypot(P[:, 0], np.maximum(np.abs(P[:, 1]) - (h - r), 0)) - r, P[:, 2]) - F(w), m)
        out.append((s if i % 2 else s.rot(0, 90, 0)).at(M))
    return U(*out)


def chainend(a, b, n):
    return links(a, b, n)


def scroll(P, f=5.0, seed=0):
    """engraved vines: lines where a warped wave crosses zero"""
    q = noise(P * f, 1, seed) + 0.5 * noise(P * f * 2.1, 1, seed + 3)
    return step(0.16, 0.05, np.abs(q))


def runes(P, y0, y1, n, r, seed=1):
    """carved strokes around a shaft"""
    v = (P[:, 1] - y0) / (y1 - y0) * n
    i = np.floor(v)
    a = np.arctan2(P[:, 0], -P[:, 2]) * r / 0.045
    b = (saw(v) - 0.5) * (y1 - y0) / n / 0.045
    h = lambda k: _hash(i, k + seed)
    s1 = np.abs(a + (h(1) - 0.5) * 1.2)
    s2 = np.abs((a - (h(2) - 0.5)) + (b - (h(3) - 0.5) * 1.4) * np.where(h(4) > 0.5, 1, -1)) / 1.4
    s3 = np.abs((a + (h(5) - 0.5)) - (b + (h(6) - 0.5)) * np.where(h(7) > 0.5, 1, -1)) / 1.4
    d = np.minimum(s1, np.minimum(np.where(np.abs(a) < 1.1, s2, 9), np.where(np.abs(a) < 1.1, s3, 9)))
    return step(0.30, 0.12, d) * (np.abs(b) < 1.5) * (v > 0) * (v < n) * (np.abs(a) < 1.6)


def _hash(i, k):
    x = np.sin(i * 127.1 + k * 311.7) * 43758.5453
    return x - np.floor(x)


def carve(s, g, depth, m=None):
    """cuts a pattern g(P) in 0..1 into a surface"""
    s2 = s.push(lambda P: -depth * g(P))
    return s2 if m is None else s2.paint(lambda P, k: np.where(g(P) > 0.45, m, k))


# ---------------------------------------------------------------- knights
def bellmaul():
    # two bell mouths back to back; the profile is radius over distance from the shaft
    o = [(0.0, 0.0), (0.27, 0.0), (0.28, 0.12), (0.33, 0.20), (0.36, 0.34), (0.385, 0.50), (0.42, 0.66), (0.48, 0.80), (0.555, 0.90), (0.565, 0.945), (0.53, 0.96), (0.47, 0.93), (0.40, 0.80), (0.34, 0.62), (0.30, 0.42), (0.0, 0.36)]
    bell = spin(o, STEEL)
    deco = lambda P: 0.012 * (bump(P[:, 1] - 0.24, 0.012) + bump(P[:, 1] - 0.29, 0.010) + bump(P[:, 1] - 0.74, 0.013) + bump(P[:, 1] - 0.69, 0.009))
    letters = lambda P: 0.010 * step(0.1, 0.3, noise(np.stack([np.arctan2(P[:, 0], P[:, 2]) * 9, P[:, 1] * 34, P[:, 0] * 0], 1), 1, 5)) * (np.abs(P[:, 1] - 0.505) < 0.055)
    bell = bell.push(lambda P: (deco(P) + letters(P)) * (np.hypot(P[:, 0], P[:, 2]) > 0.30))
    r_ = lambda P: np.hypot(P[:, 0], P[:, 2])
    skin_ = lambda P: np.interp(P[:, 1], [0.12, 0.20, 0.34, 0.50, 0.66, 0.80, 0.90], [0.28, 0.33, 0.36, 0.385, 0.42, 0.48, 0.555])
    bell = bell.paint(lambda P, m: np.where(P[:, 1] > 0.885, TRIM, np.where(r_(P) < skin_(P) - 0.028, np.where(P[:, 1] > 0.34, VOID, m), np.where(np.abs(P[:, 1] - 0.715) < 0.042, TRIM, np.where(np.abs(P[:, 1] - 0.265) < 0.04, TRIM, m)))))
    crack = tube([(0.30, 0.95, 0.46), (0.33, 0.80, 0.30), (0.27, 0.66, 0.30), (0.30, 0.54, 0.22)], 0.012)
    bell = D(bell, crack, m=VOID)
    clap = U(tube([(0, 0.36, 0), (0.05, 0.80, 0.02)], 0.035, DARK), ball(0.115, DARK).move(0.06, 0.86, 0.02))
    side = U(bell, clap)
    head = U(side.rot(90, 0, 0), side.rot(-90, 180, 0)).move(0, 3.1, 0)
    collar = U(cyl(0.30, 0.10, 0.02, TRIM).rot(90, 0, 0), box(0.17, 0.34, 0.155, 0.03, DARK)).move(0, 3.1, 0)
    lang = U(*[box(0.018, 0.62, 0.05, 0.012, DARK).move(0.088 * s, 2.35, 0) for s in (1, -1)], *[ball(0.024, TRIM).move(0.106 * s, y, 0) for s in (1, -1) for y in (1.9, 2.25, 2.6)])
    top = spin([(0, 0), (0.15, 0), (0.16, 0.06), (0.09, 0.12), (0.075, 0.18), (0.0, 0.62)], TRIM).move(0, 3.42, 0)
    haft = U(shaft(-1.72, 3.3, 0.085), grip(-1.45, 0.45, 0.092, LEATHER, 0.10, 0.012), grip(1.2, 1.55, 0.092, ROPE, 0.045, 0.012),
             ringat(0.47, 0.10, 0.022), ringat(-1.47, 0.10, 0.022), ringat(1.18, 0.10, 0.018), ringat(1.57, 0.10, 0.018))
    pom = spin([(0, -2.02), (0.06, -1.99), (0.13, -1.90), (0.15, -1.80), (0.11, -1.70), (0.10, -1.64), (0, -1.64)], TRIM).push(lambda P: 0.012 * np.cos(np.arctan2(P[:, 0], P[:, 2]) * 8) * bump(P[:, 1] + 1.82, 0.10))
    return [("R", U(head, collar, lang, top, haft, pom), ((-0.62, -2.06, -1.0), (0.62, 4.1, 1.0)), 2600)]


def armingsword(y1=3.45, w=0.165, fancy=True):
    bl = edge2(0.36, y1, taper(w, w * 0.62, 0.13), taper(0.045, 0.026, 0.05), None, "diamond", 0.026, 0.62)
    guard = tube(curve([(0, 0.02, -0.56), (0, 0.0, -0.30), (0, -0.01, 0), (0, 0.0, 0.30), (0, 0.02, 0.56)], 5, False), 0.044, TRIM).scale(0.85, 1, 1).move(0, 0.31, 0)
    ends = U(*[spin([(0, -0.07), (0.05, -0.05), (0.075, 0), (0.05, 0.05), (0, 0.07)], TRIM).rot(90, 0, 0).move(0, 0.33, 0.58 * s) for s in (1, -1)])
    block = box(0.075, 0.075, 0.12, 0.022, TRIM).move(0, 0.31, 0)
    pom = U(cyl(0.155, 0.045, 0.02, TRIM).rot(0, 0, 90).move(0, -0.52, 0), cyl(0.10, 0.062, 0.02, STEEL).rot(0, 0, 90).move(0, -0.52, 0), box(0.068, 0.075, 0.016, 0.006, TRIM).move(0, -0.52, 0), box(0.068, 0.016, 0.075, 0.006, TRIM).move(0, -0.52, 0))
    return U(bl, guard, ends, block, grip(-0.38, 0.25, 0.062, LEATHER, 0.06, 0.010, 1, 0.012), ringat(-0.06, 0.078, 0.010), pom)


def swordcenser():
    sw = armingsword()
    # a small chapel of brass with a fire in it
    c = -1.9
    hexd = lambda P: np.max(np.stack([np.abs(P[:, 0] * math.cos(a) + P[:, 2] * math.sin(a)) for a in (TAU / 12, TAU / 4, TAU * 5 / 12)], 0), 0)

    def body(P):
        y = P[:, 1] - c
        r = np.interp(y, [-0.42, -0.36, -0.28, -0.22, 0.14, 0.19, 0.22, 0.44, 0.52], [0.05, 0.15, 0.30, 0.285, 0.285, 0.33, 0.31, 0.07, 0.03])
        return np.maximum((hexd(P) - r) * 0.82, np.abs(y - 0.05) - 0.47).astype(F)
    win = lambda P: (np.abs(P[:, 0]) < 0.085) & (P[:, 1] - c > -0.17) & (P[:, 1] - c < 0.05 + 0.07 * np.cos(np.clip(P[:, 0] / 0.085, -1, 1) * 1.57))
    w = S(lambda P: np.maximum(np.abs(P[:, 0]) - 0.082 * np.clip((0.115 - (P[:, 1] - c)) / 0.12, 0, 1) ** 0.5, np.maximum(-0.17 - (P[:, 1] - c), np.abs(P[:, 2] - 0.29) - 0.12)).astype(F))
    shell = D(S(body, TRIM), w.ring(6), m=GLOW)
    core = S(lambda P: np.maximum((hexd(P) - 0.20) * 0.85, np.abs(P[:, 1] - c + 0.02) - 0.17).astype(F), GLOW)
    ribs = tube([(0, c - 0.25, 0.345), (0, c + 0.20, 0.345), (0, c + 0.50, 0.05)], [0.024, 0.024, 0.012], TRIM).rot(0, 30, 0).ring(6)
    pin = spin([(0, 0.10), (0.02, 0.09), (0.03, 0.05), (0, 0.0)], TRIM).move(0, c + 0.20, 0.33).ring(6, phase=math.pi / 6)
    foot = spin([(0, -0.14), (0.05, -0.10), (0.03, -0.05), (0.09, 0.0), (0, 0.03)], TRIM).move(0, c - 0.42, 0)
    ch = links((0, 0.02, 0), (0, c + 0.52, 0), 11, 0.05, 0.017, STEEL)
    ring_ = torus(0.12, 0.025, TRIM).rot(0, 0, 90).move(0, 0.04, 0)
    bar = tube([(0, 0.02, -0.17), (0, 0.02, 0.17)], 0.04, TRIM)
    return [("R", sw, ((-0.2, -0.72, -0.68), (0.2, 3.5, 0.68)), 1100), ("L", U(shell, core, ribs, pin, foot, ch, ring_, bar), ((-0.42, -2.52, -0.42), (0.42, 0.22, 0.42)), 1700)]


def gateshield():
    bl = edge2(0.36, 2.55, taper(0.21, 0.17, 0.22), taper(0.055, 0.035, 0.08), None, "diamond", 0.03, 0.6)
    gd = U(box(0.075, 0.06, 0.40, 0.025, STEEL).move(0, 0.31, 0), *[box(0.09, 0.10, 0.045, 0.02, TRIM).move(0, 0.31, 0.38 * s) for s in (1, -1)])
    pom = S(lambda P: np.max(np.abs(P * [1, 0.8, 1]) @ np.array([[1, 0.7, 0], [0, 0.0, 1], [0, 0.7, 0]], F), 1) - 0.105, STEEL).move(0, -0.47, 0)
    sw = U(bl, gd, grip(-0.38, 0.26, 0.066, LEATHER, 0.07, 0.011, 1, 0.012), pom)
    # the shield: oak planks behind an iron grille
    W, H, z = 0.93, 1.68, -0.24
    dome = lambda P: 0.10 * (P[:, 0] / W) ** 2 + 0.03 * (P[:, 1] / H) ** 2  # curls toward the bearer
    bend = lambda s: Map(s, lambda P: np.stack([P[:, 0], P[:, 1], P[:, 2] - z - dome(P)], 1).astype(F))
    plank = lambda P: 0.018 * step(0.03, 0.0, np.abs(saw(P[:, 0] / 0.31 + 0.5) - 0.5) - 0.47 + 0.03) * 0 + 0.016 * step(0.45, 0.49, np.abs(saw(P[:, 0] / 0.31) - 0.5))
    wood_ = box(W, H, 0.055, 0.015, WOOD).push(lambda P: -plank(P))
    frame_ = D(box(W + 0.05, H + 0.05, 0.085, 0.02, DARK), box(W - 0.10, H - 0.10, 1))
    bars = U(*[tube([(x, -H - 0.02, -0.095), (x, H, -0.095)], 0.052, STEEL).scale(1, 1, 0.8) for x in (-0.56, -0.28, 0, 0.28, 0.56)], *[box(W - 0.02, 0.055, 0.022, 0.012, STEEL).move(0, y, -0.075) for y in (-1.12, -0.56, 0.0, 0.56, 1.12)])
    teeth = U(*[S(lambda P: np.maximum((np.abs(P[:, 0]) + np.abs(P[:, 2]) - 0.095 * np.clip((P[:, 1] + 0.32) / 0.32, 0, 1)) * 0.68, np.maximum(P[:, 1] - 0.02, -0.32 - P[:, 1])).astype(F), STEEL).move(x, -H - 0.03, -0.05) for x in (-0.56, -0.28, 0, 0.28, 0.56)])
    riv = U(*[ball(0.042, TRIM).scale(1, 1, 0.7).move(x, y, -0.125) for x in (-0.56, -0.28, 0, 0.28, 0.56) for y in (-1.12, -0.56, 0.56, 1.12)], *[ball(0.036, TRIM).move(x, y, -0.09) for x in (-0.9, 0.9) for y in np.linspace(-1.55, 1.55, 9)])
    boss = spin([(0, 0), (0.30, 0), (0.31, 0.035), (0.25, 0.05), (0.22, 0.10), (0.13, 0.17), (0.05, 0.20), (0.0, 0.34)], TRIM).push(lambda P: 0.010 * np.cos(np.arctan2(P[:, 0], P[:, 2]) * 8) * bump(np.hypot(P[:, 0], P[:, 2]) - 0.16, 0.07)).rot(-90, 0, 0).move(0, 0, -0.10)
    hold = U(tube([(0, -0.26, 0.10), (0, -0.2, 0.22), (0, 0.2, 0.22), (0, 0.26, 0.10)], 0.035, LEATHER), box(0.05, 1.2, 0.02, 0.01, DARK).move(-0.5, 0, 0.065), box(0.05, 1.2, 0.02, 0.01, DARK).move(0.5, 0, 0.065))
    sh = bend(U(wood_, frame_, bars, teeth, riv, boss, hold))
    return [("R", sw, ((-0.2, -0.66, -0.5), (0.2, 2.6, 0.5)), 700), ("L", sh, ((-1.05, -2.1, -0.75), (1.05, 1.8, 0.2)), 2600)]


def longsword():
    bl = edge2(0.36, 4.15, taper(0.155, 0.085, 0.10), taper(0.046, 0.024, 0.04), None, "diamond", 0.026, 0.45, 0.45)
    ric = box(0.055, 0.13, 0.115, 0.02, STEEL).move(0, 0.47, 0)
    q = curve([(0, 0.18, -0.74), (0, 0.06, -0.50), (0, 0.0, -0.22), (0, -0.01, 0), (0, 0.0, 0.22), (0, 0.06, 0.50), (0, 0.18, 0.74)], 5, False)
    gd = tube(q, 0.045, STEEL).move(0, 0.30, 0)
    gd = carve(gd, lambda P: step(0.7, 0.9, np.sin(P[:, 2] * 60)) * (np.abs(P[:, 2]) > 0.12) * (np.abs(P[:, 2]) < 0.6), 0.007)
    ends = U(*[U(box(0.075, 0.10, 0.075, 0.018, TRIM), S(lambda P: (np.abs(P).sum(1) - 0.115) * 0.58, STEEL).move(0, 0.10, 0)).rot(38 * s, 0, 0).move(0, 0.50, 0.76 * s) for s in (1, -1)])
    rings_ = U(*[torus(0.15, 0.020, STEEL).rot(0, 0, 90).rot(0, 0, 0).move(0.10 * s, 0.33, 0) for s in (1, -1)])
    hub = box(0.08, 0.085, 0.10, 0.025, TRIM).move(0, 0.30, 0)
    gr = U(grip(-0.30, 0.24, 0.060, LEATHER, 0.06, 0.010, 1, 0.010), grip(-0.94, -0.34, 0.052, TRIM, 0.022, 0.006, 1, 0.012), ringat(-0.32, 0.07, 0.020, STEEL), ringat(-0.95, 0.062, 0.018, STEEL))
    pom = spin([(0, -1.36), (0.05, -1.35), (0.085, -1.30), (0.145, -1.14), (0.13, -1.06), (0.07, -0.98), (0.06, -0.94), (0, -0.94)], TRIM).push(lambda P: 0.014 * np.abs(np.cos(np.arctan2(P[:, 0], P[:, 2]) * 4)) * bump(P[:, 1] + 1.14, 0.12))
    return [("R", U(bl, ric, gd, ends, rings_, hub, gr, pom), ((-0.3, -1.4, -0.95), (0.3, 4.2, 0.95)), 1900)]


# ---------------------------------------------------------------- north
def facets(P, f, seed):
    """broken ice: every cell is a flat face"""
    c = cells(P, f, seed)
    return c[:, 0], c[:, 1] - c[:, 0], c[:, 2]


def iceaxe():
    out = curve([(-0.10, 0.36), (-0.55, 0.62), (-1.05, 1.02), (-1.32, 0.92), (-1.44, 0.45), (-1.42, 0.0), (-1.28, -0.52), (-1.02, -0.95), (-0.78, -0.86), (-0.62, -0.42), (-0.36, -0.24), (-0.10, -0.26)], 6)
    q = lambda P: poly(P[:, 2], P[:, 1] - 3.0, out)

    def f(P):
        d = q(P)
        e = np.clip(-d / 0.34, 0, 1)
        t = 0.012 + 0.10 * e ** 0.9 * np.clip(1 - (-P[:, 2] - 0.1) / 2.2, 0.25, 1)
        g, b, k = facets(P * [0.4, 1, 1], 5.5, 3)
        chip = 0.022 * (k - 0.5) * step(0.0, 0.10, -d) + 0.05 * step(0.35, 0.7, noise(P * 7, 1, 6)) * step(0.06, 0.0, -d)
        return np.maximum((np.abs(P[:, 0]) - t - chip) * 0.8, d + chip * 0.5).astype(F)
    frost = lambda P: q(P) > -0.22 + 0.12 * noise(P * 5, 1, 9)
    ax = S(f, STEEL).paint(lambda P, m: np.where(frost(P), ICE, m))
    ax = carve(ax, lambda P: step(0.028, 0.012, np.abs(q(P) + 0.32)) + step(0.35, 0.15, np.abs(np.hypot(P[:, 2] + 0.62, P[:, 1] - 3.02) - 0.13) / 0.06) * 1.0, 0.012, TRIM)
    spike = tube([(0, 3.05, 0.12), (0, 3.02, 0.42), (0, 2.86, 0.92)], [0.13, 0.095, 0.006], STEEL)
    sock = U(box(0.135, 0.40, 0.17, 0.04, DARK).move(0, 3.0, 0), ringat(2.66, 0.13, 0.03), ringat(3.36, 0.13, 0.03), tube([(0, 3.36, 0), (0, 3.72, 0)], [0.075, 0.004], STEEL))
    ice = U(*[S(lambda P, r=r: np.maximum((np.abs(P[:, 0]) * 0.8 + np.abs(P[:, 2]) * 0.6 - r * np.clip(1 - np.abs(P[:, 1]) / (r * 3.4), 0, 1)) * 0.75, np.abs(P[:, 1]) - r * 3.4).astype(F), ICE).rot(rx, 0, rz).move(x, y, z) for r, rx, rz, x, y, z in [(0.07, 40, 25, 0.13, 3.25, -0.12), (0.055, 100, -20, -0.13, 3.1, -0.2), (0.05, 160, 30, 0.12, 2.8, -0.1), (0.06, -30, -28, -0.12, 3.32, 0.05)]])
    haft = U(shaft(-1.75, 3.2, 0.088, WOOD, 0.018, 4), grip(-1.45, 0.62, 0.098, LEATHER, 0.105, 0.013), grip(1.35, 2.05, 0.096, ROPE, 0.05, 0.013), ringat(0.64, 0.108, 0.022, BONE), ringat(-1.47, 0.108, 0.022, BONE))
    haft = carve(haft, lambda P: runes(P, 0.75, 1.30, 4, 0.09, 3), 0.012)
    pom = spin([(0, -2.02), (0.05, -1.98), (0.12, -1.86), (0.13, -1.76), (0.09, -1.70), (0, -1.70)], BONE)
    fur = grip(2.38, 2.62, 0.12, FUR, 0.05, 0.03)
    return [("R", U(ax, spike, sock, ice, haft, pom, fur), ((-0.4, -2.08, -1.5), (0.4, 3.8, 1.0)), 2700)]


def onepick():
    pts_ = [(0, 1.32, -1.02), (0, 1.56, -0.80), (0, 1.72, -0.50), (0, 1.79, -0.18), (0, 1.79, 0.10), (0, 1.84, 0.40)]
    pts_ = curve(pts_, 6, False)
    r = np.interp(np.linspace(0, 1, len(pts_)), [0, 0.1, 0.5, 0.8, 1], [0.004, 0.035, 0.072, 0.085, 0.045])
    beak = Map(tube(pts_, r, STEEL), lambda P: P * np.array([1.7, 1, 1], F), 0.62)
    teeth = lambda P: 0.030 * step(0.5, 0.9, saw((P[:, 2] - P[:, 1] * 0.4) / 0.085)) * (P[:, 2] < -0.25) * (P[:, 2] > -0.85)
    beak = beak.push(lambda P: -teeth(P) * step(0.0, 0.05, 1.76 - 0.42 * np.clip(-P[:, 2] - 0.1, 0, 1) ** 1.6 - P[:, 1]))
    adze = slab(curve([(0.36, 1.78), (0.60, 1.62), (0.66, 1.80), (0.60, 2.0), (0.36, 1.90)], 5), 0.022, 0.006, STEEL).rot(0, -90, 0)
    head = U(beak, adze, box(0.085, 0.17, 0.12, 0.03, DARK).move(0, 1.76, 0.02), ringat(1.56, 0.082, 0.02))
    haft = U(shaft(-0.48, 1.7, 0.062, WOOD), grip(-0.36, 0.42, 0.068, LEATHER, 0.07, 0.010), grip(1.12, 1.40, 0.066, ROPE, 0.04, 0.010), ringat(0.43, 0.072, 0.014, BONE))
    haft = carve(haft, lambda P: runes(P, 0.5, 1.05, 4, 0.06, 7), 0.009)
    end = U(spin([(0, -0.62), (0.05, -0.60), (0.09, -0.52), (0.07, -0.44), (0, -0.44)], BONE), torus(0.10, 0.020, ROPE).rot(0, 0, 90).move(0, -0.68, 0), tube([(0, -0.78, 0), (0.02, -0.95, 0.03), (0.0, -1.12, 0.02)], [0.02, 0.035, 0.008], FUR))
    return U(head, haft, end)


def picks():
    p, b = onepick(), ((-0.2, -1.16, -1.08), (0.2, 2.05, 0.72))
    return [("R", p, b, 900), ("L", p, b, 900)]


def runestaff():
    a = curve([(0, -2.55, 0), (0.05, -1.4, 0.02), (-0.04, 0.0, 0.03), (0.05, 1.5, -0.02), (0, 2.8, 0)], 8, False)
    core = tube(a, np.interp(np.linspace(0, 1, len(a)), [0, 0.3, 0.8, 1], [0.05, 0.075, 0.088, 0.12]), WOOD).push(lambda P: 0.018 * noise(P * [6, 1.6, 6], 1, 3, 2) + 0.012 * np.sin(np.arctan2(P[:, 0], P[:, 2]) * 3 + P[:, 1] * 7))
    core = carve(core, lambda P: runes(P, 0.55, 2.35, 9, 0.085, 5), 0.014, GLOW)
    # roots that grip a stone
    arms = []
    for i in range(5):
        t = TAU * i / 5
        c, s = math.cos(t), math.sin(t)
        q = curve([(0, 2.7, 0), (c * 0.16, 2.95, s * 0.22), (c * 0.24, 3.30, s * 0.40), (c * 0.20, 3.66, s * 0.36), (c * 0.08, 3.95 + 0.12 * (i % 2), s * 0.12)], 5, False)
        arms.append(tube(q, np.linspace(0.085, 0.012, len(q)), WOOD).push(lambda P: 0.010 * noise(P * 11, 1, 4)))
    cres = [tube(curve([(0, 2.95, 0), (0, 3.02, 0.36 * s), (0, 3.38, 0.60 * s), (0, 3.86, 0.52 * s), (0, 4.18, 0.22 * s)], 6, False), np.interp(np.linspace(0, 1, 25), [0, 0.5, 1], [0.05, 0.062, 0.006]), STEEL).scale(0.8, 1, 1) for s in (1, -1)]
    stone = S(lambda P: np.maximum((np.abs(P[:, 0]) * 0.9 + np.abs(P[:, 2]) * 0.55 - 0.15 * np.clip(1 - np.abs(P[:, 1]) / 0.36, 0, 1)) * 0.75, np.abs(P[:, 0]) * 0.5 + np.abs(P[:, 2]) * 0.86 - 0.13).astype(F), GLOW).move(0, 3.42, 0)
    ties = U(grip(2.42, 2.72, 0.115, ROPE, 0.045, 0.014), grip(-0.35, 0.40, 0.082, LEATHER, 0.09, 0.012), grip(-1.6, -1.35, 0.075, ROPE, 0.045, 0.012))
    charms = []
    for i, (x, z, L) in enumerate([(0.13, 0.05, 0.42), (-0.12, 0.07, 0.55), (0.04, -0.14, 0.48), (0.10, -0.10, 0.36)]):
        charms += [tube([(x * 0.8, 2.50, z * 0.8), (x * 1.3, 2.50 - L * 0.6, z * 1.3)], 0.008, ROPE)]
        if i % 2:
            charms += [tube([(x * 1.3, 2.50 - L * 0.55, z * 1.3), (x * 1.4, 2.50 - L, z * 1.5)], [0.030, 0.006], BONE)]
        else:
            charms += [ball(0.034, BONE).move(x * 1.3, 2.50 - L * 0.6, z * 1.3), slab(curve([(0, 0.05), (0.035, -0.05), (0, -0.24), (-0.035, -0.05)], 4), 0.006, 0.002, FEATHER).rot(0, 30 * i, 0).move(x * 1.35, 2.46 - L * 0.7, z * 1.35)]
    foot = U(spin([(0, 0.12), (0.075, 0.10), (0.085, 0.02), (0.06, -0.05), (0, -0.55)], STEEL).move(0, -2.5, 0))
    return [("R", U(core, *arms, *cres, stone, ties, *charms, foot), ((-0.45, -3.1, -0.72), (0.45, 4.3, 0.72)), 2700)]


def harpoon():
    haft = U(shaft(-2.35, 3.3, 0.078, WOOD, 0.012, 2), grip(-0.55, 0.55, 0.084, ROPE, 0.05, 0.012), grip(1.35, 2.15, 0.084, LEATHER, 0.09, 0.012), grip(2.75, 3.12, 0.088, ROPE, 0.045, 0.014))
    sock = spin([(0, 3.05), (0.095, 3.05), (0.115, 3.10), (0.10, 3.2), (0.07, 3.55), (0.055, 3.75), (0, 3.75)], DARK)
    q = curve([(0.0, 1.25), (0.10, 0.90), (0.17, 0.52), (0.245, 0.12), (0.30, -0.18), (0.17, 0.02), (0.075, 0.10), (0.06, -0.15), (-0.06, -0.15), (-0.075, 0.10), (-0.17, 0.02), (-0.30, -0.18), (-0.245, 0.12), (-0.17, 0.52), (-0.10, 0.90)], 4)
    head = blade(q, 0.048, 0.11, BLADE).rot(0, 90, 0).move(0, 3.75, 0)
    ridge = tube([(0, 3.7, 0), (0, 4.85, 0)], [0.052, 0.006], STEEL)
    ringe = torus(0.13, 0.030, STEEL).rot(0, 0, 90).move(0, -2.48, 0)
    ch = links((0, -2.6, 0), (0.22, -1.55, 0.26), 9, 0.055, 0.018, STEEL, 0.40)
    ch2 = links((0.22, -1.55, 0.26), (0.10, -0.75, 0.08), 8, 0.055, 0.018, STEEL, 0.10)
    teeth = U(*[tube([(0.09 * s, 2.6 - i * 0.10, 0.02 * i), (0.14 * s, 2.44 - i * 0.12, 0.03 * i)], [0.028, 0.006], BONE) for i in range(3) for s in (1, -1)])
    cap = spin([(0, -2.44), (0.07, -2.42), (0.095, -2.34), (0.085, -2.22), (0, -2.22)], DARK)
    return [("R", U(haft, sock, head, ridge, ringe, ch, ch2, teeth, cap), ((-0.45, -3.2, -0.42), (0.5, 5.05, 0.55)), 2300)]


# ---------------------------------------------------------------- dawn clans
def sori(c, p=2.0):
    return lambda u: c * u ** p


def tsuba(kind, r=0.24, t=0.026, m=TRIM):
    if kind == "flame":
        q = [(math.cos(a) * r * (1 + 0.10 * math.cos(6 * a)), math.sin(a) * r * 1.08 * (1 + 0.10 * math.cos(6 * a))) for a in np.linspace(0, TAU, 72, endpoint=False)]
    else:
        q = [(math.cos(a) * r * (1 + 0.05 * abs(math.cos(4 * a))), math.sin(a) * r * 1.15 * (1 + 0.05 * abs(math.cos(4 * a)))) for a in np.linspace(0, TAU, 72, endpoint=False)]
    p = slab(np.array(q), t, 0.010, m)
    holes = ball(0.052).move(0, r * 0.64, 0).ring(6, 2)
    p = D(p, holes, k=0.006)
    return p.rot(90, 0, 0)


def katana():
    bl = edge2(0.30, 3.85, taper(0.125, 0.088, 0.075), lambda u: 0.040 - 0.012 * u, sori(0.46, 1.9), "single", 0.010, 0.75)
    hab = box(0.050, 0.055, 0.120, 0.012, TRIM).move(0, 0.33, 0)
    hd = diamondgrip(-0.92, 0.18, 0.058, 0.078, LACE, PAPER, 9)
    cap = U(spin([(0, -1.03), (0.05, -1.02), (0.07, -0.97), (0.07, -0.90), (0, -0.90)], TRIM).scale(1, 1, 1.25), spin([(0, 0.14), (0.068, 0.14), (0.072, 0.21), (0, 0.21)], TRIM).scale(1, 1, 1.25))
    cord = tube(curve([(0, -1.0, 0.0), (0.05, -1.12, 0.05), (0.07, -1.32, 0.05), (0.06, -1.50, 0.06)], 5, False), 0.014, LACE)
    lan = U(spin([(0, 0.17), (0.06, 0.16), (0.065, 0.13), (0, 0.13)], DARK), spin([(0, 0.14), (0.07, 0.13), (0.105, 0.04), (0.105, -0.05), (0.07, -0.14), (0, -0.15)], GLOW).push(lambda P: 0.008 * np.cos(P[:, 1] * 95)), spin([(0, -0.14), (0.055, -0.14), (0.05, -0.18), (0, -0.18)], DARK), tube([(0, -0.18, 0), (0, -0.36, 0)], [0.030, 0.012], LACE)).move(0.06, -1.66, 0.06)
    menuki = egg(0.018, 0.12, 0.035, TRIM).move(0.062, -0.25, 0).mir()
    return [("R", U(bl, hab, tsuba("flame").move(0, 0.24, 0), hd, cap, cord, lan, menuki), ((-0.3, -2.06, -0.36), (0.3, 3.9, 0.62)), 1500)]


def umbrella():
    sh = U(shaft(-0.5, 3.3, 0.040, WOOD), grip(-0.42, 0.30, 0.060, LEATHER, 0.055, 0.010), ringat(0.32, 0.066, 0.016), spin([(0, -0.66), (0.05, -0.64), (0.078, -0.56), (0.05, -0.46), (0, -0.46)], TRIM), tube([(0, -0.62, 0), (0.03, -0.82, 0.03), (0.01, -1.02, 0.02)], [0.02, 0.032, 0.010], LACE))
    prof = lambda y: np.interp(y, [0.70, 0.82, 1.35, 2.2, 3.0, 3.34], [0.13, 0.20, 0.235, 0.165, 0.085, 0.05])
    ang = lambda P: np.arctan2(P[:, 0], P[:, 2])
    pl = lambda P: np.abs(np.sin(ang(P) * 5 + 0.9 * np.sin(P[:, 1] * 0.8)))
    can = S(lambda P: np.maximum((np.hypot(P[:, 0], P[:, 2]) - prof(P[:, 1]) * (0.80 + 0.30 * pl(P))) * 0.72, np.maximum(0.70 - P[:, 1], P[:, 1] - 3.34)).astype(F), CLOTH)
    can = can.paint(lambda P, m: np.where((P[:, 1] < 0.80) | (np.abs(P[:, 1] - 0.94) < 0.022), CLOTH2, m))
    ribs = S(lambda P: np.maximum(np.hypot((np.hypot(P[:, 0], P[:, 2]) - prof(P[:, 1]) * 1.10), P[:, 0] * 0) * 0 + np.hypot(np.hypot(P[:, 0], P[:, 2]) - prof(P[:, 1]) * 1.12, (saw(ang(P) * 10 / TAU + 0.9 * np.sin(P[:, 1] * 0.8) * 5 / math.pi * 0 ) - 0.5) * TAU / 10 * prof(P[:, 1])) - 0.012, np.maximum(0.62 - P[:, 1], P[:, 1] - 3.3)).astype(F), STEEL)
    tie = U(ringat(1.36, 0.268, 0.024, LACE), ringat(1.44, 0.258, 0.016, LACE), tube([(0, 1.38, -0.27), (0.03, 1.20, -0.30), (0.02, 1.0, -0.30)], [0.02, 0.026, 0.008], LACE))
    tip = U(edge2(3.30, 4.15, taper(0.085, 0.060, 0.45), taper(0.034, 0.02, 0.2), None, "diamond"), spin([(0, 3.22), (0.07, 3.22), (0.085, 3.28), (0.06, 3.40), (0, 3.42)], TRIM))
    return [("R", U(sh, tip), ((-0.2, -1.06, -0.2), (0.2, 4.2, 0.2)), 700), ("R", U(can, ribs, tie), ((-0.34, 0.60, -0.36), (0.34, 3.4, 0.36)), 1000, "folded", 1.35), ("R", canopy(), ((-1.95, 2.2, -1.95), (1.95, 3.5, 1.95)), 1300, "canopy", 0.62)]


def canopy():
    """the open umbrella: a round roof on the shaft that catches thrusts"""
    R, y0 = 1.80, 2.96
    a_ = lambda P: np.arctan2(P[:, 0], P[:, 2])
    r_ = lambda P: np.hypot(P[:, 0], P[:, 2])
    fold = lambda P: np.abs(np.sin(a_(P) * 5))
    scal = lambda P: 1 - 0.060 * fold(P)
    top = lambda P: y0 + 0.20 - 0.62 * (r_(P) / R) ** 1.7 - 0.06 * fold(P) * (r_(P) / R)
    c = S(lambda P: np.maximum((np.abs(P[:, 1] - top(P)) - 0.014) * 0.75, np.maximum(r_(P) - R * scal(P), 0.05 - r_(P))).astype(F), CLOTH)
    c = c.paint(lambda P, m: np.where((np.abs(r_(P) - R * 0.84) < 0.045) | (np.abs(r_(P) - R * 0.76) < 0.014) | (r_(P) < 0.26), CLOTH2, m))
    rib = S(lambda P: np.maximum(np.hypot(P[:, 1] - top(P) + 0.020, (saw(a_(P) * 10 / TAU + 0.5) - 0.5) * TAU / 10 * np.maximum(r_(P), 0.05)) - 0.018, r_(P) - R * 1.02).astype(F), WOOD)
    prop = tube([(0, y0 - 0.62, 0.05), (0, y0 - 0.10, 0.92)], 0.014, WOOD).ring(10)
    hub = U(spin([(0.03, 0.30), (0.075, 0.26), (0.10, 0.17), (0.08, 0.06), (0.03, 0.06)], TRIM).move(0, y0, 0), cyl(0.075, 0.05, 0.015, TRIM).move(0, y0 - 0.64, 0))
    return U(c, rib, prop, hub)


def mancatcher():
    haft = U(shaft(-2.35, 3.2, 0.090, WOOD), *[cyl(0.108, 0.07, 0.012, DARK).move(0, y, 0) for y in (-2.0, -1.45, 1.15, 1.75, 2.35, 2.9)], grip(-0.6, 0.65, 0.096, LEATHER, 0.10, 0.012), grip(-1.35, -0.75, 0.096, ROPE, 0.05, 0.012))
    haft = U(haft, *[ball(0.022, TRIM).move(0.108, 0, 0).ring(4).move(0, y, 0) for y in (-2.0, -1.45, 1.15, 1.75, 2.35, 2.9)])
    jaws = []
    for s in (1, -1):
        q = curve([(0, 3.12, 0), (0, 3.34, 0.42 * s), (0, 3.80, 0.70 * s), (0, 4.28, 0.62 * s), (0, 4.62, 0.36 * s), (0, 4.70, 0.18 * s)], 6, False)
        jaws.append(Map(tube(q, np.interp(np.linspace(0, 1, len(q)), [0, 0.3, 0.8, 1], [0.12, 0.095, 0.07, 0.02]), STEEL), lambda P: P * np.array([1.5, 1, 1], F), 0.7))
        for y, z, a in ((3.62, 0.60, 14), (3.95, 0.68, 0), (4.28, 0.60, -20)):
            jaws.append(tube([(0, y, z * s), (0, y - 0.03, (z - 0.32) * s)], [0.042, 0.004], BLADE))
            jaws.append(tube([(0, y, z * s), (0, y + 0.05, (z + 0.20) * s)], [0.045, 0.006], STEEL))
    hinge = U(cyl(0.15, 0.13, 0.03, DARK).rot(0, 0, 90).move(0, 3.22, 0), ball(0.07, TRIM).move(0.13, 3.22, 0), ball(0.07, TRIM).move(-0.13, 3.22, 0), box(0.12, 0.22, 0.12, 0.03, DARK).move(0, 3.02, 0))
    ch = links((0.0, 2.78, 0.12), (0.0, 1.92, 0.12), 9, 0.05, 0.016, STEEL, 0.0)
    ch = Map(ch, lambda P: P - np.stack([0 * P[:, 0], 0 * P[:, 0], 0.16 * np.sin(np.clip((P[:, 1] - 1.92) / 0.86, 0, 1) * math.pi)], 1).astype(F))
    lock = U(box(0.05, 0.085, 0.075, 0.02, TRIM).move(0, 1.78, 0.14), torus(0.05, 0.014, STEEL).rot(0, 0, 90).move(0, 1.89, 0.14))
    end = spin([(0, -2.60), (0.05, -2.58), (0.10, -2.46), (0.115, -2.34), (0.10, -2.24), (0, -2.24)], DARK)
    return [("R", U(haft, *jaws, hinge, ch, lock, end), ((-0.24, -2.65, -0.98), (0.24, 4.8, 0.98)), 2500)]


def nagamaki():
    bl = edge2(0.82, 4.25, taper(0.165, 0.150, 0.13), lambda u: 0.050 - 0.016 * u, sori(0.52, 1.8), "single", 0.012, 0.6)
    hab = box(0.058, 0.07, 0.15, 0.014, TRIM).move(0, 0.86, 0)
    hd = diamondgrip(-1.62, 0.70, 0.070, 0.088, LACE, PAPER, 17)
    cap = U(spin([(0, -1.80), (0.06, -1.78), (0.09, -1.70), (0.085, -1.60), (0, -1.60)], TRIM).scale(1, 1, 1.2), spin([(0, 0.66), (0.085, 0.66), (0.088, 0.74), (0, 0.74)], TRIM).scale(1, 1, 1.2))
    rib = U(*[tube(curve([(0, -1.76, 0.02 * s), (0.10 * s, -2.02, 0.10), (-0.04 * s, -2.36, 0.06 * s + 0.08), (0.10 * s, -2.72, 0.02), (0.02, -2.98 + 0.12 * s, 0.08)], 5, False), 0.045, CLOTH).scale(1, 1, 0.45) for s in (1, -1)])
    return [("R", U(bl, hab, tsuba("mokko", 0.26, 0.030).move(0, 0.77, 0), hd, cap, rib), ((-0.32, -3.1, -0.4), (0.32, 4.3, 0.76)), 1700)]


# ---------------------------------------------------------------- heaven
def cloud(P, f=6.5):
    a = np.arctan2(P[:, 0], P[:, 2])
    c = cells(np.stack([np.cos(a), P[:, 1] * 1.1, np.sin(a)], 1), f * 0.34, 4)
    return step(0.35, 0.5, 0.5 + 0.5 * np.sin(c[:, 0] * 26))


def ruyi():
    core = cyl(0.105, 2.55, 0.02, DARK)
    core = carve(core, lambda P: cloud(P) * (np.abs(P[:, 1]) > 0.75) * (np.abs(P[:, 1]) < 1.72), 0.010, TRIM)
    prof = [(0, -0.55), (0.118, -0.55), (0.155, -0.52), (0.155, -0.47), (0.128, -0.44), (0.135, 0.18), (0.165, 0.24), (0.170, 0.30), (0.140, 0.35), (0.150, 0.48), (0.120, 0.56), (0, 0.60)]
    cap = spin(prof, TRIM).push(lambda P: 0.014 * cloud(P, 8) * bump(P[:, 1] + 0.12, 0.22))
    caps = U(cap.move(0, 2.35, 0), cap.rot(180, 0, 0).move(0, -2.35, 0))
    rg = U(*[ringat(s * y, 0.108, 0.020) for s in (1, -1) for y in (1.76, 0.72)], *[beads(s * 0.66, 0.112, 14, 0.012) for s in (1, -1)])
    gr = grip(-0.60, 0.60, 0.106, LEATHER, 0.10, 0.009)
    return [("R", U(core, caps, rg, gr), ((-0.24, -3.0, -0.24), (0.24, 3.0, 0.24)), 1300)]


def flameblade():
    q = curve([(0, -0.62), (0.10, -0.55), (0.30, -0.40), (0.235, -0.16), (0.40, 0.10), (0.225, 0.22), (0.31, 0.56), (0.13, 0.60), (0.10, 0.95), (0.0, 1.35), (-0.10, 0.95), (-0.13, 0.60), (-0.31, 0.56), (-0.225, 0.22), (-0.40, 0.10), (-0.235, -0.16), (-0.30, -0.40), (-0.10, -0.55)], 5)
    d = lambda P: poly(P[:, 2], P[:, 1] - 3.85, q)
    s = S(lambda P: np.maximum(d(P), (np.abs(P[:, 0]) - (0.006 + 0.055 * np.clip(-d(P) / 0.12, 0, 1) ** 0.8 - 0.020 * step(0.12, 0.16, -d(P)))) * 0.86).astype(F), BLADE)
    return s.paint(lambda P, m: np.where(-d(P) > 0.125, GLOW, np.where(-d(P) > 0.10, TRIM, m)))


def tassel(y, r=0.20, h=0.52, m=LACE, seed=0):
    prof = lambda t: np.interp(t, [0, 0.12, 0.5, 1], [0.35, 0.85, 1.0, 0.72])

    def f(P):
        t = (y - P[:, 1]) / h
        a = np.arctan2(P[:, 0], P[:, 2])
        R = r * prof(np.clip(t, 0, 1)) + 0.022 * np.cos(a * 17 + 2 * noise(P * 6, 1, seed)) + 0.02 * noise(P * [9, 2, 9], 1, seed + 1)
        return np.maximum((np.hypot(P[:, 0], P[:, 2]) - R) * 0.75, np.maximum(-t * h, (t - 1 - 0.16 * noise(np.stack([a * 5, a * 0, a * 0], 1), 1, seed)) * h)).astype(F)
    return S(f, m)


def firespear():
    haft = U(shaft(-2.45, 3.1, 0.076, WOOD), *[cyl(0.092, 0.055, 0.012, TRIM).move(0, y, 0) for y in (-2.2, -1.5, 0.75, 1.5, 2.2)], grip(-0.62, 0.62, 0.080, LACE, 0.05, 0.010))
    haft = carve(haft, lambda P: cloud(P, 7) * (P[:, 1] > 0.85) * (P[:, 1] < 2.1), 0.006, TRIM)
    col_ = spin([(0, 2.92), (0.10, 2.92), (0.12, 2.98), (0.20, 3.04), (0.21, 3.10), (0.12, 3.16), (0.10, 3.26), (0.13, 3.32), (0.07, 3.42), (0, 3.42)], TRIM).push(lambda P: 0.016 * np.cos(np.arctan2(P[:, 0], P[:, 2]) * 8) * bump(P[:, 1] - 3.08, 0.05))
    end = U(spin([(0, -2.85), (0.03, -2.76), (0.085, -2.58), (0.10, -2.48), (0.09, -2.38), (0, -2.38)], TRIM))
    return [("R", U(haft, flameblade(), col_, tassel(2.98, 0.20, 0.50), end), ((-0.28, -2.9, -0.46), (0.28, 5.25, 0.46)), 2200)]


def onefan():
    n, R, r0 = 11, 1.92, 0.34
    a = lambda P: np.arctan2(P[:, 2], P[:, 1])
    r = lambda P: np.hypot(P[:, 1], P[:, 2])
    A = math.radians(66)
    k = lambda P: (a(P) + A) / (2 * A) * n
    zig = lambda P: (np.abs(saw(k(P)) - 0.5) * 2 - 0.5) * 0.065 * np.clip(r(P) / R, 0, 1)
    edge_ = lambda P: R - 0.09 * np.abs(saw(k(P)) - 0.5) * 2
    leaf = S(lambda P: np.maximum(np.maximum((np.abs(P[:, 0] - zig(P)) - 0.012) * 0.72, r(P) - edge_(P)), np.maximum(0.72 - r(P), (np.abs(a(P)) - A) * r(P))).astype(F), CLOTH)
    leaf = leaf.paint(lambda P, m: np.where(r(P) > edge_(P) - 0.10, BLADE, np.where((np.abs(r(P) - 1.62) < 0.02) | (np.abs(r(P) - 0.86) < 0.02), TRIM, np.where((np.abs(r(P) - 1.24 - 0.10 * np.sin(k(P) * TAU / n * 5)) < 0.09) & (scroll(P, 7, 2) > 0.5), CLOTH2, m))))
    ribs = []
    for i in range(n + 1):
        t = -A + 2 * A * i / n
        c, s = math.cos(t), math.sin(t)
        z = R - 0.13
        ribs.append(tube([(0.002, r0 * 0.4 * c, r0 * 0.4 * s), (0.024, 0.9 * c, 0.9 * s), (0.038, z * c, z * s)], [0.030, 0.026, 0.012], STEEL))
    guard = [tube([(0, 0.05 * math.cos(t), 0.05 * math.sin(t)), (0, (R - 0.02) * math.cos(t), (R - 0.02) * math.sin(t))], [0.045, 0.028], TRIM).scale(1.0, 1, 1) for t in (-A, A)]
    piv = U(cyl(0.10, 0.075, 0.02, TRIM).rot(0, 0, 90), ball(0.05, GLOW).move(0.075, 0, 0).mir())
    hd = U(tube([(0, -0.02, 0), (0, -0.30, 0)], [0.05, 0.045], LEATHER), grip(-0.32, -0.02, 0.05, LEATHER, 0.05, 0.009), tube([(0, -0.32, 0), (0.03, -0.52, 0.04), (0.0, -0.64, 0.03)], 0.014, LACE), tassel(-0.62, 0.065, 0.42, LACE, 5))
    return U(leaf, *ribs, *guard, piv, hd)


def fans():
    f, b = onefan(), ((-0.2, -1.12, -1.95), (0.2, 2.08, 1.95))
    return [("R", f, b, 1500), ("L", f, b, 1500)]


def trident():
    haft = U(shaft(-2.55, 3.05, 0.108, WOOD), *[cyl(0.128, 0.075, 0.015, TRIM).move(0, y, 0) for y in (-2.2, -1.35, 0.95, 1.75, 2.55)], grip(-0.75, 0.75, 0.114, LEATHER, 0.115, 0.014))
    haft = U(haft, *[ball(0.026, STEEL).move(0.128, 0, 0).ring(6).move(0, y, 0) for y in (-2.2, 0.95, 2.55)])
    mid = edge2(3.35, 5.05, lambda u: 0.055 * (1 - u) + 0.15 * np.maximum(np.sin(u ** 0.75 * math.pi), 0) ** 0.8 * (1 - u) ** 0.35, lambda u: 0.060 * (1 - 0.6 * u), None, "diamond")
    side = []
    for s in (1, -1):
        q = curve([(0, 3.25, 0.05 * s), (0, 3.30, 0.42 * s), (0, 3.62, 0.70 * s), (0, 4.12, 0.72 * s), (0, 4.72, 0.56 * s)], 6, False)
        side.append(Map(tube(q, np.interp(np.linspace(0, 1, len(q)), [0, 0.35, 0.7, 1], [0.11, 0.10, 0.085, 0.004]), BLADE), lambda P: P * np.array([1.6, 1, 1], F), 0.66))
        side.append(tube([(0, 3.52, 0.62 * s), (0, 3.38, 0.98 * s)], [0.07, 0.005], STEEL))
        side.append(tube([(0, 4.20, 0.70 * s), (0, 4.06, 0.94 * s)], [0.055, 0.004], BLADE))
    # a bull mask on the collar
    mask = U(egg(0.16, 0.22, 0.17, TRIM).move(0, 3.16, 0), *[tube(curve([(0.10 * s, 3.26, 0), (0.24 * s, 3.32, 0), (0.30 * s, 3.46, 0)], 5, False), np.linspace(0.05, 0.006, 11), HORN) for s in (1, -1)], cyl(0.16, 0.06, 0.02, TRIM).move(0, 2.96, 0), ball(0.03, GLOW).move(0.10, 3.20, -0.12).mir(), torus(0.06, 0.016, STEEL).move(0, 3.02, -0.17))
    end = spin([(0, -2.95), (0.04, -2.88), (0.11, -2.68), (0.145, -2.56), (0.12, -2.44), (0, -2.44)], TRIM)
    return [("R", U(haft, mid, *side, mask, tassel(2.94, 0.24, 0.42, FUR, 3), end), ((-0.36, -3.0, -1.02), (0.36, 5.1, 1.02)), 2700)]


# ---------------------------------------------------------------- outcasts
def cutlasspistol():
    w = lambda u: (0.150 + 0.050 * np.sin(np.clip(u - 0.35, 0, 1) * 3.4) ** 2) * np.where(u > 0.86, np.sqrt(np.clip((1 - u) / 0.14, 0, 1)), 1)
    bl = edge2(0.34, 3.15, w, lambda u: 0.042 - 0.014 * u, sori(0.36, 1.8), "single", 0.014, 0.72)
    # shell guard and a knuckle bow with feathers of a crow cut into it
    bow = tube(curve([(0, 0.30, -0.10), (0, 0.26, -0.34), (0, 0.02, -0.46), (0, -0.30, -0.38), (0, -0.50, -0.10)], 6, False), 0.036, TRIM)
    shell_ = X(egg(0.22, 0.26, 0.34).shell(0.028).move(0, 0.20, -0.13), half((0, -1, 0), -0.02), half((0, 1, 0), 0.34), half((0, 0, 1), 0.12)).mat(TRIM)
    shell_ = shell_.push(lambda P: 0.010 * np.cos(np.arctan2(P[:, 0], -P[:, 2]) * 14) * step(0.33, 0.27, P[:, 1]))
    quil = U(tube([(0, 0.32, 0.05), (0, 0.34, 0.30), (0, 0.27, 0.42)], [0.045, 0.036, 0.05], TRIM), box(0.075, 0.05, 0.13, 0.02, TRIM).move(0, 0.32, 0))
    sw = U(bl, bow, shell_, quil, grip(-0.42, 0.28, 0.060, LEATHER, 0.055, 0.010, 1, 0.012), spin([(0, -0.62), (0.06, -0.60), (0.10, -0.52), (0.075, -0.43), (0, -0.42)], TRIM))
    # flintlock, barrel along +Y
    stock = tube(curve([(0, -0.40, 0.30), (0, -0.26, 0.17), (0, -0.05, 0.05), (0, 0.20, 0.01), (0, 0.55, 0.0), (0, 1.05, -0.01)], 6, False), np.interp(np.linspace(0, 1, 31), [0, 0.12, 0.4, 0.7, 1], [0.10, 0.082, 0.088, 0.072, 0.058]), WOOD)
    barrel = D(U(tube([(0, 0.10, -0.075), (0, 1.35, -0.075)], [0.066, 0.052], DARK), *[torus(r, 0.012, m).move(0, y, -0.075) for y, r, m in ((0.16, 0.066, TRIM), (0.62, 0.062, DARK), (1.33, 0.058, TRIM))]), tube([(0, 0.8, -0.075), (0, 1.6, -0.075)], 0.034), m=VOID)
    butt = U(ball(0.115, TRIM).scale(1, 0.8, 1).move(0, -0.42, 0.32), *[torus(0.076, 0.012, TRIM).rot(20, 0, 0).move(0, y, -0.03) for y in (0.80,)])
    lockp = U(slab(curve([(-0.16, 0.0), (0.0, 0.06), (0.24, 0.045), (0.30, 0.0), (0.2, -0.045), (0.0, -0.05)], 5), 0.012, 0.004, STEEL).rot(0, 0, 90).rot(0, 90, 0).move(0.088, 0.16, 0.0),
              tube(curve([(0.10, 0.06, 0.02), (0.11, 0.0, -0.10), (0.11, 0.10, -0.20), (0.11, 0.18, -0.17)], 5, False), 0.024, STEEL), box(0.03, 0.035, 0.03, 0.008, STEEL).move(0.11, 0.19, -0.16), tube([(0.10, 0.30, -0.08), (0.11, 0.27, -0.20)], [0.03, 0.022], STEEL), ball(0.022, TRIM).move(0.105, 0.05, 0.03))
    trig = U(tube(curve([(0, 0.18, 0.08), (0, 0.10, 0.18), (0, -0.04, 0.18), (0, -0.08, 0.10)], 5, False), 0.014, TRIM), tube([(0, 0.07, 0.07), (0, 0.04, 0.14)], 0.013, STEEL))
    rod = tube([(0, 0.55, 0.050), (0, 1.09, 0.026)], 0.014, DARK)
    gun = carve(U(stock, barrel, butt, lockp, trig, rod), lambda P: scroll(P, 9, 4) * (P[:, 1] < 0.0) * (P[:, 1] > -0.30), 0.004, TRIM)
    return [("R", sw, ((-0.3, -0.66, -0.52), (0.3, 3.2, 0.62)), 1300), ("L", gun, ((-0.18, -0.56, -0.26), (0.18, 1.42, 0.46)), 1100)]


def saifshield():
    w = lambda u: (0.115 + 0.022 * np.sin(np.clip(u - 0.5, 0, 1) * 6.0) ** 2) * np.where(u > 0.90, np.sqrt(np.clip((1 - u) / 0.10, 0, 1)), 1)
    bl = edge2(0.34, 3.5, w, lambda u: 0.036 - 0.014 * u, sori(0.80, 2.0), "single", 0.012, 0.7)
    bl = carve(bl, lambda P: scroll(P * [0.2, 1, 1], 9, 8) * (P[:, 1] < 1.35) * (P[:, 1] > 0.42), 0.005, TRIM)
    gd = U(tube(curve([(0, -0.02, -0.40), (0, 0.02, -0.20), (0, 0.03, 0), (0, 0.02, 0.20), (0, 0.10, 0.40)], 5, False), 0.036, TRIM), ball(0.055, TRIM).move(0, -0.03, -0.42), ball(0.055, TRIM).move(0, 0.12, 0.42), S(lambda P: np.maximum(np.abs(P[:, 0]) - 0.052, (np.abs(P[:, 1]) * 0.8 + np.abs(P[:, 2]) * 1.6 - 0.16) * 0.6).astype(F), TRIM)).move(0, 0.30, 0)
    hd = U(grip(-0.36, 0.26, 0.056, LEATHER, 0.05, 0.008, 1, 0.006), tube(curve([(0, -0.34, 0), (0, -0.46, -0.03), (0, -0.55, -0.14), (0, -0.54, -0.22)], 5, False), np.interp(np.linspace(0, 1, 16), [0, 0.5, 1], [0.06, 0.066, 0.04]), TRIM), ringat(-0.10, 0.068, 0.010))
    cord = tube(curve([(0, -0.52, -0.20), (0.04, -0.68, -0.18), (0.02, -0.80, -0.16)], 5, False), 0.012, LACE)
    sw = U(bl, gd, hd, cord, tassel(-0.78, 0.05, 0.34, LACE, 2).move(0.02, 0, -0.16))
    # hide shield with a golden star
    R = 1.10
    r = lambda P: np.hypot(P[:, 0], P[:, 1])
    a = lambda P: np.arctan2(P[:, 0], P[:, 1])
    z = lambda P: -0.16 - 0.30 * np.clip(1 - (r(P) / R) ** 2, 0, 1) - 0.06 * bump(r(P) - R, 0.09)
    star = lambda P: 0.60 / np.maximum(np.cos((np.abs(saw(a(P) * 8 / TAU + 0.5) - 0.5)) * TAU / 8 * 2.2) * 1.45, 0.4)
    face = S(lambda P: np.maximum((np.abs(P[:, 2] - z(P)) - 0.030) * 0.86, r(P) - R).astype(F), LEATHER)
    in_star = lambda P: (np.abs(r(P) - star(P)) < 0.028) | (np.abs(r(P) - 0.86) < 0.018) | (np.abs(r(P) - 0.80) < 0.010)
    face = face.push(lambda P: 0.016 * in_star(P)).paint(lambda P, m: np.where(in_star(P), TRIM, np.where((r(P) > 0.88) & (r(P) < 1.0) & (saw(a(P) * 24 / TAU) < 0.5), CLOTH2, m)))
    rim = S(lambda P: np.hypot(r(P) - R, P[:, 2] + 0.215) - 0.050 - 0.012 * np.sin(a(P) * 60), TRIM)
    boss = spin([(0, 0), (0.26, 0), (0.27, 0.035), (0.20, 0.06), (0.17, 0.12), (0.07, 0.19), (0.05, 0.22), (0, 0.36)], TRIM).push(lambda P: 0.012 * np.cos(np.arctan2(P[:, 0], P[:, 2]) * 8) * bump(np.hypot(P[:, 0], P[:, 2]) - 0.15, 0.05)).rot(-90, 0, 0).move(0, 0, -0.45)
    studs = spin([(0, 0), (0.105, 0), (0.09, 0.05), (0.04, 0.09), (0, 0.10)], TRIM).rot(-90, 0, 0)
    studs = U(*[studs.move(0.58 * math.sin(t), 0.58 * math.cos(t), -0.375) for t in (TAU / 8, 3 * TAU / 8, 5 * TAU / 8, 7 * TAU / 8)])
    hold = tube([(0, -0.24, -0.34), (0, -0.16, 0.0), (0, 0.16, 0.0), (0, 0.24, -0.34)], 0.032, LEATHER)
    ts = U(*[tassel(0, 0.055, 0.40, LACE, i).move(x, -1.06 + 0.02 * i, -0.24) for i, x in enumerate((-0.14, 0.0, 0.14))])
    return [("R", sw, ((-0.2, -1.2, -0.5), (0.2, 3.55, 1.0)), 1100), ("L", U(face, rim, boss, studs, hold, ts), ((-1.2, -1.62, -0.9), (1.2, 1.2, 0.08)), 1700)]


def onekhanjar():
    b = lambda u: -0.62 * u ** 2.1
    w = lambda u: 0.150 * (1 - u) ** 0.62 + 0.004
    bl = edge2(0.22, 1.80, w, lambda u: 0.044 * (1 - 0.7 * u), b, "diamond", 0, 0.6, 0.38)
    rid = S(lambda P: np.hypot(P[:, 0] * 0.8, P[:, 2] - b(np.clip((P[:, 1] - 0.22) / 1.58, 0, 1))) - 0.030 * np.clip(1.75 - P[:, 1], 0, 1) ** 0.4 * (P[:, 1] < 1.7), STEEL)
    rid = X(rid, half((0, 1, 0), 1.68), half((0, -1, 0), -0.22))
    hilt = Map(spin([(0, -0.50), (0.10, -0.50), (0.165, -0.45), (0.155, -0.39), (0.075, -0.28), (0.058, -0.12), (0.068, 0.04), (0.120, 0.14), (0.150, 0.20), (0.120, 0.24), (0, 0.24)], BONE), lambda P: P * np.array([1.25, 1, 1], F), 0.8)
    hilt = carve(hilt, lambda P: scroll(P, 11, 3) * ((P[:, 1] < -0.32) | (P[:, 1] > 0.10)), 0.006, TRIM)
    trims = U(*[Map(ringat(y, r, 0.014), lambda P: P * np.array([1.25, 1, 1], F), 0.8) for y, r in ((-0.12, 0.06), (-0.17, 0.062), (0.12, 0.112))], ball(0.05, GLOW).move(0, -0.51, 0), tube(curve([(0, -0.52, 0.02), (0.03, -0.66, 0.05), (0.01, -0.78, 0.05)], 5, False), 0.011, LACE), tassel(-0.76, 0.045, 0.30, LACE, 6).move(0.01, 0, 0.05))
    return U(bl, rid, hilt, trims)


def khanjars():
    k, b = onekhanjar(), ((-0.2, -1.1, -0.72), (0.2, 1.85, 0.3))
    return [("R", k, b, 850), ("L", k, b, 850)]


def anchor():
    rust = lambda P: 0.012 * noise(P * 5, 1, 2, 3) + 0.006 * noise(P * 22, 1, 5, 2)
    q = curve([(0, 2.62, -1.42), (0, 3.02, -1.12), (0, 3.34, -0.62), (0, 3.46, 0), (0, 3.34, 0.62), (0, 3.02, 1.12), (0, 2.62, 1.42)], 7, False)
    arms = Map(tube(q, np.interp(np.linspace(0, 1, len(q)), [0, 0.1, 0.5, 0.9, 1], [0.03, 0.12, 0.20, 0.12, 0.03]), DARK), lambda P: P * np.array([1.25, 1, 1], F), 0.8)
    shank = S(lambda P: np.maximum(np.maximum(np.abs(P[:, 0]) - (0.105 + 0.02 * (P[:, 1] - 1) / 2), np.abs(P[:, 2]) - (0.115 + 0.03 * (P[:, 1] - 1) / 2)), np.maximum(-1.35 - P[:, 1], P[:, 1] - 3.45)).astype(F) - 0.012, DARK)
    crown = tube([(0, 3.35, 0), (0, 3.88, 0)], [0.17, 0.015], DARK)
    fl = slab(curve([(0, 0.62), (0.20, 0.22), (0.42, -0.20), (0.22, -0.30), (0, -0.26), (-0.22, -0.30), (-0.42, -0.20), (-0.20, 0.22)], 5) * 1.12, 0.05, 0.02, DARK)
    flukes = U(fl.rot(-38, 0, 0).move(0, 2.86, 1.16), fl.rot(-38, 0, 0).rot(0, 180, 0).move(0, 2.86, -1.16))
    iron = U(arms, shank, crown, flukes, k=0.07).push(rust)
    stock = U(tube([(-0.92, -0.98, 0), (-0.45, -0.98, 0), (0, -0.98, 0), (0.45, -0.98, 0), (0.92, -0.98, 0)], [0.085, 0.115, 0.145, 0.115, 0.085], WOOD), *[torus(r, 0.022, STEEL).rot(0, 0, 90).move(x * s, -0.98, 0) for s in (1, -1) for x, r in ((0.30, 0.128), (0.74, 0.098))])
    ringo = torus(0.20, 0.045, DARK).rot(0, 0, 90).move(0, -1.56, 0).push(rust)
    gr = U(grip(-0.62, 0.72, 0.150, ROPE, 0.062, 0.020), grip(1.35, 1.75, 0.165, ROPE, 0.062, 0.020))
    ch = U(links((0.10, -1.72, 0.05), (0.34, -0.40, 0.30), 9, 0.075, 0.025, STEEL, 0.30), links((0.34, -0.40, 0.30), (0.16, 0.95, 0.22), 9, 0.075, 0.025, STEEL, 0.05), links((0.16, 0.95, 0.22), (-0.24, 1.25, 0.10), 4, 0.075, 0.025, STEEL, 0.05))
    r = np.random.default_rng(3)
    barn = []
    for i in range(16):
        y, s = r.uniform(1.85, 3.3), r.choice([-1, 1])
        x = r.uniform(0.028, 0.050)
        barn.append(D(spin([(0, 0), (x, 0), (x * 0.6, x * 1.0), (0, x * 1.0)], BONE), ball(x * 0.45).move(0, x * 1.1, 0)).rot(0, 0, -90 * s).move(0.125 * s, y, r.uniform(-0.09, 0.09)))
    weed = [tube(curve([(0.10 * s, y, 0.1 * s), (0.18 * s, y - 0.20, 0.14 * s), (0.13 * s, y - 0.45, 0.08 * s), (0.19 * s, y - 0.72, 0.13 * s)], 5, False), np.linspace(0.035, 0.008, 16), LACE).scale(1, 1, 0.6) for s, y in ((1, 2.75), (-1, 2.5), (1, 3.0))]
    return [("R", U(iron, stock, ringo, gr, ch, *barn, *weed), ((-1.05, -2.0, -1.55), (1.05, 3.95, 1.55)), 3000)]


ALL = dict(bellmaul=bellmaul, swordcenser=swordcenser, gateshield=gateshield, longsword=longsword, iceaxe=iceaxe, picks=picks, runestaff=runestaff, harpoon=harpoon, katana=katana, umbrella=umbrella,
           mancatcher=mancatcher, nagamaki=nagamaki, ruyi=ruyi, firespear=firespear, fans=fans, trident=trident, cutlasspistol=cutlasspistol, saifshield=saifshield, khanjars=khanjars, anchor=anchor)


def parts(kind, m):
    out = []
    for hand, solid, where, tris, *more in ALL[kind]():
        M = m.K["Hand" + hand]
        f = lambda P, y=M[:3, 1]: np.tile(y, (len(P), 1))
        out.append(Part("weapon" + hand, solid, where, tris, "Weap" + hand, step=0.0125, size=1.35, place=M, flow=f, seed=50))
        if more:  # pieces that come and go: the folded and the open umbrella
            out[-1].group, out[-1].size = more[0], more[1]
    return out
