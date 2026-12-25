"""Clothes and lighter armour: shirts, robes, coats, lamellar, furs, boots, trousers, belts, capes."""
from kit import *
from plates import *
from cloth import *

TAU = 2 * math.pi


def fold(P):
    return np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1)


def left(p):
    """a right-side piece worn on the left instead"""
    f = np.array([-1, 1, 1], F)
    if p.solid is not None:
        p.solid = p.solid.map(lambda P: P * f)
        lo, hi = np.asarray(p.where[0], float), np.asarray(p.where[1], float)
        p.where = (np.array([-hi[0], lo[1], lo[2]]), np.array([-lo[0], hi[1], hi[2]]))
    s = p.skin
    sw = lambda k: k[:-1] + "L" if k[-1] == "R" else k[:-1] + "R" if k[-1] == "L" and k != "L" else k
    if isinstance(s, str):
        p.skin = sw(s) if s[-1] in "RL" else s
    else:
        p.skin = lambda P: {(sw(k) if k[:4] in ("UArm", "LArm", "Hand", "Thig", "Shin", "Foot") else k): v for k, v in s(P * f).items()}
    p.twin = False
    return p


def one(p):
    """a twin piece worn on the right side only"""
    p.twin = False
    return p


def trunkskin(legs=0.5, y0=WAIST - 0.25, y1=WAIST - 1.0):
    def f(P):
        up = smooth(0.5 + (P[:, 1] - WAIST) / 0.5)
        t = smooth((y0 - P[:, 1]) / (y0 - y1)) * legs
        r = smooth(0.5 + P[:, 0] / 0.5)
        return {"Chest": up, "Hips": (1 - up) * (1 - t), "ThighR": (1 - up) * t * r, "ThighL": (1 - up) * t * (1 - r)}
    return f


def torso(m, soft=0.08, hips=0.25):
    """the surface of trunk and hips as one simple form"""
    T, L = m.field("trunk", soft), m.field("leg", 0.1)
    return S(lambda P: smin(T(P), L(fold(P)), hips))


# ---------------------------------------------------------------- first layer
def suit(m, torso_=CLOTH, uarm=None, larm=None, thigh=None, shin=None, short=None, thick=0.03, tris=2600, crease=0.016, paint=None, low=0.25):
    """one skin over trunk, arms and legs; each region has its material, SKIN lies bare.
    short: how far the sleeve covers the upper arm, the rest is as the forearm"""
    K = m.K
    u = torso_ if uarm is None else uarm
    l = u if larm is None else larm
    h = torso_ if thigh is None else thigh
    mats = np.array([torso_, u, l, h, h if shin is None else shin])
    sh, el, kn = K["UArmR"], K["LArmR"], K["ShinR"]
    w = skin_body(m)
    names = [("Hips", "Chest"), ("UArmR", "UArmL"), ("LArmR", "LArmL"), ("ThighR", "ThighL"), ("ShinR", "ShinL", "FootR", "FootL")]

    def kind(P):
        q = w(P)
        z = np.stack([sum(q[n] for n in g) for g in names], 1).argmax(1)
        k = mats[z]
        if short is not None:
            y = -((fold(P) - sh[:3, 3]) @ sh[:3, :3])[:, 1]
            k = np.where((z == 1) & (y > short), l, k)
        return k
    g = lambda P: creases(P, [(el, 0.16, 1), (kn, 0.18, 0.8), (sh, 0.2, 0.6)], crease) + 0.75 * crease * noise(P * [3, 5, 3], 1, 4, 2)
    bare = (mats == SKIN).any()

    def f(P):
        Q = fold(P)
        d = smin(m.field("trunk", 0.06)(P), smin(m.field("arm", 0.045)(Q), m.field("leg", 0.05)(Q), 0.06), 0.1) - thick - g(Q)
        if bare:
            b = smin(m.field("trunk", 0.02)(P), smin(m.field("arm", 0.0)(Q), m.field("leg", 0.0)(Q), 0.03), 0.05)
            d = np.where(kind(P) == SKIN, b, d)
        return d
    ck = K["LArmR"] @ np.array([0, -B.DIM["LArm"], 0, 1])
    ax = K["LArmR"][:3, 1]
    s = X(S(f), half((0, 1, 0), NECK + 0.02), half((0, -1, 0), -low - 0.05), field_of(lambda P: np.where(fold(P)[:, 0] > 0.95, -((fold(P) - ck[:3]) @ ax), -1.0)))
    s = s.paint(lambda P, n: kind(P))
    if paint is not None:
        s = s.paint(paint)
    x = 2.35 * m.bulk
    return Part("suit", s, ((-x, low, -1.1), (x, NECK + 0.05, 0.85)), tris, w, step=0.028 if not bare else 0.024, size=1.0 if not bare else 1.1)


# ---------------------------------------------------------------- surface patterns: (push, paint)
def quilting(w=0.115, h=0.022, r=0.62, rows=None):
    def push(P):
        a = np.sqrt(np.abs(np.sin(az(P) * r / w * math.pi)))
        if rows:
            a = a * np.sqrt(np.abs(np.sin(P[:, 1] / rows * math.pi)))
        return h * a
    return push, None


def lamellae(y0=NECK, h=0.17, w=0.11, r=0.66, lift=0.024, gapm=LEATHER, lace=LACE, plates=STEEL):
    """rows of small laced plates"""
    def uv(P):
        b = (y0 - P[:, 1]) / h
        row = np.floor(b)
        a = az(P) * r / w + 0.5 * (row % 2)
        u, v = a - np.floor(a) - 0.5, b - row
        return u, v, np.minimum((0.46 - np.abs(u)) * w, np.minimum(v, 1 - v) * h)

    def push(P):
        u, v, e = uv(P)
        t = step(0.0, 0.013, e)
        return lift * t * (0.45 + 0.55 * v) + 0.006 * bump(u, 0.12) * t

    def paint(P, n):
        u, v, e = uv(P)
        q = np.where(e > 0.003, plates, gapm)
        return np.where((np.abs(np.abs(u) - 0.21) * w < 0.0125) & (np.abs(v - 0.24) * h < 0.03), lace, q)
    return push, paint


def scales(y0=NECK, h=0.12, w=0.15, r=0.66, lift=0.03, plates=SCALE, rim=TRIM):
    """overlapping round scales"""
    def uv(P):
        best, who = np.full(len(P), -9.0), None
        b = (y0 - P[:, 1]) / h
        out = np.zeros(len(P))
        edge = np.zeros(len(P))
        for k in (1, 0):  # the row above lies on top of the one below
            row = np.floor(b) - k
            a = az(P) * r / w + 0.5 * (row % 2)
            u, v = a - np.floor(a) - 0.5, b - row
            e = 0.52 * w - np.hypot(u * w, np.maximum(v - 0.75, 0) * h * 1.25)
            on = e > 0
            hgt = lift * (0.35 + 0.65 * np.clip(v / 1.4, 0, 1)) * step(0, 0.012, e)
            out = np.where(on & (hgt > out), hgt, out)
            edge = np.where(on & (hgt >= out), e, edge)
        return out, edge

    def push(P):
        return uv(P)[0]

    def paint(P, n):
        h_, e = uv(P)
        return np.where(e < 0.0, DARK, np.where(e < 0.017, rim, plates))
    return push, paint


def mountain(y0=NECK, h=0.15, w=0.15, r=0.66, lift=0.028):
    """the star-shaped plates of old Chinese generals"""
    def field(P):
        a, b = az(P) * r / w, (y0 - P[:, 1]) / h
        # three-armed stars on a honeycomb
        q = np.stack([a - 0.5 * np.floor(b) % 1.0 * 0, b], 1)
        row = np.floor(q[:, 1])
        u = q[:, 0] + 0.5 * (row % 2)
        u, v = u - np.floor(u) - 0.5, q[:, 1] - row - 0.5
        t = np.arctan2(u, v)
        d = np.hypot(u, v)
        star = 0.46 - d * (1.0 - 0.32 * np.cos(3 * t))
        return star, u, v

    def push(P):
        s, u, v = field(P)
        return lift * step(-0.02, 0.10, s) + 0.008 * bump(s - 0.22, 0.05)

    def paint(P, n):
        s, u, v = field(P)
        return np.where(s < 0.0, DARK, np.where(np.abs(s - 0.22) < 0.05, TRIM, SCALE))
    return push, paint


