"""Small files for meshes and pictures that Luau can unpack quickly.

Pictures are cut into 8 x 8 blocks and turned into waves (cosine transform), the way JPEG does it; waves too fine
to notice are rounded away. The numbers of all blocks are stored wave by wave, so Zstandard packs them well.
Meshes are stored as small steps from one corner to the next. `unpicture` and `unmesh` are the reference readers:
Client/ArtCodec.luau must give the same result."""
import numpy as np
import numba as nb
from scipy.fft import dctn, idctn

LUMA = np.array([[16, 11, 10, 16, 24, 40, 51, 61], [12, 12, 14, 19, 26, 58, 60, 55], [14, 13, 16, 24, 40, 57, 69, 56], [14, 17, 22, 29, 51, 87, 80, 62],
                 [18, 22, 37, 56, 68, 109, 103, 77], [24, 35, 55, 64, 81, 104, 113, 92], [49, 64, 78, 87, 103, 121, 120, 101], [72, 92, 95, 98, 112, 100, 103, 99]], float)
CHROMA = np.full((8, 8), 18.0)
RELIEF = np.fromfunction(lambda i, j: 10 + 1.6 * (i + j), (8, 8))
ZIG = np.array(sorted(range(64), key=lambda i: (i // 8 + i % 8, i // 8 if (i // 8 + i % 8) % 2 else i % 8)))


def table(base, s):
    q = np.clip(np.round(base * s), 8, 255)
    q[0, 0] = 8
    return q


def plane(p, q):
    """p: h x w of 0..255. Returns bytes: q in zigzag order (64), last wave of every block, then the waves"""
    h, w = p.shape
    b = (p.astype(float) - 128).reshape(h // 8, 8, w // 8, 8).transpose(0, 2, 1, 3)
    c = np.clip(np.round(dctn(b, axes=(2, 3), norm="ortho") / q), -127, 127).astype(np.int8).reshape(-1, 64)[:, ZIG]
    last = np.where((c != 0).any(1), 63 - np.argmax(c[:, ::-1] != 0, 1), 0).astype(np.uint8)
    d = c[:, 0].astype(np.int16)
    c[1:, 0] = (d[1:] - d[:-1]).astype(np.int8)  # wraps around, the reader adds the same way
    return q.reshape(-1)[ZIG].astype(np.uint8).tobytes() + last.tobytes() + c.T.tobytes()


def unplane(raw, w, h):
    n = w * h // 64
    a = np.frombuffer(raw, np.uint8)
    q = np.zeros(64)
    q[ZIG] = a[:64]
    c = np.zeros((n, 64))
    c[:, ZIG] = a[64 + n:].view(np.int8).reshape(64, n).T
    c[:, 0] = np.cumsum(a[64 + n:64 + 2 * n].view(np.int8).astype(np.int64)).astype(np.int8)
    b = idctn((c * q).reshape(h // 8, w // 8, 8, 8), axes=(2, 3), norm="ortho") + 128
    return np.clip(np.floor(b + 0.5), 0, 255).astype(np.uint8).transpose(0, 2, 1, 3).reshape(h, w)


def size_of(w, h):
    return 64 + w * h // 64 * 65


def picture(im, kind, s):
    """im: h x w x 3 (colour), h x w x 2 (normal) or h x w (grey), 0..255"""
    im = np.asarray(im).astype(float)
    if kind == "colour":
        h, w = im.shape[:2]
        y = 0.299 * im[..., 0] + 0.587 * im[..., 1] + 0.114 * im[..., 2]
        half = lambda x: np.clip(x, 0, 255).reshape(h // 2, 2, w // 2, 2).mean((1, 3))
        return plane(y, table(LUMA, s)) + plane(half((im[..., 2] - y) / 1.772 + 128), table(CHROMA, s)) + plane(half((im[..., 0] - y) / 1.402 + 128), table(CHROMA, s))
    if kind == "normal":
        return plane(im[..., 0], table(RELIEF, s)) + plane(im[..., 1], table(RELIEF, s))
    return plane(im, table(LUMA, s))


def unpicture(raw, kind, w, h):
    """RGBA, h x w x 4"""
    out = np.full((h, w, 4), 255, np.uint8)
    a, b = size_of(w, h), size_of(w // 2, h // 2)
    if kind == "colour":
        y = unplane(raw[:a], w, h).astype(float)
        up = lambda x: np.repeat(np.repeat(x, 2, 0), 2, 1).astype(float) - 128
        cb, cr = up(unplane(raw[a:a + b], w // 2, h // 2)), up(unplane(raw[a + b:], w // 2, h // 2))
        rgb = np.stack([y + 1.402 * cr, y - 0.344136 * cb - 0.714136 * cr, y + 1.772 * cb], -1)
        out[..., :3] = np.clip(np.floor(rgb + 0.5), 0, 255)
    elif kind == "normal":
        x, y = unplane(raw[:a], w, h).astype(float), unplane(raw[a:], w, h).astype(float)
        nx, ny = x / 127.5 - 1, y / 127.5 - 1
        out[..., 0], out[..., 1] = x, y
        out[..., 2] = np.floor(np.sqrt(np.maximum(1 - nx * nx - ny * ny, 0)) * 127.5 + 128)
    else:
        out[..., :3] = unplane(raw, w, h)[..., None]
    return out


# ---------------------------------------------------------------- meshes
@nb.jit(nopython=True, cache=True)
def _walk(T, start, adj, nbr):
    """an order of triangles in which each one touches one drawn just before"""
    n = len(T)
    done = np.zeros(n, np.bool_)
    out = np.empty(n, np.int64)
    stack = np.empty(n * 4, np.int64)
    k = 0
    for s0 in range(n):
        s = start[s0]
        if done[s]:
            continue
        top = 0
        stack[0] = s
        top = 1
        while top:
            top -= 1
            t = stack[top]
            if done[t]:
                continue
            while t >= 0:
                done[t] = True
                out[k] = t
                k += 1
                nxt = -1
                for i in range(3):
                    o = nbr[t, i]
                    if o >= 0 and not done[o]:
                        if nxt >= 0:
                            stack[top] = nxt
                            top += 1
                        nxt = o
                t = nxt
    return out


def order(T, nv):
    """triangles in a walk over the surface, vertices in the order they are first met. Returns new T, old vertex of every new one"""
    e = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
    who = np.tile(np.arange(len(T)), 3)
    side = np.repeat(np.arange(3), len(T))
    s = np.sort(e, 1)
    o = np.lexsort((s[:, 1], s[:, 0]))
    same = (s[o][1:] == s[o][:-1]).all(1)
    nbr = np.full((len(T), 3), -1, np.int64)
    a, b = o[:-1][same], o[1:][same]
    nbr[who[a], side[a]] = who[b]
    nbr[who[b], side[b]] = who[a]
    w = _walk(T.astype(np.int64), np.arange(len(T)), nbr, nbr)
    T = T[w]
    # turn every triangle so that a corner met for the first time comes last
    new, rank = np.full(nv, -1), 0
    old = []
    R = np.empty_like(T)
    for i, t in enumerate(T.tolist()):
        for k in range(3):
            if new[t[k]] >= 0 and new[t[(k + 1) % 3]] >= 0:
                t = t[k:] + t[:k]
                break
        for v in t:
            if new[v] < 0:
                new[v] = rank
                rank += 1
                old.append(v)
        R[i] = [new[v] for v in t]
    return R, np.array(old)


def zigzag(d):
    d = d.astype(np.int64)
    return np.where(d >= 0, d * 2, -d * 2 - 1).astype(np.int64)


def two(x):
    """numbers below 65536 as a row of low bytes and a row of high bytes"""
    x = x.astype("<u2")
    return (x & 255).astype(np.uint8).tobytes() + (x >> 8).astype(np.uint8).tobytes()


def octa(N):
    n = N / (np.abs(N).sum(1, keepdims=True) + 1e-12)
    x, y = n[:, 0], n[:, 1]
    fx = np.where(n[:, 2] < 0, (1 - np.abs(y)) * np.where(x >= 0, 1, -1), x)
    fy = np.where(n[:, 2] < 0, (1 - np.abs(x)) * np.where(y >= 0, 1, -1), y)
    return np.round(np.stack([fx, fy], 1) * 127).astype(int)


def unocta(q):
    f = q / 127.0
    z = 1 - np.abs(f[:, 0]) - np.abs(f[:, 1])
    t = np.maximum(-z, 0)
    n = np.stack([f[:, 0] - np.where(f[:, 0] >= 0, t, -t), f[:, 1] - np.where(f[:, 1] >= 0, t, -t), z], 1)
    return n / np.linalg.norm(n, axis=1, keepdims=True)


def mesh(V, T, UV, N, W=None, C=None):
    """returns bytes and head. Order of rows: places 3 x 2, sheet 2 x 2, normals 2, joints 4, weights 3, corners 2.
    With C (a number below 256 for every corner, its tint) in place of W: one row of tints instead of joints and
    weights, and the sheet may repeat up to four times"""
    T, old = order(T.astype(np.int64), len(V))
    V, UV, N = V[old], UV[old], N[old]
    lo = V.min(0)
    step = float((V.max(0) - lo).max() / 16383)
    p = np.round((V - lo) / step).astype(int)
    u = np.round(np.clip(UV, 0, 1 if C is None else 3.999) * 8192).astype(int)
    n = octa(N)
    raw = b""
    for c in range(3):
        raw += two(zigzag(np.diff(p[:, c], prepend=0)))
    for c in range(2):
        raw += two(zigzag(np.diff(u[:, c], prepend=0)))
    for c in range(2):
        raw += (np.diff(n[:, c], prepend=0) & 255).astype(np.uint8).tobytes()
    if C is not None:
        raw += C[old].astype(np.uint8).tobytes()
    else:
        W = W[old]
        top = np.argsort(-W, 1, kind="stable")[:, :4]
        w = np.take_along_axis(W, top, 1)
        w = w / w.sum(1, keepdims=True)
        q = np.floor(w * 255 + 1e-6).astype(int)
        q[:, 0] += 255 - q.sum(1)
        top = np.where(q > 0, top, 0)
        raw += top.astype(np.uint8).T.tobytes() + q[:, 1:].astype(np.uint8).T.tobytes()
    # corners: how far back the vertex is, counted from the newest one; 0 is a new vertex
    code, high = np.empty(T.size, np.int64), 0
    for i, v in enumerate(T.ravel().tolist()):
        code[i] = high - v
        if v == high:
            high += 1
    raw += two(code)
    head = dict(verts=len(V), tris=len(T), lo=[round(float(x), 6) for x in lo], step=round(step, 9))
    if C is not None:
        head["tint"] = True
    return raw, head


def unmesh(raw, head):
    n, t = head["verts"], head["tris"]
    a = np.frombuffer(raw, np.uint8).astype(np.int64)
    k = 0

    def row(m):
        nonlocal k
        k += m
        return a[k - m:k]

    def pair(m):
        return row(m) + row(m) * 256
    un = lambda z: np.where(z % 2 == 0, z // 2, -(z // 2) - 1)
    V = np.stack([np.cumsum(un(pair(n))) for _ in range(3)], 1) * head["step"] + np.array(head["lo"])
    UV = np.stack([np.cumsum(un(pair(n))) for _ in range(2)], 1) / 8192
    N = unocta(np.stack([(np.cumsum(row(n)) + 128) % 256 - 128 for _ in range(2)], 1))
    if head.get("tint"):
        J, Q = row(n), None
    else:
        J = np.stack([row(n) for _ in range(4)], 1)
        w = np.stack([row(n) for _ in range(3)], 1)
        Q = np.concatenate([255 - w.sum(1, keepdims=True), w], 1) / 255
    code = pair(t * 3)
    T, high = np.empty(t * 3, int), 0
    for i, c in enumerate(code.tolist()):
        T[i] = high - c
        if c == 0:
            high += 1
    return V, T.reshape(-1, 3), UV, N, J, Q
