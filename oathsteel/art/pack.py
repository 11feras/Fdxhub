"""One file per hero for the game: mesh, bones, weights and maps, made small.

    python pack.py [Hero ...]     reads the finished maps, writes ../dist/art/<Hero>.bin and index.json

File: "OSA1", u32 length of the head, the head as JSON, then blocks of Zstandard data the head points to."""
import hashlib
import json
import os
import struct
import sys
import numpy as np
import zstandard as zs
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("ART_OUT", "/tmp/claude-0/s/025640417456/scratchpad/bl/out")
DIST = os.path.join(HERE, "..", "dist", "art")
BONES = "Hips Chest Head UArmR LArmR HandR UArmL LArmL HandL ThighR ShinR FootR ThighL ShinL FootL Cape1 Cape2 Cape3 WeapR WeapL".split()
PARENT = dict(Chest="Hips", Head="Chest", UArmR="Chest", LArmR="UArmR", HandR="LArmR", UArmL="Chest", LArmL="UArmL", HandL="LArmL", ThighR="Hips", ShinR="ThighR", FootR="ShinR",
              ThighL="Hips", ShinL="ThighL", FootL="ShinL", Cape1="Chest", Cape2="Cape1", Cape3="Cape2", WeapR="HandR", WeapL="HandL")
SCALE = dict(Bellwarden=1.05, Candlebearer=0.97, Portcullis=1.06, Quillon=1.0, Floebreaker=1.05, Sealhunter=0.98, Runewife=1.0, Harpooner=1.04, EmberLantern=1.0, PaperCrane=0.96,
             IronJailer=1.09, GaleReaper=1.01, Wukong=0.98, Nezha=0.98, IronFan=0.99, BullKing=1.14, Saltcrow=0.98, SamoomFaris=1.01, NightJasmine=0.95, Anchorman=1.07)
C = zs.ZstdCompressor(level=19, write_content_size=True)


class Pack:
    def __init__(self, head):
        self.head, self.blocks, self.at = head, [], 0
        head["parts"] = {}

    def add(self, name, data, **info):
        raw = data if isinstance(data, bytes) else data.tobytes()
        c = C.compress(raw)
        self.head["parts"][name] = dict(at=self.at, size=len(c), raw=len(raw), **info)
        self.blocks.append(c)
        self.at += len(c)

    def write(self, path):
        h = json.dumps(self.head, separators=(",", ":")).encode()
        blob = b"OSA1" + struct.pack("<I", len(h)) + h + b"".join(self.blocks)
        open(path, "wb").write(blob)
        return blob


def u16(x):
    return np.clip(np.round(x * 65535), 0, 65535).astype("<u2")


def meshblock(V, T, UV, N, W):
    """one array after the other; places are parts of the box around the mesh"""
    lo, hi = V.min(0), V.max(0)
    top = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, top, 1)
    w = w / w.sum(1, keepdims=True)
    q = np.floor(w * 255 + 1e-6).astype(int)
    q[:, 0] += 255 - q.sum(1)
    j = np.where(q > 0, top, 0)
    n = np.round(N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-9) * 127).astype(np.int8)
    raw = u16((V - lo) / (hi - lo)).T.tobytes() + u16(np.clip(UV, 0, 1)).T.tobytes() + n.T.tobytes() + j.astype(np.uint8).T.tobytes() + q.astype(np.uint8).T.tobytes() + T.astype("<u2").tobytes()
    return raw, lo, hi


def order(T, n):
    """vertices in the order the triangles meet them: smaller files, faster drawing"""
    _, first = np.unique(T.ravel(), return_index=True)
    seq = T.ravel()[np.sort(first)]
    new = np.full(n, -1)
    new[seq] = np.arange(len(seq))
    return seq, new[T]


def image(name, k, size=None, mode="L"):
    im = Image.open(f"{OUT}/{name}_{k}.png").convert(mode)
    return im.resize((size, size), Image.BOX) if size else im


def pack(name):
    z = np.load(f"{OUT}/{name}.npz")
    k = SCALE[name]
    seq, T = order(z["T"], len(z["V"]))
    V, UV, N, W = z["V"][seq] * k, z["UV"][seq], z["N"][seq], z["W"][seq]
    assert len(T) <= 20000 and len(V) < 60000, (name, len(T), len(V))
    raw, lo, hi = meshblock(V, T, UV, N, W)
    K = z["K"].copy()
    K[:, :3, 3] *= k
    head = dict(hero=name, scale=k, lo=[round(float(x), 5) for x in lo], hi=[round(float(x), 5) for x in hi], verts=len(V), tris=len(T),
                bones=[dict(name=b, parent=PARENT.get(b), cf=[round(float(x), 6) for x in np.concatenate([K[i, :3, 3], K[i, :3, :3].ravel()])]) for i, b in enumerate(BONES)])
    p = Pack(head)
    p.add("mesh", raw, kind="mesh")
    for s in (1, 2, 3):
        im = image(name, f"color{s}", None, "RGB").quantize(256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
        pal = np.zeros((256, 4), np.uint8)
        c = np.array(im.getpalette(), np.uint8).reshape(-1, 3)
        pal[:len(c), :3], pal[:, 3] = c, 255
        p.add(f"color{s}", pal.tobytes() + np.asarray(im).tobytes(), kind="palette", w=im.width, h=im.height)
    n = np.asarray(image(name, "normal", None, "RGB"))[..., :2]
    p.add("normal", n.tobytes(), kind="normal", w=n.shape[1], h=n.shape[0])
    for m in ("rough", "metal"):
        a = np.asarray(image(name, m, 512))
        p.add(m, a.tobytes(), kind="grey", w=512, h=512)
    g = np.asarray(image(name, "glow", 512))
    if g.max() > 40:
        p.add("glow", g.tobytes(), kind="grey", w=512, h=512)
    extra = f"{OUT}/{name}_canopy.npz"
    if os.path.exists(extra):
        z = np.load(extra)
        seq, T = order(z["T"], len(z["V"]))
        W = np.zeros((len(seq), len(BONES)))
        W[:, BONES.index("WeapL")] = 1
        raw, lo, hi = meshblock(z["V"][seq] * k, T, z["UV"][seq], z["N"][seq], W)
        head["canopy"] = dict(lo=[round(float(x), 5) for x in lo], hi=[round(float(x), 5) for x in hi], verts=len(seq), tris=len(T))
        p.add("canopy", raw, kind="mesh")
    os.makedirs(DIST, exist_ok=True)
    blob = p.write(os.path.join(DIST, name + ".bin"))
    print(name, len(V), "vertices", len(T), "triangles", len(blob), "bytes", {k: v["size"] for k, v in head["parts"].items()}, flush=True)
    return dict(file=name + ".bin", size=len(blob), sha=hashlib.sha256(blob).hexdigest(), blob=hashlib.sha1(b"blob %d\0" % len(blob) + blob).hexdigest())


if __name__ == "__main__":
    path = os.path.join(DIST, "index.json")
    index = json.load(open(path)) if os.path.exists(path) else dict(heroes={})
    for name in sys.argv[1:] or SCALE:
        index["heroes"][name] = pack(name)
    json.dump(index, open(path, "w"), indent=1, sort_keys=True)