# ---------------------------------------------------------------- upper body
def vest(m, mat=CLOTH, at=0.07, t=0.05, low=0.35, rim=TRIM, roll=0.012, w=0.03, pattern=(None, None), neck=0.34, arms=0.36, soft=0.08, opening=None, tris=1500, name="vest", high=0.0, wrinkle=0.0, dip=0.0, paint=None, step_=0.014, size=1.0):
    """anything worn over the trunk: armour made of small plates, quilted coats, jerkins"""
    base = torso(m, soft)
    push, pt = pattern
    front = lambda P: step(0.06, -0.02, P[:, 2])

    def shape(P):
        d = base(P)
        if push:
            d = d - push(P)
        if wrinkle:
            d = d - folds(P, az(P) * 0.6, 3.2, wrinkle, 3) - 0.4 * wrinkle * noise(P * [4, 9, 4], 1, 8, 2)
        return d
    hole = egg(neck * 1.08, 0.34, neck).move(0, NECK - 0.02 + high, 0.02)
    edges = [outside(hole), outside(armholes(m, arms)), above(WAIST - low, dip, 0.25)]
    if opening is not None:
        edges.append(lambda P: np.where(P[:, 2] < 0, np.abs(P[:, 0]) - opening(P[:, 1]), 1.0))
    s = plate(S(shape), at, t, edges, roll, w, mat, rim)
    if pt:
        s = s.paint(lambda P, n: np.where(n == mat, pt(P, n), n))
    if paint:
        s = s.paint(paint)
    x = 1.2 * m.bulk
    return Part(name, s, ((-x, WAIST - low - 0.1, -1.15), (x, NECK + 0.18 + high, 0.95)), tris, trunkskin(), step=step_, size=size)


def robe(m, mat=CLOTH, band_=CLOTH2, at=0.06, low=0.5, deep=0.30, tris=1700, wide=0.11, amp=0.022, neck=0.27, piping=None, arms=0.33, seed=3):
    """a wrapped robe, left side over right, with a broad collar band"""
    base = torso(m, 0.09)
    b = m.bulk
    A, Bq = np.array([-neck, NECK + 0.04]), np.array([deep * b + 0.12, WAIST + 0.12])
    e = Bq - A
    L = np.hypot(*e)
    nx, ny = e[1] / L, -e[0] / L

    def line(P, s):
        return (P[:, 0] * s - A[0]) * nx + (P[:, 1] - A[1]) * ny
    behind = lambda P: step(-0.10, 0.10, P[:, 2])

    def lay(P):
        o, i, k = line(P, 1), line(P, -1), behind(P)
        nape = NECK + 0.10 - P[:, 1]
        o_, i_ = o * (1 - k) + nape * k, i * (1 - k) + nape * k
        out = step(-0.004, 0.008, o) * (1 - k)
        b1 = step(0, 0.008, o_) * step(wide, wide - 0.010, o_)
        b2 = step(0, 0.008, i_) * step(wide, wide - 0.010, i_) * (1 - out)
        return o_, i_, 0.026 * out + 0.022 * np.maximum(b1, b2 * (1 - k)), np.maximum(b1, b2) > 0.5

    def shape(P):
        o, i, lift, _ = lay(P)
        q = np.where(P[:, 0] > 0, line(P, 1), line(P, -1))
        t = step(WAIST + 0.35, WAIST - 0.05, P[:, 1])
        f = folds(P, q * 0.55 + az(P) * 0.25, 4.2, amp, seed) * (1 - t) + folds(P, az(P) * 0.62, 5.0, amp * 0.9, seed + 4) * t
        return base(P) - lift - f * np.where(_ , 0.25, 1.0)
    edges = [lambda P: np.maximum(*lay(P)[:2]), outside(armholes(m, arms)), above(WAIST - low)]
    s = plate(S(shape), at, 0.04, edges, 0.0, 0.02, mat, None)
    s = s.paint(lambda P, n: np.where(lay(P)[3], band_, mat))
    if piping is not None:
        s = s.paint(lambda P, n: np.where((np.abs(lay(P)[0] - 0.010) < 0.012) | ((np.abs(lay(P)[1] - 0.010) < 0.012) & (lay(P)[0] < 0)), piping, n))
    x = 1.2 * b
    return Part("robe", s, ((-x, WAIST - low - 0.06, -1.1), (x, NECK + 0.22, 0.95)), tris, trunkskin(), step=0.014)


def collar(m, mat=CLOTH, high=0.24, r=0.29, flare=0.05, tris=360, rim=None, gap=0.10, fur=False, seed=0, low=-0.12):
    """a standing collar, open at the throat"""
    def base(P):
        y = P[:, 1] - NECK
        R = r + flare * np.clip((y + 0.05) / 0.3, -0.3, 1.2) ** 2 + 0.22 * np.clip(-(y + 0.02) / 0.2, 0, 1.2) ** 2
        n = 0.022 * noise(np.stack([az(P) * 5, P[:, 1] * 3, P[:, 0] * 0], 1), 1, seed, 2) if fur else 0.006 * noise(P * 6, 1, seed)
        return np.hypot(P[:, 0] * 0.95, P[:, 2] - 0.05) - R - n
    ed = [lambda P: P[:, 1] - NECK - low, lambda P: NECK + high - 0.35 * bump(P[:, 0], 0.16) * (P[:, 2] < 0) - P[:, 1], lambda P: np.where(P[:, 2] < 0.05, np.abs(P[:, 0]) - gap, 1.0)]
    s = plate(S(base), 0.0, 0.10 if fur else 0.045, ed, 0.010, 0.022, mat, rim, k=0.03 if fur else 0.012)
    return Part("collar", s, ((-0.75, NECK + low - 0.05, -0.75), (0.75, NECK + high + 0.08, 0.85)), tris, mix(Chest=0.7, Head=0.3), step=0.013, flow=(lambda P: np.stack([P[:, 0], -0.7 * np.ones(len(P)), P[:, 2]], 1)) if fur else None)


