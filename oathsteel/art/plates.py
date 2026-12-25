"""Plate armour."""
from kit import *


def under(m, cloth=CLOTH, thick=0.03, tris=2600, head=False, mail=None, legs=None):
    """the padded suit below everything: one skin over trunk, arms and legs, bent smoothly at every joint"""
    K = m.K
    sh, el, kn, hp = K["UArmR"], K["LArmR"], K["ShinR"], K["ThighR"]
    g = lambda P: creases(P, [(el, 0.16, 1), (kn, 0.18, 0.8), (sh, 0.2, 0.6)], 0.016) + 0.012 * noise(P * [3, 5, 3], 1, 4, 2)

    def one(P):
        Q = np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1)
        d = smin(m.field("trunk", 0.06)(P), smin(m.field("arm", 0.045)(Q), m.field("leg", 0.05)(Q), 0.06), 0.1)
        return d - thick - g(Q)
    ck = K["LArmR"] @ np.array([0, -B.DIM["LArm"], 0, 1])
    s = X(S(one, cloth), half((0, 1, 0), NECK + 0.02), half((0, -1, 0), -0.3))
    # the hands are made on their own
    ax = K["LArmR"][:3, 1]
    s = X(s, field_of(lambda P: -((np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1) - ck[:3]) @ ax) - 0.0))
    if mail is not None or legs is not None:
        def pick(P, n):
            q = np.where((P[:, 1] > WAIST - 0.35), cloth if mail is None else mail, cloth if legs is None else legs)
            return q
        s = s.paint(pick)
    x = 2.35 * m.bulk
    return Part("under", s, ((-x, 0.25, -1.1), (x, NECK + 0.05, 0.85)), tris, skin_body(m), step=0.028)


def skin_body(m, arm=0.2, leg=0.24):
    """smooth weights for anything that covers the whole body"""
    K = m.K

    def f(P):
        r = P[:, 0] >= 0
        Q = np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1)
        a = K["UArmR"]
        q = (Q - a[:3, 3]) @ a[:3, :3]
        # arm: beyond a slanted plane through the shoulder that also leaves the flanks to the trunk
        ta = smooth(0.5 - (q[:, 1] + 0.12 + np.maximum(0, -q[:, 0])) / (2 * arm)) * smooth((Q[:, 0] / m.bulk - 0.40) / 0.12) * smooth((Q[:, 1] - WAIST + 0.45) / 0.3)
        e = K["LArmR"]
        n = e[:3, 1] + a[:3, 1]
        te = smooth(0.5 - ((Q - e[:3, 3]) @ (n / np.linalg.norm(n))) / 0.36)
        h, k = K["ThighR"], K["ShinR"]
        q = Q - h[:3, 3]
        tl = smooth(0.5 - (q[:, 1] + 0.10 - 0.25 * np.abs(q[:, 0])) / (2 * leg)) * (1 - ta)
        side = smooth(0.5 + P[:, 0] / 0.16)
        n = h[:3, 1] + k[:3, 1]
        tk = smooth(0.5 - ((Q - k[:3, 3]) @ (n / np.linalg.norm(n))) / 0.4)
        an = K["FootR"][:3, 3]
        tf = smooth(0.5 - (Q[:, 1] - an[1] - 0.02) / 0.2) * (Q[:, 1] < 0.6)
        trunk = (1 - ta) * (1 - tl)
        up = smooth(0.5 + (P[:, 1] - WAIST) / 0.5)
        w = {"Hips": trunk * (1 - up), "Chest": trunk * up}
        for s, on in (("R", r), ("L", ~r)):
            w["UArm" + s], w["LArm" + s] = ta * (1 - te) * on, ta * te * on
        for s, on in (("R", side), ("L", 1 - side)):
            w["Thigh" + s], w["Shin" + s], w["Foot" + s] = tl * (1 - tk) * on, tl * tk * (1 - tf) * on, tl * tk * tf * on
        return w
    return f


