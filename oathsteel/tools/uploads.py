"""Joins the ids of the uploaded models (dist/art/uploaded.json, noted by tools/upload.luau) with the heads of the
model files: dist/models.json is all that tools/models.luau needs. A model whose file changed since is left out.
What tools/cloud.py sent later is added: materials, sharper sheets, plants, films of smoke and fire, and the heroes in
full detail. dist/art/wanted.json says what there should be, dist/art/cloud.json which ids it has; whatever has not
arrived whole is left out, and the game does without it.

    python3 tools/uploads.py            writes dist/models.json
    python3 tools/uploads.py test       invents an id for everything and writes tests/shots/models.json
    python3 tools/uploads.py preview    only for what is not sent yet, and writes tests/shots/preview.json"""
import json
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEST, PREVIEW = sys.argv[1:] == ["test"], sys.argv[1:] == ["preview"]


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
path = ROOT + "/dist/art/wanted.json"
want = json.load(open(path)) if os.path.exists(path) else {}
path = ROOT + "/dist/art/cloud.json"
sent = json.load(open(path)) if os.path.exists(path) else {}


class Missing(Exception):
    pass


def got(file):
    """the id under which the engine finds a file: of the picture or the mesh itself, not of the asset around it"""
    if TEST or PREVIEW:
        got.n = getattr(got, "n", 200000) + 1
        return str(got.n)
    if not sent.get(file, {}).get("use"):
        raise Missing(file)
    return sent[file]["use"]


def each(things, make):
    done, left = {}, []
    for k, v in things.items():
        try:
            done[k] = make(v)
        except Missing:
            left.append(k)
    if left:
        print("not here yet:", len(left), ", ".join(left[:6]))
    return done


def sheet(v):
    return dict({k: got(f) for k, f in v["maps"].items()}, **({"cut": True} if v.get("cut") else {}))


def mesh(v):
    return dict(id=got(v["file"]), **{k: v[k] for k in ("mid", "size", "bones") if v.get(k)})


materials = each(want.get("materials", {}), lambda v: dict(maps=sheet(v), tile=v["tile"], laid=v["laid"]))
if materials:
    out["Materials"] = dict(materials=materials)
for name, kit in want.get("kit", {}).items():
    have = each(kit, mesh)
    leaf = each({k: v for k, v in want["looks"].get(name, {}).items() if v.get("cut")}, sheet)
    for k, v in have.items():
        # a trunk without its crown would be a bare pole, and leaves are nothing without their pictures
        if leaf and (k.endswith("_leaf") or k + "_leaf" in have) and (not k.endswith("_leaf") or k[:-5] not in kit or k[:-5] in have):
            out[name]["kit"][k] = v
for name, looks in want.get("looks", {}).items():
    if name in out:
        out[name]["looks"].update(each(looks, sheet))
if "Pictures" in out:
    out["Pictures"]["pictures"].update(each(want.get("sprites", {}), got))
if TEST:
    bones = [["Hips", "Chest", "Head", "UArmR", "UArmL", "Cape1", "Cape2", "Cape3"], ["Hips", "Chest", "UArmR", "LArmR", "HandR", "UArmL", "LArmL", "HandL", "ThighR", "ShinR", "FootR", "ThighL", "ShinL", "FootL"], ["WeapR", "WeapL"]]
    n, fine = 90000, {}
    for name in [k for k, v in out.items() if "bones" in v and k != "Quillon"]:  # one hero without, so both ways are tried
        looks = {p: dict(colours=[str(n + 10 * i + j) for j in range(3)], normal=str(n + 10 * i + 4), rough=str(n + 10 * i + 5), metal=str(n + 10 * i + 6)) for i, p in enumerate(("Upper", "Lower", "Weapon"))}
        meshes = {p: dict(id=str(n + 40 + i), mid=[0.1, 3.0 + i, -0.2], size=[3, 3, 3], bones=bones[i]) for i, p in enumerate(("Upper", "Lower", "Weapon"))}
        meshes.update({f"Weapon_{k}": dict(id=str(n + 50 + i), mid=[0, 4, 0], size=[2, 2, 2]) for i, k in enumerate(out[name]["extra"])})
        fine[name] = dict(meshes=meshes, looks=looks)
        n += 100
else:
    fine = each(want.get("fine", {}), lambda v: dict(meshes={k: mesh(m) for k, m in v["meshes"].items()}, looks={k: dict(sheet(m), colours=[got(f) for f in m["colours"]]) for k, m in v["looks"].items()}))
for name, f in fine.items():
    if name in out:
        out[name]["fine"] = f
path = ROOT + ("/tests/shots/models.json" if TEST else "/tests/shots/preview.json" if PREVIEW else "/dist/models.json")
json.dump(out, open(path, "w"), separators=(",", ":"), sort_keys=True)
print(len(out), "models", os.path.getsize(path), "bytes", "without " + ", ".join(missing) if missing else "")
