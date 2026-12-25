"""The bare human under every hero: the CC0 MakeHuman base mesh (mpfb2 data), shaped, posed onto our skeleton
and turned into distance grids that armour and cloth are built on."""
import gzip
import json
import os
import numpy as np

DATA = os.environ.get("MPFB_DATA", "/home/user/makehumancommunity/mpfb2/src/mpfb/data") + "/"
F = np.float32


def load():
    V, groups, g = [], {}, None
    T = []
    for l in open(DATA + "3dobjs/base.obj"):
        if l.startswith("v "):
            V.append([float(x) for x in l.split()[1:4]])
        elif l.startswith("vt "):
            T.append([float(x) for x in l.split()[1:3]])
        elif l.startswith("g "):
            g = groups.setdefault(l.split()[1], [])
        elif l.startswith("f "):
            g.append([[int(y) - 1 for y in x.split("/")[:2]] for x in l.split()[1:]])
    return np.array(V), np.array(T), groups


BASE, TEX, GROUPS = load()
WEIGHTS = json.load(open(DATA + "rigs/standard/weights.default.json"))["weights"]


def target(path):
    out = np.zeros_like(BASE)
    for l in gzip.open(DATA + "targets/" + path + ".target.gz", "rt"):
        if l[0] == "#" or not l.strip():
            continue
        q = l.split()
        out[int(q[0])] = [float(x) for x in q[1:4]]
    return out


def exists(path):
    return os.path.exists(DATA + "targets/" + path + ".target.gz")


def morph(sex="male", race=None, muscle=1.0, weight=0.0, tall=0.0, age=0.0, ideal=0.5, extra=None):
    """muscle and weight run from -1 (least) to 1 (most), age 0 young to 1 old; extra = {target: amount}"""
    race = race or {"caucasian": 1}
    V = BASE.copy()
    ages = [("young", 1 - age), ("old", age)]
    for r, k in race.items():
        for a, q in ages:
            if q:
                V += k * q * target(f"macrodetails/{r}-{sex}-{a}")

    def split(v, lo, mid, hi):
        return [(lo, max(0, -v)), (mid, 1 - abs(v)), (hi, max(0, v))]
    for a, q in ages:
        for m, i in split(muscle, "minmuscle", "averagemuscle", "maxmuscle"):
            for w, j in split(weight, "minweight", "averageweight", "maxweight"):
                k = q * i * j
                if k < 1e-3:
                    continue
                V += k * target(f"macrodetails/universal-{sex}-{a}-{m}-{w}")
                h = f"macrodetails/height/{sex}-{a}-{m}-{w}-" + ("maxheight" if tall > 0 else "minheight")
                if tall and exists(h):
                    V += k * abs(tall) * target(h)
                p = f"macrodetails/proportions/{sex}-{a}-{m}-{w}-idealproportions"
                if ideal and exists(p):
                    V += k * ideal * target(p)
    for t, k in (extra or {}).items():
        V += k * target(t)
    return V


def joint(V, name):
    ids = sorted({c[0] for q in GROUPS["joint-" + name] for c in q})
    return V[ids].mean(0)


# ---------------------------------------------------------------- our skeleton, in the pose heroes are modelled in
DIM = dict(Hip=3.22, Waist=0.42, Neck=1.58, ShX=0.78, ShY=1.26, UArm=1.0, LArm=0.88, Grip=0.36, Palm=0.125, HipX=0.36, Thigh=1.5, Shin=1.45, Ankle=0.26)


def rx(a):
    c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
    return np.array([[1, 0, 0, 0], [0, c, -s, 0], [0, s, c, 0], [0, 0, 0, 1.0]])


def ry(a):
    c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
    return np.array([[c, 0, s, 0], [0, 1, 0, 0], [-s, 0, c, 0], [0, 0, 0, 1.0]])


def rz(a):
    c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
    return np.array([[c, -s, 0, 0], [s, c, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1.0]])


def tr(x, y, z):
    M = np.eye(4)
    M[:3, 3] = x, y, z
    return M


