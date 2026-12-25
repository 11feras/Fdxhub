"""The second set of pictures and models: ground and wall materials, sharper sheets for the buildings, plants with real
leaves, films of fire, smoke and dust, and the heroes in full detail.

    python3 tools/cloud.py prepare            collects them from ART_OUT into ART_OUT/cloud and writes dist/art/wanted.json
    python3 tools/cloud.py upload [n]         sends what has no id yet to Roblox (Open Cloud); n files at most
    python3 tools/cloud.py list               what is still missing

The key never comes near this file: the request goes out with a placeholder and the network adds the real one. Ids are
noted in dist/art/cloud.json after every file, so an upload that was cut off goes on where it stopped.
tools/uploads.py turns wanted.json and cloud.json into dist/models.json."""
import concurrent.futures as cf
import json
import os
import subprocess
import sys
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.environ.get("ART_OUT", ROOT + "/art/out")
HOME = OUT + "/cloud"
WANTED, NOTED = ROOT + "/dist/art/wanted.json", ROOT + "/dist/art/cloud.json"
API = "https://apis.roblox.com/assets/v1/"

# ground and walls: how many studs one picture covers, and whether the engine may turn and mix it to hide the repeats
TILE = dict(Wood=8, Fabric=6)
LAID = {"Cobblestone", "Pavement", "Brick", "Wood", "WoodPlanks", "ClayRoofTiles", "Fabric", "Metal", "CorrodedMetal"}
# sheets for the pieces that are uploaded already, with the same places on them
SHEETS = dict(Grounds=dict(craft="craft2", leaf="leaf"), Arena=dict(stone="stone2", pave="pave2"))
PLANTS = "Tree Tree_leaf Pine Pine_leaf PineSnow PineSnow_leaf PineFar PineFar_leaf PineSnowFar PineSnowFar_leaf Bamboo_leaf Bush_leaf Grass_leaf Hay_leaf Reeds_leaf Ivy_leaf Lilies_leaf".split()
SPRITES = "Smoke Dust Flame Blood Clash Flakes Embers Leaves Petals Wisp Spark Trail Ring Shade Splat Crack Print Shaft".split()