def mantle(m, mat=FUR, r=0.13, low=0.42, tris=1500, seed=0, gap=0.08, arms=0.45, size=0.8, neck=0.27, shag=0.05):
    """a fur over neck and shoulders"""
    T, Ar = m.field("trunk", 0.14), m.field("arm", 0.1)

    def tuft(P):
        a = np.arctan2(P[:, 2], P[:, 0])
        n = noise(np.stack([P[:, 0] * 5.5, P[:, 1] * 2.4, P[:, 2] * 5.5], 1), 1, seed, 2)
        k = noise(np.stack([P[:, 0] * 13, P[:, 1] * 4.5, P[:, 2] * 13], 1), 1, seed + 4)
        return shag * n + 0.45 * shag * k

    fl = lambda P: np.stack([P[:, 0] * 0.9, np.full(len(P), -0.75), P[:, 2] * 0.9], 1)

    held = {}

    def lie(P):
        # locks that lie over each other, thick at the tips; worked out once on a fine grid
        if not held:
            lo, h = np.array([-1.6 * m.bulk, SHY - low - 0.3, -1.2]), 0.0155
            n = np.ceil((np.array([1.6 * m.bulk, NECK + 0.5, 1.2]) - lo) / h).astype(int)
            Q = np.stack(np.meshgrid(*[lo[i] + h * np.arange(n[i]) for i in range(3)], indexing="ij"), -1).reshape(-1, 3).astype(F)
            q = locks(Q, fl(Q), np.stack([Q[:, 0], np.full(len(Q), 0.8), Q[:, 2]], 1), 0.125, 4.4, 0.60, seed + 11)
            held["f"] = grid((shag * (0.55 * q[:, 0] - 0.35 + 0.40 * (1 - q[:, 1] ** 2)) * q[:, 3]).reshape(n), lo, h)
        return np.clip(held["f"](P), -shag, 2 * shag) + 0.7 * tuft(P)

    def base(P):
        return smin(T(P), Ar(fold(P)), 0.18) - (lie(P) if FINE["on"] and mat == FUR else tuft(P))

    def edge(P):
        # a wide yoke that hangs lower in front and back than on the arms
        x = np.abs(P[:, 0]) / m.bulk
        lowest = SHY - low * (1 - 0.30 * np.clip(x / 1.2, 0, 1)) - 0.9 * np.maximum(x - (0.78 + arms), 0)
        q = P[:, 1] - lowest - 0.09 * noise(np.stack([P[:, 0] * 7, P[:, 0] * 0, P[:, 2] * 7], 1), 1, seed + 9, 2)
        return np.minimum(q, (0.78 + arms) * m.bulk - np.abs(P[:, 0]) + 0.10 * noise(P * 6, 1, seed + 2))
    hole = lambda P: np.hypot(P[:, 0], P[:, 2] - 0.02) - neck - 0.05 * noise(P * 6, 1, seed + 5)
    ed = [edge, hole, lambda P: np.where(P[:, 2] < 0, np.abs(P[:, 0]) - gap * step(SHY + 0.2, SHY - 0.5, P[:, 1]), 1)]
    s = plate(S(base), r * 0.75, r, ed, 0.0, 0.02, mat, None, k=0.05)
    x = 1.55 * m.bulk

    def skin(P):
        t = 0.65 * smooth((np.abs(P[:, 0]) - 0.45 * m.bulk) / 0.6)
        on = P[:, 0] > 0
        return {"Chest": 1 - t, "UArmR": t * on, "UArmL": t * ~on}
    out = Part("mantle", s, ((-x, SHY - low - 0.22, -1.15), (x, NECK + 0.42, 1.1)), tris, skin, step=0.02, flow=fl, size=size, seed=seed)
    out.smooth = S(lambda P: smin(T(P), Ar(fold(P)), 0.18))
    return out


def corset(m, mat=LEATHER, y0=WAIST - 0.30, y1=WAIST + 0.62, at=0.10, lace=True, tris=700, rim=LEATHER, ribs=10):
    base = torso(m, 0.09)
    sh = S(lambda P: base(P) - 0.012 * np.abs(np.cos(az(P) * ribs)) ** 6)
    top = lambda P: (y1 + 0.05 * np.cos(az(P) * 2)) - P[:, 1]
    s = plate(sh, at, 0.045, [top, above(y0, 0.10, 0.2)], 0.010, 0.026, mat, rim)
    if lace:
        z = lambda P: np.minimum(np.abs(P[:, 0] - 0.05 * np.sin(P[:, 1] * 34)), np.abs(P[:, 0] + 0.05 * np.sin(P[:, 1] * 34)))
        s = U(s, S(lambda P: np.maximum(np.maximum(np.abs(base(P) - at - 0.035) - 0.012, z(P) * 0.6 - 0.010), np.maximum(P[:, 2], np.maximum(P[:, 1] - y1 + 0.07, y0 + 0.10 - P[:, 1]))).astype(F), ROPE))
    x = 1.0 * m.bulk
    return Part("corset", s, ((-x, y0 - 0.16, -1.0), (x, y1 + 0.12, 0.8)), tris, trunkskin(0.2), step=0.013)


# ---------------------------------------------------------------- belts
def belt(m, y=WAIST - 0.10, h=0.075, at=0.15, mat=LEATHER, tris=420, boss=None, pouches=(), slope=0.0, soft=0.09, studs=0, ring=0.09, name="belt", t=0.035, rim=None):
    base = torso(m, soft)
    slant = (lambda P: slope * P[:, 0]) if slope else None
    s = band(base, at, t, y, h, mat, slant)
    if rim is not None:
        s = s.paint(lambda P, n: np.where(np.abs(P[:, 1] - y - (slope * P[:, 0])) > h - 0.022, rim, n))
    add = []
    if boss is None:
        p = hit(base, [[0, y, -1.8]], [[0, 0, 1]], 1.8, at + t / 2)[0]
        add.append(buckle(p, grad(base, pts([p]))[0], ring * 1.15, ring, 0.018))
    elif boss is not False:
        p = hit(base, [[0, y, -1.8]], [[0, 0, 1]], 1.8, at + t / 2)[0]
        add.append(boss.at(look(p, np.array([0, 0, -1.0]))))
    if studs:
        q = ringpts(base, at + t / 2, y, studs, 14, 346, tilt=(lambda a: slope * np.sin(a) * 0.7) if slope else None)
        add.append(rivets(base, at + t / 2, q, 0.024))
    for a, w_, h_ in pouches:
        q = ringpts(base, at + 0.02, y - h_ * 0.55 + slope * 0.7 * math.sin(math.radians(a)), 1, a, a)[0]
        n = np.array([math.sin(math.radians(a)), 0, -math.cos(math.radians(a))])
        bag = U(box(w_, h_, 0.085, 0.04, LEATHER), slab(curve([(-w_ - 0.014, h_ * 1.05), (w_ + 0.014, h_ * 1.05), (w_ * 0.9, 0.02), (0, -h_ * 0.3), (-w_ * 0.9, 0.02)], 4), 0.016, 0.008, LEATHER).move(0, 0, 0.092), ball(0.026, TRIM).move(0, -h_ * 0.12, 0.112), box(0.03, h_ * 0.6, 0.012, 0.006, LEATHER).move(0, h_ * 0.9, 0.09))
        add.append(bag.at(look(q + n * 0.06, n)))
    x = 1.25 * m.bulk
    return Part(name, U(s, *add), ((-x, y - 0.55, -1.25), (x, y + h + 0.25, 1.15)), tris, trunkskin(0.35), step=0.013)


def sash(m, y=WAIST + 0.02, h=0.16, at=0.12, mat=CLOTH2, tris=520, seed=0, soft=0.09, cord=None, knot=None, name="sash"):
    """a broad wound cloth around the waist. knot: angle in degrees where it is tied"""
    base = torso(m, soft)

    def f(P):
        q = P[:, 1] - y
        n = 0.016 * np.sin((q + 0.03 * np.sin(az(P) * 2 + seed)) * 62) + 0.012 * noise(np.stack([az(P) * 3, P[:, 1] * 16, P[:, 0] * 0 + seed], 1), 1, seed, 2)
        d = np.abs(base(P) - at) - 0.035 - n
        return -smin(-d, h - np.abs(q) + 0.01 * noise(P * 5, 1, seed + 3), 0.035)
    parts = [S(f, mat)]
    if cord is not None:
        parts.append(S(lambda P: np.hypot(base(P) - at - 0.055, P[:, 1] - y - 0.012 * np.sin(az(P) * 40)) - 0.026, cord))
    if knot is not None:
        a = math.radians(knot)
        p = ringpts(base, at + 0.05, y, 1, knot, knot)[0]
        n = np.array([math.sin(a), 0, -math.cos(a)])
        side = np.array([math.cos(a), 0, math.sin(a)])
        k = egg(0.13, 0.11, 0.09, mat).push(lambda P: 0.012 * np.sin(P[:, 0] * 40 + P[:, 1] * 22))
        parts.append(k.at(look(p + n * 0.03, n)))
    x = 1.2 * m.bulk
    return Part(name, U(*parts, k=0.0), ((-x, y - h - 0.12, -1.2), (x, y + h + 0.12, 1.1)), tris, trunkskin(0.2), step=0.014)


