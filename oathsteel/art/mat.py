"""What everything is made of. Each recipe gets the points of the texture and returns colour, roughness, metalness
and a fine height in studs."""
from kit import *

GOLDEN = np.array([226, 176, 74]) / 255.0


class Tape:
    """The recipes ask for the same noise again for every palette. The first run is recorded, the others read it back"""

    def __init__(self):
        self.list, self.at, self.mode = [], 0, None

    def wrap(self, fn):
        def run(*a, **k):
            if self.mode == "read":
                self.at += 1
                return self.list[self.at - 1]
            r = fn(*a, **k)
            if self.mode == "write":
                self.list.append(r)
            return r
        return run

    def start(self, mode):
        self.at, self.mode = 0, mode
        if mode != "read":
            self.list = []


TAPE = Tape()
noise, cells, locks = TAPE.wrap(noise), TAPE.wrap(cells), TAPE.wrap(locks)


def lin(c):
    return (np.asarray(c, float) / 255.0) ** 2.2


class Ctx:
    """P: points in the part's own space, W: in body space, n: normal, edge: 0..1 on worn edges, cav: 0..1 in corners, ao: 0..1 open"""

    def __init__(self, **k):
        self.__dict__.update(k)

    def take(self, i):
        c = Ctx()
        for k, v in self.__dict__.items():
            c.__dict__[k] = v[i] if isinstance(v, np.ndarray) and len(v) == self.N else v
        c.N = int(i.sum())
        return c


def col(c, N):
    return np.repeat(np.asarray(c, float)[None], N, 0)


def mixc(a, b, t):
    t = np.clip(t, 0, 1)[:, None]
    return a * (1 - t) + b * t


def scratches(P, seed=0, dens=1.0):
    """thin random lines"""
    out = np.zeros(len(P))
    if FINE["on"]:  # each line is as thin as the picture allows and fades at both ends
        for i, (a, b, c) in enumerate([(20, 40, 10), (-35, 10, 60), (70, -20, 25), (10, 80, -50), (45, 15, 75), (-60, 50, -15)]):
            Q = P @ euler(a, b, c)
            w, w2 = (noise(np.stack([Q[:, 0] * 2.1 + i * 9, (Q[:, 1] + o) * 34, Q[:, 2] * 2.1], 1), 1.0, seed + i) for o in (0, 0.002))
            far = np.abs(w) / np.maximum(np.abs(w2 - w) / 0.002, 9.0)
            g = noise(Q * np.array([3.3, 9.0, 3.3], F), 1.0, seed + 31 + i)
            out = np.maximum(out, step(0.0050, 0.0012, far) * step(0.34 / dens, 0.72 / dens, g))
        return out
    for i, (a, b, c) in enumerate([(20, 40, 10), (-35, 10, 60), (70, -20, 25), (10, 80, -50)]):
        R = euler(a, b, c)
        Q = P @ R
        w = noise(np.stack([Q[:, 0] * 3.1, Q[:, 1] * 60, Q[:, 2] * 3.1], 1), 1.0, seed + i)
        g = noise(Q * 2.2, 1.0, seed + 31 + i)
        out = np.maximum(out, step(0.80, 0.93, np.abs(w)) * step(0.25 / dens, 0.6 / dens, g))
    return out


def flatwise(c):
    """two coordinates along the surface: those of a sheet of cloth, or the plane that faces the surface most"""
    P, n = c.P, np.abs(c.n)
    ax = np.argmax(n * [1, 0.7, 1], 1)
    a = np.where(ax == 0, P[:, 2], P[:, 0])
    b = np.where(ax == 1, P[:, 2], P[:, 1])
    if c.uv is not None and hasattr(c, "sheet"):
        a, b = np.where(c.sheet, c.uv[:, 0], a), np.where(c.sheet, c.uv[:, 1], b)
    return a, b


