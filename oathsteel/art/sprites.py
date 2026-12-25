"""Draws the small pictures of the fight screen (guard blades, broken shield, clash star, gamepads) and
packs them into src/ReplicatedStorage/Oathsteel/Shared/Pictures.luau. Everything is made from maths here.
  python art/sprites.py [folder for PNG previews]"""
import base64, math, os, sys
import numpy as np
import zstandard
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../src/ReplicatedStorage/Oathsteel/Shared/Pictures.luau")
K = 4  # every picture is drawn this much larger, then shrunk


def shrink(rgba):
    h, w = rgba.shape[0] // K, rgba.shape[1] // K
    a = rgba[..., 3:4]
    pre = np.concatenate([rgba[..., :3] * a, a], 2).reshape(h, K, w, K, 4).mean((1, 3))
    a = pre[..., 3:4]
    rgb = np.where(a > 1e-4, pre[..., :3] / np.maximum(a, 1e-4), 1)
    return np.concatenate([rgb, a], 2)


def over(top, under):
    a, b = top[..., 3:4], under[..., 3:4]
    out = a + b * (1 - a)
    rgb = (top[..., :3] * a + under[..., :3] * b * (1 - a)) / np.maximum(out, 1e-5)
    return np.concatenate([rgb, out], 2)


def flat(color, alpha):
    return np.concatenate([np.ones(alpha.shape + (1,)) * np.array(color), alpha[..., None]], 2)


# ---------------------------------------------------------------- the guard sign: one curved steel blade
# The canvas is the whole sign, its middle is the middle of the ring; the left and right blades are the
# same picture turned by 120 degrees.
def blade_field(n):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    x, y = (x + 0.5) / n * 2 - 1, 1 - (y + 0.5) / n * 2
    r, t = np.hypot(x, y), np.degrees(np.arctan2(x, y))
    span = 53.0
    u = np.clip(np.abs(t) / span, 0, 1)
    inner = 0.625 - 0.012 * (1 - u)
    # the outer edge rises to a spike in the middle and falls in a hollow curve to the two points
    outer = inner + 0.004 + 0.092 * (1 - u) ** 0.62 + 0.15 * np.clip(1 - np.abs(t) / 19, 0, 1) ** 1.75
    return x, y, r, t, u, inner, outer, span


def blade():
    n = 256 * K
    x, y, r, t, u, inner, outer, span = blade_field(n)
    px = 2 / n
    d = np.minimum(np.minimum(r - inner, outer - r), (span - np.abs(t)) * math.pi / 180 * r)
    body = np.clip(d / px + 0.5, 0, 1)
    v = np.clip((r - inner) / np.maximum(outer - inner, 1e-3), 0, 1)
    # ground steel: a bright outer facet, a darker inner one, a thin light along the ridge and the edges
    side = np.clip(0.5 - t / span * 0.5, 0, 1)
    up, low = 0.80 + 0.20 * side, 0.50 + 0.20 * (1 - side)
    tone = np.where(v > 0.46, up, low)
    tone += 0.22 * np.exp(-((v - 0.46) / 0.07) ** 2)
    brushed = np.sin(t * 7.3) * 0.012 + np.sin(t * 17.9 + 1.7) * 0.010
    tone = np.clip(tone + brushed, 0, 1)
    rim = np.clip(d / px / (1.4 * K), 0, 1)
    tone = tone * rim + 1.0 * (1 - rim)
    steel = np.concatenate([np.repeat(tone[..., None], 3, 2), body[..., None]], 2)
    # a soft dark halo keeps it readable on snow and on fire
    halo = gaussian_filter(body, 2.6 * K) * 1.35
    line = np.clip(gaussian_filter(body, 0.9 * K) * 2.6, 0, 1)
    dark = flat([0.02, 0.02, 0.03], np.clip(np.maximum(halo * 0.55, line * 0.9), 0, 0.92))
    return shrink(over(steel, dark))


def glow():
    n = 256 * K // 2
    x, y, r, t, u, inner, outer, span = blade_field(n)
    d = np.minimum(np.minimum(r - inner, outer - r), (span - np.abs(t)) * math.pi / 180 * r)
    body = (d > -0.004).astype(np.float32)
    k = K / 2
    a = gaussian_filter(body, 3 * k) * 0.75 + gaussian_filter(body, 8 * k) * 0.95 + gaussian_filter(body, 18 * k) * 1.1
    out = flat([1, 1, 1], np.clip(a, 0, 1))
    h = n // K
    return out.reshape(h, K, h, K, 4).mean((1, 3))