def prepare():
    sys.path.insert(0, ROOT + "/art")
    import numpy as np
    from PIL import Image, ImageFile
    import glb
    ImageFile.MAXBLOCK = 2 ** 26  # a fine JPEG of a large picture must fit in one piece
    os.makedirs(HOME, exist_ok=True)
    todo = []

    def picture(src, name, alpha=False):
        """a picture without clear places is sent as a fine JPEG, which is a quarter of the size"""
        to = f"{HOME}/{name}.{'png' if alpha else 'jpg'}"
        if not os.path.exists(to) or os.path.getmtime(to) < os.path.getmtime(src):
            todo.append((src, to, alpha))
        return os.path.basename(to)

    def maps(src, name, kinds=("color", "normal", "rough", "metal", "glow"), alpha=False):
        return {k: picture(f"{src}_{k}.png", f"{name}_{k}", alpha and k == "color") for k in kinds if os.path.exists(f"{src}_{k}.png")}

    want = dict(materials={}, looks={}, kit={}, sprites={}, fine={})
    for f in sorted(os.listdir(OUT + "/mat")):
        if f.endswith("_color.png"):
            n = f[:-10]
            want["materials"][n] = dict(maps=maps(f"{OUT}/mat/{n}", "mat_" + n), tile=TILE.get(n, 10), laid=n in LAID)
    for file, sheets in SHEETS.items():
        want["looks"][file] = {k: dict(maps=maps(f"{OUT}/{v}", "sheet_" + v, alpha=k == "leaf"), cut=k == "leaf") for k, v in sheets.items()}
    data, kit, hues = np.load(OUT + "/grounds.npz"), {}, np.array(json.load(open(OUT + "/grounds.json"))["hues"])
    for n in PLANTS:
        V, T, UV, N, C = (data[f"{n}.{k}"] for k in ("V", "T", "UV", "N", "C"))
        mid = (V.min(0) + V.max(0)) / 2
        glb.write(f"{HOME}/kit_{n}.glb", V - mid, T, UV, N, name=n, C=hues[C // 32] * (C % 32 / 24)[:, None])  # a corner carries a hue and how much light reaches it
        kit[n] = dict(file=f"kit_{n}.glb", mid=mid.round(5).tolist(), size=(V.max(0) - V.min(0)).round(5).tolist(), tris=len(T))
    want["kit"]["Grounds"] = kit
    for n in SPRITES:
        want["sprites"][n] = picture(f"{OUT}/fx/{n}.png", "fx_" + n, True)
    index = json.load(open(OUT + "/glb/index.json")) if os.path.exists(OUT + "/glb/index.json") else {}
    for hero, pages in sorted(index.items()):
        meshes, looks = {}, {}
        for page, m in pages.items():
            name = f"{hero}_{page}"
            subprocess.run(["cp", "-u", f"{OUT}/glb/{name}.glb", f"{HOME}/hero_{name}.glb"], check=True)
            meshes[page] = dict(m, file=f"hero_{name}.glb")
            if "_" not in page:
                m2 = maps(f"{OUT}/{name}", "hero_" + name, ("normal", "rough", "metal", "glow"))
                looks[page] = dict(maps=m2, colours=[picture(f"{OUT}/{name}_color{i}.png", f"hero_{name}_color{i}") for i in (1, 2, 3)])
        want["fine"][hero] = dict(meshes=meshes, looks=looks)

    def convert(job):
        src, to, alpha = job
        im, part = Image.open(src), to + ".part"
        if alpha:
            im.convert("RGBA").save(part, "PNG", optimize=True)
        else:
            im.convert("RGB").save(part, "JPEG", quality=94, subsampling=0, optimize=True)
        assert os.path.getsize(part) < 19.5e6, to + " is too large"
        os.replace(part, to)
    with cf.ThreadPoolExecutor(3) as pool:
        list(pool.map(convert, todo))
    json.dump(want, open(WANTED, "w"), separators=(",", ":"), sort_keys=True)
    have = files(want)
    print(len(have), "files", round(sum(os.path.getsize(f"{HOME}/{f}") for f in have) / 1e6), "MB,", len(todo), "made new")


def files(want):
    """every file in the order it is most useful: what everybody sees first"""
    out = [*want["sprites"].values()]
    for m in want["materials"].values():
        out += m["maps"].values()
    for sheets in want["looks"].values():
        for s in sheets.values():
            out += s["maps"].values()
    for kit in want["kit"].values():
        out += [m["file"] for m in kit.values()]
    for hero in want["fine"].values():
        out += [m["file"] for m in hero["meshes"].values()]
        for s in hero["looks"].values():
            out += [*s["colours"], *s["maps"].values()]
    return out


def noted():
    return json.load(open(NOTED)) if os.path.exists(NOTED) else {}


def curl(*args):
    r = subprocess.run(["curl", "-sS", "--max-time", "180", "-H", "x-api-key: placeholder", "-w", "\n%{http_code}", *args], capture_output=True, text=True)
    body, _, code = r.stdout.rpartition("\n")
    try:
        body = json.loads(body)
    except ValueError:
        body = dict(message=(body or r.stderr)[:300])
    return int(code or 0), body


def send(name, creator, kind):
    """one file; returns its asset id. kind: what a picture is called there"""
    model = name.endswith(".glb")
    mime = "model/gltf-binary" if model else "image/png" if name.endswith(".png") else "image/jpeg"
    ask = dict(assetType="Model" if model else kind, displayName="Oathsteel " + name.rsplit(".", 1)[0][:40], description="Part of the game Oathsteel", creationContext=dict(creator=creator))
    for tries in range(8):
        code, body = curl("-X", "POST", API + "assets", "--form-string", "request=" + json.dumps(ask), "-F", f"fileContent=@{HOME}/{name};type={mime}")
        if code == 200:
            break
        if code in (429, 500, 502, 503, 504, 0):
            time.sleep(min(60, 4 * 2 ** tries))
            continue
        raise RuntimeError(f"{name}: {code} {body}")
    else:
        raise RuntimeError(f"{name}: {code} {body}")
    for wait in (1, 1, 2, 2, 3, 3, 5, 5, 8, 8, 10, 10, 15, 15, 20, 20, 30, 30):
        if body.get("done"):
            break
        time.sleep(wait)
        code, got = curl(API + body.get("path", "operations/" + str(body.get("operationId"))))
        if code == 200:
            body = got
    if not body.get("done") or "error" in body:
        raise RuntimeError(f"{name}: {body}")
    a = body["response"]
    return dict(id=str(a["assetId"]), state=(a.get("moderationResult") or {}).get("moderationState"), type=a.get("assetType"))


def upload(most, creator, kind, hands=4):
    want, ids = json.load(open(WANTED)), noted()
    todo = [f for f in files(want) if f not in ids][:most]
    lock, bad = threading.Lock(), []

    def one(f):
        if len(bad) > 5:
            return
        try:
            got = send(f, creator, kind)
        except Exception as e:
            bad.append(str(e))
            print("NOT", e, flush=True)
            return
        with lock:
            ids[f] = got
            json.dump(ids, open(NOTED + ".new", "w"), separators=(",", ":"), sort_keys=True)
            os.replace(NOTED + ".new", NOTED)
            print(len(ids), f, got, flush=True)
    with cf.ThreadPoolExecutor(hands) as pool:
        list(pool.map(one, todo))
    print("sent", len(todo) - len(bad), "failed", len(bad), "left", len([f for f in files(want) if f not in ids]))


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "list"
    if what == "prepare":
        prepare()
    elif what == "upload":
        # who owns the files is given from outside, so it is never written into this public place
        upload(int(sys.argv[2]) if len(sys.argv) > 2 else 10 ** 6, json.loads(os.environ["OATH_CREATOR"]), os.environ.get("OATH_PICTURE", "Image"))
    else:
        want, ids = json.load(open(WANTED)), noted()
        left = [f for f in files(want) if f not in ids]
        print(len(ids), "sent,", len(left), "left", left[:8])