def ornament(a, b, kind):
    """a small engraved pattern that repeats once in every unit, 0 to 1; one kind for each people"""
    x, y = saw(a) - 0.5, saw(b) - 0.5
    line = lambda d, w=0.055: step(w, w * 0.35, np.abs(d))
    if kind == "Rime":  # two bands that cross over and under
        u, v = 0.27 * np.sin(a * math.tau), -0.27 * np.sin(a * math.tau)
        over = np.cos(a * math.tau) > 0
        p, q = line(y - u, 0.10), line(y - v, 0.10)
        return np.where(over, np.maximum(p, q * (np.abs(y - u) > 0.15)), np.maximum(q, p * (np.abs(y - v) > 0.15)))
    if kind == "Lantern":  # waves like scales
        out = 0
        for k, (cx, cy) in enumerate(((0, -0.5), (-0.5, 0), (0.5, 0), (0, 0.5))):
            r = np.hypot(x - cx, (y - cy) * 1.0)
            ring = np.maximum(line(r - 0.48), np.maximum(line(r - 0.32), line(r - 0.16)))
            out = np.where(r < 0.52, ring, out)
        return out
    if kind == "Jade":  # a key pattern
        u, v = np.abs(x), np.abs(y)
        m = np.maximum(u, v)
        g = np.maximum(line(m - 0.42), line(m - 0.18))
        cut = (x > 0) & (np.abs(y) < 0.10) & (m > 0.30)
        return np.where(cut, line(y - 0.0, 0.05), np.maximum(g, line(x - 0.0, 0.05) * (v > 0.18) * (y < 0) * (v < 0.42)))
    if kind == "Tide":  # stars with eight points
        r, t = np.hypot(x, y), np.arctan2(y, x)
        star = 0.30 + 0.09 * np.abs(((t / math.tau * 8) % 1) - 0.5) * 2
        return np.maximum(line(r - star), np.maximum(line(r - 0.13), line(np.abs(x) + np.abs(y) - 0.62, 0.05)))
    q = np.stack([a * 2.3, b * 2.3, a * 0], 1)  # Crown: vines
    v = noise(q, 1, 3) + 0.5 * noise(q * 2.1, 1, 7)
    return step(0.17, 0.05, np.abs(v))


PEOPLE = dict(zip("Bellwarden Candlebearer Portcullis Quillon Floebreaker Sealhunter Runewife Harpooner EmberLantern PaperCrane IronJailer GaleReaper Wukong Nezha IronFan BullKing Saltcrow SamoomFaris NightJasmine Anchorman".split(), [f for f in ("Crown", "Rime", "Lantern", "Jade", "Tide") for _ in range(4)]))


def engraved(c, base, seed, rough, dark):
    """rims and fittings: fine metal with the pattern of the people cut into it, dark in the cuts"""
    k, r, m, h = metalwork(c, base, 0.6, seed, rough, dark)
    if not FINE["on"]:
        return k, r, m, h
    a, b = flatwise(c)
    o = ornament(a / 0.085, b / 0.085, PEOPLE.get(getattr(c, "hero", ""), "Crown")) * (1 - 0.7 * c.edge)
    k = mixc(k, k * 0.24, o * 0.85)
    return k, np.clip(r + 0.25 * o, 0, 1), m * (1 - 0.35 * o), h - 0.0042 * o


