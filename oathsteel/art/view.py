"""Quick grey pictures of a mesh, cast with rays: view.sheet(out.png, V, T, colours, angles)"""
import numpy as np
from PIL import Image


def caster(V, T):
    import trimesh
    from trimesh.ray.ray_pyembree import RayMeshIntersector
    m = trimesh.Trimesh(V, T, process=False)
    return m, RayMeshIntersector(m, scale_to_box=False)


def shot(V, T, C=None, yaw=0, pitch=5, centre=(0, 3.1, 0), tall=6.8, w=420, h=760, smooth=True, cast=None):
    m, R = cast or caster(V, T)
    a, b = np.radians(yaw), np.radians(pitch)
    f = np.array([np.sin(a) * np.cos(b), np.sin(b), -np.cos(a) * np.cos(b)])  # towards the camera
    right = np.array([-np.cos(a), 0, -np.sin(a)])
    up = np.cross(right, f) * -1
    s = tall / h
    X, Y = np.meshgrid((np.arange(w) - w / 2 + 0.5) * s, (h / 2 - np.arange(h) - 0.5) * s)
    O = np.asarray(centre) + f * 20 + X.reshape(-1, 1) * right + Y.reshape(-1, 1) * up
    D = np.repeat(-f[None], len(O), 0)
    tri = R.intersects_first(O, D)
    img = np.full((len(O), 3), (0.17, 0.18, 0.2))
    ok = tri >= 0
    t = tri[ok]
    n = m.face_normals[t]
    if smooth:
        tv = V[T[t]]
        dn = (np.cross(tv[:, 1] - tv[:, 0], tv[:, 2] - tv[:, 0]))
        den = (D[ok] * dn).sum(1)
        q = O[ok] + D[ok] * (((tv[:, 0] - O[ok]) * dn).sum(1) / np.where(np.abs(den) < 1e-9, 1e-9, den))[:, None]
        area = np.linalg.norm(dn, axis=1) + 1e-12
        u = np.linalg.norm(np.cross(tv[:, 1] - q, tv[:, 2] - q), axis=1) / area
        v = np.linalg.norm(np.cross(tv[:, 2] - q, tv[:, 0] - q), axis=1) / area
        N = m.vertex_normals[T[t]]
        n = N[:, 0] * u[:, None] + N[:, 1] * v[:, None] + N[:, 2] * np.clip(1 - u - v, 0, 1)[:, None]
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    key, fill = np.array([0.45, 0.7, 0]) + f * 0.6 + right * -0.5, f * 0.4 + right * 0.9
    key, fill = key / np.linalg.norm(key), fill / np.linalg.norm(fill)
    half_ = (key + f) / np.linalg.norm(key + f)
    lit = 0.16 + 0.74 * np.clip(n @ key, 0, 1) + 0.24 * np.clip(n @ fill, 0, 1) + 0.12 * np.clip(n[:, 1], 0, 1)
    spec = 0.28 * np.clip(n @ half_, 0, 1) ** 40
    col = np.full((ok.sum(), 3), 0.72) if C is None else np.asarray(C)[t]
    img[ok] = np.clip(col * lit[:, None] + spec[:, None], 0, 1)
    return Image.fromarray((img.reshape(h, w, 3) ** (1 / 1.7) * 255).astype(np.uint8))


def sheet(path, V, T, C=None, yaws=(0, 35, 90, 180), **o):
    c = caster(V, T)
    ims = [shot(V, T, C, yaw=y, cast=c, **o) for y in yaws]
    s = Image.new("RGB", (sum(i.width for i in ims) + 6 * (len(ims) - 1), ims[0].height), (255, 0, 255))
    x = 0
    for i in ims:
        s.paste(i, (x, 0))
        x += i.width + 6
    s.save(path)
