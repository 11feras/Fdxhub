"""Writes the meshes of fine.py as .glb files, with bones and weights, for the upload through the Roblox Open Cloud.

    python glb.py Bellwarden ...        writes out/glb/<hero>_<page>.glb and notes middle, size and bones in out/glb/index.json"""
import json
import os
import struct
import sys
import numpy as np
from build import OUT, BONES


HOME = f"{OUT}/glb"


def write(path, V, T, UV, N, W=None, K=None, name="Body", C=None):
    """V in studs around the origin; W: weights for every bone; K: frames of the bones, moved like V; C: a colour for
    every corner, 0 to 1.
    Bones that carry nothing are left out. Returns the names of those that stay"""
    chunks, views, acc = [], [], []

    def put(a, kind, comp, target=None, bounds=False):
        raw = a.tobytes()
        at = sum(len(c) for c in chunks)
        chunks.append(raw + b"\0" * (-len(raw) % 4))
        v = dict(buffer=0, byteOffset=at, byteLength=len(raw))
        if target:
            v["target"] = target
        views.append(v)
        d = dict(bufferView=len(views) - 1, componentType=comp, count=len(a), type=kind)
        if bounds:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(d)
        return len(acc) - 1
    prim = dict(attributes=dict(POSITION=put(V.astype("<f4"), "VEC3", 5126, 34962, True), NORMAL=put(N.astype("<f4"), "VEC3", 5126, 34962), TEXCOORD_0=put(UV.astype("<f4"), "VEC2", 5126, 34962)),
                indices=put(T.astype("<u4").reshape(-1, 1), "SCALAR", 5125, 34963))
    if C is not None:
        c = np.concatenate([np.clip(C, 0, 1), np.ones((len(C), 1))], 1)
        prim["attributes"]["COLOR_0"] = put((c * 255 + 0.5).astype("u1"), "VEC4", 5121, 34962)
        acc[-1]["normalized"] = True
    doc = dict(asset=dict(version="2.0", generator="oathsteel"), scene=0, meshes=[dict(name=name, primitives=[prim])])
    names = []
    if W is not None:
        used = [i for i in range(W.shape[1]) if W[:, i].max() > 1e-4]
        w = W[:, used]
        top = np.argsort(-w, 1)[:, :4]
        if top.shape[1] < 4:
            top = np.pad(top, ((0, 0), (0, 4 - top.shape[1])))
        q = np.take_along_axis(w, top, 1).astype(np.float32)
        q[:, len(used):] = 0
        q /= q.sum(1, keepdims=True)
        top = np.where(q > 0, top, 0)
        prim["attributes"]["JOINTS_0"] = put(top.astype("<u2"), "VEC4", 5123, 34962)
        prim["attributes"]["WEIGHTS_0"] = put(q.astype("<f4"), "VEC4", 5126, 34962)
        inv = np.stack([np.linalg.inv(K[i]).T for i in used]).astype("<f4")  # glTF keeps matrices by columns
        doc["skins"] = [dict(joints=[2 + i for i in range(len(used))], inverseBindMatrices=put(inv.reshape(-1, 16), "MAT4", 5126), skeleton=1)]
        names = [BONES[i] for i in used]
        nodes = [dict(name=name, mesh=0, skin=0), dict(name="Rig", children=[2 + i for i in range(len(used))])]
        for i in used:
            m = K[i]
            nodes.append(dict(name=BONES[i], matrix=m.T.reshape(-1).tolist()))
        doc["nodes"], doc["scenes"] = nodes, [dict(nodes=[0, 1])]
    else:
        doc["nodes"], doc["scenes"] = [dict(name=name, mesh=0)], [dict(nodes=[0])]
    doc["bufferViews"], doc["accessors"] = views, acc
    blob = b"".join(chunks)
    doc["buffers"] = [dict(byteLength=len(blob))]
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)))
        f.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
        f.write(struct.pack("<II", len(blob), 0x004E4942) + blob)
    return names


def hero(name):
    os.makedirs(HOME, exist_ok=True)
    book = {}
    for f in sorted(os.listdir(OUT)):
        if not f.startswith(name + "_") or not f.endswith(".npz") or f[len(name) + 1:-4].split("_")[0] not in ("Upper", "Lower", "Weapon"):
            continue
        z = np.load(f"{OUT}/{f}")
        page = f[len(name) + 1:-4]
        V, K = z["V"].astype(float), z["K"].astype(float).copy()
        lo, hi = V.min(0), V.max(0)
        mid = (lo + hi) / 2
        K[:, :3, 3] -= mid
        skinned = "_" not in page  # an opened umbrella and the like hang on one bone as a whole
        bones = write(f"{HOME}/{name}_{page}.glb", V - mid, z["T"], z["UV"], z["N"], z["W"] if skinned else None, K if skinned else None, page)
        book[page] = dict(mid=mid.tolist(), size=(hi - lo).tolist(), bones=bones, tris=len(z["T"]))
    return book


if __name__ == "__main__":
    os.makedirs(HOME, exist_ok=True)
    path = f"{HOME}/index.json"
    index = json.load(open(path)) if os.path.exists(path) else {}
    for h in sys.argv[1:]:
        index[h] = hero(h)
        print(h, {k: (v["tris"], v["bones"]) for k, v in index[h].items()})
    json.dump(index, open(path, "w"))
