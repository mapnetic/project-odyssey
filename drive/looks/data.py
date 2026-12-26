#!/usr/bin/env python3
"""What the three looks of the seat's view need (looks.gd), from the scene painted-map drew the picture from:

    python data.py <painted-map> <chunk folder> <render.py's folder> <data folder> <out folder>

houses.f32   triangles, 14 a corner: x y z, the face's normal, u v, tint (linear), picture (layer of pics.png; -1: tint
             alone; -2 boards, -3 wire, -4 a wall), what it is (0 wall 1 roof 2 window 3 door 4 a detail 5 a fence), a
             number 0..1 of its house
pics.png     the pictures of engine/houses one under the other, 512 x 512 each
leaves.f32   the crowns as leaf cards, two triangles each, 11 a corner: x y z, normal (out of the crown), u v, colour
blobs.f32    the crowns as a model maker's balls, 9 a corner: x y z, normal, colour
grass.f32    tufts near the seat, 11 a corner, as the leaves
"""
import sys
from pathlib import Path

args = sys.argv[:]
here = Path(__file__).resolve().parent
sys.argv = args[:5]
exec((here.parent / 'tools' / 'lidar.py').read_text().split("rows = []")[0].split('"""', 2)[2])     # (its reading of the scene)
res = Path(args[5])
res.mkdir(parents=True, exist_ok=True)
lin = lambda c: houses3d._lin(c)
UV = np.frombuffer(m.uv, np.float32).reshape(-1, 2)
TI = np.frombuffer(m.tint, np.float32).reshape(-1, 3)
MI = np.frombuffer(m.mat, np.int32)
pics = sorted({q[1] for q in houses3d.MATS if q[1]})
sheet = Image.new('RGB', (512, 512 * len(pics)))
for i, p in enumerate(pics):
    im = Image.open(pm / 'engine' / 'houses' / (p + '.png')).convert('RGBA')
    bg = Image.new('RGBA', im.size, (120, 90, 70, 255))
    sheet.paste(Image.alpha_composite(bg, im).convert('RGB').resize((512, 512), Image.LANCZOS), (0, 512 * i))
sheet.save(res / 'pics.png')
from scipy.spatial import cKDTree  # noqa: E402
near_house = cKDTree(np.c_[z['house_x'] + cx, z['house_y'] + cy])
out_ = []


def tri(p, uv, tint, pic, kind, who):
    nrm = np.cross(p[1] - p[0], p[2] - p[0])
    if np.linalg.norm(nrm) < 1e-6:
        return
    nrm = nrm / np.linalg.norm(nrm)
    for i in range(1, len(p) - 1):
        t = [0, i, i + 1]
        out_.append(np.c_[p[t], np.tile(nrm, (3, 1)), uv[t], np.tile(tint, (3, 1)), np.full(3, pic), np.full(3, kind), np.full(3, who)])


s = 0
for n, mi in zip(N, MI):
    p, uv, ti = V[s:s + n], UV[s:s + n], TI[s]
    s += n
    name, pic, tm, col, _ = houses3d.MATS[mi]
    c = p.mean(0)
    far = max(abs(c[0] - mx), abs(c[1] - my))
    k = kind_of(name)
    if far < size / 2 + 25 or (far < 900 and k in (0, 1)):
        who = near_house.query(c[:2])[1]
        tri(p.astype(float), uv, ti if pic else ti * lin(col), pics.index(pic) if pic else -1, k, (who * 0.61803) % 1.0)
fp, fl, fk, fh, fc = z['fence_pts'], z['fence_line'], z['fence_kind'], z['fence_h'], z['fence_col']
run = 0.0
for i in range(len(fp) - 1):
    if fl[i] != fl[i + 1]:
        run = 0.0
        continue
    a, b = fp[i] + (cx, cy, 0), fp[i + 1] + (cx, cy, 0)
    if max(abs(a[0] - mx), abs(a[1] - my)) > size / 2 + 25:
        continue
    h = float(fh[fl[i]])
    up = np.array((0, 0, h))
    ln = float(np.hypot(*(b - a)[:2]))
    kd = int(fk[fl[i]])
    tri(np.array([a, b, b + up, a + up], float), np.array([(run, 0), (run + ln, 0), (run + ln, h), (run, h)], float),
        lin(fc[fl[i]]), -3 if kd in WIRE else -4 if kd == 3 else -2, 5, 0.5)
    run += ln
np.vstack(out_).astype(np.float32).tofile(res / 'houses.f32')

# --- the trees
tx, ty, tz, tr, th = z['tree_x'] + cx, z['tree_y'] + cy, z['tree_z'], z['tree_r'], z['tree_h']
far = np.maximum(abs(tx - mx), abs(ty - my))
sp = z['sp_col'][z['tree_sp']] / 255.0
leaves, blobs = [], []


def cards(at, nrm, w, col, tile):
    """square cards at `at`, facing any way, lit as the crown is (nrm)"""
    k = len(at)
    a = rng.normal(size=(k, 3)); a /= np.linalg.norm(a, axis=1)[:, None]
    b = np.cross(a, rng.normal(size=(k, 3))); b /= np.linalg.norm(b, axis=1)[:, None]
    w = np.broadcast_to(w, k)[:, None] / 2
    q = [at - a * w - b * w, at + a * w - b * w, at + a * w + b * w, at - a * w + b * w]
    uv = [(0, 1), (1, 1), (1, 0), (0, 0)]
    r = np.empty((k, 6, 11), np.float32)
    for j, i in enumerate((0, 1, 2, 0, 2, 3)):
        r[:, j] = np.c_[q[i], nrm, np.tile(uv[i], (k, 1)) + np.c_[tile, tile * 0], col]
    return r.reshape(-1, 11)


