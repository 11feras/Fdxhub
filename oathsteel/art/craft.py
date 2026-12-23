"""One sheet of four materials for the buildings of the two maps: timber, roof tiles, stone and a pale soft one for
plaster, snow, paint and leaves.

    python craft.py        needs stone.py run before; writes out/craft_color.png, _normal.png, _rough.png"""
import math
import numpy as np
from PIL import Image
from stone import SIZE, TILE, X, Y, noise, cells, step, mix, rgb, blur, save, OUT

PITCH = 1.25  # studs from one row of roof tiles to the next, in both directions


def timber():
    """old wood, the grain runs along u"""
    bend = Y + 0.020 * noise(3, 2, seed=201, oct=3)
    fib = noise(4, 70, seed=202, oct=4, gain=0.62, y=bend % 1)
    wide = noise(2, 14, seed=203, oct=3, y=bend % 1)
    a, _, k = cells(5, 204, X, bend % 1)
    knot = (1 - step(0.02, 0.24, a)) * (k > 0.70)
    split_ = step(0.50, 0.75, noise(3, 46, seed=205, oct=2, y=bend % 1))
    h = 0.030 * fib + 0.018 * wide - 0.055 * split_ + 0.02 * knot
    c = np.broadcast_to(rgb(148, 113, 82), X.shape + (3,)) * (1 + 0.42 * fib + 0.30 * wide)[..., None]
    c = mix(c, rgb(150, 142, 132) * (1 + 0.3 * fib)[..., None], step(-0.15, 0.45, noise(3, 5, seed=206, oct=4)) * 0.55)  # weathered grey
    c = mix(c, c * 0.42, np.maximum(split_ * 0.9, knot * 0.7))
    save("timber", c, h, 0.84 + 0.10 * fib - 0.04 * knot, 1.2)


def tiles():
    """half-round roof tiles; u across the roof, v from the eave up"""
    n = round(TILE / PITCH)
    u, v = X * n, Y * n
    i, j = np.floor(u).astype(int) % n, np.floor(v).astype(int) % n
    a, b = u - np.floor(u), v - np.floor(v)
    r = np.random.default_rng(210).random((n, n))
    s = np.abs(a - 0.5) / 0.30
    cover = np.where(s < 1, np.sqrt(np.clip(1 - s * s, 0, 1)), 0)  # the round tile over the joint of two flat ones
    flat_ = 0.25 * (np.minimum(a, 1 - a) / 0.2).clip(0, 1) * (s >= 1)
    lap = 1 - b  # every tile lies over the one below it
    h = 0.30 * cover + 0.05 * lap - 0.05 * flat_ + 0.012 * noise(24, seed=211, oct=4)
    edge = step(0.0, 0.06, b) * (1 - step(0.94, 1.0, b))
    c = np.broadcast_to(rgb(92, 112, 116), X.shape + (3,)) * (0.78 + 0.34 * r[j, i])[..., None]
    c = c * (0.50 + 0.50 * (cover * 0.9 + 0.12))[..., None] * (0.55 + 0.45 * edge)[..., None]
    c = c * (1 + 0.22 * noise(6, seed=212, oct=5))[..., None]
    c = mix(c, rgb(104, 118, 84) * (0.6 + 0.4 * cover)[..., None], step(0.10, 0.5, noise(4, seed=213, oct=5)) * 0.4)  # moss
    save("tiles", c, h, 0.62 + 0.12 * noise(12, seed=214, oct=3) + 0.1 * (1 - cover), 0.9)


def soft():
    big, fine = noise(4, seed=221, oct=6), noise(70, seed=222, oct=3, gain=0.7)
    h = 0.022 * big + 0.008 * fine
    c = np.broadcast_to(rgb(236, 236, 236), X.shape + (3,)) * (1 + 0.10 * big + 0.05 * fine)[..., None]
    c = mix(c, c * rgb(226, 220, 208), step(0.05, 0.5, noise(3, 2, seed=223, oct=5)) * 0.6)
    save("soft", c, h, 0.86 + 0.06 * fine, 1.0)


def sheet():
    """timber | tiles over stone | soft, each 512 wide"""
    half = SIZE // 2
    for m in ("color", "normal", "rough"):
        out = Image.new("L" if m == "rough" else "RGB", (SIZE, SIZE))
        for k, at in (("timber", (0, 0)), ("tiles", (half, 0)), ("stone", (0, half)), ("soft", (half, half))):
            im = Image.open(f"{OUT}/{k}_{m}.png").convert(out.mode).resize((half, half), Image.BOX)
            out.paste(im, at)
        out.save(f"{OUT}/craft_{m}.png")


if __name__ == "__main__":
    timber()
    tiles()
    soft()
    sheet()