def armholes(m, r=0.4, tall=1.25, inn=0.0):
    c = np.array([SHX * m.bulk * 0.97 + inn, SHY - 0.10, 0.0])
    s = egg(r * 1.25, r * tall, r * 1.3).move(*c)
    return s.mir()


def cuirass(m, belly=0.05, ridge=0.04, low=0.0, rim=TRIM, gap=0.09, metal=STEEL, tris=1500, plackart=True, neck=0.36, arms=0.36, extra=None):
    b = m.bulk
    T = m.field("trunk", 0.11)
    front = lambda P: step(-0.1, 0.25, -P[:, 2])

    def shape(P):
        y = P[:, 1]
        return T(P) - front(P) * (belly * bump(y - (WAIST + 0.42), 0.36) + ridge * bump(P[:, 0], 0.07) * step(WAIST - 0.1, WAIST + 0.35, y)) - 0.018 * bump(y - (WAIST + 0.95), 0.3) * front(P) * bump(np.abs(P[:, 0]) - 0.36 * b, 0.22)
    base = S(shape)
    hole = egg(neck * 1.08, 0.34, neck).move(0, NECK - 0.02, 0.02)
    sides = lambda P: np.abs(np.abs(az(P)) - math.pi / 2) * 0.62
    edges = [outside(hole), outside(armholes(m, arms)), above(WAIST + 0.0 + low, 0.09, 0.22)]
    s = plate(base, gap, 0.05, edges, 0.022, 0.032, metal, rim)
    # the seam between breast and back plate, closed with straps
    s = D(s, field_of(lambda P: np.maximum(sides(P) - 0.008, -(base(P) - gap - 0.012))), m=VOID)
    add = []
    if plackart:
        top = lambda P: (WAIST + 0.50 + 0.10 * np.cos(np.clip(P[:, 0] / (0.62 * b), -1, 1) * math.pi) - 0.16 * bump(P[:, 0], 0.07)) - P[:, 1]
        add.append(plate(base, gap + 0.036, 0.045, [top, above(WAIST - 0.01 + low, 0.09, 0.22), lambda P: sides(P) - 0.04], 0.012, 0.022, metal, rim))
        y = WAIST + 0.12
        add.append(rivets(base, gap + 0.06, [(x * b, WAIST + 0.45 + 0.10 * math.cos(x / 0.62 * math.pi), -0.9) for x in (-0.44, -0.29, 0.29, 0.44)], 0.02, rim))
    for y in (WAIST + 0.24, WAIST + 0.62):
        side = lambda P: 0.17 - sides(P)
        add.append(band(base, gap + 0.045, 0.028, y, 0.038, LEATHER, a=side))
    s = U(s, *add, *(extra(base, gap) if extra else []))
    w = 1.05 * b
    return Part("cuirass", s, ((-w, WAIST - 0.25, -0.95), (w, NECK + 0.14, 0.75)), tris, "Chest", step=0.014)


def gorget(m, tris=500, rim=TRIM, high=0.16, metal=STEEL):
    def r(P):
        y = P[:, 1]
        t = (NECK + 0.06 - y) / 0.34
        R = 0.285 + 0.20 * np.clip(t, -0.3, 1.3) ** 2 * np.sign(t + 1e-6) + 0.012 * saw(t * 3)
        q = np.hypot(P[:, 0] * 0.96, (P[:, 2] - 0.0 - 0.05 * np.clip(t, 0, 1)) * 0.98)
        return (q - R) * 0.8
    base = S(r)
    s = plate(base, 0.0, 0.04, [above(NECK - 0.27, 0.10, 0.2), below(NECK + high)], 0.014, 0.022, metal, rim)
    return Part("gorget", s, ((-0.75, NECK - 0.45, -0.75), (0.75, NECK + 0.3, 0.75)), tris, mix(Chest=0.75, Head=0.25), step=0.012)


