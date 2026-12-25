# draws the plans written by "lune run field.luau dump"
import json, math, sys
from PIL import Image, ImageDraw
S = 4
for f in json.load(open("shots/fields.json")):
    W, H = int(f["hx"] * 2 * S + 80), int(f["hz"] * 2 * S + 80)
    im = Image.new("RGB", (W, H), (228, 226, 220)); d = ImageDraw.Draw(im)
    p = lambda x, z: (W / 2 + x * S, H / 2 + z * S)
    d.rectangle([*p(-f["hx"], -f["hz"]), *p(f["hx"], f["hz"])], outline=(60, 60, 60), width=3)
    for z in f["zones"]:
        d.ellipse([*p(z["x"] - z["r"], z["z"] - z["r"]), *p(z["x"] + z["r"], z["z"] + z["r"])], fill=(244, 214, 130), outline=(170, 120, 20), width=3)
    for s in f["solids"]:
        c = (40, 60, 90) if s.get("pit") else (120, 90, 70) if s["h"] >= 5 else (170, 150, 120)
        if "r" in s: d.ellipse([*p(s["x"] - s["r"], s["z"] - s["r"]), *p(s["x"] + s["r"], s["z"] + s["r"])], fill=c)
        else:
            a = s.get("a", 0); co, si = math.cos(a), math.sin(a)
            q = [(s["x"] + lx * co + lz * si, s["z"] - lx * si + lz * co) for lx, lz in ((-s["hx"], -s["hz"]), (s["hx"], -s["hz"]), (s["hx"], s["hz"]), (-s["hx"], s["hz"]))]
            d.polygon([p(*v) for v in q], fill=c)
        d.text(p(s["x"], s["z"]), s["p"][:7], fill=(255, 255, 255) if "r" not in s or s["r"] > 3 else (0, 0, 0), anchor="mm")
    for n in f["nodes"]: d.ellipse([*p(n[0] - .7, n[1] - .7), *p(n[0] + .7, n[1] + .7)], fill=(200, 40, 40))
    for i, s in enumerate(f["spawns"]): d.ellipse([*p(s[0] - 1.6, s[1] - 1.6), *p(s[0] + 1.6, s[1] + 1.6)], fill=(40, 140, 60))
    for z in f["zones"]: d.text(p(z["x"], z["z"]), z["id"], fill=(0, 0, 0), anchor="mm")
    im.save(sys.argv[1] + "/" + f["name"] + ".png")
