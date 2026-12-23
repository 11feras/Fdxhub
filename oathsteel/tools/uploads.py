"""Joins the ids of the uploaded models (dist/art/uploaded.json, noted by tools/upload.luau) with the heads of the
model files: dist/models.json is all that tools/models.luau needs. A model whose file changed since is left out.

    python3 tools/uploads.py            writes dist/models.json
    python3 tools/uploads.py test       invents an id for everything and writes tests/shots/models.json"""
import json
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEST = sys.argv[1:] == ["test"]


def invent():
    ids, n = dict(Pictures=dict(parts={k: "1" for k in "Blade Glow Bolts Broken Star Badge PadPS PadXbox".split()})), 1000
    index = json.load(open(ROOT + "/dist/art/index.json"))
    for name in [*index["heroes"], *index["sets"]]:
        blob = open(f"{ROOT}/dist/art/{name}.bin", "rb").read()
        head = json.loads(blob[8:8 + struct.unpack("<I", blob[4:8])[0]])
        ids[name] = dict(sum=sum(blob) % 65521, parts={k: dict(id=str(n + i), mid=[0.5, 3.5, -0.7], size=[5, 7, 5]) for i, k in enumerate(head["parts"])})
        n += 100
    return ids


ids = invent() if TEST else json.load(open(ROOT + "/dist/art/uploaded.json"))
out, missing = {}, []
for name, note in sorted(ids.items()):
    if name == "Pictures":
        out[name] = dict(pictures=note["parts"])
        continue
    blob = open(f"{ROOT}/dist/art/{name}.bin", "rb").read()
    head = json.loads(blob[8:8 + struct.unpack("<I", blob[4:8])[0]])
    have = note["parts"]
    if note["sum"] != sum(blob) % 65521 or set(head["parts"]) != set(have):
        missing.append(name)
        continue
    mesh = {k: have[k] for k, i in head["parts"].items() if i["kind"] == "mesh"}
    pic = {k: have[k]["id"] for k, i in head["parts"].items() if i["kind"] != "mesh"}
    if "bones" in head:
        out[name] = dict(scale=head["scale"], bones=[dict(name=b["name"], cf=b["cf"]) for b in head["bones"]], body=mesh.pop("mesh"), extra=mesh,
                         colours=[pic[f"colour{i}"] for i in (1, 2, 3)], maps={k: v for k, v in pic.items() if not k.startswith("colour")})
    else:
        looks = {}
        for k, v in pic.items():
            sheet, kind = k.rsplit("_", 1)
            looks.setdefault(sheet, {})[kind] = v
        out[name] = dict(kit=mesh, looks=looks, list=json.dumps({k: head[k] for k in ("place", "look") if k in head}, separators=(",", ":")))
path = ROOT + ("/tests/shots" if TEST else "/dist") + "/models.json"
json.dump(out, open(path, "w"), separators=(",", ":"), sort_keys=True)
print(len(out), "models", os.path.getsize(path), "bytes", "without " + ", ".join(missing) if missing else "")