def tails(m, body, at=0, y=WAIST - 0.05, L=1.4, w=0.2, n=2, mat=CLOTH2, spreadx=0.10, tris=160, paint=None, seed=5, fringe=None):
    """loose ends of a sash hanging from an angle (degrees)"""
    out = []
    G, lo, h = body
    x = np.abs(np.arange(G.shape[0]) * h + lo[0])
    G = np.where((x > 1.10 * m.bulk)[:, None, None], np.maximum(G, (x - 1.0 * m.bulk)[:, None, None]), G)  # not the hanging arms
    body = (G, lo, h)
    s = grid(G.astype(F), lo, h)
    R0 = 1.15 * m.bulk
    for i in range(n):
        a0 = at + (i - (n - 1) / 2) * math.degrees(spreadx / 0.6) * 1.6
        A = np.radians(np.linspace(a0 - math.degrees(w / 1.3), a0 + math.degrees(w / 1.3), 7))
        d = np.stack([np.sin(A), np.zeros(7), -np.cos(A)], 1)
        o = d * R0 + [0, y, 0]
        top = hit(s, o, -d, R0, 0.05).astype(float)
        nrm = np.array([math.sin(math.radians(a0)), -0.9, -math.cos(math.radians(a0))])
        C = drape_cape(m, body, top, L * (1 - 0.18 * i), 1.15, nu=22, nv=60, out=nrm, gap=0.035, wind=(0, 0, 0), steps=90, seed=seed + i)
        out.append(Cloth("tail", Sheet(finer(C, 2), paint or mat), tris, skirt_skin(m, y, y - L)))
    return out


def bandolier(m, side=1, w=0.075, at=0.13, mat=LEATHER, tris=360, pouches=0, soft=0.09, high=0.26, low=-0.05, t=0.034, extra=None, name="bandolier", gear=None):
    """a strap from one shoulder to the other hip. side 1: over the hero's right shoulder"""
    base = m.field("trunk", soft)
    A = np.array([side * 0.36 * m.bulk, SHY + high])
    C = np.array([-side * 0.66 * m.bulk, WAIST + low])
    e = (C - A) / np.hypot(*(C - A))
    n = np.array([-e[1], e[0]])
    q = lambda P: (P[:, 0] - A[0]) * n[0] + (P[:, 1] - A[1]) * n[1]
    s = S(lambda P: -smin(-(np.abs(base(P) - at) - t / 2), w - np.abs(q(P)), 0.012), mat)
    s = s.paint(lambda P, k: np.where(np.abs(np.abs(q(P)) - w + 0.02) < 0.006, ROPE, k))
    add = []
    if gear:
        for u in np.linspace(0.22, 0.80, gear[0]):
            p2 = A + (C - A) * u
            p = hit(S(lambda P: base(P)), [[p2[0], p2[1], -1.8]], [[0, 0, 1]], 1.8, at + 0.02)[0]
            M = look(p, np.array([0, 0.1, -1.0]), (e[0] * -1, -e[1], 0))
            add.append(gear[1].at(M))
    p2 = A + (C - A) * 0.12
    p = hit(S(lambda P: base(P)), [[p2[0], p2[1], -1.8]], [[0, 0, 1]], 1.8, at + 0.02)[0]
    add.append(buckle(p, grad(S(lambda P: base(P)), pts([p]))[0], 0.10, 0.075, 0.015, TRIM, (-e[0], -e[1], 0)))
    x = 1.1 * m.bulk
    return Part(name, U(s, *add), ((-x, WAIST - 0.3, -1.2), (x, NECK + 0.15, 0.95)), tris, trunkskin(0), step=0.013)


# ---------------------------------------------------------------- arms
def sleeve(m, mat=CLOTH, rim=None, r0=0.24, r1=0.30, droop=0.30, y1=-0.74, top=-0.10, tris=700, amp=0.018, seed=0, twin=True, inner=CLOTH2):
    """a wide sleeve; the spare cloth hangs on the underside of a raised forearm"""
    Ku, Kl = m.K["UArmR"], m.K["LArmR"]
    A = m.field("arm", 0.05)

    def f(P):
        q = (P - Ku[:3, 3]) @ Ku[:3, :3]
        t = np.clip(-q[:, 1] / 1.0, 0, 1)
        a = np.arctan2(q[:, 0], -q[:, 2])
        up = np.hypot(q[:, 0], q[:, 2]) - (r0 + 0.03 - 0.02 * t) - amp * np.sin(q[:, 1] * 34 + 2.5 * noise(P * 3, 1, seed)) * (0.4 + 0.6 * t) * 0.8
        up = np.maximum(up, np.maximum(q[:, 1] - top, -q[:, 1] - 1.12))
        w = (P - Kl[:3, 3]) @ Kl[:3, :3]
        s = np.clip(-w[:, 1] / 0.74, -0.25, 1.1)
        g = np.clip(s, 0, 1.1) ** 1.35
        rx, rz = r0 + (r1 - r0) * g, r0 + (r1 - r0) * g + droop * g * 0.5
        z = w[:, 2] - droop * g * 0.5
        b = np.arctan2(w[:, 0] / rx, z / rz)
        e = np.hypot(w[:, 0] / rx, z / rz)
        lo = (e - 1) * np.minimum(rx, rz) - amp * (0.4 + g) * (0.7 * np.sin(b * 7 + 2 * noise(P * 2.4, 1, seed + 2)) + 0.6 * noise(P * [5, 3, 5], 1, seed + 3))
        lo = np.maximum(lo, np.maximum(w[:, 1] - 0.10, y1 - w[:, 1] - 0.05 * droop / 0.3 * np.cos(b)))
        # open at the wrist
        hole = np.maximum(lo + 0.035, w[:, 1] + 0.12 * 0 + 0.30)
        return np.maximum(smin(up, lo, 0.07), -hole)
    s = S(f, mat)

    def paint(P, n):
        w = (P - Kl[:3, 3]) @ Kl[:3, :3]
        g = np.clip(-w[:, 1] / 0.74, 0, 1.1) ** 1.35
        rx, rz = r0 + (r1 - r0) * g, r0 + (r1 - r0) * g + droop * g * 0.5
        e = (np.hypot(w[:, 0] / rx, (w[:, 2] - droop * g * 0.5) / rz) - 1) * np.minimum(rx, rz)
        q = np.where((e < -0.024) & (w[:, 1] < -0.3), inner, n)
        return q if rim is None else np.where((w[:, 1] < y1 + 0.11) & (e > -0.024), rim, q)
    s = s.paint(paint)
    a, b = Ku[:3, 3], m.at("LArmR", (0, -0.9, 0))
    lo, hi = np.minimum(a, b) - 0.62, np.maximum(a, b) + 0.62
    ch = chain(m.K, ["UArmR", "LArmR"], 0.18)

    def skin(P):
        w = ch(P)
        q = (P - Ku[:3, 3]) @ Ku[:3, :3]
        t = smooth((-q[:, 1] + 0.02) / 0.3)
        return {"Chest": (1 - t) * 0.45, "UArmR": w["UArmR"] * (t + (1 - t) * 0.55), "LArmR": w["LArmR"] * (t + (1 - t) * 0.55)}
    return Part("sleeve", s, (lo, hi), tris, skin, twin=twin, step=0.015)


def wraps(m, bone="LArmR", y0=-0.10, y1=-0.80, mat=CLOTH2, w=0.12, at=0.035, tris=360, slope=0.5, seed=0, twin=True, straps=0, name="wraps"):
    """strips of cloth wound around a limb"""
    A, M = m.field("arm" if bone[1:4] == "Arm" else "leg", 0.03), m.K[bone]

    def v(P):
        q, a = limb(P, M)
        return (-q[:, 1] + slope * w * a / TAU + 0.02 * noise(P * 4, 1, seed)) / w, q, a

    def base(P):
        t, q, a = v(P)
        s = saw(t)
        return A(P) - 0.024 * s ** 1.4 + 0.012 * bump(s, 0.06) - 0.008 * noise(P * 9, 1, seed + 2)
    ed = [lambda P: v(P)[1][:, 1] - y1, lambda P: y0 - v(P)[1][:, 1]]
    s = plate(S(base), at, 0.035, ed, 0.0, 0.02, mat, None)
    add = []
    for i in range(straps):
        h = y0 + (y1 - y0) * (i + 0.7) / (straps + 0.4)
        add.append(S(lambda P, h=h: np.maximum(np.abs(A(P) - at - 0.045) - 0.013, np.abs(limb(P, M)[0][:, 1] - h) - 0.032), LEATHER))
    c = m.at(bone, (0, (y0 + y1) / 2, 0))
    r = abs(y1 - y0) / 2 + 0.38
    return Part(name, U(s, *add) if add else s, (c - r, c + r), tris, bone, twin=twin)