PARENT = dict(Hips=None, Chest="Hips", Head="Chest", UArmR="Chest", LArmR="UArmR", HandR="LArmR", UArmL="Chest", LArmL="UArmL", HandL="LArmL",
              ThighR="Hips", ShinR="ThighR", FootR="ShinR", ThighL="Hips", ShinL="ThighL", FootL="ShinL", Cape1="Chest", Cape2="Cape1", Cape3="Cape2")
BONES = list(PARENT)


def skeleton(bulk=1.0, arm=40, bend=35, leg=4, knee=-8, cape=1.0):
    """bone frames of the modelling pose; limbs run down their own -Y, -Z is the front"""
    D, B = DIM, {}
    B["Hips"] = tr(0, D["Hip"], 0)
    B["Chest"] = B["Hips"] @ tr(0, D["Waist"], 0)
    B["Head"] = B["Chest"] @ tr(0, D["Neck"], 0)
    for s, x in (("R", 1), ("L", -1)):
        B["UArm" + s] = B["Chest"] @ tr(D["ShX"] * bulk * x, D["ShY"], 0) @ rz(arm * x)
        B["LArm" + s] = B["UArm" + s] @ tr(0, -D["UArm"], 0) @ rx(bend)
        B["Hand" + s] = B["LArm" + s] @ tr(0, -D["LArm"], 0) @ rx(-90) @ tr(-D["Palm"] * x, 0, -D["Grip"])  # centre of the shaft in the fist
        B["Thigh" + s] = B["Hips"] @ tr(D["HipX"] * bulk * x, -0.05, 0) @ rz(leg * x)
        B["Shin" + s] = B["Thigh" + s] @ tr(0, -D["Thigh"], 0) @ rx(knee)
        an = (B["Shin" + s] @ tr(0, -D["Shin"], 0))[:3, 3]
        B["Foot" + s] = tr(*an) @ ry(-12 * x)
    B["Cape1"] = B["Chest"] @ tr(0, 1.3, 0.42 * bulk)
    B["Cape2"] = B["Cape1"] @ tr(0, -cape, 0)
    B["Cape3"] = B["Cape2"] @ tr(0, -cape, 0)
    return B


def basis(x, y):
    """right-handed axes with Y kept and X as close as possible to x"""
    y = y / np.linalg.norm(y)
    x = x - y * (x @ y)
    x /= np.linalg.norm(x)
    return np.stack([x, y, np.cross(x, y)], 1)


def fist(V, close=1.0):
    """curls the fingers of both hands around a shaft"""
    out = V.copy()
    for s in ("r", "l"):
        S = s.upper()
        wrist, idx, pin = joint(V, s + "-hand"), joint(V, s + "-finger-2-1"), joint(V, s + "-finger-5-1")
        mid = joint(V, s + "-finger-3-1")
        side = idx - pin
        fwd = mid - wrist
        palm = np.cross(side, fwd) * (1 if s == "r" else -1)
        palm /= np.linalg.norm(palm)
        # which way the palm faces: the thumb tip hangs on the palm side
        if (joint(V, s + "-finger-1-4") - mid) @ palm < 0:
            palm = -palm
        for f in (1, 2, 3, 4, 5):
            J = [joint(V, f"{s}-finger-{f}-{i}") for i in (1, 2, 3, 4)]
            d = J[3] - J[0]
            if f == 1:
                ax = np.cross(d, fwd / np.linalg.norm(fwd) * 0.9 + side / np.linalg.norm(side) * -0.55 + palm * 0.12)
                ang = (24, 34, 46)
            else:
                ax = np.cross(d, palm)
                ang = ((50, 76, 46), (54, 78, 46), (58, 78, 46), (63, 76, 44))[f - 2]
            ax /= np.linalg.norm(ax)
            M = np.eye(4)
            for i in range(3):
                a = np.radians(ang[i]) * close
                K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
                R = np.eye(4)
                R[:3, :3] = np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K
                M = M @ tr(*J[i]) @ R @ tr(*-J[i])
                # vertices of this joint and of everything beyond it move with M
                for vi, w in WEIGHTS[f"finger{f}-{i + 1}.{S}"]:
                    out[vi] += w * ((M @ np.append(V[vi], 1))[:3] - V[vi])
    return out


