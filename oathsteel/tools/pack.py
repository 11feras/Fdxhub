"""Packs the game into one file that Studio can fetch and unpack by itself: dist/oathsteel.json"""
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
os.makedirs(ROOT + "/dist", exist_ok=True)
data = dict(version=version, count=len(out), bytes=sum(len(s["src"].encode()) for s in out), scripts=out)
json.dump(data, open(ROOT + "/dist/oathsteel.json", "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))
print(version, len(out), "scripts", os.path.getsize(ROOT + "/dist/oathsteel.json"), "bytes")
