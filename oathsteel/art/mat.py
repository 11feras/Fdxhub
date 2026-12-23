"""What everything is made of. Each recipe gets the points of the texture and returns colour, roughness, metalness
and a fine height in studs."""
from kit import *

GOLDEN = np.array([226, 176, 74]) / 255.0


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
    for i, (a, b, c) in enumerate([(20, 40, 10), (-35, 10, 60), (70, -20, 25), (10, 80, -50)]):
        R = euler(a, b, c)
        Q = P @ R
        w = noise(np.stack([Q[:, 0] * 3.1, Q[:, 1] * 60, Q[:, 2] * 3.1], 1), 1.0, seed + i)
        g = noise(Q * 2.2, 1.0, seed + 31 + i)
        out = np.maximum(out, step(0.80, 0.93, np.abs(w)) * step(0.25 / dens, 0.6 / dens, g))
    return out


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
    return k, np.clip(r, 0.16, 0.95), m, h


def weave(c, scale=0.024):
    """threads over and under, in the plane that faces the surface most"""
    P, n = c.P, np.abs(c.n)
    if c.uv is not None:
        a, b = c.uv[:, 0], c.uv[:, 1]
    else:
        ax = np.argmax(n * [1, 0.7, 1], 1)
        a = np.where(ax == 0, P[:, 2], P[:, 0])
        b = np.where(ax == 1, P[:, 2], P[:, 1])
    a, b = a / scale * math.pi, b / scale * math.pi
    s = np.sin(a) * np.sin(b)
    return np.where(s > 0, np.abs(np.sin(a)), np.abs(np.sin(b)))


def fabric(c, base, seed=0, rough=0.88, heavy=1.0, sheen=0.0):
    P, N = c.P, c.N
    n1, n2, n3 = noise(P * 1.3, 1, seed, 3), noise(P * 9, 1, seed + 5, 2), noise(P * 40, 1, seed + 9)
    w = weave(c)
    k = col(base, N) * (1 + 0.10 * n1 + 0.07 * n2 + 0.05 * n3 + 0.10 * (w - 0.6) * heavy)[:, None]
    k = mixc(k, k * 0.42, c.cav * 0.8)
    grey = k.mean(1, keepdims=True)
    k = mixc(k, (k * 0.72 + grey * 0.28) * 1.35 + 0.012, c.edge * (0.45 + 0.3 * n2))
    # mud climbs from the ground
    mud = step(1.0, 0.1, c.W[:, 1] + 0.25 * n1 + 0.10 * n2) * 0.62
    k = mixc(k, lin([74, 60, 46]) * (0.8 + 0.3 * n2)[:, None], mud)
    r = rough + 0.05 * n1 - sheen * (1 - c.cav) + 0.06 * mud
    h = 0.0022 * (w - 0.5) * heavy + 0.0016 * n2
    return k, np.clip(r, 0.3, 1), np.zeros(N), h


def leather(c, base, seed=0, rough=0.52):
    P, N = c.P, c.N
    n1, n2 = noise(P * 2.1, 1, seed, 3), noise(P * 12, 1, seed + 5, 2)
    g = cells(P, 34.0, seed)
    crack = step(0.02, 0.16, g[:, 1] - g[:, 0])
    k = col(base, N) * (1 + 0.16 * n1 + 0.08 * n2)[:, None] * (0.80 + 0.20 * crack)[:, None]
    k = mixc(k, k * 0.35, c.cav * 0.85)
    k = mixc(k, k * 1.7 + 0.02 * np.array([1, 0.7, 0.45]), c.edge * (0.7 + 0.4 * n2) * 0.8)
    r = rough + 0.12 * n1 + 0.18 * c.cav + 0.10 * (1 - crack) - 0.08 * c.edge
    return k, np.clip(r, 0.25, 1), np.zeros(N), 0.0028 * (crack - 1) + 0.002 * n1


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
    return k, np.clip(0.50 + 0.08 * n1 + 0.16 * c.cav, 0.3, 1), np.zeros(N), 0.0010 * n2 + 0.0006 * n3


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
    return k, np.clip(rough + 0.10 * (1 - ring) + 0.15 * c.cav, 0.3, 1), np.zeros(N), 0.0034 * ring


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
        TRIM: lambda q: metalwork(q, pal["trim"], 0.6, 23, 0.30, 0.26),
        SCALE: lambda q: metalwork(q, pal["metal"], 0.8, 41, 0.38, 0.22),
        DARK: lambda q: metalwork(q, lin([58, 56, 58]), 0.8, 29, 0.48, 0.4),
        MAIL: lambda q: mail(q, pal["metal"], 13),
        CLOTH: lambda q: fabric(q, pal["cloth"], 3),
        CLOTH2: lambda q: fabric(q, pal["cloth2"], 7),
        QUILT: lambda q: fabric(q, pal["cloth"], 9, 0.92, 0.7),
        LEATHER: lambda q: leather(q, pal["leather"], 5),
        SKIN: lambda q: skin(q, tone, 2),
        LIP: lambda q: skin(q, tone * np.array([0.82, 0.48, 0.46]), 2),
        BROW: lambda q: strands(q, hair * 0.55 + tone * 0.06, 4, 0.2, 0.7),
        HAIR: lambda q: strands(q, hair, 4),
        FUR: lambda q: strands(q, fur, 6, 0.12, 1.5, 0.9, 0.016, 1.9),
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