def ico(sub):
    t = (1 + 5 ** .5) / 2
    v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    T = np.array([[v[i] for i in q] for q in f], float)
    for _ in range(sub):
        a, b, c = T[:, 0], T[:, 1], T[:, 2]
        ab, bc, ca = (a + b) / 2, (b + c) / 2, (c + a) / 2
        T = np.concatenate([np.stack(q, 1) for q in ((a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca))])
    return T / np.linalg.norm(T, axis=2)[..., None]


I0, I1 = ico(1), ico(2)               # (each ball's corners lie on it: a smooth one would shine like plastic)
bark = np.array((0.16, 0.115, 0.08))
for i in np.nonzero(far < 900)[0]:
    r, h = float(tr[i]), float(th[i])
    near = far[i] < size / 2 + 20
    if far[i] > 420 and rng.random() < 0.45:
        continue
    low = min(0.28 * h, 2.6)
    mid = np.array((tx[i], ty[i], tz[i] + (h + low) / 2))
    semi = np.array((r, r, (h - low) / 2))
    n = int(min(620, 90 + 11 * r * h)) if near else 9 if far[i] < 420 else 5
    q = rng.normal(size=(n, 3)); q /= np.linalg.norm(q, axis=1)[:, None]
    lump = 1 + 0.15 * np.sin(q @ rng.normal(size=3) * 5 + rng.uniform(0, 6)) + 0.10 * np.sin(q @ rng.normal(size=3) * 9)
    deep = rng.uniform(0.45, 1, n) ** 0.4
    e = q / semi; e /= np.linalg.norm(e, axis=1)[:, None]
    col = lin(sp[i] * 255 * rng.uniform(0.88, 1.12)) * (0.45 + 0.75 * deep ** 3)[:, None] * rng.uniform(0.8, 1.2, (n, 1))
    leaves.append(cards(mid + q * (lump * deep)[:, None] * semi, e, (0.55 + 0.13 * r) if near else r * 1.25, col, rng.integers(0, 4, n)))
    for k in range(3 if near else 1):
        off = rng.normal(size=3) * semi * (0.34 if near else 0)
        sc = semi * (rng.uniform(0.62, 0.82) if near else 0.95)
        b = (I1 if near else I0) * sc + mid + off
        nn = np.cross(b[:, 1] - b[:, 0], b[:, 2] - b[:, 0]); nn /= np.linalg.norm(nn, axis=1)[:, None]
        nn *= np.sign((nn * (b.mean(1) - mid - off)).sum(1))[:, None]           # (outwards)
        g = np.tile(lin(sp[i] * 255 * rng.uniform(0.9, 1.1)), (len(b) * 3, 1))
        blobs.append(np.c_[b.reshape(-1, 3), np.repeat(nn, 3, 0), g])
    if near:                                                # its trunk
        w = 0.07 + 0.017 * h
        a = np.linspace(0, 6.2832, 8)
        ring = np.c_[np.cos(a), np.sin(a), a * 0]
        foot, top = np.array((tx[i], ty[i], tz[i] - 0.2)), np.array((tx[i], ty[i], tz[i] + low * 1.7))
        for j in range(7):
            c4 = [foot + ring[j] * w * 1.25, foot + ring[j + 1] * w * 1.25, top + ring[j + 1] * w * 0.7, top + ring[j] * w * 0.7]
            for t in (0, 1, 2, 0, 2, 3):
                nn = ring[j] if t in (0, 3) else ring[j + 1]
                leaves.append(np.array([[*c4[t], *nn, 9.0, 0.5, *bark]], np.float32))
                blobs.append(np.array([[*c4[t], *nn, *bark]]))
np.vstack(leaves).astype(np.float32).tofile(res / 'leaves.f32')
np.vstack(blobs).astype(np.float32).tofile(res / 'blobs.f32')

# --- the grass by the seat (args: where it stands)
gx, gy_ = (float(v) for v in args[6].split(','))
surf = np.asarray(Image.open(out / 'surface.png'))
k = 60000
rr, aa = 62 * rng.uniform(0, 1, k) ** 0.7, rng.uniform(0, 6.2832, k)
p = np.c_[gx + rr * np.cos(aa), gy_ + rr * np.sin(aa)]
ij = np.clip(((np.c_[y0 + size - p[:, 1], p[:, 0] - u0]) * 4).astype(int), 0, 1599)
near_road = ndi.binary_dilation(surf > 0, iterations=3)
solid = np.asarray(Image.open(out / 'solid.png'), float) / 20 - 6.4
p = p[~near_road[ij[:, 0], ij[:, 1]] & (solid[ij[:, 0], ij[:, 1]] > 0.05)]
k = len(p)
zg = ground(p[:, 0], p[:, 1])
a = rng.uniform(0, 3.1416, k)
w, hh = rng.uniform(0.25, 0.5, k), rng.uniform(0.10, 0.30, k)
d = np.c_[np.cos(a), np.sin(a), a * 0] * (w / 2)[:, None]
b0 = np.c_[p, zg - 0.03]
tp = np.c_[p, zg + hh]
g = np.empty((k, 6, 11), np.float32)
col = rng.uniform(0.75, 1.2, (k, 1)) * np.array((1.0, 1.0, 1.0))
q = [b0 - d, b0 + d, tp + d, tp - d]
uv = [(4, 1), (5, 1), (5, 0), (4, 0)]
for j, i in enumerate((0, 1, 2, 0, 2, 3)):
    g[:, j] = np.c_[q[i], np.tile((0, 0, 1), (k, 1)), np.tile(uv[i], (k, 1)), col]
g.reshape(-1, 11).tofile(res / 'grass.f32')
print({p.name: p.stat().st_size // 1024 for p in res.iterdir()}, 'pics', pics)
