"""The twenty heroes: who wears what."""
from kit import *
from plates import *
from cloth import *
from garments import *
import heads as H
import weapons as W
from build import Hero


def P5(cloth, cloth2, metal, trim, leather):
    return dict(cloth=cloth, cloth2=cloth2, metal=metal, trim=trim, leather=leather)


STEELC, DARKC, BLACKC, BRASS, GOLD, BROWN = (176, 178, 184), (98, 100, 108), (60, 60, 66), (178, 138, 72), (226, 176, 74), (84, 58, 40)
PALE, FAIR, TAN, OLIVE = (226, 190, 166), (210, 166, 136), (182, 134, 98), (164, 118, 84)


def union(parts):
    """all solid parts of a hero as one shape, for cloth to lie on"""
    lists = [(quicken(p.solid, *p.where) if p.local is None else p.solid, p.twin, np.asarray(p.where[0], F) - 0.25, np.asarray(p.where[1], F) + 0.25) for p in parts if p.solid is not None and p.local is None]

    def f(P):
        d = np.full(len(P), 0.6, F)
        Q = P * np.array([-1, 1, 1], F)
        for s, twin, lo, hi in lists:
            for R in ((P, Q) if twin else (P,)):
                w = np.flatnonzero(((R > lo) & (R < hi)).all(1))
                if len(w):
                    d[w] = np.minimum(d[w], s(R[w]))
        return d
    return S(f)


def body_of(parts, *skip):
    return solid_grid(union([p for p in parts if p.name not in ("helm", "crown", "antlers", "plume", "feather", "cage", "horns", "pheasant", "cranes", "phoenix", "face") + skip]))


def chainpath(q, r=0.055, w=0.017, m=STEEL):
    """links along points"""
    q = np.asarray(q, float)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    n = max(2, int(L[-1] / (r * 1.75)))
    s = (np.arange(n) + 0.5) / n * L[-1]
    p = np.stack([np.interp(s, L, q[:, i]) for i in range(3)], 1)
    t = np.gradient(p, axis=0)
    out = []
    for i in range(n):
        d = t[i] / (np.linalg.norm(t[i]) + 1e-9)
        o = np.cross(d, [0.0, 0.12, 1.0])
        o /= np.linalg.norm(o) + 1e-9
        o2 = np.cross(d, o)
        z = (o + o2) if i % 2 else (o - o2)
        M = look(p[i], z / np.linalg.norm(z), d)
        out.append(torus(r * 0.72, w, m).rot(90, 0, 0).scale(0.86, 1.28, 1).at(M))
    return U(*out)


def around(m, y, tilt=0.0, at=0.17, n=40, a0=0, a1=360, soft=0.10):
    return ringpts(torso(m, soft), at, y, n, a0, a1, tilt=lambda a: tilt * np.sin(a))