def metalwork(c, base, wear=1.0, seed=0, rough=0.34, dark=0.30, hammer=0.0014):
    P, N = c.P, c.N
    n1, n2, n3 = noise(P * 1.6, 1, seed, 3), noise(P * 7, 1, seed + 5, 2), noise(P * 26, 1, seed + 9, 2)
    s = scratches(P, seed) * wear
    grime = np.clip(c.cav * 1.25 + 0.55 * step(0.1, 0.75, n1) * (1 - c.edge) + 0.18 * n2, 0, 1)
    k = col(base, N) * (1 + 0.10 * n1 + 0.06 * n2)[:, None]
    k = mixc(k, k * dark + 0.012 * np.array([1.0, 0.75, 0.5]), grime * 0.72)
    bright = np.clip(c.edge * (0.75 + 0.5 * n3) + 0.55 * s, 0, 1)
    k = mixc(k, np.minimum(k * 1.55 + 0.10, 1.0), bright * 0.75)
    r = rough + 0.10 * n1 + 0.08 * n2 + 0.38 * grime - 0.12 * bright
    d = cells(P * np.array([1, 1, 1], F), 9.0, seed + 3)[:, 0]
    h = 0.0035 * n1 + hammer * (d - 0.5) * 2 - 0.0016 * s + 0.0007 * n3
    m = 1.0 - 0.45 * grime
    if FINE["on"]:
        hair = scratches(P * F(2.7), seed + 60, 1.3) * wear  # hairlines
        pit = cells(P, 46.0, seed + 70)
        pits = step(0.30, 0.10, pit[:, 0]) * (pit[:, 2] > 0.62) * step(-0.2, 0.5, n1 + 0.4 * n2)
        dent = cells(P, 3.4, seed + 71)[:, 0]
        k = mixc(k, np.minimum(k * 1.5 + 0.06, 1), hair * 0.40)
        k = mixc(k, k * 0.30 + 0.02 * np.array([1.0, 0.5, 0.25]), pits * 0.75)
        # brown bloom where water stands
        rust = step(0.35, 0.95, c.cav + 0.45 * n1 + 0.25 * n3) * wear * 0.55
        k = mixc(k, lin([104, 62, 36]) * (0.7 + 0.5 * n3)[:, None] + 0 * k, rust * 0.55)
        r = r + 0.10 * n3 * 0.6 + 0.22 * pits + 0.30 * rust - 0.05 * hair
        m = m * (1 - 0.55 * rust) * (1 - 0.3 * pits)
        h = h - 0.0010 * hair - 0.0022 * pits + 0.0040 * (dent - 0.45) * step(-0.1, 0.6, n1)
    return k, np.clip(r, 0.16, 0.95), np.clip(m, 0, 1), h


def weave(c, scale=0.024):
    """threads over and under, in the plane that faces the surface most"""
    P, n = c.P, np.abs(c.n)
    if FINE["on"]:
        a, b = flatwise(c)
    elif c.uv is not None:
        a, b = c.uv[:, 0], c.uv[:, 1]
    else:
        ax = np.argmax(n * [1, 0.7, 1], 1)
        a = np.where(ax == 0, P[:, 2], P[:, 0])
        b = np.where(ax == 1, P[:, 2], P[:, 1])
    if FINE["on"]:
        a, b = a / scale, b / scale
        i, j = np.floor(a), np.floor(b)
        u, v = a - i - 0.5, b - j - 0.5
        up = ((i + j) % 2) * 2 - 1.0  # which of the two threads is on top here
        warp = np.sqrt(np.maximum(1 - (2.1 * u) ** 2, 0)) * (0.5 + 0.5 * up * np.cos(v * math.pi))
        weft = np.sqrt(np.maximum(1 - (2.1 * v) ** 2, 0)) * (0.5 - 0.5 * up * np.cos(u * math.pi))
        return np.maximum(warp, weft)
    a, b = a / scale * math.pi, b / scale * math.pi
    s = np.sin(a) * np.sin(b)
    return np.where(s > 0, np.abs(np.sin(a)), np.abs(np.sin(b)))


