"""One hero's body with everything needed to dress it: bone frames, distance fields of trunk, arm, leg and head,
and Part, the unit all clothes, armour and weapons are made of."""
import hashlib
import json
import os
import numpy as np
import body as B
from sdf import *

CACHE = os.environ.get("ART_CACHE", "/tmp/claude-0/s/025640417456/scratchpad/bl/cache")
os.makedirs(CACHE, exist_ok=True)
SHX, SHY = B.DIM["ShX"], B.DIM["Hip"] + B.DIM["Waist"] + B.DIM["ShY"]
WAIST = B.DIM["Hip"] + B.DIM["Waist"]
NECK = WAIST + B.DIM["Neck"]


def blur(G, s, h):
    from scipy.ndimage import gaussian_filter
    return gaussian_filter(G, s / h, mode="nearest")


class Man:
    """sex, race, muscle, weight, extra: see body.morph; bulk, wide, thick, limb: see body.pose"""

    def __init__(self, sex="male", race=None, muscle=0.7, weight=0.0, tall=0.0, age=0.0, extra=None, bulk=1.0, wide=1.0, thick=1.0, limb=1.0, head=1.04, hand=1.12, foot=1.08):
        key = json.dumps([sex, race, muscle, weight, tall, age, extra, bulk, wide, thick, limb, head, hand, foot, B.DIM, 9], sort_keys=True)
        path = f"{CACHE}/man_{hashlib.md5(key.encode()).hexdigest()[:12]}.npz"
        self.bulk, self.sex = bulk, sex
        if not os.path.exists(path):
            V = B.morph(sex, race, muscle, weight, tall, age, 0.5, extra)
            P, K = B.pose(V, bulk, wide, thick, limb, head, hand, foot)
            T, _ = B.faces("body")
            arm = B.share(B.ARM("R") + ["clavicle.R"]) + B.share(B.HAND("R"))
            hand_, leg = B.share(B.HAND("R")), B.share(B.LEG("R") + B.FOOT("R"))
            off = B.share(B.ARM("R") + B.ARM("L") + B.HAND("R") + B.HAND("L"))
            low = B.share(["lowerleg01.R", "lowerleg02.R", "lowerleg01.L", "lowerleg02.L"] + B.FOOT("R") + B.FOOT("L"))
            y = P[:, 1]
            f = {}

            def cut(mask, lo, hi, h):
                t = T[mask[T].min(1)]
                return B.field(P, t, lo, hi, h)
            w = 1.35 * bulk
            f["trunk"] = cut((off < 0.55) & (low < 0.5) & (y < NECK + 0.02), (-w, 1.5, -1.0), (w, NECK + 0.6, 1.0), 0.035)
            f["arm"] = cut(arm > 0.35, (0.2, 2.6, -1.3), (2.45 * bulk, SHY + 0.6, 0.7), 0.03)
            f["leg"] = cut(leg > 0.35, (-0.3, -0.1, -1.1), (1.3 * bulk, B.DIM["Hip"] + 0.5, 0.75), 0.03)
            f["head"] = cut((y > NECK - 0.35) & (off < 0.4), (-0.7, NECK - 0.4, -0.75), (0.7, 6.5, 0.75), 0.022)
            c = 0.5 * (P[y > NECK + 0.5].min(0) + P[y > NECK + 0.5].max(0))
            f["face"] = cut((y > NECK - 0.35) & (off < 0.4), (-0.40, NECK + 0.12, c[2] - 0.62), (0.40, NECK + 1.02, c[2] + 0.02), 0.0085)
            f["fist"] = cut(hand_ > 0.3, K["HandR"][:3, 3] - 0.62, K["HandR"][:3, 3] + 0.62, 0.016)
            np.savez_compressed(path, P=P, T=T, **{"K_" + n: m for n, m in K.items()}, **{f"{n}_{i}": x for n, g in f.items() for i, x in enumerate(g)})
        z = np.load(path)
        self.P, self.T = z["P"].astype(F), z["T"]
        self.K = {n: z["K_" + n] for n in B.BONES}
        self.g = {n: (z[n + "_0"], z[n + "_1"], float(z[n + "_2"])) for n in ("trunk", "arm", "leg", "head", "face", "fist")}
        self.memo = {}

    def field(self, name, soft=0.0, m=0):
        """the skin of one region; soft melts muscles and creases away, as thick cloth or plate would"""
        q = (name, round(soft, 3))
        if q not in self.memo:
            G, lo, h = self.g[name]
            self.memo[q] = grid(blur(G, soft, h) if soft else G, lo, h)
        s = self.memo[q]
        return S(s.fn, m)

    def put(self, s, bone):
        """a shape modelled in the space of a bone"""
        return s.at(self.K[bone])

    def at(self, bone, p):
        """a point of a bone's space in model space"""
        return (self.K[bone] @ np.append(np.asarray(p, float), 1))[:3]


class Part:
    """solid: an S in model space. where: (low corner, high corner). tris: how many triangles it may use.
    skin: a bone, or a function of points giving {bone: weight}. twin: modelled on the right side, copied to the left.
    size: texture density. frame: the part's own axes, for grain that runs along a shaft. flow: direction of hair"""

    sheet = local = None
    smooth = None  # the shape without its locks of fur: hair lies along this one

    def __init__(self, name, solid, where, tris, skin, twin=False, step=0.014, size=1.0, frame=None, flow=None, seed=0, keep=False, eye=None, blush=None, place=None):
        if place is not None:  # modelled in its own space, for weapons and everything that hangs on a bone
            self.local, solid, frame = solid, solid.at(place), place
        self.name, self.solid, self.where, self.tris, self.skin = name, solid, where, tris, skin
        self.twin, self.step, self.size, self.frame, self.flow = twin, step, size, frame, flow
        self.seed, self.keep, self.eye, self.blush = seed, keep, eye, blush


class Cloth(Part):
    """a hanging sheet (cloth.Sheet)"""

    def __init__(self, name, sheet, tris, skin, twin=False, size=0.8, back=0.45, seed=0, keep=False):
        super().__init__(name, None, None, tris, skin, twin, size=size, seed=seed, keep=keep)
        self.sheet, self.back = sheet, back


def about(P, m=0.06):
    """a box around points"""
    P = np.asarray(P, float)
    return P.min(0) - m, P.max(0) + m


# ---------------------------------------------------------------- weights
def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def chain(K, names, soft=0.2):
    """blends from bone to bone along a limb; each joint bends over `soft` studs on both sides"""
    def f(P):
        w, left = {}, np.ones(len(P))
        for i, n in enumerate(names):
            if i + 1 < len(names):
                M = K[names[i + 1]]
                a = M[:3, 1] + K[n][:3, 1]  # across the joint
                a /= np.linalg.norm(a)
                t = smooth(0.5 - ((P - M[:3, 3]) @ a) / (2 * soft))
                w[n] = left * (1 - t)
                left = left * t
            else:
                w[n] = left
        return w
    return f


def mix(**k):
    return lambda P: {n: np.full(len(P), v) for n, v in k.items()}