def bracer(m, mat=LEATHER, rim=TRIM, splints=5, bands=(-0.26, -0.70), y0=-0.12, y1=-0.86, flare=0.03, tris=420, strip=STEEL, twin=True):
    """a leather guard on the forearm with metal strips"""
    A, M = m.field("arm", 0.05), m.K["LArmR"]

    def base(P):
        q, a = limb(P, M)
        t = np.clip(-q[:, 1] / 0.9, 0, 1)
        cone = np.hypot(q[:, 0], q[:, 2]) - (0.205 - 0.07 * t)
        return np.minimum(cone, A(P)) - flare * step(y1 + 0.2, y1, q[:, 1]) - flare * 0.6 * step(y0 - 0.12, y0, q[:, 1])
    y = lambda P: limb(P, M)[0][:, 1]
    s = plate(S(base), 0.04, 0.032, [lambda P: y(P) - y1, lambda P: y0 - y(P)], 0.010, 0.022, mat, rim)
    add = []
    if splints:
        def strips(P):
            q, a = limb(P, M)
            k = (saw(a / TAU * splints * 1.0 + 0.5) - 0.5) * TAU / splints * 0.17
            d = np.maximum(np.abs(base(P) - 0.066) - 0.013, np.maximum(np.abs(k) - 0.030, np.maximum(q[:, 1] - y0 + 0.08, y1 + 0.08 - q[:, 1])))
            return d
        add.append(S(strips, strip))
    for h in bands:
        add.append(S(lambda P, h=h: np.maximum(np.abs(base(P) - 0.082) - 0.012, np.abs(y(P) - h) - 0.036), LEATHER))
        q = m.at("LArmR", (0.5, h, 0))
        add.append(None)
    s = U(s, *[a for a in add if a is not None])
    c = m.at("LArmR", (0, -0.5, 0))
    return Part("bracer", s, (c - 0.60, c + 0.60), tris, "LArmR", twin=twin)


def bangle(m, bone="UArmR", y=-0.55, h=0.05, at=0.03, mat=TRIM, tris=120, twin=True, name="bangle"):
    A, M = m.field("arm" if "Arm" in bone else "leg", 0.03), m.K[bone]
    s = S(lambda P: np.maximum(np.abs(A(P) - at) - 0.022 - 0.012 * bump(limb(P, M)[0][:, 1] - y, h * 0.5), np.abs(limb(P, M)[0][:, 1] - y) - h), mat)
    c = m.at(bone, (0, y, 0))
    return Part(name, s, (c - 0.42, c + 0.42), tris, bone, twin=twin)


def hands(m, mat=SKIN, tris=700, wrap=None):
    """closed hands, bare or in thin gloves"""
    M = m.K["HandR"]
    G = m.field("fist", 0.0)
    c = M[:3, 3]
    s = S(lambda P: G(P) - (0.0 if mat == SKIN else 0.012 + 0.004 * noise(P * 14, 1, 3)), mat)
    if wrap is not None:
        loc = lambda P: (P - c) @ M[:3, :3]
        s = s.push(lambda P: 0.016 * step(0.02, 0.05, loc(P)[:, 2]) * (0.6 + 0.4 * saw(loc(P)[:, 2] * 13 + loc(P)[:, 1] * 3)))
        s = s.paint(lambda P, n: np.where(loc(P)[:, 2] > 0.035, wrap, n))
    return Part("hand", s, (c - 0.52, c + 0.52), tris, "HandR", twin=True, step=0.0105)


# ---------------------------------------------------------------- shoulders
def sode(m, rows=5, size=1.0, tris=520, mat=STEEL, lace=LACE, rim=TRIM, twin=True, crest=None):
    """a hanging shoulder board of laced strips"""
    M = m.K["UArmR"].copy()
    M[:3, :3] = B.rz(20)[:3, :3]
    W, Ht = 0.35 * size, 0.80 * size
    x0 = 0.34 * m.bulk

    def uvw(P):
        z, y = P[:, 2], 0.24 - P[:, 1]
        t = y / (Ht / rows)
        x = P[:, 0] - (x0 + 0.05 + 0.10 * np.clip(y / Ht, -0.1, 1) - 1.0 * z ** 2) - 0.020 * saw(t) * (y > 0)
        return x, y, z, t

    def f(P):
        x, y, z, t = uvw(P)
        ed = np.maximum(np.abs(z) - W, np.maximum(-y, y - Ht))
        return -smin(-(np.abs(x) - 0.022), -ed, 0.012) * 0.85

    def paint(P, n):
        x, y, z, t = uvw(P)
        ed = np.minimum(W - np.abs(z), np.minimum(y, Ht - y))
        k = np.floor(t)
        lac = (np.abs(saw(z / 0.115 + 0.5) - 0.5) < 0.15) & (saw(t) > 0.42) & (y > Ht / rows * 0.7)
        q = np.where(lac & (x > 0), lace, n)
        q = np.where((k == 0) & (y > 0), rim if crest is None else n, q)
        return np.where(ed < 0.022, rim, q)
    s = S(f, mat).paint(paint)
    parts = [s]
    if crest is not None:
        parts.append(crest.at(look(np.array([x0 + 0.10, 0.14, 0]), np.array([1.0, 0.15, 0]))))
    parts.append(tube([(x0 - 0.16, 0.30, 0.13), (x0 + 0.02, 0.25, 0.16)], 0.022, ROPE))
    parts.append(tube([(x0 - 0.16, 0.30, -0.13), (x0 + 0.02, 0.25, -0.16)], 0.022, ROPE))
    s = U(*parts).at(M)
    c = M[:3, 3] + M[:3, 0] * x0
    return Part("sode", s, (c - np.array([0.55, 0.95, 0.55]) * max(size, 1), c + np.array([0.65, 0.55, 0.55]) * max(size, 1)), tris, spread(m, M), twin=twin, step=0.013)


def leaf(L, w, t=0.018, bend=0.25, mat=STEEL, rim=TRIM, vein=TRIM, ridge=0.02):
    """a pointed leaf from the origin along -Y, curling out toward +X"""
    q = curve([(0, 0.03), (w * 0.55, -0.12 * L), (w, -0.45 * L), (w * 0.55, -0.80 * L), (0, -L), (-w * 0.55, -0.80 * L), (-w, -0.45 * L), (-w * 0.55, -0.12 * L)], 5)

    def f(P):
        y = -P[:, 1] / L
        x = P[:, 0] - bend * np.clip(y, -0.1, 1.1) ** 2 * L * 0.5 + 0.55 * P[:, 2] ** 2 / w
        d2 = poly(P[:, 2], P[:, 1], q)
        r = ridge * bump(P[:, 2], w * 0.16)
        return -smin(-(np.abs(x - r) - t), -d2, 0.010) * 0.85
    s = S(f, mat)
    return s.paint(lambda P, n: np.where(poly(P[:, 2], P[:, 1], q) > -0.020, rim, np.where(np.abs(P[:, 2]) < w * 0.07, vein, n)))