def fabric(c, base, seed=0, rough=0.88, heavy=1.0, sheen=0.0, rich=0.0):
    P, N = c.P, c.N
    fine = FINE["on"]
    n1, n2, n3 = noise(P * 1.3, 1, seed, 3), noise(P * 9, 1, seed + 5, 2), noise(P * 40, 1, seed + 9)
    w = weave(c, 0.030) if fine else weave(c)
    k = col(base, N) * (1 + 0.10 * n1 + 0.07 * n2 + 0.05 * n3 + 0.10 * (w - 0.6) * heavy)[:, None]
    woven, h = 0, 0
    if fine:
        fuzz = noise(P * 95, 1, seed + 12)
        k = k * (1 + 0.08 * (w - 0.6) * heavy + 0.10 * fuzz)[:, None]
        if hasattr(c, "sheet"):  # hanging cloth: folds that run down, sun and rain, and a pattern woven into the good ones
            a, b = flatwise(c)
            run = lambda x, y, i: noise(np.stack([a * x, b * y, np.full(N, seed * 3.1 + i)], 1).astype(F), 1, seed + 30 + i, 2)
            f1 = run(2.3, 0.26, 0)
            f2 = noise(np.stack([a * 6.4 + 0.8 * f1, b * 0.55, np.full(N, seed + 3.0)], 1).astype(F), 1, seed + 33, 2)
            f3 = np.abs(noise(np.stack([a * 1.7 + b * 1.1, b * 2.6 - a * 0.8, np.full(N, seed + 7.0)], 1).astype(F), 1, seed + 35, 2))
            crease = step(0.30, 0.0, f3) ** 2 * step(0.0, 0.6, n1 + 0.2)
            wet = step(0.15, 0.75, run(0.9, 0.7, 4) + 0.35 * n2)
            k = k * (1 + c.sheet * (0.32 * f1 + 0.20 * f2 - 0.07 * crease - 0.18 * wet))[:, None]
            h = c.sheet * (0.042 * f1 + 0.0135 * f2 - 0.0060 * crease)
            if rich:
                woven = damask(a, b, PEOPLE.get(getattr(c, "hero", ""), "Crown")) * c.sheet * rich
                k = k * (1 - 0.30 * woven)[:, None]
    k = mixc(k, k * 0.42, c.cav * 0.8)
    grey = k.mean(1, keepdims=True)
    k = mixc(k, (k * 0.72 + grey * 0.28) * 1.35 + 0.012, c.edge * (0.45 + 0.3 * n2))
    # mud climbs from the ground
    mud = step(1.0, 0.1, c.W[:, 1] + 0.25 * n1 + 0.10 * n2) * 0.62
    if fine:  # and dust higher still, in streaks
        mud = np.maximum(mud, step(2.5, 0.7, c.W[:, 1] + 0.55 * n1 + 0.25 * noise(P * np.array([7, 1.2, 7], F), 1, seed + 40, 2)) * 0.34)
    k = mixc(k, lin([74, 60, 46]) * (0.8 + 0.3 * n2)[:, None], mud)
    r = rough + 0.05 * n1 - sheen * (1 - c.cav) + 0.06 * mud - 0.16 * woven
    h = h + 0.0022 * (w - 0.5) * heavy + 0.0016 * n2
    if fine:
        h = h + 0.0009 * fuzz + 0.0012 * woven
    return k, np.clip(r, 0.3, 1), np.zeros(N), h


def damask(a, b, kind):
    """a large figure in rows, every second row shifted, 0 to 1"""
    s = 0.46
    row = np.floor(b / s)
    x, y = (saw(a / s + 0.5 * (row % 2)) - 0.5) * 2, (saw(b / s) - 0.5) * 2
    r, t = np.hypot(x, y), np.arctan2(y, x)
    f = lambda d, w=0.05: step(w, -w, d)
    if kind == "Crown":  # a bell flower
        return np.maximum(f(r - 0.42 - 0.20 * np.cos(4 * t)) * (1 - f(r - 0.16)), f(np.abs(r - 0.86) - 0.035) * (np.abs(np.sin(2 * t)) < 0.8))
    if kind == "Rime":  # a cross of knots
        return np.maximum(f(np.abs(np.abs(x) + np.abs(y) - 0.62) - 0.07), f(np.minimum(np.abs(x), np.abs(y)) - 0.05) * (r < 0.45))
    if kind == "Lantern":  # a paper lantern
        body = f(np.hypot(x * 1.25, y) - 0.52)
        return np.maximum(body * (np.abs(np.sin(y * 9)) > 0.35), f(np.maximum(np.abs(x) - 0.16, np.abs(np.abs(y) - 0.60) - 0.05)))
    if kind == "Jade":  # clouds that curl
        c1 = np.abs(np.hypot(x + 0.22, y) - 0.26) - 0.05
        c2 = np.abs(np.hypot(x - 0.26, y - 0.10) - 0.20) - 0.05
        return np.maximum(f(np.minimum(c1, c2)), f(np.maximum(np.abs(y + 0.36) - 0.05, np.abs(x) - 0.62)))
    star = f(r - 0.36 - 0.16 * np.abs(((t / math.tau * 8) % 1) - 0.5) * 2)  # Tide: a star with a ring
    return np.maximum(star * (1 - f(r - 0.15)), f(np.abs(r - 0.74) - 0.035))


