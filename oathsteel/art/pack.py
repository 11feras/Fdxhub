"""One file per hero for the game: mesh, bones, weights and maps, made small. The arena and the pieces of the other maps are files like that too.

    python pack.py [Hero ...] [Arena] [Grounds]     reads the finished maps, writes ../dist/art/<Hero>.bin and index.json

File: "OSA2", u32 length of the head, the head as JSON, then blocks of Zstandard data the head points to."""
import hashlib
import json
import os
import struct
import sys
import numpy as np
import zstandard as zs
from PIL import Image
import codec

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("ART_OUT", "/tmp/claude-0/s/025640417456/scratchpad/bl/out")
DIST = os.path.join(HERE, "..", "dist", "art")
BONES = "Hips Chest Head UArmR LArmR HandR UArmL LArmL HandL ThighR ShinR FootR ThighL ShinL FootL Cape1 Cape2 Cape3 WeapR WeapL".split()
PARENT = dict(Chest="Hips", Head="Chest", UArmR="Chest", LArmR="UArmR", HandR="LArmR", UArmL="Chest", LArmL="UArmL", HandL="LArmL", ThighR="Hips", ShinR="ThighR", FootR="ShinR",
              ThighL="Hips", ShinL="ThighL", FootL="ShinL", Cape1="Chest", Cape2="Cape1", Cape3="Cape2", WeapR="HandR", WeapL="HandL")
SCALE = dict(Bellwarden=1.05, Candlebearer=0.97, Portcullis=1.06, Quillon=1.0, Floebreaker=1.05, Sealhunter=0.98, Runewife=1.0, Harpooner=1.04, EmberLantern=1.0, PaperCrane=0.96,
             IronJailer=1.09, GaleReaper=1.01, Wukong=0.98, Nezha=0.98, IronFan=0.99, BullKing=1.14, Saltcrow=0.98, SamoomFaris=1.01, NightJasmine=0.95, Anchorman=1.07)
C = zs.ZstdCompressor(level=19, write_content_size=True)
FINE = dict(colour1=0.8, colour2=1.0, colour3=1.0, normal=1.2, rough=0.8, metal=0.9, glow=1.2)  # how much is rounded away


class Pack:
    def __init__(self, head):
        self.head, self.blocks, self.at = head, [], 0
        head["parts"] = {}

    def add(self, name, raw, **info):
        c = C.compress(raw)
        self.head["parts"][name] = dict(at=self.at, size=len(c), raw=len(raw), **info)
        self.blocks.append(c)
        self.at += len(c)

    def write(self, path):
        h = json.dumps(self.head, separators=(",", ":")).encode()
        blob = b"OSA2" + struct.pack("<I", len(h)) + h + b"".join(self.blocks)
        open(path, "wb").write(blob)
        return blob


def image(name, k, size=None, mode="L"):
    im = Image.open(f"{OUT}/{name}_{k}.png").convert(mode)
    return np.asarray(im.resize((size, size), Image.BOX) if size else im)


def pack(name):
    k = SCALE[name]
    z = np.load(f"{OUT}/{name}.npz")
    assert len(z["T"]) <= 20000 and len(z["V"]) < 60000, (name, len(z["T"]), len(z["V"]))
    K = z["K"].copy()
    K[:, :3, 3] *= k
    head = dict(hero=name, scale=k, bones=[dict(name=b, parent=PARENT.get(b), cf=[round(float(x), 6) for x in np.concatenate([K[i, :3, 3], K[i, :3, :3].ravel()])]) for i, b in enumerate(BONES)])
    p = Pack(head)
    for part in ("", "folded", "canopy"):
        path = f"{OUT}/{name}{part and '_' + part}.npz"
        if os.path.exists(path):
            z = np.load(path)
            raw, info = codec.mesh(z["V"] * k, z["T"], z["UV"], z["N"], z["W"])
            p.add(part or "mesh", raw, kind="mesh", **info)
    for s in (1, 2, 3):
        a = image(name, f"color{s}", None, "RGB")
        p.add(f"colour{s}", codec.picture(a, "colour", FINE[f"colour{s}"]), kind="colour", w=a.shape[1], h=a.shape[0])
    a = image(name, "normal", None, "RGB")[..., :2]
    p.add("normal", codec.picture(a, "normal", FINE["normal"]), kind="normal", w=a.shape[1], h=a.shape[0])
    for m in ("rough", "metal", "glow"):
        a = image(name, m, 512)
        if m != "glow" or a.max() > 40:
            p.add(m, codec.picture(a, "grey", FINE[m]), kind="grey", w=512, h=512)
    os.makedirs(DIST, exist_ok=True)
    blob = p.write(os.path.join(DIST, name + ".bin"))
    print(name, len(blob), "bytes", {k: v["size"] for k, v in head["parts"].items()}, flush=True)
    return dict(size=len(blob), sha=hashlib.sha256(blob).hexdigest())