def fauld(m, n=4, low=0.62, tris=1000, rim=TRIM, metal=STEEL, flare=0.16, notch=0.2):
    """hoops around the hips"""
    T, L = m.field("trunk", 0.12), m.field("leg", 0.1)
    y0 = WAIST + 0.05

    def shape(P):
        Q = np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1)
        t = (y0 - P[:, 1]) / low
        return smin(T(P), L(Q), 0.25) - 0.02 - flare * np.clip(t, 0, 1.2) - lames(y0, y0 - low, n, 0.035)(P)
    base = S(shape)
    cut = lambda P: np.maximum((P[:, 1] - (y0 - low * 0.55)) * 0.7, np.abs(P[:, 0]) - notch * np.clip((y0 - low * 0.5 - P[:, 1]) / (low * 0.5), 0, 1) - 0.001) if notch else np.full(len(P), 1.0)
    s = plate(base, 0.09, 0.04, [above(y0 - low), below(y0), cut], 0.012, 0.02, metal, rim)
    h = low / n
    s = s.paint(lambda P, k: np.where((saw((y0 - P[:, 1]) / h) > 0.9), rim, k))
    pin = []
    for i in range(n):
        y = y0 - h * (i + 0.55)
        for a in (38, 142, 218, 322):
            pin.append((1.2 * math.sin(math.radians(a)), y, -1.2 * math.cos(math.radians(a))))
    o = np.array(pin)
    d = -o * [1, 0, 1]
    p = hit(base, o, d, 1.6, 0.115)
    s = U(s, rivets(base, 0.115, p, 0.019, rim))
    w = 1.2 * m.bulk

    def skin(P):
        t = smooth((y0 - P[:, 1]) / low) * 0.5
        r = smooth(0.5 + P[:, 0] / 0.5)
        return {"Hips": 1 - t, "ThighR": t * r, "ThighL": t * (1 - r)}
    return Part("fauld", s, ((-w, y0 - low - 0.06, -1.05), (w, y0 + 0.08, 1.0)), tris, skin, step=0.015)


def tasset(m, n=3, y0=None, long=0.62, tris=420, rim=TRIM, metal=STEEL, a0=-52, a1=62, at=0.17):
    """hinged plates over the front of the thigh"""
    L = m.field("leg", 0.1)
    y0 = y0 or WAIST - 0.5
    M = m.K["ThighR"]
    c = lambda P: (M[0, 3] + (M[1, 3] - P[:, 1]) * math.tan(math.radians(4)))
    ang = lambda P: np.arctan2(P[:, 0] - c(P), -(P[:, 2] - 0.02))
    mid, hw = math.radians((a0 + a1) / 2), math.radians((a1 - a0) / 2)
    edge = lambda P: (hw - np.abs(ang(P) - mid)) * 0.44
    tip = lambda P: P[:, 1] - (y0 - long + 0.55 * np.abs(ang(P) - mid) ** 2 * 0.3)
    base = S(lambda P: L(P) - 0.05 * np.clip((y0 - P[:, 1]) / long, 0, 1) - lames(y0, y0 - long, n, 0.03)(P) - 0.03 * bump(ang(P) - mid, 0.12))
    s = plate(base, at, 0.04, [edge, tip, below(y0 + 0.02)], 0.014, 0.024, metal, rim)
    pin = [(M[0, 3] + 1.0 * math.sin(math.radians(a)), y0 - long * (i + 0.5) / n, -1.0 * math.cos(math.radians(a))) for i in range(n) for a in (a0 + 14, a1 - 14)]
    o = np.array(pin)
    cen = np.array([M[0, 3] + 0.05, 0, 0.0])
    p = hit(base, o, (cen - o) * [1, 0, 1], 1.4, at + 0.02)
    s = U(s, rivets(base, at + 0.02, p, 0.02, rim))
    return Part("tasset", s, ((-0.15, y0 - long - 0.08, -1.05), (1.25 * m.bulk, y0 + 0.08, 0.5)), tris, mix(ThighR=0.72, Hips=0.28), twin=True)


def limb(P, M):
    """points in the space of a limb bone, and the angle around it (0 front, 90 outside)"""
    q = (P - M[:3, 3]) @ M[:3, :3]
    return q, np.arctan2(q[:, 0], -q[:, 2])