# red lightning and sparks around the struck side, on the same canvas (drawn for the top blade)
def bolts():
    n = 256 * 2
    im = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(11)
    for i in range(9):
        t = math.radians(rng.uniform(-48, 48))
        r = rng.uniform(0.60, 0.74)
        p = [(r * math.sin(t), r * math.cos(t))]
        way = t + rng.uniform(-0.9, 0.9)
        for _ in range(rng.integers(3, 6)):
            way += rng.uniform(-0.8, 0.8)
            s = rng.uniform(0.035, 0.075)
            p.append((p[-1][0] + math.sin(way) * s, p[-1][1] + math.cos(way) * s))
        q = [((a + 1) / 2 * n, (1 - b) / 2 * n) for a, b in p]
        d.line(q, fill=255, width=2, joint="curve")
    for i in range(26):
        t = math.radians(rng.uniform(-60, 60))
        r = rng.uniform(0.74, 0.97)
        s = rng.uniform(0.012, 0.05)
        a, b = r * math.sin(t), r * math.cos(t)
        way = t + rng.uniform(-0.5, 0.5)
        e = (a + math.sin(way) * s, b + math.cos(way) * s)
        d.line([((a + 1) / 2 * n, (1 - b) / 2 * n), ((e[0] + 1) / 2 * n, (1 - e[1]) / 2 * n)], fill=235, width=int(rng.integers(2, 4)))
    a = np.asarray(im, np.float32) / 255
    a = np.clip(a + gaussian_filter(a, 3) * 1.6 + gaussian_filter(a, 9) * 1.1, 0, 1)
    h = n // 2
    return flat([1, 1, 1], a).reshape(h, 2, h, 2, 4).mean((1, 3))


# ---------------------------------------------------------------- the broken guard
def shield_path(s):
    # half of the outline from the top middle down to the point, mirrored
    half = [(0, 1.0), (0.18, 0.90), (0.42, 0.82), (0.72, 0.80), (0.74, 0.34), (0.70, 0.02), (0.60, -0.30), (0.42, -0.60), (0.20, -0.86), (0, -1.02)]
    p = half + [(-a, b) for a, b in reversed(half[1:-1])]
    return [(a * s, b * s) for a, b in p]


def broken():
    n = 208 * K
    c = lambda pts: [((a * 0.72 + 1) / 2 * n, (1 - b * 0.72) / 2 * n) for a, b in pts]
    def mask(draw):
        im = Image.new("L", (n, n), 0)
        draw(ImageDraw.Draw(im))
        return np.asarray(im, np.float32) / 255
    outer = mask(lambda d: d.polygon(c(shield_path(1.0)), fill=255))
    gap = mask(lambda d: d.polygon(c(shield_path(0.84)), fill=255))
    core = mask(lambda d: d.polygon(c(shield_path(0.74)), fill=255))
    # cracks: a hole in the middle with torn arms that split towards the rim
    arms = [
        ([(0.04, 0.10), (-0.10, 0.30), (-0.05, 0.46), (-0.26, 0.62), (-0.40, 0.92)], 0.10),
        ([(0.06, 0.12), (0.22, 0.24), (0.20, 0.44), (0.34, 0.58), (0.36, 0.92)], 0.085),
        ([(0.10, 0.04), (0.32, -0.02), (0.44, -0.16), (0.86, -0.20)], 0.075),
        ([(-0.04, 0.02), (-0.24, 0.06), (-0.40, -0.08), (-0.88, -0.06)], 0.08),
        ([(0.02, -0.04), (-0.10, -0.28), (0.02, -0.46), (-0.12, -0.66), (-0.06, -0.98)], 0.10),
        ([(0.06, -0.06), (0.18, -0.30), (0.34, -0.42), (0.40, -0.70)], 0.06),
        ([(-0.26, 0.62), (-0.44, 0.50), (-0.80, 0.52)], 0.05),
    ]
    def crack(d):
        for pts, w in arms:
            m = len(pts) - 1
            left, right = [], []
            for i, (a, b) in enumerate(pts):
                q, o = pts[max(0, i - 1)], pts[min(m, i + 1)]
                dx, dy = o[0] - q[0], o[1] - q[1]
                l = math.hypot(dx, dy)
                k = w * (1 - 0.82 * i / m) * (1.25 if i % 2 == 0 else 0.7) / 2
                left.append((a - dy / l * k, b + dx / l * k))
                right.append((a + dy / l * k, b - dx / l * k))
            d.polygon(c(left + right[::-1]), fill=255)
        d.polygon(c([(-0.06, 0.24), (0.14, 0.30), (0.22, 0.10), (0.10, -0.12), (-0.08, -0.16), (-0.16, 0.04)]), fill=255)
    hole = mask(crack)
    shape = np.clip(outer - gap, 0, 1) + core
    solid = np.clip(shape * (1 - hole), 0, 1)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n * 2 - 1
    heat = np.clip(1.05 - np.hypot(x, y + 0.02) * 1.05, 0, 1)
    rim = np.clip(solid - gaussian_filter(solid, 2.2 * K), 0, 1) * 1.6
    rgb = np.stack([np.ones_like(x), 0.10 + 0.42 * heat ** 1.5 + 0.5 * rim, 0.08 + 0.30 * heat ** 1.8 + 0.45 * rim], 2)
    body = np.concatenate([np.clip(rgb, 0, 1), solid[..., None]], 2)
    dark = flat([0.16, 0.0, 0.0], np.clip(gap * 0.62 + outer * 0.2, 0, 0.7) * (1 - 0.35 * hole))
    a = gaussian_filter(solid, 3 * K) * 0.7 + gaussian_filter(solid, 10 * K) * 0.75
    red = flat([1.0, 0.08, 0.05], np.clip(a, 0, 0.9))
    return shrink(over(body, over(dark, red)))