def arena():
    """the stones of arena.py, their two textures and the list of where everything stands"""
    d, z = json.load(open(f"{OUT}/arena.json")), np.load(f"{OUT}/arena.npz")
    p = Pack(dict(hues=d["hues"], look={k: v["mat"] for k, v in d["look"].items()}, place=d["place"]))
    for name in d["look"]:
        raw, info = codec.mesh(*(z[f"{name}.{k}"] for k in ("V", "T", "UV", "N")), C=z[f"{name}.C"])
        p.add(name, raw, kind="mesh", **info)
    for k in ("stone", "pave"):
        for m, kind, fine in (("color", "colour", 1.2), ("normal", "normal", 1.6), ("rough", "grey", 1.2)):
            a = image(k, m, 512 if m == "rough" else None, "L" if m == "rough" else "RGB")
            p.add(k + "_" + m, codec.picture(a[..., :2] if m == "normal" else a, kind, fine), kind=kind, w=a.shape[1], h=a.shape[0])
    blob = p.write(os.path.join(DIST, "Arena.bin"))
    print("Arena", len(blob), "bytes", {k: v["size"] for k, v in p.head["parts"].items()}, flush=True)
    return dict(size=len(blob), sha=hashlib.sha256(blob).hexdigest())


def grounds():
    """the pieces of grounds.py with the sheet of craft.py"""
    d, z = json.load(open(f"{OUT}/grounds.json")), np.load(f"{OUT}/grounds.npz")
    p = Pack(dict(hues=d["hues"]))
    for name in sorted({k.split(".")[0] for k in z.files}):
        raw, info = codec.mesh(*(z[f"{name}.{k}"] for k in ("V", "T", "UV", "N")), C=z[f"{name}.C"])
        p.add(name, raw, kind="mesh", **info)
    for m, kind, fine in (("color", "colour", 0.8), ("normal", "normal", 1.3), ("rough", "grey", 1.2)):
        a = image("craft", m, 512 if m == "rough" else None, "L" if m == "rough" else "RGB")
        p.add("craft_" + m, codec.picture(a[..., :2] if m == "normal" else a, kind, fine), kind=kind, w=a.shape[1], h=a.shape[0])
    blob = p.write(os.path.join(DIST, "Grounds.bin"))
    print("Grounds", len(blob), "bytes", {k: v["size"] for k, v in p.head["parts"].items()}, flush=True)
    return dict(size=len(blob), sha=hashlib.sha256(blob).hexdigest())


if __name__ == "__main__":
    path = os.path.join(DIST, "index.json")
    index = json.load(open(path)) if os.path.exists(path) else dict(heroes={})
    index.setdefault("sets", {})
    for name in sys.argv[1:] or [*SCALE, "Arena", "Grounds"]:
        if name == "Arena":
            index["sets"][name] = arena()
        elif name == "Grounds":
            index["sets"][name] = grounds()
        else:
            index["heroes"][name] = pack(name)
    json.dump(index, open(path, "w"), indent=1, sort_keys=True)