def leafpauldron(m, n=5, L=0.52, w=0.17, rows=2, tris=760, mat=STEEL, rim=TRIM, vein=TRIM, twin=True, size=1.0, bend=0.35):
    """layers of leaves or petals over the shoulder"""
    M = m.K["UArmR"].copy()
    M[:3, :3] = B.rz(24)[:3, :3]
    lf = leaf(L * size, w * size, bend=bend, mat=mat, rim=rim, vein=vein)
    parts = []
    r = 0.30 * size * (0.8 + 0.2 * m.bulk)
    for k in range(rows):
        cnt = n + k
        for i in range(cnt):
            a = (i - (cnt - 1) / 2) * (150 / max(cnt - 1, 1))
            parts.append(lf.rot(0, 0, 38 - 12 * k).move(r * (0.72 + 0.10 * k), 0.20 - 0.17 * k, 0).rot(0, a, 0))
    parts.append(X(egg(r * 1.12, r * 0.92, r * 1.12, mat).move(0.02, 0.05, 0).shell(0.045), half((0, -1, 0), 0.0)).paint(lambda P, k: np.where(P[:, 1] < 0.045, rim, k)))
    parts.append(torus(r * 0.36, 0.02, rim).move(0.02, 0.05 + r * 0.86, 0))
    s = U(*parts).at(M)
    c = M[:3, 3]
    return Part("leafpauldron", s, (c - np.array([0.55, 0.85, 0.7]) * size, c + np.array([0.98, 0.62, 0.7]) * size), tris, spread(m, M), twin=twin, step=0.013)


def beast(k=1.0, mat=TRIM, eye=GLOW, horns=False):
    """the head of a guardian lion looking along +Z, open jaws"""
    curls = [torus(0.045, 0.020, mat).rot(90, 0, 0).move(0.20 * math.cos(a), 0.05 + 0.19 * math.sin(a), -0.02 + 0.02 * math.sin(3 * a)) for a in np.radians(np.linspace(-35, 215, 9))]
    skull = U(egg(0.17, 0.15, 0.15, mat).move(0, 0.05, 0.02), egg(0.115, 0.075, 0.13, mat).move(0, -0.01, 0.13), egg(0.10, 0.035, 0.10, mat).move(0, -0.13, 0.09), k=0.04)
    face_ = U(skull,
              egg(0.035, 0.024, 0.024, mat).move(0.035, 0.035, 0.245).mir(),
              tube(curve([(0.02, 0.10, 0.15), (0.07, 0.135, 0.15), (0.14, 0.115, 0.10), (0.17, 0.16, 0.05)], 4, False), [0.022] * 13, mat).mir(),
              tube([(0.055, -0.045, 0.205), (0.058, -0.105, 0.215)], [0.016, 0.003], BONE).mir(),
              tube([(0.040, -0.11, 0.165), (0.042, -0.065, 0.175)], [0.012, 0.003], BONE).mir(),
              egg(0.05, 0.07, 0.03, mat).rot(0, 0, -35).move(0.16, 0.17, -0.01).mir(), k=0.012)
    mouth = egg(0.085, 0.040, 0.12, VOID).move(0, -0.075, 0.16)
    s = U(D(face_, mouth, m=VOID), ball(0.030, eye).move(0.066, 0.075, 0.150).mir(), *curls)
    if horns:
        s = U(s, tube(curve([(0.09, 0.17, 0.03), (0.16, 0.26, 0.0), (0.15, 0.36, 0.05)], 5, False), np.linspace(0.032, 0.006, 11), HORN).mir())
    return s.scale(k)


def beastpauldron(m, n=3, size=1.0, tris=1100, metal=SCALE, rim=TRIM, k=1.35):
    b = beast(k)
    M = m.K["UArmR"].copy()
    p = spaulder(m, n, tris, rim, metal, size, name="beast")
    M[:3, :3] = B.rz(26)[:3, :3]
    r = np.array([0.40, 0.36, 0.42]) * size * (0.86 + 0.14 * m.bulk)
    o = b.at(look(np.array([0.03 + r[0] * 0.86, 0.03 + r[1] * 0.42, 0]), np.array([1.0, 0.45, 0]))).at(M)
    p.solid = U(p.solid, o)
    lo, hi = p.where
    p.where = (lo, hi + np.array([0.35, 0.25, 0.0]))
    return p


def squarepauldron(m, n=3, size=1.0, tris=760, metal=STEEL, rim=TRIM, spikes=0, twin=True):
    """a boxy shoulder: a bent iron board over strips"""
    M = m.K["UArmR"].copy()
    M[:3, :3] = B.rz(22)[:3, :3]
    a, b, c = 0.40 * size, 0.26 * size, 0.41 * size

    def cap(P):
        q = np.stack([np.abs(P[:, 0] - 0.05), np.abs(P[:, 1] - 0.02), np.abs(P[:, 2])], 1) / [a, b, c]
        n5 = (q ** 5).sum(1) ** 0.2
        return (n5 - 1) * min(a, b, c)

    def shape(P):
        y = P[:, 1] - 0.02
        q = np.stack([np.abs(P[:, 0] - 0.05), np.abs(P[:, 2])], 1) / [a, c]
        side = ((q ** 5).sum(1) ** 0.2 - 1) * a * (1 + 0.0 * y)
        return np.where(y > 0, cap(P), side + 0.10 * np.clip(-y, 0, 1)) - lames(-0.10, -0.10 - 0.17 * n * size, n, 0.034)(P)
    base = S(shape)
    ed = [lambda P: P[:, 1] + 0.10 + 0.17 * n * size, lambda P: P[:, 0] * 0.85 + P[:, 1] * 0.5 + 0.18 * size, lambda P: P[:, 0] + 0.28 * size]
    s = plate(base, 0.0, 0.05, ed, 0.016, 0.034, metal, rim)
    s = s.paint(lambda P, k: np.where((np.abs(P[:, 1] + 0.055) < 0.034), rim, np.where((P[:, 1] < -0.12) & (saw((-0.10 - P[:, 1]) / (0.17 * size)) > 0.88), rim, k)))
    q = [(0.05 + 1.2, y, z) for y in (-0.055,) for z in (-0.28, -0.14, 0.0, 0.14, 0.28)] + [(0.05 + 1.2, -0.10 - 0.17 * size * (i + 0.45), z) for i in range(n) for z in (-0.24, 0.24)]
    o = np.array(q)
    o[:, 2] *= size
    parts = [s, rivets(base, 0.03, hit(base, o, np.tile([[-1.0, 0, 0]], (len(o), 1)), 1.4, 0.03), 0.026, rim)]
    if spikes:
        for i in range(spikes):
            z = (i - (spikes - 1) / 2) * 0.24
            parts.append(tube([(0.12, 0.02 + b * 0.9, z), (0.16, 0.02 + b + 0.20, z)], [0.055, 0.004], rim))
    s = U(*parts).at(M)
    e = M[:3, 3]
    return Part("square", s, (e - np.array([0.62, 0.95, 0.66]) * size, e + np.array([0.90, 0.72, 0.66]) * size), tris, spread(m, M), twin=twin, step=0.014)


