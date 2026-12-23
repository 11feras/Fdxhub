"""Packs the game so that Studio can fetch and unpack it by itself: dist/oathsteel.json holds the scripts and the
list of model files (dist/art, made by art/pack.py). The hero files are also written as text to build/art, from where
`rojo build -o Oathsteel.rbxl` puts them into a ready place."""
import base64
import hashlib
import json
import os
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIND = {".server.luau": "Script", ".client.luau": "LocalScript", ".luau": "ModuleScript"}

out = []
for top, _, files in sorted(os.walk(ROOT + "/src")):
    for f in sorted(files):
        for end, kind in KIND.items():
            if f.endswith(end):
                at = os.path.relpath(top, ROOT + "/src").split(os.sep)
                out.append(dict(at=at, name=f[:-len(end)], kind=kind, src=open(f"{top}/{f}", encoding="utf8").read()))
                break
version = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
# a text value in Studio holds 200000 characters; four characters carry three bytes
PIECE = 200000
index = json.load(open(ROOT + "/dist/art/index.json"))
index = {**index["heroes"], **index["sets"]}
art = {}
for hero, about in sorted(index.items()):
    blob = open(f"{ROOT}/dist/art/{hero}.bin", "rb").read()
    assert len(blob) == about["size"] and hashlib.sha256(blob).hexdigest() == about["sha"], f"{hero}: pack it again"
    text = base64.b64encode(blob).decode()
    home = f"{ROOT}/build/art/{hero}"
    os.makedirs(home, exist_ok=True)
    pieces = [text[i:i + PIECE] for i in range(0, len(text), PIECE)]
    for old in os.listdir(home):
        if old not in [f"{i + 1}.txt" for i in range(len(pieces))]:
            os.remove(f"{home}/{old}")
    for i, piece in enumerate(pieces):
        path = f"{home}/{i + 1}.txt"
        if not os.path.exists(path) or open(path).read() != piece:
            open(path, "w").write(piece)
    art[hero] = dict(size=len(blob), sum=sum(blob) % 65521, pieces=len(pieces))
os.makedirs(ROOT + "/dist", exist_ok=True)
data = dict(version=version, count=len(out), bytes=sum(len(s["src"].encode()) for s in out), scripts=out, art=art)
json.dump(data, open(ROOT + "/dist/oathsteel.json", "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
print(version, len(out), "scripts", os.path.getsize(ROOT + "/dist/oathsteel.json"), "bytes,", len(art), "model files", sum(a["size"] for a in art.values()), "bytes")