def diagonal(m, side=1, at=0.16, n=60, high=0.24, low=-0.02, soft=0.10):
    """points of a loop from one shoulder to the other hip"""
    base = m.field("trunk", soft)
    A, C = np.array([side * 0.36 * m.bulk, SHY + high]), np.array([-side * 0.66 * m.bulk, WAIST + low])
    out = []
    for z in (-1, 1):
        u = np.linspace(0, 1, n // 2)
        p = A + (C - A) * u[:, None]
        o = np.stack([p[:, 0], p[:, 1], np.full(len(p), 1.8 * z)], 1)
        h = hit(S(lambda P: base(P)), o, np.tile([[0, 0, -z]], (len(p), 1)), 1.8, at)
        out.append(h if z < 0 else h[::-1])
    q = np.concatenate(out)
    return q


def necklace(m, items, at=0.10, r=0.34, drop=0.42, m_=ROPE, thick=0.012, name="necklace", tris=360):
    """a string of small things on the chest"""
    base = torso(m, 0.09)
    t = np.linspace(-1, 1, 25)
    q = np.stack([t * r, NECK - 0.02 - drop * (1 - t ** 2), np.full(25, -1.7)], 1)
    p = hit(base, q, np.tile([[0, 0, 1]], (25, 1)), 1.7, at)
    out = [tube(p, thick, m_)]
    for i, s in enumerate(items):
        u = (i + 0.5) / len(items) * 1.5 - 0.75
        j = int((u + 1) / 2 * 24)
        out.append(s.at(look(p[j], np.array([p[j][0] * 0.4, 0.1, -1.0]))))
    return Part(name, U(*out), ((-0.62, NECK - drop - 0.42, -1.15), (0.62, NECK + 0.14, 0.1)), tris, "Chest", step=0.0115, size=1.2)


def tooth(L=0.13, r=0.028, m=BONE):
    return tube([(0, 0.0, 0.02), (0, -L * 0.55, 0.035), (0, -L, 0.015)], [r * 0.8, r, 0.004], m)


def runestone(k=1.0):
    return U(egg(0.055 * k, 0.075 * k, 0.022 * k, BONE).move(0, -0.08 * k, 0.02), tube([(0, -0.045 * k, 0.045 * k), (0, -0.115 * k, 0.045 * k)], 0.008 * k, GLOW), tube([(0, -0.06 * k, 0.045 * k), (0.022 * k, -0.08 * k, 0.045 * k), (0, -0.09 * k, 0.045 * k)], 0.007 * k, GLOW))


def keyring(n=4, r=0.10, m=TRIM):
    out = [torus(r, 0.013, STEEL).rot(90, 0, 0).move(0, -r, 0.03)]
    for i in range(n):
        a = math.radians(-34 + 68 * i / max(1, n - 1))
        k = U(tube([(0, 0, 0), (0, -0.26, 0)], 0.013, m), torus(0.034, 0.011, m).rot(90, 0, 0).move(0, 0.03, 0), box(0.034, 0.012, 0.010, 0.003, m).move(0.034, -0.235, 0), box(0.026, 0.010, 0.010, 0.003, m).move(0.026, -0.195, 0))
        out.append(k.rot(0, 0, math.degrees(a)).move(math.sin(a) * r, -r - math.cos(a) * r, 0.045 + 0.012 * i))
    return U(*out)


def book(w=0.13, h=0.17, t=0.05):
    return U(box(w, h, t, 0.012, LEATHER), box(w - 0.012, h - 0.016, t - 0.014, 0.004, PAPER).move(0.018, 0, 0), *[box(0.024, 0.024, t + 0.008, 0.006, TRIM).move(sx * (w - 0.02), sy * (h - 0.02), 0) for sx in (1, -1) for sy in (1, -1)], box(w * 0.36, 0.014, t + 0.010, 0.004, TRIM), box(0.014, h * 0.42, t + 0.010, 0.004, TRIM).move(0, 0.0, 0), box(0.02, 0.10, 0.012, 0.004, LEATHER).move(0, h + 0.07, 0)).move(0, -h - 0.10, t + 0.02)


def lantern(k=1.0, paper=GLOW):
    s = spin([(0, -0.20), (0.075, -0.195), (0.115, -0.12), (0.125, 0.0), (0.115, 0.12), (0.075, 0.195), (0, 0.20)], paper).push(lambda P: 0.008 * np.cos(P[:, 1] * 120))
    ribs = [tube([(0.10 * math.cos(a), 0.20, 0.10 * math.sin(a)), (0.10 * math.cos(a), -0.20, 0.10 * math.sin(a))], 0.001, DARK) for a in ()]
    s = U(s, cyl(0.085, 0.022, 0.006, DARK).move(0, 0.205, 0), cyl(0.085, 0.022, 0.006, DARK).move(0, -0.205, 0), torus(0.05, 0.010, TRIM).rot(90, 0, 0).move(0, 0.275, 0), tube([(0, 0.32, 0), (0, 0.44, -0.02)], 0.012, ROPE), W.tassel(-0.22, 0.05, 0.20, LACE), *ribs)
    return s.scale(k).move(0, -0.46 * k, 0.14 * k)


def scabbard(m, L=2.0, r=0.060, side=-1, m_=DARK):
    p = curve([(side * 0.60 * m.bulk, WAIST + 0.10, -0.62), (side * 0.80 * m.bulk, WAIST - 0.04, 0.05), (side * 0.90 * m.bulk, WAIST - 0.30, 0.85), (side * 0.92 * m.bulk, WAIST - 0.66, 1.55)], 8, False)
    s = Map(tube(p, r, m_), lambda P: P, 1.0)
    d0 = p[1] - p[0]
    out = [s, cyl(r + 0.014, 0.03, 0.008, TRIM).at(look(p[0], d0) @ frame(rx=90)), tube([p[-2], p[-1] + (p[-1] - p[-2]) * 0.4], r + 0.010, TRIM)]
    for i in (5, 9):
        out.append(torus(r + 0.006, 0.020, LACE).at(look(p[i], p[i + 1] - p[i]) @ frame(rx=90)))
    out.append(coil([p[7] + [side * 0.05, 0, 0], p[7] + [side * 0.10, -0.20, 0.05], p[9] + [side * 0.08, -0.26, 0.0], p[10] + [side * 0.05, 0.0, 0]], 0.020, LACE))
    q = np.asarray(p)
    return Part("scabbard", U(*out), about(q, 0.36), 420, mix(Hips=1.0), step=0.0125)


def discplate(m, items, tris=700, metal=STEEL, rim=TRIM, name="mirrors", at=0.15):
    """separate breast plates: (angle, height, half width, half height, round)"""
    base = torso(m, 0.10)
    out = []
    for a, y, w, h, rnd in items:
        t = math.radians(a)
        c = ringpts(base, at, y, 1, a, a)[0]
        n = np.array([math.sin(t), 0, -math.cos(t)])
        M = look(c, n)
        loc = lambda P, M=M: (P - M[:3, 3].astype(F)) @ M[:3, :3].astype(F)

        def e(P, loc=loc, w=w, h=h, rnd=rnd):
            q = loc(P)
            if rnd:
                d = (1 - np.hypot(q[:, 0] / w, q[:, 1] / h)) * min(w, h)
            else:
                d = -(np.hypot(np.maximum(np.abs(q[:, 0]) - w + 0.07, 0), np.maximum(np.abs(q[:, 1]) - h + 0.07, 0)) - 0.07 + np.minimum(np.maximum(np.abs(q[:, 0]) - w + 0.07, np.abs(q[:, 1]) - h + 0.07), 0))
            return np.minimum(d, 0.5 - np.abs(q[:, 2]))

        def lift(P, e=e, loc=loc, w=w, h=h, rnd=rnd):
            q = loc(P)
            d = e(P)
            r = np.hypot(q[:, 0], q[:, 1])
            star = 0.012 * np.cos(np.arctan2(q[:, 1], q[:, 0]) * 8) * step(0.04, 0.10, r) * step(min(w, h) * 0.9, min(w, h) * 0.55, r)
            return 0.03 * step(0, 0.12, d) + 0.014 * bump(d - 0.055, 0.010) + star + 0.030 * bump(r, 0.055)
        s = plate(S(lambda P, lift=lift: base(P) - lift(P)), at, 0.045, [e], 0.012, 0.026, metal, rim)
        out.append(s.paint(lambda P, k, loc=loc: np.where(np.hypot(loc(P)[:, 0], loc(P)[:, 1]) < 0.055, rim, k)))
    x = 1.05 * m.bulk
    return Part(name, U(*out), ((-x, WAIST - 0.2, -1.2), (x, NECK + 0.05, 0.95)), tris, "Chest", step=0.0135)


def tiger(u, v, s):
    n = noise(np.stack([u * 9, v * 5, u * 0], 1), 1, 3, 2)
    k = np.sin((v * 7.5 + 0.55 * n + 0.8 * np.abs(np.sin(u * 14))) * math.pi * 1.0)
    return np.where(s, np.where((k > 0.62 + 0.25 * noise(np.stack([u * 20, v * 9, u * 0], 1), 1, 7)), DARK, FUR), LEATHER)


def petalskirt(m, n=9, L=0.95, w=0.27, y=WAIST - 0.12, rows=2, mat=CLOTH2, rim=TRIM, tris=900, at=0.12):
    base = torso(m, 0.10)
    out = []
    for r in range(rows):
        for i in range(n):
            a = 360 / n * (i + 0.5 * r)
            q = ringpts(base, at + 0.03 * (rows - r), y - 0.02 * r, 1, a, a)[0]
            t = math.radians(a)
            lf = leaf(L * (1 - 0.28 * (1 - r)), w, 0.016, 0.22, mat, rim, mat, 0.012)
            out.append(lf.rot(0, 0, 14).rot(0, a - 90 if False else 90 - a, 0).move(*q))
    x = 1.45 * m.bulk
    return Part("petals", U(*out), ((-x, y - L - 0.15, -1.5), (x, y + 0.12, 1.4)), tris, skirt_skin(m, y, y - L, 0.65), step=0.015)


def bare(parts):
    """without the fur over the shoulders, so that a cape can hang from under it"""
    return [p for p in parts if p.name != "mantle"]


# ================================================================ Order of the Ashen Crown
def Bellwarden():
    m = Man(muscle=0.9, weight=0.25, bulk=1.12)
    parts = [under(m, CLOTH, 0.03, 2400, mail=MAIL, legs=MAIL), cuirass(m), gorget(m), fauld(m, 3, 0.42, 640), cuisse(m), poleyn(m), greave(m), sabaton(m), rerebrace(m), couter(m), vambrace(m), gauntlet(m), spaulder(m, 4, 800, haute=0.16)]
    body = body_of(parts)
    parts += skirt(m, body, WAIST - 0.34, 1.35, 1.5, [(-62, 62), (118, 242)], edging(CLOTH, TRIM, 0.045, 0.02), 1300, flare=0.4)
    parts.append(cape(m, body, 3.45, 1.45, 1.0, edging(CLOTH, TRIM, 0.03, 0.012, CLOTH2, 0.028), 1200, seed=4))
    parts += [H.bellhelm(m)] + W.parts("bellmaul", m)
    return Hero("Bellwarden", m, dict(), [P5((58, 58, 64), (150, 116, 58), DARKC, BRASS, BROWN), P5((120, 30, 28), (220, 200, 160), STEELC, GOLD, BROWN), P5((226, 220, 204), (60, 90, 120), BLACKC, GOLD, (40, 36, 34))], parts)


def Candlebearer():
    m = Man("female", muscle=0.68, bulk=0.95)
    band_ = lambda P, n: np.where((n == CLOTH) & (np.abs(P[:, 0]) < 0.27) & (P[:, 1] < NECK - 0.1), np.where(np.abs(P[:, 0]) > 0.235, TRIM, CLOTH2), n)
    cross = lambda P, n: np.where((n == CLOTH2) & (P[:, 2] < 0) & (((np.abs(P[:, 0]) < 0.032) & (P[:, 1] > WAIST + 0.42) & (P[:, 1] < WAIST + 1.06)) | ((np.abs(P[:, 1] - WAIST - 0.84) < 0.032) & (np.abs(P[:, 0]) < 0.165))), TRIM, n)
    parts = [suit(m, CLOTH, MAIL, MAIL, CLOTH, CLOTH), vest(m, CLOTH, 0.055, 0.045, 0.55, CLOTH, 0.006, 0.02, wrinkle=0.016, paint=lambda P, n: cross(P, band_(P, n))),
             rerebrace(m), couter(m, wing=0.18), vambrace(m), gauntlet(m), spaulder(m, 4, 820, size=0.86, flute=9), shoes(m, LEATHER),
             belt(m, WAIST - 0.02, 0.085, 0.125, studs=18), hung(m, [(62, book()), (-58, keyring(4)), (100, lantern(0.62))], y=WAIST - 0.08, tris=620)]
    body = body_of(parts, "trinkets")

    def habit(u, v, s):
        q = np.minimum(u, 1 - u)
        b = np.abs(u - 0.5)
        tab = (q < 0.052) | (b < 0.052)
        ed = (np.abs(q - 0.052) < 0.006) | (np.abs(b - 0.052) < 0.006)
        return np.where(s, np.where(ed | ((v > 0.955) & (v < 0.985)), TRIM, np.where(tab, CLOTH2, CLOTH)), CLOTH)
    parts += skirt(m, body, WAIST - 0.22, 0.32, 1.9, None, habit, 1700)
    parts += H.candlecrown(m) + W.parts("swordcenser", m)
    return Hero("Candlebearer", m, dict(skin=PALE, glow=(255, 176, 84)), [P5((226, 218, 200), (128, 30, 34), STEELC, BRASS, BROWN), P5((44, 40, 48), (196, 150, 70), BLACKC, GOLD, (50, 36, 30)), P5((72, 92, 128), (232, 226, 210), STEELC, GOLD, BROWN)], parts)


def Portcullis():
    m = Man(muscle=0.9, weight=0.4, bulk=1.18)
    parts = [under(m, CLOTH, 0.03, 2200, mail=MAIL, legs=MAIL), cuirass(m, belly=0.08), gorget(m, high=0.20), fauld(m, 5, 0.66, 900, flare=0.22), tasset(m), cuisse(m), poleyn(m, wing=0.30), greave(m), sabaton(m), rerebrace(m), couter(m, wing=0.28), vambrace(m, flare=0.10), gauntlet(m, knuckles=0.06), squarepauldron(m, 3, 1.06, 800)]
    q = around(m, NECK - 0.60, 0.0, 0.17, 15, -40, 40)
    q[:, 1] -= 0.16 * np.cos(np.linspace(-math.pi / 2, math.pi / 2, len(q)))
    c = U(chainpath(q, 0.062, 0.019, DARK), keyring(3, 0.12).at(look(q[len(q) // 2], np.array([0, 0.1, -1.0]))))
    parts.append(Part("chain", c, about(q, 0.62), 760, "Chest", step=0.0125))
    body = body_of(parts, "chain")
    parts += skirt(m, body, WAIST - 0.55, 1.15, 1.5, [(-34, 34), (125, 235)], edging(CLOTH, CLOTH2, 0.10, 0.0), 760, flare=0.3)
    parts += H.gatehelm(m) + W.parts("gateshield", m)
    return Hero("Portcullis", m, dict(), [P5((70, 74, 60), (40, 40, 44), (120, 116, 110), (120, 90, 60), BROWN), P5((34, 60, 104), (210, 210, 214), STEELC, GOLD, BROWN), P5((110, 36, 30), (30, 30, 32), BLACKC, BRASS, (40, 32, 28))], parts)


def Quillon():
    m = Man(muscle=0.82, bulk=1.0)
    parts = [suit(m, QUILT, QUILT, QUILT, LEATHER, LEATHER), vest(m, QUILT, 0.07, 0.06, 0.62, CLOTH2, 0.010, 0.04, quilting(0.115, 0.026), dip=0.12), collar(m, QUILT, 0.20, rim=CLOTH2), gorget(m, 420, high=0.06), rerebrace(m), couter(m), vambrace(m), gauntlet(m), spaulder(m, 3, 760, size=0.92, flute=11), tasset(m, 3, WAIST - 0.36, 0.60, at=0.20), cuisse(m), poleyn(m), greave(m), sabaton(m),
             belt(m, WAIST - 0.06, 0.07, 0.15, pouches=((70, 0.10, 0.10),)), bandolier(m, -1, 0.055, 0.15)]
    body = body_of(parts)
    parts.append(cape(m, body, 2.9, 1.5, 1.0, edging(CLOTH, CLOTH2, 0.035, 0.02, CLOTH2, 0.03), 1100, half=-1, seed=3))
    parts += H.barbute(m) + W.parts("longsword", m)
    return Hero("Quillon", m, dict(hair=(70, 46, 30)), [P5((36, 82, 88), (224, 214, 190), STEELC, BRASS, BROWN), P5((148, 40, 40), (40, 38, 42), STEELC, GOLD, BROWN), P5((48, 44, 60), (176, 150, 210), DARKC, STEELC, (40, 34, 40))], parts)


# ================================================================ Children of Rime
def Floebreaker():
    m = Man("female", muscle=0.95, weight=0.15, bulk=1.10)
    boss = U(cyl(0.13, 0.022, 0.012, TRIM).rot(90, 0, 0), *[tube([(0.10 * math.cos(a), 0.10 * math.sin(a), 0.03), (0.02 * math.cos(a), 0.02 * math.sin(a), 0.035)], 0.010, STEEL) for a in np.radians(range(0, 360, 60))], ball(0.034, ICE).move(0, 0, 0.03))
    parts = [suit(m, CLOTH, CLOTH, CLOTH, LEATHER, LEATHER), vest(m, STEEL, 0.075, 0.05, 0.40, LEATHER, 0.008, 0.03, lamellae(NECK, 0.18, 0.125)), mantle(m, FUR, 0.17, 0.46, 1500, shag=0.06), bracer(m, LEATHER, TRIM, 5), hands(m, LEATHER, 640), bangle(m, "UArmR", -0.62, 0.05, 0.05), belt(m, WAIST - 0.10, 0.10, 0.155, boss=boss, studs=12, pouches=((95, 0.10, 0.11),)), boots(m, -0.28, LEATHER, fur=FUR, straps=(-0.72, -1.02))]
    parts.append(necklace(m, [tooth(0.16, 0.032), tooth(0.20, 0.036), runestone(1.1), tooth(0.20, 0.036), tooth(0.16, 0.032)], 0.24, 0.30, 0.52))
    body = body_of(parts, "necklace")
    parts += skirt(m, body, WAIST - 0.24, 1.75, 1.35, [(-74, -8), (8, 74), (106, 254)], lambda u, v, s: np.where(s, FUR, LEATHER), 1000, keep=torn(2, 0.14, 7), flare=0.35)
    parts.append(cape(m, body_of(bare(parts), "necklace"), 2.9, 1.5, 1.0, lambda u, v, s: np.where(s, FUR, LEATHER), 1000, keep=torn(5, 0.13, 6), seed=6, tuck=0.16))
    parts += H.icehelm(m) + W.parts("iceaxe", m)
    return Hero("Floebreaker", m, dict(skin=PALE, hair=(214, 200, 168), fur=(168, 158, 144)), [P5((70, 96, 118), (176, 200, 214), (134, 150, 162), (190, 196, 198), (92, 74, 60)), P5((104, 44, 40), (200, 180, 150), DARKC, BRASS, BROWN), P5((40, 48, 62), (120, 200, 220), BLACKC, (170, 220, 232), (52, 50, 56))], parts)


def Sealhunter():
    m = Man(muscle=0.72, bulk=0.98)
    hook = U(tube(curve([(0, 0.02, 0.03), (0, -0.16, 0.035), (0.03, -0.24, 0.035), (0.09, -0.21, 0.035), (0.10, -0.14, 0.035)], 5, False), np.linspace(0.018, 0.005, 21), BONE), torus(0.022, 0.008, ROPE).rot(90, 0, 0).move(0, 0.03, 0.03))
    stitch = lambda P, n: np.where((n == CLOTH) & (np.abs(np.abs(az(P)) - 0.42) < 0.018) & (saw(P[:, 1] * 9) < 0.6), ROPE, n)
    parts = [suit(m, CLOTH2, CLOTH, CLOTH, LEATHER, LEATHER), vest(m, CLOTH, 0.09, 0.07, 0.80, FUR, 0.035, 0.075, soft=0.10, wrinkle=0.020, paint=stitch, arms=0.34, tris=1700),
             wraps(m, "LArmR", -0.10, -0.82, CLOTH2, 0.13, straps=2), hands(m, LEATHER, 640), belt(m, WAIST - 0.10, 0.07, 0.19, pouches=((60, 0.10, 0.11), (100, 0.09, 0.10), (-70, 0.12, 0.12)), soft=0.10), bandolier(m, 1, 0.06, 0.17, gear=(5, hook), tris=700), boots(m, -0.22, LEATHER, fur=FUR, straps=(-0.62, -0.98)),
             necklace(m, [tooth(0.13), tooth(0.17), tooth(0.13)], 0.20, 0.24, 0.40)]
    loop_ = U(*[torus(0.17 + 0.012 * i, 0.026, ROPE).rot(90, 0, 0).move(0, -0.22, 0.05 + 0.035 * i) for i in range(3)])
    parts.append(hung(m, [(-108, loop_)], 0.20, WAIST - 0.10, 0.10, tris=320))
    body = body_of(parts, "necklace", "trinkets")
    parts += tails(m, body, 160, WAIST - 0.14, 1.2, 0.18, 2, CLOTH2)
    parts += H.snowhood(m) + W.parts("picks", m)
    return Hero("Sealhunter", m, dict(skin=TAN, fur=(196, 186, 170), hair=(40, 32, 28)), [P5((128, 104, 82), (82, 106, 118), DARKC, (206, 198, 180), (84, 66, 52)), P5((60, 66, 74), (150, 46, 40), STEELC, (210, 206, 196), (50, 44, 42)), P5((214, 214, 210), (70, 110, 140), STEELC, (150, 170, 180), (110, 96, 84))], parts)


def Runewife():
    m = Man("female", muscle=0.6, bulk=0.95)
    fe = lambda s: feather_small(s)
    parts = [suit(m, CLOTH, CLOTH, CLOTH, CLOTH, LEATHER), robe(m, CLOTH, CLOTH2, 0.06, 0.50, piping=TRIM), mantle(m, FUR, 0.14, 0.40, 1300, seed=4, neck=0.26), sleeve(m, CLOTH, CLOTH2, 0.22, 0.30, 0.34, tris=620), wraps(m, "LArmR", -0.30, -0.84, LEATHER, 0.10), hands(m, SKIN, 700), shoes(m, LEATHER),
             belt(m, WAIST - 0.02, 0.095, 0.135, studs=10), necklace(m, [runestone(1.0), tooth(0.14), runestone(1.35), tooth(0.14), runestone(1.0)], 0.22, 0.27, 0.50, tris=520)]
    skullb = U(egg(0.075, 0.075, 0.09, BONE).move(0, -0.14, 0.05), egg(0.045, 0.045, 0.06, BONE).move(0, -0.21, 0.08), ball(0.022, VOID).move(0.032, -0.14, 0.125).mir(), k=0.0)
    parts.append(hung(m, [(-55, U(runestone(1.5), tube([(0, 0, 0), (0, -0.04, 0.02)], 0.012, ROPE))), (-38, tooth(0.24, 0.036)), (44, skullb), (64, tooth(0.20, 0.030)), (84, runestone(1.4))], 0.16, WAIST - 0.06, tris=560))
    body = body_of(parts, "necklace", "trinkets")
    parts += skirt(m, body, WAIST - 0.20, 0.25, 1.9, None, edging(CLOTH, CLOTH2, 0.05, 0.06), 1500, keep=torn(3, 0.07, 12))
    parts.append(cape(m, body_of(bare(parts), "necklace", "trinkets"), 3.1, 1.6, 0.95, CLOTH2, 1000, keep=torn(8, 0.20, 8, 0.16), seed=7, tuck=0.14))
    parts += H.antlercrown(m) + W.parts("runestaff", m)
    return Hero("Runewife", m, dict(skin=PALE, hair=(150, 72, 44), glow=(110, 220, 230), fur=(120, 100, 82)), [P5((54, 74, 70), (146, 126, 92), DARKC, (190, 180, 156), (78, 60, 46)), P5((40, 36, 52), (116, 80, 150), BLACKC, (200, 196, 210), (46, 38, 44)), P5((206, 204, 196), (96, 40, 36), STEELC, BRASS, BROWN)], parts)


def Harpooner():
    m = Man(muscle=0.95, weight=0.35, bulk=1.08)
    op = lambda y: 0.05 + 0.30 * step(NECK - 0.75, NECK + 0.05, y) + 0.16 * step(WAIST + 0.2, WAIST - 0.4, y)
    parts = [suit(m, CLOTH2, CLOTH, CLOTH, LEATHER, LEATHER), vest(m, CLOTH, 0.10, 0.055, 0.48, LEATHER, 0.014, 0.045, soft=0.10, wrinkle=0.024, opening=op, arms=0.34, high=0.02, tris=1500), collar(m, CLOTH, 0.22, 0.31, 0.10, rim=LEATHER, gap=0.20), bracer(m, LEATHER, BONE, 0, (-0.30, -0.66), tris=360), hands(m, LEATHER, 640),
             belt(m, WAIST - 0.08, 0.095, 0.165, studs=14, pouches=((80, 0.12, 0.12),)), boots(m, -0.12, LEATHER, straps=(-0.95,), flare=0.09), necklace(m, [tooth(0.14, 0.03), tooth(0.19, 0.036), tooth(0.25, 0.042), tooth(0.19, 0.036), tooth(0.14, 0.03)], 0.10, 0.22, 0.42)]
    for i in range(3):
        q = diagonal(m, -1, 0.20 + 0.012 * i, 70, 0.24 - 0.075 * i, -0.02 - 0.085 * i)
        parts.append(Part("ropes", coil(q[::2], 0.040, closed=True, n=2), about(q, 0.12), 520, trunkskin(0), step=0.0125))
    body = body_of(parts, "necklace")
    parts += skirt(m, body, WAIST - 0.36, 1.20, 1.45, [(22, 338)], edging(CLOTH, LEATHER, 0.05, 0.0, CLOTH2, 0.012), 1100, flare=0.4)
    parts += H.whalecap(m) + W.parts("harpoon", m)
    return Hero("Harpooner", m, dict(skin=FAIR, hair=(196, 150, 90), fur=(120, 96, 70)), [P5((176, 142, 64), (50, 60, 70), DARKC, (216, 206, 184), (70, 54, 44)), P5((44, 62, 82), (200, 196, 184), STEELC, (216, 206, 184), (48, 44, 44)), P5((94, 38, 34), (40, 40, 42), BLACKC, (196, 186, 164), (52, 40, 34))], parts)


# ================================================================ Crimson Lantern Isles
def EmberLantern():
    m = Man(muscle=0.75, bulk=0.98)
    parts = [suit(m, CLOTH, CLOTH2, CLOTH2, CLOTH2, CLOTH2), robe(m, CLOTH, CLOTH2, 0.06, 0.35, piping=TRIM), sleeve(m, CLOTH, CLOTH2, 0.24, 0.29, 0.30, -0.55), wraps(m, "LArmR", -0.36, -0.84, DARK, 0.10, straps=0), hands(m, LEATHER, 640), trousers(m, CLOTH2, 0.36, 0.50, 0.52, 0.42, pleats=16, rim=CLOTH, tris=900), sash(m, WAIST + 0.0, 0.15, 0.11, CLOTH2, cord=TRIM, knot=14), one(sode(m, 6, 1.05)), shoes(m, DARK, WOOD, strap_=True),
             scabbard(m), hung(m, [(72, lantern(1.15))], 0.17, WAIST - 0.10, tris=420)]
    body = body_of(parts, "trinkets", "scabbard")
    parts += tails(m, body, 14, WAIST - 0.06, 1.0, 0.15, 2, CLOTH2, paint=edging(CLOTH2, TRIM, 0.05, 0.04))
    parts += scarf(m, body, CLOTH2, ((0.12, 2.3, 0.30), (-0.16, 1.9, 0.26)), r=0.27, high=0.02, fat=0.095, paint=torn_tail(CLOTH2, TRIM))
    parts += H.kasa(m) + W.parts("katana", m)
    return Hero("EmberLantern", m, dict(skin=FAIR, hair=(28, 24, 26), glow=(255, 140, 50)), [P5((132, 32, 30), (34, 30, 34), BLACKC, BRASS, (60, 42, 34)), P5((32, 44, 70), (214, 206, 190), DARKC, STEELC, (48, 40, 38)), P5((220, 214, 200), (150, 40, 36), STEELC, GOLD, BROWN)], parts)


def PaperCrane():
    m = Man("female", muscle=0.5, bulk=0.90)
    crest = lambda u, v, s: np.where(s, np.where((v > 0.80 + 0.05 * np.sin(u * 25)) & (v < 0.985), CLOTH2, np.where(np.abs(v - 0.79 - 0.05 * np.sin(u * 25)) < 0.009, TRIM, CLOTH)), CLOTH2)
    parts = [suit(m, CLOTH, CLOTH, CLOTH, CLOTH, CLOTH), robe(m, CLOTH, CLOTH2, 0.055, 0.40, 0.26, piping=PAPER, neck=0.25, amp=0.016), sleeve(m, CLOTH, CLOTH2, 0.21, 0.28, 0.80, -0.70, tris=900, amp=0.014), hands(m, SKIN, 700), sash(m, WAIST + 0.22, 0.26, 0.095, CLOTH2, 620, cord=TRIM), shoes(m, PAPER, WOOD)]
    # the bow of the obi
    base = torso(m, 0.09)
    q = ringpts(base, 0.16, WAIST + 0.28, 1, 180, 180)[0]
    lp = lambda s: D(egg(0.30, 0.15, 0.09, CLOTH2).push(lambda P: 0.010 * np.sin(P[:, 1] * 45)), egg(0.22, 0.09, 0.14, CLOTH)).rot(0, 0, s * 16).move(s * 0.27, 0.05, 0.03)
    bow = U(lp(1), lp(-1), egg(0.10, 0.13, 0.10, CLOTH2).push(lambda P: 0.008 * np.sin(P[:, 0] * 60)))
    parts.append(Part("bow", bow.at(look(q, np.array([0, 0, 1.0]))), (q - [0.68, 0.34, 0.12], q + [0.68, 0.34, 0.32]), 420, "Chest", step=0.0125))
    body = body_of(parts, "bow")
    parts += skirt(m, body, WAIST - 0.16, 0.22, 1.30, None, crest, 1300, flare=0.22)
    parts += tails(m, body, 180, WAIST + 0.12, 1.9, 0.22, 2, CLOTH2, 0.16, 200, edging(CLOTH2, TRIM, 0.04, 0.03))
    parts += H.cranehair(m) + W.parts("umbrella", m)
    return Hero("PaperCrane", m, dict(skin=PALE, hair=(24, 22, 28)), [P5((232, 228, 220), (190, 44, 44), STEELC, (206, 160, 80), (70, 50, 46)), P5((44, 40, 66), (220, 180, 200), DARKC, GOLD, (48, 38, 44)), P5((60, 110, 104), (236, 224, 190), STEELC, GOLD, BROWN)], parts)


def IronJailer():
    m = Man(muscle=1.0, weight=0.55, bulk=1.26)
    parts = [suit(m, CLOTH, CLOTH, CLOTH, CLOTH, CLOTH), vest(m, DARK, 0.08, 0.06, 0.45, TRIM, 0.012, 0.03, lamellae(NECK, 0.20, 0.15, 0.74, 0.028, plates=DARK), tris=1600), squarepauldron(m, 3, 1.02, 820, STEEL, TRIM, spikes=2), bracer(m, DARK, TRIM, 6, tris=460), hands(m, LEATHER, 640), bangle(m, "LArmR", -0.78, 0.07, 0.11, STEEL), tasset(m, 3, WAIST - 0.34, 0.66, metal=STEEL, at=0.19), poleyn(m, wing=0), greave(m), shoes(m, DARK, DARK),
             belt(m, WAIST - 0.10, 0.11, 0.18, studs=16, boss=False)]
    for s_, k in ((1, 0), (-1, 1)):
        q = diagonal(m, s_, 0.21 + 0.03 * k, 80)
        parts.append(Part("chains", chainpath(np.concatenate([q, q[:1]]), 0.075, 0.023, STEEL), about(q, 0.14), 1500, trunkskin(0), step=0.0135))
    q0 = hit(m.field("trunk", 0.1), [[0, WAIST + 0.62, -1.8]], [[0, 0, 1]], 1.8, 0.24)[0]
    padlock = U(box(0.15, 0.14, 0.055, 0.03, TRIM), torus(0.085, 0.026, STEEL).rot(90, 0, 0).move(0, 0.15, 0), cyl(0.030, 0.06, 0, VOID).rot(90, 0, 0).move(0, 0.02, 0.01), box(0.011, 0.040, 0.06, 0, VOID).move(0, -0.035, 0.01), *[ball(0.018, STEEL).move(sx * 0.12, sy * 0.11, 0.055) for sx in (1, -1) for sy in (1, -1)])
    parts.append(Part("padlock", padlock.at(look(q0, np.array([0, 0, -1.0]))), (q0 - 0.30, q0 + 0.32), 360, "Chest", step=0.011))
    parts.append(hung(m, [(66, keyring(5, 0.15)), (-70, U(torus(0.11, 0.030, STEEL).rot(90, 0, 0).move(0, -0.16, 0.04), torus(0.11, 0.030, STEEL).rot(90, 0, 0).move(0.05, -0.42, 0.07), torus(0.045, 0.015, STEEL).rot(90, 90, 0).move(0.02, -0.29, 0.05)))], 0.20, WAIST - 0.14, tris=700))
    body = body_of(parts, "trinkets", "chains", "padlock")
    parts += skirt(m, body, WAIST - 0.40, 1.05, 1.5, [(-30, 30), (125, 235)], edging(CLOTH2, TRIM, 0.05, 0.03), 700, flare=0.3)
    parts += H.ironcage(m) + W.parts("mancatcher", m)
    return Hero("IronJailer", m, dict(skin=TAN, hair=(30, 26, 24)), [P5((58, 62, 58), (120, 96, 50), (88, 84, 82), (150, 84, 54), (66, 48, 38)), P5((90, 30, 34), (30, 28, 30), BLACKC, BRASS, (40, 30, 28)), P5((40, 58, 84), (200, 196, 180), STEELC, GOLD, BROWN)], parts)


def GaleReaper():
    m = Man("female", muscle=0.72, bulk=0.98)
    parts = [suit(m, CLOTH, CLOTH, CLOTH, CLOTH2, CLOTH2), vest(m, STEEL, 0.075, 0.05, 0.10, TRIM, 0.014, 0.032, lamellae(NECK - 0.10, 0.155, 0.095, 0.62, 0.022, DARK, LACE)), sode(m, 6, 1.0, 560), bracer(m, CLOTH2, TRIM, 7, tris=460), hands(m, LEATHER, 640), trousers(m, CLOTH2, 0.35, 0.48, 0.44, 0.95, gather=0.30, pleats=14, tris=820), greave(m, 420, TRIM, STEEL, False), shoes(m, DARK, DARK), sash(m, WAIST - 0.02, 0.10, 0.115, CLOTH2, cord=TRIM, knot=0)]
    # hanging strips of laced plate around the hips
    base = torso(m, 0.10)
    boards = []
    for a in (-24, 24, 72, -72, 122, -122, 180):
        q = ringpts(base, 0.16, WAIST - 0.10, 1, a, a)[0]
        t = math.radians(a)

        def f(P, W_=0.225, Ht=0.66, n=4):
            y = -P[:, 1]
            t_ = y / (Ht / n)
            x = P[:, 2] - 0.20 * np.clip(y / Ht, 0, 1) - 0.018 * saw(t_) + 0.5 * P[:, 0] ** 2
            return -smin(-(np.abs(x) - 0.018), -np.maximum(np.abs(P[:, 0]) - W_ - 0.03 * y, np.maximum(-y, y - Ht)), 0.010) * 0.85

        def pt(P, k, W_=0.225, Ht=0.66, n=4):
            y = -P[:, 1]
            t_ = y / (Ht / n)
            lac = (np.abs(saw(P[:, 0] / 0.092 + 0.5) - 0.5) < 0.17) & (saw(t_) > 0.42)
            return np.where((np.abs(P[:, 0]) > W_ + 0.03 * y - 0.022) | (y > Ht - 0.03) | (y < 0.03), TRIM, np.where(lac, LACE, k))
        boards.append(S(f, STEEL).paint(pt).at(look(q, np.array([math.sin(t), 0, -math.cos(t)]))))
    x = 1.25 * m.bulk
    parts.append(Part("boards", U(*boards), ((-x, WAIST - 0.92, -1.3), (x, WAIST + 0.0, 1.25)), 1300, skirt_skin(m, WAIST - 0.05, WAIST - 0.9, 0.6), step=0.0135))
    body = body_of(parts)
    parts.append(cape(m, body, 2.9, 1.45, 1.0, edging(CLOTH, TRIM, 0.03, 0.02, CLOTH2, 0.02), 1000, half=1, seed=5, keep=torn(4, 0.05, 6)))
    parts += H.galehelm(m) + W.parts("nagamaki", m)
    return Hero("GaleReaper", m, dict(skin=FAIR, hair=(30, 26, 30)), [P5((40, 92, 96), (224, 222, 210), (74, 82, 92), GOLD, (58, 46, 40)), P5((150, 38, 36), (32, 30, 34), BLACKC, GOLD, BROWN), P5((96, 78, 136), (230, 226, 236), DARKC, STEELC, (50, 42, 52))], parts)


# ================================================================ Court of the Jade Summit
def Wukong():
    m = Man(muscle=0.75, bulk=0.98)
    parts = [suit(m, CLOTH, CLOTH, CLOTH, CLOTH2, CLOTH2), vest(m, SCALE, 0.075, 0.05, 0.25, TRIM, 0.014, 0.034, mountain(NECK, 0.165, 0.165)), discplate(m, [(-26, NECK - 0.62, 0.20, 0.21, 1), (26, NECK - 0.62, 0.20, 0.21, 1), (180, NECK - 0.70, 0.27, 0.27, 1)], 620, TRIM, TRIM, at=0.13), collar(m, CLOTH2, 0.16, 0.28, 0.05, rim=TRIM), beastpauldron(m, 3, 0.95, 1150, SCALE, TRIM, 1.30), bracer(m, CLOTH, TRIM, 0, (), tris=360, flare=0.05), hands(m, FUR, 700), sash(m, WAIST + 0.0, 0.13, 0.115, CLOTH2, 480), belt(m, WAIST - 0.10, 0.065, 0.165, LEATHER, 620, boss=beast(1.05), studs=14, rim=TRIM), trousers(m, CLOTH2, 0.34, 0.46, 0.44, 0.92, gather=0.26, tris=760), boots(m, -0.42, DARK, cuff=False, straps=(), rim=TRIM, toe=0.05, tris=560)]
    body = body_of(parts)
    parts += skirt(m, body, WAIST - 0.20, 1.72, 1.30, [(-78, -6), (6, 78), (104, 256)], tiger, 1000, keep=torn(6, 0.10, 5), flare=0.42)
    parts += scarf(m, body, CLOTH, ((0.26, 3.2, 0.42), (-0.26, 2.9, 0.40)), 480, 0.30, 0.06, fat=0.12, paint=edging(CLOTH, TRIM, 0.03, 0.02), wind=5.5)
    parts += H.monkeyhead(m) + W.parts("ruyi", m)
    return Hero("Wukong", m, dict(skin=(214, 160, 118), hair=(150, 92, 44), fur=(176, 106, 46), feather=(160, 92, 44), glow=(255, 60, 40)), [P5((178, 40, 34), (214, 140, 50), (206, 160, 76), GOLD, (92, 54, 36)), P5((224, 176, 70), (150, 30, 30), (206, 204, 196), GOLD, (110, 70, 40)), P5((36, 40, 52), (96, 196, 180), (74, 80, 92), (120, 220, 200), (44, 40, 44))], parts)


def Nezha():
    m = Man(muscle=0.62, bulk=0.94)
    parts = [suit(m, CLOTH, SKIN, SKIN, CLOTH, CLOTH), vest(m, CLOTH2, 0.065, 0.05, 0.18, TRIM, 0.014, 0.032, scales(NECK, 0.20, 0.25, 0.62, 0.032, CLOTH2, TRIM)), leafpauldron(m, 5, 0.46, 0.17, 2, 820, CLOTH2, TRIM, CLOTH2), bangle(m, "UArmR", -0.58, 0.045, 0.02), bracer(m, CLOTH, TRIM, 0, (), y0=-0.22, tris=320), hands(m, SKIN, 700), sash(m, WAIST + 0.0, 0.12, 0.105, CLOTH, 460, cord=TRIM), petalskirt(m), trousers(m, CLOTH, 0.33, 0.42, 0.40, 1.05, gather=0.24, tris=680), wraps(m, "ShinR", -0.42, -1.30, PAPER, 0.13), bangle(m, "ShinR", -1.22, 0.04, 0.05), shoes(m, CLOTH, DARK, toe=0.04, strap_=2)]
    q = diagonal(m, 1, 0.19, 80, 0.26, -0.06)
    parts.append(Part("ring", U(tube(np.concatenate([q, q[:1]]), 0.050, TRIM), *[torus(0.052, 0.014, STEEL).at(look(q[i], q[(i + 1) % len(q)] - q[i]) @ frame(rx=90)) for i in range(4, len(q), 13)]), about(q, 0.10), 760, trunkskin(0), step=0.013))
    body = body_of(parts)
    parts += scarf(m, body, CLOTH, ((0.30, 3.6, 0.36), (-0.30, 3.3, 0.34)), 420, 0.28, 0.02, fat=0.085, paint=edging(CLOTH, TRIM, 0.02, 0.02), wind=6.5)
    parts += H.lotushair(m) + W.parts("firespear", m)
    return Hero("Nezha", m, dict(skin=FAIR, hair=(26, 22, 26), glow=(255, 120, 40)), [P5((204, 48, 44), (236, 150, 160), (214, 170, 92), GOLD, (110, 60, 44)), P5((46, 120, 120), (240, 210, 130), STEELC, GOLD, BROWN), P5((236, 230, 222), (236, 110, 60), (214, 170, 92), GOLD, (120, 80, 56))], parts)


def IronFan():
    m = Man("female", muscle=0.5, bulk=0.92)
    pend = U(torus(0.075, 0.018, TRIM).rot(90, 0, 0).move(0, -0.10, 0.03), cyl(0.045, 0.012, 0.006, GLOW).rot(90, 0, 0).move(0, -0.10, 0.03), W.tassel(-0.20, 0.045, 0.42, LACE).move(0, 0, 0.03), ball(0.026, TRIM).move(0, -0.20, 0.03))
    parts = [suit(m, CLOTH2, CLOTH, CLOTH, CLOTH2, CLOTH2), robe(m, CLOTH, CLOTH2, 0.055, 0.35, 0.24, piping=TRIM, neck=0.29, amp=0.016), sleeve(m, CLOTH, CLOTH2, 0.21, 0.32, 0.62, -0.74, tris=860, amp=0.015), hands(m, SKIN, 700), leafpauldron(m, 5, 0.42, 0.115, 2, 760, TRIM, TRIM, STEEL, size=0.92, bend=0.45), sash(m, WAIST + 0.12, 0.19, 0.095, CLOTH2, 520), belt(m, WAIST + 0.12, 0.055, 0.145, TRIM, 520, boss=U(cyl(0.10, 0.022, 0.012, TRIM).rot(90, 0, 0), egg(0.055, 0.055, 0.035, GLOW).move(0, 0, 0.02)), studs=14), shoes(m, CLOTH2, DARK, toe=0.05, strap_=False),
             hung(m, [(0, pend.scale(1.1)), (-40, pend.scale(0.8))], 0.17, WAIST + 0.04, tris=520)]
    body = body_of(parts, "trinkets")
    hem = lambda u, v, s: np.where(s, np.where((v > 0.90) & (v < 0.985), CLOTH2, np.where((np.abs(v - 0.895) < 0.008) | (v >= 0.985), TRIM, CLOTH)), CLOTH2)
    parts += skirt(m, body, WAIST - 0.06, 0.15, 1.75, None, hem, 1700, flare=0.38)
    parts += tails(m, body, 0, WAIST - 0.02, 2.3, 0.24, 1, CLOTH2, 0.1, 220, edging(CLOTH2, TRIM, 0.02, 0.015, sides=0.07))
    parts += scarf(m, body, CLOTH2, ((0.42, 3.3, 0.30), (-0.42, 3.1, 0.30)), 60, 0.30, 0.0, fat=0.02, paint=edging(CLOTH2, TRIM, 0.02, 0.02), wind=5.0)[1:]
    parts += H.phoenixhair(m) + W.parts("fans", m)
    return Hero("IronFan", m, dict(skin=FAIR, hair=(22, 20, 24), glow=(60, 200, 140)), [P5((38, 128, 92), (236, 226, 196), (206, 160, 76), GOLD, (90, 60, 44)), P5((150, 36, 74), (240, 200, 120), STEELC, GOLD, BROWN), P5((60, 66, 120), (196, 210, 236), STEELC, (210, 214, 226), (60, 50, 60))], parts)


def BullKing():
    m = Man(muscle=1.0, weight=0.45, bulk=1.32)
    parts = [suit(m, CLOTH, SKIN, SKIN, CLOTH, CLOTH), vest(m, SCALE, 0.08, 0.06, 0.35, TRIM, 0.018, 0.04, scales(NECK, 0.15, 0.19, 0.76, 0.034), tris=1700), discplate(m, [(0, WAIST + 0.72, 0.34, 0.33, 1)], 420, TRIM, STEEL, at=0.16), gorget(m, 420, high=0.02), beastpauldron(m, 3, 1.02, 1200, SCALE, TRIM, 1.55), bangle(m, "UArmR", -0.66, 0.06, 0.03), bracer(m, DARK, TRIM, 6, tris=460, flare=0.05), hands(m, SKIN, 700), sash(m, WAIST - 0.0, 0.14, 0.13, CLOTH2, 480), belt(m, WAIST - 0.14, 0.11, 0.19, LEATHER, 760, boss=beast(1.6), studs=16, rim=TRIM), tasset(m, 4, WAIST - 0.36, 0.80, 460, TRIM, SCALE, at=0.21), poleyn(m, 420, TRIM, SCALE, wing=0.0, spike=0.12), greave(m, 420, TRIM, SCALE), sabaton(m, 420, TRIM, DARK)]
    body = body_of(parts)
    parts += skirt(m, body, WAIST - 0.40, 0.95, 1.5, [(-30, 30), (115, 245)], edging(CLOTH, CLOTH2, 0.06, 0.03, sides=0.04), 760, flare=0.32)
    parts.append(cape(m, body, 3.5, 1.35, 1.0, lambda u, v, s: np.where(s, np.where(v < 0.16, FUR, CLOTH), CLOTH2), 1100, keep=torn(9, 0.09, 6), seed=8))
    parts += H.bullhead(m) + W.parts("trident", m)
    return Hero("BullKing", m, dict(skin=(118, 82, 64), hair=(58, 40, 32), fur=(70, 50, 40), glow=(255, 70, 30), horn=(84, 68, 56)), [P5((74, 36, 32), (180, 130, 60), (150, 112, 62), GOLD, (66, 44, 34)), P5((36, 40, 46), (150, 30, 30), BLACKC, (190, 60, 40), (40, 30, 28)), P5((214, 206, 190), (40, 90, 80), STEELC, GOLD, BROWN)], parts)


# ================================================================ The Free Tide
def Saltcrow():
    m = Man("female", muscle=0.55, bulk=0.93)
    op = lambda y: 0.13 + 0.05 * np.abs(y - WAIST) * 2
    btn = lambda P, n: n
    parts = [suit(m, CLOTH2, CLOTH2, CLOTH2, LEATHER, LEATHER), corset(m, LEATHER, WAIST - 0.20, WAIST + 0.58, 0.06), collar(m, CLOTH2, 0.16, 0.265, 0.07, gap=0.05), vest(m, CLOTH, 0.105, 0.05, 0.22, TRIM, 0.012, 0.03, soft=0.09, wrinkle=0.014, opening=op, arms=0.33, tris=1500), collar(m, CLOTH, 0.30, 0.34, 0.14, 340, TRIM, 0.24), sleeve(m, CLOTH, None, 0.215, 0.225, 0.10, -0.50, tris=620, inner=CLOTH2), hands(m, LEATHER, 640), belt(m, WAIST - 0.10, 0.065, 0.15, ring=0.10, pouches=((-62, 0.09, 0.10),)), belt(m, WAIST - 0.24, 0.055, 0.175, slope=0.24, name="belt2", studs=12, ring=0.075), bandolier(m, 1, 0.065, 0.155, gear=(4, U(cyl(0.028, 0.075, 0.008, LEATHER), cyl(0.024, 0.03, 0.006, TRIM).move(0, 0.085, 0)).rot(0, 0, 40)), tris=640), boots(m, 0.02, LEATHER, straps=(-0.55, -1.0), flare=0.09, rim=None)]
    # turned-back cuffs with buttons, shoulder boards, buttons down the coat
    A, M = m.field("arm", 0.05), m.K["LArmR"]
    y = lambda P: limb(P, M)[0][:, 1]
    cb = lambda P: np.hypot(limb(P, M)[0][:, 0], limb(P, M)[0][:, 2] - 0.02) - 0.245 - 0.10 * np.clip((y(P) + 0.62) / 0.34, 0, 1)
    cuff = plate(S(lambda P: cb(P) * 0.95), 0.0, 0.045, [lambda P: y(P) + 0.64, lambda P: -0.26 - y(P)], 0.010, 0.030, CLOTH2, TRIM)
    c = m.at("LArmR", (0, -0.45, 0))
    parts.append(Part("cuff", cuff, (c - 0.50, c + 0.50), 280, "LArmR", twin=True))
    base = torso(m, 0.09)
    bt = []
    for s_ in (1, -1):
        o = np.array([(s_ * (0.19 + 0.10 * abs(h - 0.6)), WAIST + h, -1.8) for h in np.linspace(-0.05, 1.05, 6)])
        for q in hit(base, o, np.tile([[0, 0, 1]], (len(o), 1)), 1.8, 0.140):
            bt.append(egg(0.030, 0.030, 0.018, TRIM).at(look(q, np.array([q[0], 0, -1.0]))))
    parts.append(Part("buttons", U(*bt), ((-0.6, WAIST - 0.2, -1.15), (0.6, NECK, -0.1)), 260, "Chest", step=0.010, keep=True, size=0.8))
    ep = S(lambda P: ((np.abs(P[:, 0] / 0.24) ** 2.5 + np.abs(P[:, 2] / 0.17) ** 2.5) ** 0.4 - 1) * 0.16)
    Mu = m.K["UArmR"].copy()
    Mu[:3, :3] = B.rz(24)[:3, :3]
    fr = [tube([(0.10 + 0.22 * math.cos(t), 0.27 - 0.03, 0.185 * math.sin(t)), (0.14 + 0.25 * math.cos(t), 0.27 - 0.20, 0.21 * math.sin(t))], 0.021, TRIM) for t in np.radians(np.linspace(-80, 80, 13))]
    parts.append(one(Part("epaulette", U(S(lambda P: np.maximum(ep(P - np.array([0.08, 0, 0], F)), np.abs(P[:, 1] - 0.265 + 0.4 * (P[:, 0] - 0.02) ** 2) - 0.022).astype(F), CLOTH).paint(lambda P, n: np.where(ep(P - np.array([0.08, 0, 0], F)) > -0.035, TRIM, n)), *fr).at(Mu), (Mu[:3, 3] - [0.35, 0.25, 0.42], Mu[:3, 3] + [0.62, 0.52, 0.42]), 520, spread(m, Mu), step=0.0115)))
    body = body_of(parts, "belt2")
    parts += skirt(m, body, WAIST - 0.14, 0.88, 1.65, [(26, 334)], edging(CLOTH, TRIM, 0.030, 0.016, CLOTH2, 0.012), 1300, flare=0.45)
    parts += tails(m, body, -52, WAIST - 0.08, 1.35, 0.20, 2, CLOTH2, 0.10, 150, torn_tail(CLOTH2, CLOTH2))
    parts += H.tricorn(m) + W.parts("cutlasspistol", m)
    return Hero("Saltcrow", m, dict(skin=TAN, hair=(130, 52, 30), feather=(34, 34, 42), glow=(200, 30, 30)), [P5((30, 50, 66), (230, 222, 204), STEELC, BRASS, (86, 52, 34)), P5((146, 32, 34), (236, 226, 206), STEELC, GOLD, (48, 34, 28)), P5((32, 30, 34), (116, 156, 150), DARKC, STEELC, (60, 44, 38))], parts)


def SamoomFaris():
    m = Man(muscle=0.82, bulk=1.0)
    parts = [suit(m, MAIL, MAIL, MAIL, CLOTH, CLOTH), vest(m, MAIL, 0.055, 0.035, 0.60, TRIM, 0.008, 0.025, soft=0.07), discplate(m, [(0, WAIST + 0.80, 0.34, 0.36, 0), (90, WAIST + 0.52, 0.17, 0.24, 0), (-90, WAIST + 0.52, 0.17, 0.24, 0), (180, WAIST + 0.80, 0.34, 0.36, 0)], 980, BLADE, TRIM, at=0.12), spaulder(m, 4, 780, TRIM, BLADE, 0.86), vambrace(m, 400, TRIM, BLADE, 0.03, bands=(-0.30, -0.70)), couter(m, wing=0), hands(m, LEATHER, 640), sash(m, WAIST - 0.02, 0.16, 0.12, CLOTH2, 560, knot=-22), belt(m, WAIST - 0.02, 0.045, 0.175, LEATHER, 460, studs=16), trousers(m, CLOTH, 0.34, 0.44, 0.42, 0.85, gather=0.25, tris=720), boots(m, -0.36, LEATHER, cuff=False, straps=(), rim=TRIM, toe=0.07, tris=560)]
    body = body_of(parts)
    parts += skirt(m, body, WAIST - 0.20, 0.92, 1.6, [(-70, -4), (4, 70), (104, 256)], edging(CLOTH, TRIM, 0.030, 0.03, CLOTH2, 0.03, extra=lambda u, v, q: np.where((v > 0.86) & (v < 0.94), CLOTH2, q)), 1200, flare=0.42)
    parts += tails(m, body, -22, WAIST - 0.08, 1.2, 0.20, 2, CLOTH2, paint=edging(CLOTH2, TRIM, 0.05, 0.03))
    parts.append(cape(m, body, 3.5, 1.6, 1.0, edging(CLOTH, TRIM, 0.025, 0.012, CLOTH2, 0.022, extra=lambda u, v, q: np.where((v > 0.90) & (v < 0.95), CLOTH2, q)), 1200, seed=9))
    parts += H.farishelm(m) + W.parts("saifshield", m)
    return Hero("SamoomFaris", m, dict(skin=OLIVE, hair=(26, 20, 18), glow=(190, 30, 40)), [P5((214, 196, 160), (122, 34, 32), (150, 148, 142), GOLD, (96, 62, 40)), P5((30, 34, 42), (206, 160, 76), BLACKC, GOLD, (50, 38, 32)), P5((236, 232, 222), (28, 92, 72), STEELC, GOLD, BROWN)], parts)


def NightJasmine():
    m = Man("female", muscle=0.55, bulk=0.90)
    knife = U(slab(curve([(0, -0.20), (0.030, -0.08), (0.022, 0.0), (-0.022, 0.0), (-0.030, -0.08)], 4), 0.008, 0.003, BLADE), cyl(0.014, 0.05, 0.004, LEATHER).move(0, 0.05, 0), torus(0.022, 0.007, TRIM).rot(90, 0, 0).move(0, 0.115, 0)).move(0, 0.0, 0.015)
    parts = [suit(m, CLOTH, CLOTH, CLOTH, CLOTH2, CLOTH2), robe(m, CLOTH, CLOTH2, 0.05, 0.28, 0.24, piping=TRIM, wide=0.085, neck=0.24, amp=0.018), wraps(m, "LArmR", -0.10, -0.84, CLOTH2, 0.10, straps=1), bangle(m, "LArmR", -0.84, 0.035, 0.07), hands(m, LEATHER, 640), one(leafpauldron(m, 4, 0.40, 0.12, 2, 620, LEATHER, TRIM, TRIM, size=0.92)), corset(m, LEATHER, WAIST - 0.10, WAIST + 0.36, 0.085, lace=False, tris=460, rim=TRIM), sash(m, WAIST - 0.10, 0.12, 0.13, CLOTH2, 480, knot=62), bandolier(m, 1, 0.055, 0.135, gear=(5, knife), tris=760), trousers(m, CLOTH2, 0.33, 0.45, 0.43, 0.70, gather=0.22, amp=0.035, tris=820), boots(m, -0.62, LEATHER, cuff=False, straps=(-0.95,), rim=TRIM, toe=0.03, tris=520)]
    body = body_of(parts, "bandolier")
    parts += tails(m, body, 62, WAIST - 0.14, 1.7, 0.24, 2, CLOTH2, 0.10, 180, edging(CLOTH2, TRIM, 0.03, 0.03))
    parts += skirt(m, body, WAIST - 0.20, 1.35, 1.4, [(120, 240)], edging(CLOTH, TRIM, 0.03, 0.03, CLOTH2, 0.03), 420, flare=0.35)
    parts.append(cape(m, body, 2.9, 1.4, 0.92, edging(CLOTH, CLOTH, 0.02, 0.02, CLOTH2), 1000, keep=torn(5, 0.22, 6), seed=11))
    parts += H.veilhood(m) + W.parts("khanjars", m)
    return Hero("NightJasmine", m, dict(skin=OLIVE, hair=(24, 18, 20), glow=(140, 240, 150)), [P5((40, 36, 54), (120, 84, 150), DARKC, (206, 206, 214), (54, 42, 44)), P5((96, 26, 40), (224, 178, 90), STEELC, GOLD, (60, 38, 32)), P5((222, 218, 206), (74, 130, 120), STEELC, GOLD, BROWN)], parts)


def Anchorman():
    m = Man(muscle=1.0, weight=0.5, bulk=1.26, age=0.45)
    Mr = m.K["UArmR"]

    def ink(P, n):
        """tattoos: bands on the arms, a swallow of lines on the chest"""
        q = (fold(P) - Mr[:3, 3].astype(F)) @ Mr[:3, :3].astype(F)
        y, a = -q[:, 1], np.arctan2(q[:, 0], -q[:, 2])
        w = np.sin(a * 6)
        k = ((np.abs(y - 0.50 - 0.030 * w) < 0.016) | (np.abs(y - 0.58) < 0.010) | (np.abs(y - 0.42) < 0.010) | ((np.abs(y - 0.72 - 0.05 * np.abs(np.sin(a * 3))) < 0.014)))
        x, h = np.abs(P[:, 0]), P[:, 1] - (NECK - 0.72)
        chest = (P[:, 2] < 0) & ((np.abs(h - 0.35 * (x - 0.10) + 1.1 * (x - 0.10) ** 2) < 0.018) & (x > 0.10) & (x < 0.46) | ((x < 0.017) & (np.abs(h - 0.02) < 0.20)) | ((np.abs(np.hypot(x, h - 0.05) - 0.155) < 0.014) & (h < 0.02)))
        hip = (P[:, 1] < WAIST + 0.03) & (np.abs(P[:, 0]) < 1.05 * m.bulk)
        return np.where((n == SKIN) & (k & (np.abs(P[:, 0]) > 0.75) & (P[:, 1] > WAIST + 0.2) | chest | hip), CLOTH, n)
    parts = [suit(m, SKIN, SKIN, SKIN, CLOTH, CLOTH, paint=ink, tris=3000), vest(m, LEATHER, 0.05, 0.05, 0.12, LEATHER, 0.012, 0.03, soft=0.07, opening=lambda y: 0.30 + 0.12 * step(WAIST + 0.6, NECK, y), arms=0.42, tris=1100), bracer(m, LEATHER, TRIM, 0, (-0.28, -0.48, -0.68), tris=420), hands(m, SKIN, 700, wrap=ROPE), bangle(m, "UArmR", -0.88, 0.035, 0.02, ROPE), sash(m, WAIST - 0.02, 0.17, 0.10, CLOTH2, 560, knot=-30), boots(m, -0.20, LEATHER, straps=(-0.80,), flare=0.08)]
    a_ = U(torus(0.034, 0.012, TRIM).rot(90, 0, 0).move(0, 0.115, 0.02), tube([(0, 0.09, 0.02), (0, -0.10, 0.02)], 0.017, TRIM), tube([(-0.055, 0.05, 0.02), (0.055, 0.05, 0.02)], 0.012, TRIM), tube(curve([(-0.10, -0.02, 0.02), (-0.06, -0.10, 0.02), (0, -0.125, 0.02), (0.06, -0.10, 0.02), (0.10, -0.02, 0.02)], 4, False), 0.015, TRIM))
    parts.append(belt(m, WAIST - 0.14, 0.115, 0.17, LEATHER, 620, boss=U(cyl(0.17, 0.018, 0.010, STEEL).rot(90, 0, 0), torus(0.165, 0.016, TRIM).rot(90, 0, 0).move(0, 0, 0.012), a_.scale(1.05).move(0, 0, 0.004)), studs=16, pouches=((86, 0.12, 0.12),)))
    for i in range(4):
        q = diagonal(m, -1, 0.115 + 0.018 * (i % 2), 80, 0.20 - 0.088 * i, 0.12 - 0.095 * i, 0.08)
        parts.append(Part("ropes", coil(q[::2], 0.046, closed=True, n=2), about(q, 0.13), 520, trunkskin(0), step=0.0135))
    body = body_of(parts)
    parts += tails(m, body, -30, WAIST - 0.10, 1.25, 0.22, 2, CLOTH2, 0.10, 170, torn_tail(CLOTH2, CLOTH2))
    parts += H.oldsalt(m) + W.parts("anchor", m)
    return Hero("Anchorman", m, dict(skin=FAIR, hair=(206, 204, 198)), [P5((48, 66, 74), (160, 44, 38), DARKC, BRASS, (78, 54, 40)), P5((62, 52, 44), (212, 176, 96), STEELC, GOLD, BROWN), P5((36, 38, 42), (70, 150, 140), BLACKC, (120, 190, 180), (48, 40, 38))], parts)


def torn_tail(a, b):
    return edging(a, b, 0.05, 0.03)


NAMES_ = "Bellwarden Candlebearer Portcullis Quillon Floebreaker Sealhunter Runewife Harpooner EmberLantern PaperCrane IronJailer GaleReaper Wukong Nezha IronFan BullKing Saltcrow SamoomFaris NightJasmine Anchorman".split()


def make(name):
    return globals()[name]()