def pose(V, bulk=1.0, wide=1.0, thick=1.0, limb=1.0, head=1.04, hand=1.12, foot=1.08, close=1.0):
    """from the MakeHuman stance to our modelling pose, in studs. wide and thick shape the trunk, limb the arms and legs"""
    D, B = DIM, skeleton(bulk)
    body = sorted({c[0] for q in GROUPS["body"] for c in q})
    V = fist(V, close)
    J = {n[6:]: joint(V, n[6:]) for n in GROUPS if n.startswith("joint-")}
    floor, top = V[body][:, 1].min(), V[body][:, 1].max()
    k = 6.2 / (top - floor)
    turn = np.array([-1.0, 1, -1])  # MakeHuman faces +Z

    def conv(p):
        return (p - [0, floor, 0]) * turn * k
    P = conv(V)
    J = {n: conv(p) for n, p in J.items()}
    # trunk: heights by a smooth map, widths by a scale that changes with height
    from scipy.interpolate import PchipInterpolator as I
    hip, waist, neck, chin, shy = J["r-upper-leg"][1], J["spine-4"][1], J["neck"][1], J["head"][1], J["r-shoulder"][1]
    hy, wy, ny = D["Hip"] - 0.05, D["Hip"] + D["Waist"], D["Hip"] + D["Waist"] + D["Neck"]
    ymap = I([0, hip, waist, shy, neck, chin, 8], [0, hy, wy, wy + D["ShY"], ny, ny + (chin - neck) * head, ny + (8 - neck) * head])
    sx = D["ShX"] * bulk / J["r-shoulder"][0]
    hx = D["HipX"] * bulk / J["r-upper-leg"][0]
    wx = I([0, hip, waist, (waist + shy) / 2, shy, neck, chin, 8], [hx, hx * 1.0, 0.5 * (hx + sx) * wide * 0.97, sx * 0.98 * wide, sx, 1.05 * bulk, head, head])
    wz = I([0, hip, waist, (waist + shy) / 2, shy, neck, chin, 8], [bulk * thick] * 5 + [1.04, head, head])
    y = P[:, 1]
    z0 = I([0, hip, waist, shy, neck, chin, 8], [J["r-upper-leg"][2], J["r-upper-leg"][2], J["spine-4"][2] * 0.5, J["r-shoulder"][2], J["neck"][2], J["neck"][2], J["neck"][2]])
    trunk = np.stack([P[:, 0] * wx(y), ymap(y), (P[:, 2] - z0(y)) * wz(y)], 1)
    out = np.zeros_like(P)
    done = np.zeros(len(P))

    def lay(groups, M):
        for g in groups:
            q = WEIGHTS.get(g)
            if not q:
                continue
            ids = np.array([a for a, _ in q])
            w = np.array([b for _, b in q])[:, None]
            out[ids] += w * (P[ids] @ M[:3, :3].T + M[:3, 3])
            done[ids] += w[:, 0]

    def bone(a, x, y_, A, T, sl, sr):
        """source frame at a (axes x, y_) to target frame T; stretched by sl along the limb and sr across"""
        S0 = np.eye(4)
        S0[:3, :3], S0[:3, 3] = basis(x, y_), a
        return T @ np.diag([sr, sl, sr, 1]) @ np.linalg.inv(S0)
    r = k and bulk * limb
    for s, S, x in (("r", "R", 1), ("l", "L", -1)):
        sh, el, wr = J[s + "-shoulder"], J[s + "-elbow"], J[s + "-hand"]
        up, lo = sh - el, el - wr
        flex = np.cross(up, lo)  # axis of the elbow
        flex = flex if flex[0] > 0 else -flex
        lay([f"upperarm01.{S}", f"upperarm02.{S}"], bone(sh, flex, up, None, B["UArm" + S], D["UArm"] / np.linalg.norm(up), r))
        idx, pin = J[s + "-finger-2-1"], J[s + "-finger-5-1"]
        grip = idx - pin
        back = np.cross(grip, wr - (idx + pin) / 2)  # X of the hand frame
        lay([f"lowerarm01.{S}"], bone(el, flex, lo, None, B["LArm" + S], D["LArm"] / np.linalg.norm(lo), r))
        lay([f"lowerarm02.{S}"], bone(el, back, lo, None, B["LArm" + S], D["LArm"] / np.linalg.norm(lo), r))
        # the hand: grip axis along +Y, wrist towards +Z
        zc = wr - (idx + pin) / 2
        Hs = np.eye(4)
        yy = grip / np.linalg.norm(grip)
        zz = zc - yy * (zc @ yy)
        zz /= np.linalg.norm(zz)
        Hs[:3, :3], Hs[:3, 3] = np.stack([np.cross(yy, zz), yy, zz], 1), wr
        q = hand * (0.94 + 0.06 * bulk)
        Mh = B["Hand" + S] @ tr(D["Palm"] * x, 0, D["Grip"]) @ np.diag([q, q, q, 1]) @ np.linalg.inv(Hs)
        lay([f"wrist.{S}"] + [f"metacarpal{i}.{S}" for i in range(1, 5)] + [f"finger{f}-{i}.{S}" for f in range(1, 6) for i in range(1, 4)], Mh)
        hp, kn, an = J[s + "-upper-leg"], J[s + "-knee"], J[s + "-ankle"]
        lat = np.array([1.0, 0, 0])
        lay([f"upperleg01.{S}", f"upperleg02.{S}"], bone(hp, lat, hp - kn, None, B["Thigh" + S], D["Thigh"] / np.linalg.norm(hp - kn), r))
        lay([f"lowerleg01.{S}", f"lowerleg02.{S}"], bone(kn, lat, kn - an, None, B["Shin" + S], D["Shin"] / np.linalg.norm(kn - an), r))
        toe = J[s + "-foot-2"] - an
        yaw = np.degrees(np.arctan2(toe[0], -toe[2]))
        q = foot
        Mf = B["Foot" + S] @ np.diag([q, D["Ankle"] / an[1], q, 1]) @ ry(yaw) @ tr(*-an)
        lay([f"foot.{S}"] + [f"toe{f}-{i}.{S}" for f in range(1, 6) for i in range(1, 4)], Mf)
    out += trunk * np.maximum(0, 1 - done)[:, None]
    return out, B


