"""Real pictures of finished heroes (Cycles): render.py out.png yaw,yaw Hero[:skin][@n] ...  [--close] [--head] [--fine] [--pose file.json]

--fine draws the three meshes of fine.py instead of the single one.
file.json comes from tests/pose.luau; @n takes its n-th pose, without it the heroes take them in order."""
import json
import math
import os
import sys
import numpy as np
import bpy
import addon_utils

OUT = os.environ.get("ART_OUT", "/tmp/claude-0/s/025640417456/scratchpad/bl/out")
args = [a for a in sys.argv[1:] if not a.startswith("--")]
close, headshot, FINE = "--close" in sys.argv, "--head" in sys.argv, "--fine" in sys.argv
path, yaws, heroes = args[0], [float(y) for y in args[1].split(",")], args[2:]


def scene(w, h, spp):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable("cycles")
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device, s.cycles.samples, s.cycles.use_denoising = "CPU", spp, True
    s.render.resolution_x, s.render.resolution_y, s.render.film_transparent = w, h, False
    s.view_settings.view_transform = "AgX" if "AgX" in [v.name for v in bpy.types.ColorManagedViewSettings.bl_rna.properties["view_transform"].enum_items] else "Standard"
    s.view_settings.exposure = 0.35
    W = bpy.data.worlds.new("w")
    s.world = W
    W.use_nodes = True
    n = W.node_tree
    bg = n.nodes.get("Background") or n.nodes.new("ShaderNodeBackground")
    tc, sep, ramp = n.nodes.new("ShaderNodeTexCoord"), n.nodes.new("ShaderNodeSeparateXYZ"), n.nodes.new("ShaderNodeValToRGB")
    n.links.new(tc.outputs["Generated"], sep.inputs[0])
    mr = n.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -1
    n.links.new(sep.outputs["Z"], mr.inputs[0])
    n.links.new(mr.outputs[0], ramp.inputs[0])
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.40, (0.05, 0.045, 0.05, 1)
    e[1].position, e[1].color = 0.52, (0.95, 0.62, 0.42, 1)
    q = ramp.color_ramp.elements.new(0.60)
    q.color = (0.45, 0.48, 0.62, 1)
    q = ramp.color_ramp.elements.new(0.95)
    q.color = (0.16, 0.22, 0.36, 1)
    n.links.new(ramp.outputs[0], bg.inputs[0])
    bg.inputs[1].default_value = 0.85
    return s


def light(kind, loc, power, color, size=2.0, at=(0, 0, 3.3)):
    from mathutils import Vector
    l = bpy.data.lights.new("l", kind)
    l.energy, l.color = power, color
    if kind == "AREA":
        l.size = size
    else:
        l.angle = 0.05
    o = bpy.data.objects.new("l", l)
    o.location = loc
    o.rotation_euler = (Vector(at) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(o)


def material(name, skin):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, b = m.node_tree, None
    b = n.nodes["Principled BSDF"]

    def tex(k, data):
        t = n.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(f"{OUT}/{name}_{k}.png")
        if data:
            t.image.colorspace_settings.name = "Non-Color"
        return t.outputs[0]
    n.links.new(tex(f"color{skin}", False), b.inputs["Base Color"])
    n.links.new(tex("rough", True), b.inputs["Roughness"])
    n.links.new(tex("metal", True), b.inputs["Metallic"])
    nm = n.nodes.new("ShaderNodeNormalMap")
    n.links.new(tex("normal", True), nm.inputs["Color"])
    n.links.new(nm.outputs[0], b.inputs["Normal"])
    return m


def add(name, skin, x, turn, pose):
    if FINE and "_" not in name:
        for page in ("Upper", "Lower", "Weapon"):
            add(f"{name}_{page}", skin, x, turn, pose)
        return
    z = np.load(f"{OUT}/{name}.npz")
    V, T, UV = z["V"].astype(float), z["T"], z["UV"]
    if pose:
        K = z["K"]
        M = np.stack([np.array(pose[b]).reshape(4, 4) for b in BONES]) @ np.linalg.inv(K)
        H = np.concatenate([V, np.ones((len(V), 1))], 1)
        V = np.einsum("vb,bij,vj->vi", z["W"], M, H)[:, :3]
    a = math.radians(turn)
    V = V @ np.array([[math.cos(a), 0, -math.sin(a)], [0, 1, 0], [math.sin(a), 0, math.cos(a)]])
    P = np.stack([-V[:, 0] + x, V[:, 2], V[:, 1]], 1)  # the front looks at -Y, the hero's right is on the left of the picture
    me = bpy.data.meshes.new(name)
    me.from_pydata(P.tolist(), [], T.tolist())
    uv = me.uv_layers.new(name="uv")
    U = UV[T.ravel()]
    uv.data.foreach_set("uv", np.stack([U[:, 0], 1 - U[:, 1]], 1).ravel().astype(np.float32))
    me.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
    me.materials.append(material(name, skin))
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)


BONES = "Hips Chest Head UArmR LArmR HandR UArmL LArmL HandL ThighR ShinR FootR ThighL ShinL FootL Cape1 Cape2 Cape3 WeapR WeapL".split()
POSE = None
if "--pose" in sys.argv:
    POSE = json.load(open(sys.argv[sys.argv.index("--pose") + 1]))
    args.remove(sys.argv[sys.argv.index("--pose") + 1])
    heroes = args[2:]
n = len(heroes) * len(yaws)
spp = 40
W1, H1 = (480, 480) if headshot else (520, 760) if not close else (640, 640)
if n > 4:
    W1, H1, spp = (360, 360, 24) if headshot else (380, 560, 28)
s = scene(W1 * n, H1, int(os.environ.get("ART_SPP", spp)))
wide = 2.3 if headshot else 4.6 if not close else 2.6
i = 0
for j, h in enumerate(heroes):
    h, _, nth = h.partition("@")
    name, _, skin = h.partition(":")
    for y in yaws:
        add(name, int(skin or 1), (i - (n - 1) / 2) * wide, y, POSE and POSE[int(nth or j)])
        i += 1
pl = bpy.data.meshes.new("floor")
pl.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)])
fm = bpy.data.materials.new("f")
fm.use_nodes = True
fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.10, 0.095, 0.10, 1)
fm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.8
pl.materials.append(fm)
bpy.context.collection.objects.link(bpy.data.objects.new("floor", pl))
if headshot:
    light("AREA", (-1, -9, 6.5), 260, (1.0, 0.93, 0.86), 5, (0, 0, 5.8))
light("SUN", (-6, -9, 12), 3.4, (1.0, 0.86, 0.70))
light("AREA", (9, 7, 7), 900, (0.50, 0.66, 1.0), 6)
light("AREA", (-10, 8, 4), 500, (1.0, 0.55, 0.30), 5)
cam = bpy.data.cameras.new("c")
cam.type = "ORTHO"
cam.ortho_scale = max(wide * n, wide * n * H1 / (W1 * n)) if False else wide * n
co = bpy.data.objects.new("c", cam)
from mathutils import Vector
tgt = Vector((0, 0, 5.85 if headshot else 3.15 if not close else 5.0))
co.location = tgt + Vector((0, -20, 2.4))
co.rotation_euler = (tgt - co.location).to_track_quat("-Z", "Y").to_euler()
bpy.context.collection.objects.link(co)
s.camera = co
if W1 * n < H1:
    cam.sensor_fit = "HORIZONTAL"
s.render.filepath = path
bpy.ops.render.render(write_still=True)