# ---------------------------------------------------------------- steel on steel: a white core with golden rays
def star():
    n = 192 * 2
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    x, y = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1
    r, t = np.hypot(x, y), np.arctan2(y, x)
    a = np.exp(-(r / 0.10) ** 2) * 1.4 + np.exp(-(r / 0.26) ** 2) * 0.55
    rng = np.random.default_rng(4)
    for i in range(34):
        w, long = rng.uniform(0.010, 0.030), rng.uniform(0.35, 0.98) ** 1.3
        d = np.abs((t - rng.uniform(-math.pi, math.pi) + math.pi) % (2 * math.pi) - math.pi)
        a += np.exp(-(d * np.maximum(r, 0.05) / (w * (0.35 + r))) ** 2) * np.clip(1 - r / long, 0, 1) ** 1.3 * 0.75
    a *= np.clip((1 - r) / 0.15, 0, 1)
    a = np.clip(a, 0, 1)
    warm = np.clip((r - 0.08) / 0.5, 0, 1)[..., None]
    rgb = np.array([1, 1, 0.97]) * (1 - warm) + np.array([1, 0.68, 0.26]) * warm
    out = np.concatenate([rgb, a[..., None]], 2)
    h = n // 2
    return out.reshape(h, 2, h, 2, 4).mean((1, 3))


# ---------------------------------------------------------------- a small heater shield behind an emblem
def badge():
    n = 96 * K
    c = lambda s: [((a + 1) / 2 * n, (1 - b) / 2 * n) for a, b in shield_path(s)]
    im = Image.new("L", (n, n), 0)
    ImageDraw.Draw(im).polygon(c(0.94), fill=255)
    out = np.asarray(im, np.float32) / 255
    im = Image.new("L", (n, n), 0)
    ImageDraw.Draw(im).polygon(c(0.80), fill=255)
    core = np.asarray(im, np.float32) / 255
    y = np.linspace(1, 0.62, n)[:, None] * np.ones((1, n))
    tone = np.where(core > 0.5, y * 0.80, 1.0)
    return shrink(np.concatenate([np.repeat(tone[..., None], 3, 2), out[..., None]], 2))


# ---------------------------------------------------------------- the two gamepads, white lines
def curve(points, steps=14):
    # a closed Catmull-Rom line through the points
    out, m = [], len(points)
    for i in range(m):
        p0, p1, p2, p3 = (np.array(points[(i + k) % m], float) for k in (-1, 0, 1, 2))
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)))
    return out