def faces(name="body"):
    """triangles of one group of the base mesh, with their texture corners"""
    out, tex = [], []
    for q in GROUPS[name]:
        a = [c[0] for c in q]
        t = [c[1] for c in q]
        # the turn around Y keeps the winding
        for i in range(1, len(a) - 1):
            out.append((a[0], a[i], a[i + 1]))
            tex.append((t[0], t[i], t[i + 1]))
    return np.array(out, np.int32), np.array(tex, np.int32)


def share(names):
    """how much each vertex belongs to a set of MakeHuman weight groups"""
    w = np.zeros(len(BASE))
    for n in names:
        for i, v in WEIGHTS.get(n, []):
            w[i] += v
    return w


ARM = lambda S: [f"shoulder01.{S}", f"upperarm01.{S}", f"upperarm02.{S}", f"lowerarm01.{S}", f"lowerarm02.{S}"]
HAND = lambda S: [f"wrist.{S}"] + [f"metacarpal{i}.{S}" for i in range(1, 5)] + [f"finger{f}-{i}.{S}" for f in range(1, 6) for i in range(1, 4)]
LEG = lambda S: [f"upperleg01.{S}", f"upperleg02.{S}", f"lowerleg01.{S}", f"lowerleg02.{S}"]
FOOT = lambda S: [f"foot.{S}"] + [f"toe{f}-{i}.{S}" for f in range(1, 6) for i in range(1, 4)]


def field(V, T, lo, hi, h):
    """distance grid of a mesh, also of an open one"""
    import igl
    n = np.ceil((np.asarray(hi) - lo) / h).astype(int) + 1
    G = np.stack(np.meshgrid(*[np.arange(k) * h + l for k, l in zip(n, lo)], indexing="ij"), -1).reshape(-1, 3)
    r = igl.signed_distance(G, V.astype(float), T.astype(np.int64), sign_type=igl.SIGNED_DISTANCE_TYPE_FAST_WINDING_NUMBER)
    return r[0].reshape(n).astype(F), np.asarray(lo, F), h
