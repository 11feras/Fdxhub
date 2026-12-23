"""grounds.npz as one block of numbers for the browser (piece_view.mjs, ground_view.mjs)"""
import json
import sys
import numpy as np
O = sys.argv[1]
z = np.load(O + "/grounds.npz")
hues = np.array(json.load(open(O + "/grounds.json"))["hues"])
out, idx, at = [], {}, 0
for k in z.files:
    n, a = k.split(".")
    v = z[k]
    if a == "C":
        v = (hues[v // 32] * ((v % 32) / 24)[:, None]) ** 2.2
    v = v.astype(np.uint32 if a == "T" else np.float32).ravel()
    idx.setdefault(n, {})[a] = [at, len(v)]
    out.append(v.tobytes())
    at += len(out[-1])
open(O + "/kit.bin", "wb").write(b"".join(out))
json.dump(idx, open(O + "/kit.idx", "w"))