def pad(kind):
    W, H = 160 * K, 112 * K
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im)
    P = lambda a, b: (W / 2 + a * W / 2, H / 2 - b * W / 2)  # both axes in half widths
    lw = int(2.3 * K)
    def line(pts, w=lw, close=False):
        q = [P(*p) for p in pts]
        d.line(q + (q[:2] if close else []), fill=255, width=w, joint="curve")
    def ring(x, y, r, w=lw, fill=None):
        a, b = P(x - r, y + r), P(x + r, y - r)
        d.ellipse([a, b], outline=255, width=w, fill=fill)
    if kind == "ps":
        half = [(0.0, 0.50), (0.30, 0.50), (0.42, 0.53), (0.62, 0.52), (0.74, 0.42), (0.84, 0.14), (0.90, -0.24), (0.86, -0.50), (0.72, -0.55), (0.60, -0.40), (0.48, -0.16), (0.30, -0.10)]
        line(curve(half + [(0, -0.10)] + [(-a, b) for a, b in reversed(half[1:])]), close=True)
        line([(-0.31, 0.49), (-0.27, 0.17), (-0.22, 0.12), (0.22, 0.12), (0.27, 0.17), (0.31, 0.49)], int(1.7 * K))
        for s in (-1, 1): ring(s * 0.255, -0.03, 0.105)
        for a, b in ((0, 0.10), (0, -0.10), (0.10, 0), (-0.10, 0)): ring(0.585 + a, 0.27 + b, 0.044, int(1.6 * K))
        x, y, a, b = -0.585, 0.27, 0.038, 0.13
        line([(x - a, y + b), (x + a, y + b), (x + a, y + a), (x + b, y + a), (x + b, y - a), (x + a, y - a), (x + a, y - b), (x - a, y - b), (x - a, y - a), (x - b, y - a), (x - b, y + a), (x - a, y + a)], int(1.6 * K), True)
    else:
        half = [(0.0, 0.44), (0.24, 0.45), (0.36, 0.54), (0.58, 0.51), (0.72, 0.36), (0.84, 0.02), (0.90, -0.34), (0.82, -0.56), (0.68, -0.54), (0.50, -0.28), (0.34, -0.18)]
        line(curve(half + [(0, -0.18)] + [(-a, b) for a, b in reversed(half[1:])]), close=True)
        ring(-0.52, 0.24, 0.115)
        ring(0.25, -0.02, 0.105)
        ring(0, 0.30, 0.065, int(1.8 * K), 255)
        for a, b in ((0, 0.10), (0, -0.10), (0.10, 0), (-0.10, 0)): ring(0.53 + a, 0.24 + b, 0.044, int(1.6 * K))
        x, y, a, b = -0.25, -0.02, 0.036, 0.115
        line([(x - a, y + b), (x + a, y + b), (x + a, y + a), (x + b, y + a), (x + b, y - a), (x + a, y - a), (x + a, y - b), (x - a, y - b), (x - a, y - a), (x - b, y - a), (x - b, y + a), (x - a, y + a)], int(1.6 * K), True)
        for s in (-1, 1): ring(s * 0.13, 0.14, 0.022, int(1.4 * K), 255)
    a = np.asarray(im, np.float32) / 255
    return shrink(flat([1, 1, 1], a))


PICS = {"Blade": blade, "Glow": glow, "Bolts": bolts, "Broken": broken, "Star": star, "Badge": badge, "PadPS": lambda: pad("ps"), "PadXbox": lambda: pad("xbox")}


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else None
    rows, total = [], 0
    for name, fn in PICS.items():
        a = np.clip(fn() * 255 + 0.5, 0, 255).astype(np.uint8)
        a[a[..., 3] == 0] = 0
        h, w = a.shape[:2]
        if folder: Image.fromarray(a, "RGBA").save(os.path.join(folder, name + ".png"))
        grey = bool((a[..., 0] == a[..., 1]).all() and (a[..., 1] == a[..., 2]).all())
        planes = [a[..., 0], a[..., 3]] if grey else [a[..., i] for i in range(4)]
        # every plane as differences along the row: smooth pictures shrink a lot better
        raw = b"".join(np.diff(p.astype(np.int16), axis=1, prepend=0).astype(np.uint8).tobytes() for p in planes)
        text = base64.b64encode(zstandard.ZstdCompressor(level=22).compress(raw)).decode()
        total += len(text)
        rows.append('\t%s = { w = %d, h = %d, planes = %d, data = "%s" },' % (name, w, h, len(planes), text))
        print(name, w, h, "grey" if grey else "colour", len(text))
    with open(OUT, "w") as f:
        f.write("-- OATHSTEEL: the small pictures of the fight screen, made by art/sprites.py. Zstd, then base64; one plane\n-- after the other (grey and alpha, or red, green, blue and alpha), each row stored as differences.\nreturn {\n" + "\n".join(rows) + "\n}\n")
    print("total", total)


main()