# ---------------------------------------------------------------- legs
def boots(m, high=-0.10, mat=LEATHER, at=0.045, cuff=True, straps=(-0.75,), sole=DARK, tris=760, fur=None, toe=0.0, heel=0.05, flare=0.05, rim=None):
    """a tall boot: high = where it ends, measured down from the knee"""
    L, S_, Ft = m.field("leg", 0.05), m.K["ShinR"], m.K["FootR"]

    def base(P):
        q, a = limb(P, S_)
        f = (P - Ft[:3, 3]) @ Ft[:3, :3]
        z = -f[:, 2]
        cr = 0.014 * np.sin(q[:, 1] * 44 + 3 * noise(P * 3, 1, 2)) * bump(q[:, 1] + 1.28, 0.16)
        cuffy = 0.0
        if cuff:
            cuffy = (0.035 + 0.006 * noise(P * 6, 1, 7)) * step(high - 0.26, high - 0.235, q[:, 1])
        return L(P) - 0.03 * step(0.25, 0.0, P[:, 1]) - cr - flare * step(high - 0.5, high, q[:, 1]) - cuffy - toe * bump(z - 0.70, 0.13) + 0.35 * np.maximum(0, q[:, 1] - high) * 0
    top = lambda P: high - limb(P, S_)[0][:, 1]
    b = S(base)
    s = plate(b, at, 0.045, [top, lambda P: P[:, 1] - 0.0], 0.008, 0.02, mat, rim)
    # a full foot so the sole is closed
    s = U(s, X(b.off(at + 0.02), half((0, 1, 0), 0.34), half((0, -1, 0), 0.0)).mat(mat))
    q = lambda P: -((P - Ft[:3, 3]) @ Ft[:3, :3])[:, 2]
    s = s.paint(lambda P, n: np.where((P[:, 1] < 0.055) | ((P[:, 1] < 0.055 + heel) & (q(P) < -0.02)), sole, n))
    s = s.push(lambda P: 0.014 * step(0.065, 0.05, P[:, 1]))
    if fur is not None:
        fz = lambda P: limb(P, S_)[0][:, 1]
        f_ = plate(S(lambda P: base(P) - 0.05 - 0.035 * noise(np.stack([limb(P, S_)[1] * 4, P[:, 1] * 3, P[:, 0] * 0], 1), 1, 4, 2)), at, 0.12, [lambda P: high + 0.10 - fz(P), lambda P: fz(P) - high + 0.24 + 0.05 * noise(P * 9, 1, 3)], 0, 0.02, fur, None, k=0.04)
        s = U(s, f_)
    add = []
    for h in straps:
        add.append(S(lambda P, h=h: np.maximum(np.abs(base(P) - at - 0.035) - 0.014, np.abs(limb(P, S_)[0][:, 1] - h + 0.10 * limb(P, S_)[0][:, 2]) - 0.038), LEATHER))
        p = hit(b, [m.at("ShinR", (1.0, h, -0.25))], [S_[:3, :3] @ np.array([-1, 0, 0.18])], 1.2, at + 0.05)[0]
        add.append(buckle(p, grad(b, pts([p]))[0], 0.055, 0.05, 0.012))
    c, k = Ft[:3, 3], S_[:3, 3]
    chain_ = lambda P: (lambda t: {"FootR": t, "ShinR": 1 - t})(smooth(0.5 - (P[:, 1] - c[1] - 0.05) / 0.22))
    return Part("boot", U(s, *add), ((min(c[0], k[0]) - 0.46, 0.0, -1.15), (max(c[0], k[0]) + 0.5, k[1] + high + 0.24, 0.55)), tris, chain_, twin=True, flow=(lambda P: np.tile([[0, -1.0, 0]], (len(P), 1))) if fur is not None else None)


def shoes(m, mat=LEATHER, sole=DARK, tris=420, high=0.36, toe=0.0, strap_=True):
    L, Ft = m.field("leg", 0.04), m.K["FootR"]
    q = lambda P: -((P - Ft[:3, 3]) @ Ft[:3, :3])[:, 2]
    base = S(lambda P: L(P) - 0.03 - toe * bump(q(P) - 0.72, 0.12) * step(0.0, 0.2, P[:, 1]) - 0.012 * step(0.065, 0.05, P[:, 1]))
    s = X(base.off(0.012).mat(mat), half((0, 1, 0), high), half((0, -1, 0), 0.0), k=0.01)
    s = s.paint(lambda P, n: np.where(P[:, 1] < 0.055, sole, n))
    if strap_:
        s = s.push(lambda P: 0.014 * (np.abs(q(P) - 0.24) < 0.035)).paint(lambda P, n: np.where((np.abs(q(P) - 0.24) < 0.035) & (P[:, 1] > 0.07), TRIM if strap_ == 2 else LEATHER, n))
    c = Ft[:3, 3]
    return Part("shoe", s, ((c[0] - 0.42, 0.0, -1.15), (c[0] + 0.5, high + 0.04, 0.45)), tris, "FootR", twin=True)


def trousers(m, mat=CLOTH, r0=0.35, r1=0.46, r2=0.40, y1=0.55, gather=None, pleats=0, amp=0.03, tris=800, seed=0, rim=None, at=0.0):
    """wide trouser legs. gather: radius they are tied to at the ankle; pleats: knife pleats in front"""
    h, k, f_ = m.K["ThighR"][:3, 3], m.K["ShinR"][:3, 3], m.K["FootR"][:3, 3]
    top = WAIST - 0.12
    ys = np.array([y1 - 0.05, y1 + 0.02, y1 + 0.35, (y1 + k[1]) / 2 + 0.2, k[1], h[1] - 0.35, top])
    cx = np.interp(ys, [f_[1], k[1], h[1], top], [f_[0], k[0], h[0], h[0] * 0.82])
    cz = np.interp(ys, [f_[1], k[1], h[1], top], [f_[2], k[2], h[2], 0.0])
    if gather is None:
        rr = np.array([r2, r2, (r1 + r2) / 2, r1, r1 * 0.98, r0 + 0.03, r0])
    else:
        rr = np.array([gather, gather, r2, r1, r1 * 0.95, r0 + 0.03, r0])
    b = m.bulk

    def f(P):
        y = P[:, 1]
        x, z = P[:, 0] - np.interp(y, ys, cx), P[:, 2] - np.interp(y, ys, cz)
        r = np.interp(y, ys, rr) * (0.8 + 0.2 * b)
        a = np.arctan2(x, -z)
        d = np.hypot(x, z * 0.95) - r
        d = d - folds(P, a * 0.5, 4.5, amp, seed, slow=0.5) * step(top, top - 0.9, y)
        if pleats:
            d = d - 0.05 * saw(a / TAU * pleats) * step(top - 0.05, top - 0.8, y) * bump(a, 1.6)
        if gather is not None:
            d = d - 0.022 * np.sin(a * 17 + 2 * noise(P * 3, 1, seed + 2)) * step(y1 + 0.55, y1 + 0.1, y)
        return d * 0.9
    s = plate(S(f), at, 0.045, [lambda P: P[:, 1] - y1, lambda P: top - P[:, 1]], 0.0, 0.03, mat, None)
    if rim is not None:
        s = s.paint(lambda P, n: np.where(P[:, 1] < y1 + 0.09, rim, n))
    R = rr.max() * (0.8 + 0.2 * b) + 0.12

    def skin(P):
        t = smooth((top - 0.15 - P[:, 1]) / 0.6)
        n = smooth(0.5 - (P[:, 1] - k[1]) / 0.6)
        return {"Hips": 1 - t, "ThighR": t * (1 - n), "ShinR": t * n}
    return Part("trousers", s, ((cx.min() - R, y1 - 0.06, cz.min() - R), (cx.max() + R, top + 0.05, cz.max() + R)), tris, skin, twin=True, step=0.018, size=0.85)


# ---------------------------------------------------------------- hanging cloth
def skirt_skin(m, y0, y1, legs=1.0):
    """cloth over a leg goes where the leg goes, between and beside the legs it is shared; legs < 1 for stiff pieces"""
    kn, hip = m.K["ShinR"][1, 3], m.K["ThighR"][:3, 3]

    def f(P):
        t = np.maximum(smooth((hip[1] + 0.12 - P[:, 1]) / 0.62), smooth((y0 - 0.15 - P[:, 1]) / max(0.4, (y0 - y1) * 0.8)))
        r = smooth(0.5 + P[:, 0] / (1.7 * hip[0]))
        k = t * legs
        # below the knee cloth in front hangs down from it, cloth behind is pushed back by the calf
        s = smooth((kn + 0.25 - P[:, 1]) / 0.9) * (0.62 + 0.36 * smooth((P[:, 2] + 0.05) / 0.35))
        return {"Hips": 1 - k, "ThighR": k * r * (1 - s), "ShinR": k * r * s, "ThighL": k * (1 - r) * (1 - s), "ShinL": k * (1 - r) * s}
    return f


def cape_skin(top):
    def f(P):
        y = np.clip(top - P[:, 1], 0, 4)
        a, b, c = 1 - smooth(y / 0.5), smooth((y - 0.6) / 0.8), smooth((y - 1.6) / 0.8)
        return {"Chest": a, "Cape1": (1 - a) * (1 - b), "Cape2": (1 - a) * b * (1 - c), "Cape3": (1 - a) * b * c}
    return f