def cuisse(m, tris=360, rim=TRIM, metal=STEEL, y0=-0.55, y1=-1.33):
    L, M = m.field("leg", 0.07), m.K["ThighR"]

    def base(P):
        q, a = limb(P, M)
        return L(P) - 0.022 * bump(a, 0.16) - 0.02 * step(y1 + 0.2, y1, q[:, 1])
    ed = [lambda P: (math.radians(118) - np.abs(limb(P, M)[1] - math.radians(18))) * 0.36, lambda P: limb(P, M)[0][:, 1] - y1, lambda P: y0 - limb(P, M)[0][:, 1]]
    s = plate(S(base), 0.055, 0.035, ed, 0.012, 0.022, metal, rim)
    c = M[:3, 3] + M[:3, 1] * -1.0
    return Part("cuisse", s, ((-0.15, c[1] - 0.55, -0.75), (c[0] + 0.6, c[1] + 0.65, 0.6)), tris, "ThighR", twin=True)


def poleyn(m, tris=420, rim=TRIM, metal=STEEL, wing=0.26, spike=0.0):
    K = m.K["ShinR"]
    Q = K.copy()  # halfway between thigh and shin
    Q[:3, :3] = Q[:3, :3] @ B.rx(4)[:3, :3]
    dome = egg(0.25, 0.27, 0.24).move(0, 0.0, -0.12)
    base = S(lambda P: dome(P) - 0.03 * bump(P[:, 0], 0.05) - 0.016 * saw((P[:, 1] + 0.3) / 0.13) * (np.abs(P[:, 1]) > 0.13))
    s = plate(base, 0.0, 0.04, [lambda P: 0.03 - P[:, 2], lambda P: 0.265 - np.abs(P[:, 1])], 0.012, 0.022, metal, rim)
    parts = [s]
    if wing:
        # a fluted fan on the outside of the knee
        Qv = curve([(-0.10, -0.13), (0.06, -0.22), (0.20, -0.14), (0.16, 0.0), (0.20, 0.14), (0.06, 0.22), (-0.10, 0.13)], 5) * (wing / 0.22)
        fan = slab(Qv, 0.02, 0.008, metal).push(lambda P: 0.012 * np.cos(np.arctan2(P[:, 1], P[:, 0] + 0.1) * 9) * (np.abs(P[:, 2]) < 0.05))
        fan = fan.paint(lambda P, n: np.where(poly(P[:, 0], P[:, 1], Qv) > -0.02, rim, n))
        parts.append(fan.rot(0, 90, 0).move(0.27, 0, -0.06).rot(0, 0, 6))
        parts.append(ball(0.045, rim).scale(0.6, 1, 1).move(0.285, 0, -0.06))
    if spike:
        parts.append(tube([(0, 0, -0.34), (0, 0.02, -0.36 - spike)], [0.05, 0.004], rim))
    s = U(*parts).at(Q)
    c = Q[:3, 3]
    return Part("poleyn", s, (c - [0.42, 0.42, 0.62], c + [0.5, 0.42, 0.42]), tris, mix(ThighR=0.45, ShinR=0.55), twin=True, step=0.012)