def leather(c, base, seed=0, rough=0.52):
    P, N = c.P, c.N
    n1, n2 = noise(P * 2.1, 1, seed, 3), noise(P * 12, 1, seed + 5, 2)
    g = cells(P, 34.0, seed)
    crack = step(0.02, 0.16, g[:, 1] - g[:, 0])
    k = col(base, N) * (1 + 0.16 * n1 + 0.08 * n2)[:, None] * (0.80 + 0.20 * crack)[:, None]
    k = mixc(k, k * 0.35, c.cav * 0.85)
    k = mixc(k, k * 1.7 + 0.02 * np.array([1, 0.7, 0.45]), c.edge * (0.7 + 0.4 * n2) * 0.8)
    r = rough + 0.12 * n1 + 0.18 * c.cav + 0.10 * (1 - crack) - 0.08 * c.edge
    h = 0.0028 * (crack - 1) + 0.002 * n1
    if FINE["on"]:
        f = cells(P, 105.0, seed + 4)
        pore = step(0.02, 0.22, f[:, 1] - f[:, 0])
        fold = np.abs(noise(P * np.array([9, 3.5, 9], F) + 0.4 * n2[:, None], 1, seed + 8, 2))
        crease = step(0.10, 0.02, fold) * step(-0.1, 0.5, n1)
        cut = scratches(P, seed + 9, 1.0)
        k = k * (0.86 + 0.14 * pore)[:, None]
        k = mixc(k, k * 0.45, crease * 0.6)
        k = mixc(k, k * 1.8 + 0.02 * np.array([1, 0.75, 0.5]), cut * 0.5)
        r = r + 0.10 * (1 - pore) + 0.12 * crease - 0.10 * step(0.2, 0.8, n1)
        h = h + 0.0011 * (pore - 1) - 0.0030 * crease - 0.0012 * cut
    return k, np.clip(r, 0.25, 1), np.zeros(N), h


def rings(c):
    """riveted mail: rows of rings, every second row shifted"""
    P, n = c.P, np.abs(c.n)
    s = 0.062
    a = np.where(n[:, 0] > n[:, 2], P[:, 2], P[:, 0])
    # on the body the rows run around it
    b = np.where(n[:, 1] > 0.8, P[:, 2] if False else P[:, 1] + P[:, 2] * (n[:, 1] > 0.8), P[:, 1])
    row = np.floor(b / (s * 0.5))
    x = saw(a / s + 0.5 * (row % 2)) - 0.5
    y = saw(b / (s * 0.5)) - 0.5
    d1 = np.abs(np.hypot(x * 1.0, y * 0.55 + 0.12) - 0.36)
    d2 = np.abs(np.hypot(np.abs(x) - 0.5, y * 0.55 - 0.12) - 0.36)
    return 1 - np.clip(np.minimum(d1, d2) / 0.15, 0, 1)


def mail(c, base, seed=0):
    q = rings(c)
    k, r, m, h = metalwork(c, base, 0.3, seed, 0.40)
    k = k * (0.10 + 0.95 * q)[:, None]
    return k, np.clip(r + 0.3 * (1 - q), 0, 1), 0.35 + 0.6 * q, 0.009 * q