def edging(m0, m1=TRIM, w=0.04, at=0.015, inner=None, sides=None, extra=None):
    """cloth with a border near the hem (and on the sides)"""
    def f(u, v, s):
        q = np.where((v > 1 - w - at) & (v < 1 - at), m1, m0)
        if sides:
            q = np.where(((u < sides) | (u > 1 - sides)) & (v < 1 - at), m1, q)
        if extra is not None:
            q = extra(u, v, q)
        return np.where(s, q, m0 if inner is None else inner)
    return f


def torn(seed=0, deep=0.12, f=9.0, holes=0.0):
    """a ragged hem"""
    def keep(u, v):
        n = noise(np.stack([u * f, v * 0.7, u * 0 + seed], 1), 1, seed, 3)
        k = (1 - v) - deep * (0.5 + 0.9 * n)
        if holes:
            k = np.minimum(k, 0.1 * (0.72 - holes * v - noise(np.stack([u * f * 1.3, v * 9, u * 0 + seed + 3], 1), 1, seed + 1, 2)))
        return k
    return keep


def skirt(m, body, y0=WAIST - 0.25, y1=0.5, full=1.7, panels=None, paint=CLOTH, tris=1400, keep=None, flare=0.45, seed=1, nu=130, nv=52, legs=1.0, gap=0.04, back=0.35, name="skirt", size=0.8, tilt=None):
    """closed, or panels given as (from, to) in degrees"""
    out = []
    if panels is None:
        Y = drape_ring(m, body, y0, y1, 1.0, full, nu=nu, nv=nv, gap=gap, flare=flare, seed=seed, tilt=tilt)
        out.append(Cloth(name, Sheet(finer(Y, 2, True), paint, True, keep=keep), tris, skirt_skin(m, y0, y1, legs), size=size, back=back))
    else:
        for i, (a, b) in enumerate(panels):
            Y = drape_ring(m, body, y0, y1, 1.0, full, a0=a, a1=b, nu=max(24, int(abs(b - a) * 0.75)), nv=nv, gap=gap, flare=flare * 0.6, seed=seed + i, tilt=tilt)
            out.append(Cloth(name, Sheet(finer(Y, 2), paint, keep=keep), max(120, int(tris * abs(b - a) / sum(abs(q - p) for p, q in panels))), skirt_skin(m, y0, y1, legs), size=size, back=back))
    return out


def cape(m, body, L=3.4, full=1.6, wide=1.0, paint=CLOTH, tris=1200, keep=None, half=0, seed=2, high=0.30, name="cape", back=0.35, wind=3.0, size=0.8, nv=80, narrow=0.0, tuck=0.0):
    """half: 0 whole back, 1 over the right shoulder, -1 over the left; tuck: how far under a fur its top lies"""
    b = m.bulk
    if half:
        s = half
        top = [(0.66 * b * s, SHY + 0.24, -0.46), (0.74 * b * s, SHY + 0.40, -0.16), (0.62 * b * s, SHY + 0.42, 0.20), (0.36 * b * s, SHY + 0.36, 0.46), (0.02 * s, SHY + 0.29, 0.55), (-0.32 * b * s, SHY + 0.32, 0.50)]
        if s < 0:
            top = top[::-1]
    else:
        top = [(0.72 * b * wide, SHY + 0.30, -0.02), (0.60 * b * wide, SHY + high + 0.04, 0.26), (0.30 * b * wide, SHY + high, 0.50), (0, SHY + high - 0.02, 0.56), (-0.30 * b * wide, SHY + high, 0.50), (-0.60 * b * wide, SHY + high + 0.04, 0.26), (-0.72 * b * wide, SHY + 0.30, -0.02)]
    top = [(x, y - 0.6 * tuck, z - tuck * (0.4 + z)) for x, y, z in top]
    C = drape_cape(m, body, top, L, full, nu=110, nv=nv, seed=seed, wind=(0, 0, wind), narrow=narrow)
    return Cloth(name, Sheet(finer(C, 2), paint, keep=keep), tris, cape_skin(SHY + high), back=back, size=size)


def scarf(m, body, mat=CLOTH2, tails_=((0.30, 2.6, 0.32), (-0.18, 2.2, 0.28)), tris=520, r=0.30, high=0.10, seed=0, paint=None, fat=0.10, wind=4.5):
    """cloth wound around the neck with long ends down the back"""
    def f(P):
        a = az(P)
        y = P[:, 1] - NECK - high - 0.05 * np.cos(a) + 0.05
        R = r + 0.04 * np.cos(a * 1.0) * 0
        x = np.hypot(P[:, 0], P[:, 2] - 0.0) - R - 0.06
        d = np.hypot(x * 1.0, y * 0.72) - fat
        n = 0.028 * np.sin(np.arctan2(y, x) * 3 + a * 2.5 + seed) + 0.016 * noise(np.stack([a * 3, y * 12, x * 12], 1), 1, seed, 2)
        return (d - n) * 0.85
    out = [Part("scarf", S(f, mat), ((-0.7, NECK - 0.25, -0.75), (0.7, NECK + 0.5, 0.75)), tris, mix(Chest=0.6, Head=0.4), step=0.014)]
    for i, (x, L, w) in enumerate(tails_):
        q = [(x + w * t, NECK + 0.02, 0.40 - 0.05 * abs(t)) for t in np.linspace(0.5, -0.5, 5)]
        C = drape_cape(m, body, q, L, 1.35, nu=26, nv=80, out=(0.15 * (1 if x > 0 else -1), -0.3, 1.0), wind=(0.6 * (1 if x > 0 else -1), 0, wind), steps=110, seed=seed + i, gust=2.0)
        out.append(Cloth("scarftail", Sheet(finer(C, 2), paint or mat), 260, cape_skin(NECK)))
    return out


# ---------------------------------------------------------------- odds and ends
def coil(points, r=0.05, m=ROPE, strands_=3, f=7.0, n=8, closed=False):
    """a laid rope through points"""
    q = curve(points, n, closed)
    if closed:
        q = np.concatenate([q, q[:1]])
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    k = max(8, int(L[-1] / (r * 0.7)))
    s = np.linspace(0, L[-1], k)
    q = np.stack([np.interp(s, L, q[:, i]) for i in range(3)], 1)
    t = np.gradient(q, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-9
    a = np.cross(t, [0.31, 0.2, 0.93])
    a /= np.linalg.norm(a, axis=1, keepdims=True) + 1e-9
    b = np.cross(t, a)
    out = []
    for i in range(strands_):
        w = s * f / (r * 10) * 2 + i * TAU / strands_
        out.append(tube(q + (a * np.cos(w)[:, None] + b * np.sin(w)[:, None]) * r * 0.48, r * 0.58, m))
    return U(*out)


def ringrope(m, y, tilt=0.0, at=0.16, r=0.05, n=26, soft=0.10, a0=0, seed=0):
    base = torso(m, soft)
    p = ringpts(base, at, y, n, 0, 360, tilt=lambda a: tilt * np.sin(a) + 0.012 * np.sin(5 * a + seed))
    return coil(p, r, closed=True, n=3)


def hung(m, items, base_at=0.17, y=WAIST - 0.12, soft=0.09, name="trinkets", tris=300):
    """small things tied to the belt: (angle, shape modelled hanging from the origin along -Y with +Z outward)"""
    base = torso(m, soft)
    out = []
    for a, s in items:
        q = ringpts(base, base_at, y, 1, a, a)[0]
        n = np.array([math.sin(math.radians(a)), 0, -math.cos(math.radians(a))])
        out.append(s.at(look(q, n)))
    x = 1.3 * m.bulk
    return Part(name, U(*out), ((-x, y - 1.3, -1.35), (x, y + 0.2, 1.25)), tris, skirt_skin(m, y, y - 1.3, 0.55), step=0.0125, size=1.1)