def greave(m, tris=420, rim=TRIM, metal=STEEL, back=True, y0=-0.2, y1=-1.36):
    L, M = m.field("leg", 0.06), m.K["ShinR"]

    def base(P):
        q, a = limb(P, M)
        return L(P) - 0.03 * bump(a, 0.14) * step(y1, y1 + 0.3, q[:, 1]) - 0.045 * step(y1 + 0.16, y1, q[:, 1])
    top = lambda P: (y0 - 0.10 * (1 - np.cos(limb(P, M)[1])) * 0.5) - limb(P, M)[0][:, 1]
    ed = [top, lambda P: limb(P, M)[0][:, 1] - y1]
    if not back:
        ed.append(lambda P: (math.radians(105) - np.abs(limb(P, M)[1])) * 0.3)
    s = plate(S(base), 0.05, 0.035, ed, 0.013, 0.024, metal, rim)
    seam = lambda P: np.abs(np.abs(limb(P, M)[1]) - math.radians(96)) * 0.25 - 0.006
    s = D(s, field_of(lambda P: np.maximum(seam(P), -(base(P) - 0.05))), m=VOID)
    add = []
    for y in (-0.42, -0.95):
        ax = S(lambda P, y=y: np.maximum(np.abs(base(P) - 0.072) - 0.012, np.abs(limb(P, M)[0][:, 1] - y) - 0.035), LEATHER)
        add.append(ax)
    c = M[:3, 3] + M[:3, 1] * -0.8
    return Part("greave", U(s, *add), ((-0.1, 0.1, -0.7), (c[0] + 0.55, M[1, 3] + 0.02, 0.6)), tris, "ShinR", twin=True)


def sabaton(m, tris=420, rim=TRIM, metal=STEEL, toe=0.0, sole=LEATHER):
    L, M = m.field("leg", 0.05), m.K["FootR"]

    def base(P):
        q = (P - M[:3, 3]) @ M[:3, :3]
        z = -q[:, 2]
        t = np.clip((z - 0.0) / 0.12, 0, 6)
        return L(P) - 0.05 - 0.02 * (1 - saw(t)) * (z > 0.02) * (z < 0.62) * step(0.03, 0.12, P[:, 1]) - toe * bump(z - 0.74, 0.12)
    s = S(base, metal)
    s = X(s, half((0, -1, 0), -0.03), half((0, 1, 0), 0.42), k=0.02)
    s = s.paint(lambda P, n: np.where(P[:, 1] < 0.075, sole, n))
    q = lambda P: -((P - M[:3, 3]) @ M[:3, :3])[:, 2]
    s = s.paint(lambda P, n: np.where((n == metal) & (saw(np.clip(q(P) / 0.12, 0, 6)) < 0.14) & (q(P) > 0.05) & (q(P) < 0.62), rim, n))
    c = M[:3, 3]
    return Part("sabaton", s, ((c[0] - 0.42, 0.0, -1.15), (c[0] + 0.5, 0.45, 0.45)), tris, "FootR", twin=True)


def rerebrace(m, tris=260, rim=TRIM, metal=STEEL):
    A, M = m.field("arm", 0.05), m.K["UArmR"]
    y = lambda P: limb(P, M)[0][:, 1]
    base = S(lambda P: A(P) - 0.012 * bump(limb(P, M)[1] - math.radians(60), 0.2))
    s = plate(base, 0.05, 0.035, [lambda P: y(P) + 0.86, lambda P: -0.36 - y(P)], 0.012, 0.022, metal, rim)
    c = m.at("UArmR", (0, -0.6, 0))
    return Part("rerebrace", s, (c - 0.45, c + 0.45), tris, "UArmR", twin=True)


def couter(m, tris=360, rim=TRIM, metal=STEEL, wing=0.24, spike=0.0):
    E, U_ = m.K["LArmR"], m.K["UArmR"]
    M = E.copy()
    M[:3, :3] = U_[:3, :3] @ B.rx(17)[:3, :3]
    dome = egg(0.21, 0.23, 0.20).move(0, 0, 0.05)
    base = S(lambda P: dome(P) - 0.02 * bump(P[:, 0], 0.045) - 0.014 * saw((P[:, 1] + 0.3) / 0.11) * (np.abs(P[:, 1]) > 0.11))
    s = plate(base, 0.0, 0.036, [lambda P: P[:, 2] + 0.02, lambda P: 0.22 - np.abs(P[:, 1])], 0.011, 0.02, metal, rim)
    parts = [s]
    if wing:
        Qv = curve([(-0.08, -0.12), (0.06, -0.20), (0.18, -0.12), (0.15, 0.0), (0.18, 0.12), (0.06, 0.20), (-0.08, 0.12)], 5) * (wing / 0.2)
        fan = slab(Qv, 0.018, 0.007, metal).push(lambda P: 0.010 * np.cos(np.arctan2(P[:, 1], P[:, 0] + 0.1) * 8) * (np.abs(P[:, 2]) < 0.05))
        fan = fan.paint(lambda P, n: np.where(poly(P[:, 0], P[:, 1], Qv) > -0.018, rim, n))
        parts.append(fan.rot(0, 180, 0).rot(0, -90, 0).move(0.215, 0, 0.0))
        parts.append(ball(0.04, rim).scale(0.6, 1, 1).move(0.23, 0, 0.02))
    if spike:
        parts.append(tube([(0, 0, 0.24), (0, 0.0, 0.26 + spike)], [0.045, 0.004], rim))
    s = U(*parts).at(M)
    c = M[:3, 3]
    return Part("couter", s, (c - 0.42, c + 0.46), tris, mix(UArmR=0.45, LArmR=0.55), twin=True, step=0.012)