def skin(c, tone, seed=0, stubble=0.0):
    P, N = c.P, c.N
    n1, n2, n3 = noise(P * 3, 1, seed, 3), noise(P * 14, 1, seed + 4, 2), noise(P * 60, 1, seed + 7)
    k = col(tone, N) * (1 + 0.07 * n1 + 0.05 * n2 + 0.03 * n3)[:, None]
    red = lin([188, 88, 70])
    k = mixc(k, k * 0.6 + red * 0.4 * tone.mean() * 2.2, np.clip(0.28 * step(0.1, 0.7, n1) + 0.30 * c.edge + c.blush, 0, 0.6))
    k = mixc(k, k * np.array([0.36, 0.24, 0.20]), c.cav * 0.75)
    r, h = 0.50 + 0.08 * n1 + 0.16 * c.cav, 0.0010 * n2 + 0.0006 * n3
    if FINE["on"]:
        p = cells(P, 92.0, seed + 3)
        pore = step(0.04, 0.30, p[:, 0])
        f = cells(P, 26.0, seed + 5)
        freckle = step(0.24, 0.10, f[:, 0]) * (f[:, 2] > 0.72) * step(0.0, 0.5, n1 + 0.2)
        k = k * (0.93 + 0.07 * pore)[:, None]
        k = mixc(k, k * np.array([0.72, 0.52, 0.42]), freckle * 0.45)
        r = r + 0.06 * (1 - pore) - 0.05 * c.edge
        h = h - 0.0007 * (1 - pore)
    return k, np.clip(r, 0.3, 1), np.zeros(N), h


def pelt(c, base, seed=0, s=0.066, long=5.2, wild=0.55, amp=0.013, rough=0.86, tip=1.7, root=0.40, vary=0.34):
    """fur and hair in locks that lie over each other: dark at the root, light at the tip, with single hairs"""
    P, N = c.P, c.N
    q = locks(P, c.flow, c.lie, s, long, wild, seed + 21)
    t, a, who, on = q[:, 0], q[:, 1], q[:, 2], q[:, 3]
    line = np.stack([a * 4.2 + who * 61, t * 0.9 + who * 17, who * 97], 1).astype(F)
    fine = noise(line, 1, seed, 1)
    finer = noise(line * np.array([2.7, 1.6, 1], F), 1, seed + 2, 1)
    big = noise(P * 2.2, 1, seed + 5, 2)
    lit = root + (1.12 - root) * t ** 0.8
    k = col(base, N) * np.clip(lit * (1 + 0.34 * fine + 0.24 * finer) * (1 + vary * 2 * (who - 0.5) + 0.16 * big), 0.05, 2.4)[:, None]
    k = k * (1 - 0.30 * np.abs(a) ** 3)[:, None]
    k = mixc(k, np.minimum(k * tip + 0.012, 1), step(0.55, 1.0, t) * (0.40 + 0.35 * finer))
    k = mixc(k, col(base, N) * root * 0.6, 1 - on)
    k = mixc(k, k * 0.30, c.cav * 0.6)
    h = amp * on * (0.55 * t + 0.42 * (1 - a * a) + 0.26 * fine + 0.14 * finer) * step(1.0, 0.86, t)
    return k, np.clip(rough - 0.12 * t - 0.08 * fine + 0.2 * c.cav, 0.3, 1), np.zeros(N), h


def strands(c, base, seed=0, long=0.09, thick=1.0, rough=0.62, amp=0.010, tip=1.5):
    """hair and fur: fine lines that follow the flow"""
    P, N = c.P, c.N
    f = c.flow
    q = P + 0.045 * np.stack([noise(P * 5, 1, seed + 1), noise(P * 5, 1, seed + 2), noise(P * 5, 1, seed + 3)], 1)
    along = (q * f).sum(1)
    across = q - f * along[:, None]
    Q = across * (34 / thick) + f * (along * 34 / thick * long)[:, None]
    n = noise(Q, 1.0, seed, 2)
    m = noise(across * 9 + f * (along * 1.6)[:, None], 1.0, seed + 8, 2)
    k = col(base, N) * np.clip(0.80 + 0.42 * n + 0.34 * m, 0.16, 2.2)[:, None]
    k = mixc(k, k * 0.28, c.cav * 0.85)
    k = mixc(k, np.minimum(k * tip + 0.015, 1), c.edge * 0.6)
    return k, np.clip(rough - 0.10 * n + 0.2 * c.cav, 0.3, 1), np.zeros(N), amp * (0.6 * n + 0.5 * m)


def wood(c, base, seed=0, rough=0.55):
    P, N = c.P, c.N
    Q = P * np.array([11, 0.9, 11], F)
    n1 = noise(Q + 0.6 * noise(P * 2, 1, seed + 2)[:, None], 1, seed, 3)
    ring = 0.5 + 0.5 * np.sin(n1 * 9 + P[:, 0] * 14)
    k = col(base, N) * (0.62 + 0.55 * ring + 0.10 * noise(P * 3, 1, seed + 4))[:, None]
    k = mixc(k, k * 0.35, c.cav * 0.85)
    k = mixc(k, k * 1.35 + 0.02, c.edge * 0.6)
    h = 0.0034 * ring
    if FINE["on"]:
        fibre = noise(P * np.array([70, 3.2, 70], F), 1, seed + 6, 2)
        crack = step(0.05, 0.012, np.abs(noise(P * np.array([13, 0.75, 13], F), 1, seed + 7))) * step(0.0, 0.5, noise(P * 1.7, 1, seed + 9))
        k = k * (1 + 0.24 * fibre)[:, None]
        k = mixc(k, k * 0.28, crack * 0.8)
        h = h + 0.0016 * fibre - 0.0045 * crack
    return k, np.clip(rough + 0.10 * (1 - ring) + 0.15 * c.cav, 0.3, 1), np.zeros(N), h


def bone(c, base=(214, 200, 170), seed=0, lines=True):
    P, N = c.P, c.N
    n1, n2 = noise(P * 2.4, 1, seed, 3), noise(P * np.array([26, 3, 26], F), 1, seed + 5, 2)
    k = col(lin(base), N) * (1 + 0.10 * n1 + 0.12 * n2)[:, None]
    k = mixc(k, lin([82, 58, 36]) * 0.8 + 0 * k, np.clip(c.cav * 0.95 + 0.25 * step(0.35, 0.8, n1), 0, 0.92))
    k = mixc(k, np.minimum(k * 1.25 + 0.03, 1), c.edge * 0.5)
    return k, np.clip(0.52 + 0.12 * n1 + 0.2 * c.cav, 0.25, 1), np.zeros(N), 0.0024 * n2 + 0.002 * n1


def flat(c, base, rough=0.6, metal=0.0, seed=0, amp=0.001, dark=0.4):
    n1, n2 = noise(c.P * 3, 1, seed, 3), noise(c.P * 16, 1, seed + 3, 2)
    k = col(base, c.N) * (1 + 0.10 * n1 + 0.06 * n2)[:, None]
    k = mixc(k, k * dark, c.cav * 0.8)
    k = mixc(k, np.minimum(k * 1.3 + 0.02, 1), c.edge * 0.5)
    return k, np.clip(rough + 0.08 * n1, 0.1, 1), np.full(c.N, metal), amp * (n1 + n2)


def rope(c, base=(168, 138, 92), seed=0):
    k, r, m, h = strands(c, lin(base), seed, 0.25, 1.4, 0.85, 0.006, 1.3)
    return k, r, m, h