def vambrace(m, tris=360, rim=TRIM, metal=STEEL, flare=0.07, y0=-0.14, y1=-0.90, bands=(), cuff=True):
    A, M = m.field("arm", 0.05), m.K["LArmR"]

    def base(P):
        q, a = limb(P, M)
        # an even cone over the forearm, wider again at the cuff
        r = np.hypot(q[:, 0], q[:, 2])
        t = np.clip(-q[:, 1] / 0.9, 0, 1)
        cone = r - (0.215 - 0.075 * t)
        f = flare * step(y1 + 0.32, y1, q[:, 1])
        return np.minimum(cone, A(P)) - f - 0.02 * bump(a - math.radians(80), 0.18) * step(y1, y1 + 0.3, q[:, 1])
    y = lambda P: limb(P, M)[0][:, 1]
    s = plate(S(base), 0.045, 0.035, [lambda P: y(P) - y1, lambda P: y0 - y(P)], 0.014, 0.024, metal, rim)
    if cuff:
        s = s.paint(lambda P, n: np.where(np.abs(y(P) - (y1 + 0.26)) < 0.014, rim, n))
    add = [S(lambda P, h=h: np.maximum(np.abs(base(P) - 0.068) - 0.012, np.abs(y(P) - h) - 0.03), LEATHER) for h in bands]
    s = U(s, *add) if add else s
    c = m.at("LArmR", (0, -0.52, 0))
    return Part("vambrace", s, (c - 0.62, c + 0.62), tris, "LArmR", twin=True)


def gauntlet(m, tris=900, rim=TRIM, metal=STEEL, glove=LEATHER, knuckles=0.0, plates=True):
    """a closed glove with a plate on the back of the hand and lames on the fingers"""
    M = m.K["HandR"]
    G = m.field("fist", 0.0)
    soft = m.field("fist", 0.05)
    c = M[:3, 3]
    loc = lambda P: (P - c) @ M[:3, :3]
    glove_ = S(lambda P: G(P) - 0.012 - 0.004 * noise(P * 14, 1, 3), glove)
    parts = [glove_]
    if plates:
        def back(P):
            q = loc(P)
            return soft(P) - 0.012 * saw(q[:, 2] / 0.075)
        ed = [lambda P: loc(P)[:, 0] - 0.055, lambda P: loc(P)[:, 2] + 0.05, lambda P: 0.36 - loc(P)[:, 2]]
        parts.append(plate(S(back), 0.03, 0.03, ed, 0.008, 0.016, metal, rim))
        # finger plates: the glove itself, lifted in short steps on the outer side
        def fing(P):
            q = loc(P)
            out = step(-0.03, 0.04, q[:, 0] - 0.55 * (q[:, 2] + 0.05))
            return G(P) - 0.012 - 0.022 * out
        a = lambda P: np.arctan2(loc(P)[:, 0] + 0.02, -(loc(P)[:, 2] + 0.06))
        fp = S(lambda P: np.maximum(fing(P) - 0.008 * saw(a(P) * 3.2), np.maximum(loc(P)[:, 2] + 0.03, -(loc(P)[:, 0] + 0.03))), metal)
        parts.append(fp.paint(lambda P, n: np.where(saw(a(P) * 3.2) < 0.12, rim, n)))
        if knuckles:
            for y in (-0.06, 0.03, 0.12, 0.21):
                parts.append(tube([(0.09, y, -0.12), (0.09 + knuckles, y, -0.12 - knuckles * 0.8)], [0.032, 0.006], rim).at(M))
    s = U(*parts)
    return Part("gauntlet", s, (c - 0.52, c + 0.52), tris, "HandR", twin=True, step=0.0105)