def cook(c, mat, pal, look, seed=0):
    """fills the four maps for all points; pal = palette of one skin (cloth, cloth2, metal, trim, leather as linear colours)"""
    N = c.N
    K, R, M, H = np.zeros((N, 3)), np.ones(N), np.zeros(N), np.zeros(N)
    tone, hair, glow = lin(look.get("skin", (210, 166, 136))), lin(look.get("hair", (60, 44, 34))), lin(look.get("glow", (255, 170, 80)))
    fur = lin(look.get("fur", (118, 98, 78)))
    rec = {
        STEEL: lambda q: metalwork(q, pal["metal"], 1.0, 11),
        BLADE: lambda q: metalwork(q, lin([196, 200, 208]), 1.3, 17, 0.26, 0.42, 0.0004),
        TRIM: lambda q: engraved(q, pal["trim"], 23, 0.30, 0.26),
        SCALE: lambda q: metalwork(q, pal["metal"], 0.8, 41, 0.38, 0.22),
        DARK: lambda q: metalwork(q, lin([58, 56, 58]), 0.8, 29, 0.48, 0.4),
        MAIL: lambda q: mail(q, pal["metal"], 13),
        CLOTH: lambda q: fabric(q, pal["cloth"], 3, rich=1.0),
        CLOTH2: lambda q: fabric(q, pal["cloth2"], 7, rich=0.8),
        QUILT: lambda q: fabric(q, pal["cloth"], 9, 0.92, 0.7),
        LEATHER: lambda q: leather(q, pal["leather"], 5),
        SKIN: lambda q: skin(q, tone, 2),
        LIP: lambda q: skin(q, tone * np.array([0.82, 0.48, 0.46]), 2),
        BROW: lambda q: strands(q, hair * 0.55 + tone * 0.06, 4, 0.2, 0.7),
        HAIR: lambda q: pelt(q, hair, 4, 0.044, 8.5, 0.30, 0.008, 0.60, 1.5, 0.48, 0.24) if FINE["on"] else strands(q, hair, 4),
        FUR: lambda q: pelt(q, fur, 6) if FINE["on"] else strands(q, fur, 6, 0.12, 1.5, 0.9, 0.016, 1.9),
        WOOD: lambda q: wood(q, lin(look.get("wood", (104, 70, 44))), 8),
        BONE: lambda q: bone(q, look.get("bone", (214, 200, 170)), 9),
        HORN: lambda q: bone(q, look.get("horn", (96, 78, 62)), 10),
        ROPE: lambda q: rope(q, (168, 138, 92), 12),
        LACE: lambda q: strands(q, pal["cloth2"], 14, 0.3, 1.0, 0.8, 0.004, 1.2),
        PAPER: lambda q: flat(q, lin(look.get("paper", (232, 224, 206))), 0.75, 0, 15, 0.0012, 0.6),
        ICE: lambda q: flat(q, lin([150, 200, 222]), 0.16, 0.1, 16, 0.004, 0.6),
        FEATHER: lambda q: strands(q, lin(look.get("feather", (60, 60, 68))), 18, 0.14, 0.9, 0.6, 0.005, 1.4),
        STRAW: lambda q: strands(q, lin([186, 154, 96]), 19, 0.10, 1.6, 0.85, 0.007, 1.2),
        WAX: lambda q: flat(q, lin([232, 218, 186]), 0.42, 0, 20, 0.002, 0.7),
        VOID: lambda q: flat(q, lin([14, 13, 14]), 0.95, 0, 21, 0, 0.6),
        GLOW: lambda q: flat(q, np.minimum(glow * 1.3, 1), 0.5, 0, 22, 0, 0.9),
    }
    for m in np.unique(mat):
        i = mat == m
        if m == EYE:
            K[i], R[i], M[i], H[i] = c.eye[i], 0.12, 0, 0
            continue
        K[i], R[i], M[i], H[i] = rec[int(m)](c.take(i))
    return np.clip(K, 0, 1), R, M, H


def dyed(c, mat):
    """0 to 1: how much a dye may colour each point. Mud and worn threads keep their own colour"""
    on = np.isin(mat, (CLOTH, QUILT))
    n1, n2 = noise(c.W * F(1.3), 1, 3, 3), noise(c.W * F(9), 1, 8, 2)
    mud = step(1.0, 0.1, c.W[:, 1] + 0.25 * n1 + 0.10 * n2) * 0.62
    return np.where(on, 1 - mud, 0.0)