def spaulder(m, n=4, tris=900, rim=TRIM, metal=STEEL, size=1.0, haute=0.0, name="spaulder", twin=True, side=1, boss=None, flute=0):
    """a shoulder dome with overlapping lames down the arm"""
    M = m.K["UArmR"].copy()
    M[:3, :3] = B.rz(26)[:3, :3]
    r = np.array([0.40, 0.36, 0.42]) * size * (0.86 + 0.14 * m.bulk)
    dome = egg(*r).move(0.03, 0.03, 0)

    def shape(P):
        # below the middle of the dome the surface goes on as a sleeve
        y = P[:, 1] - 0.03
        q = np.hypot(P[:, 0] - 0.03, P[:, 2] * r[0] / r[2])
        tube_ = q - r[0] * (1.0 - 0.16 * np.clip(-y / 0.7, 0, 1))
        d = np.where(y > 0, dome(P), tube_)
        a = np.arctan2(P[:, 2], P[:, 0])
        return d - lames(0.0, -0.17 * n * size, n, 0.032)(P) - (0.016 * np.cos(a * flute) * step(0.30, 0.05, y) if flute else 0)
    base = S(shape)
    ed = [lambda P: P[:, 1] + 0.17 * n * size - 0.06, lambda P: P[:, 0] * 0.85 + P[:, 1] * 0.5 + 0.20 * size, lambda P: P[:, 0] + 0.25 * size]
    s = plate(base, 0.0, 0.045, ed, 0.018, 0.03, metal, rim)
    s = s.paint(lambda P, k: np.where((P[:, 1] < -0.02) & (saw(-P[:, 1] / (0.17 * size)) > 0.88), rim, k))
    parts = [s]
    pin = []
    for i in range(n):
        for a in (-55, 0, 55):
            t = math.radians(a)
            pin.append((0.03 + 1.0 * math.cos(t), -0.17 * size * (i + 0.45), 1.0 * math.sin(t)))
    pin = np.array(pin)
    parts.append(rivets(base, 0.03, hit(base, pin, (np.array([0.03, 0, 0]) - pin) * [1, 0, 1], 1.3, 0.03), 0.019, rim))
    if haute:
        # a raised collar that guards the neck
        w = plate(egg(r[0] * 0.98, 0.5, r[2] * 1.02).move(0.0, 0.05, 0), 0.0, 0.04, [lambda P: P[:, 1] - 0.17, lambda P: 0.17 + haute - 0.9 * np.abs(P[:, 2]) ** 1.5 - P[:, 1], lambda P: 0.02 - P[:, 0]], 0.014, 0.024, metal, rim)
        parts.append(w)
    if boss:
        parts.append(boss.rot(0, 0, -62).move(0.03 + r[0] * 0.80, 0.03 + r[1] * 0.62, 0))
    s = U(*parts).at(M)
    c = M[:3, 3]
    p = Part(name, s, (c - np.array([0.62, 0.95, 0.65]) * size, c + np.array([0.85, 0.75 + haute, 0.65]) * size), tris, spread(m, M), twin=twin, step=0.014)
    p.side = side
    return p


def spread(m, M):
    """a shoulder piece: the top rides on the chest, the lower strips follow the arm"""
    def f(P):
        q = (P - M[:3, 3]) @ M[:3, :3]
        t = 0.38 + 0.5 * smooth((0.12 - q[:, 1]) / 0.6)
        return {"Chest": 1 - t, "UArmR": t}
    return f
