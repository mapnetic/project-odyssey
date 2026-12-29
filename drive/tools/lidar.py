#!/usr/bin/env python3
"""What the car's LiDAR sees of the place, from the scene painted-map drew the picture from (no Blender needed):

    python lidar.py <painted-map> <chunk folder> <render.py's folder> <data folder, after pack.py>

solid.f32      triangles: the houses as houses3d.py builds them (walls, roofs, windows, doors) and the fences; for each
               corner x y z, the distances (m) to the face's three edges (99: not an edge of it), what it is
               (0 wall, 1 roof, 2 window, 3 door, 4 a detail, 5 a board fence, 6 a wire fence)
points.f32     the trees' points, x y z
far.f32 / far.i32   the relief round the place (its corners and triangles), out to 1.5 km
marks.f32      the asphalt's dashes, triangles, x y z
roads.png      0.25 m: the distance to the edge of the asphalt (red) and of a street (green), (d + 3.2) x 40, inside > 128
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

pm, work, src, out = (Path(a) for a in sys.argv[1:5])
sys.path[:0] = [str(pm / 'engine'), str(pm / 'map3d' / 'diorama')]
import houses3d  # noqa: E402
import village  # noqa: E402
import landcover as lc  # noqa: E402

z = np.load(work / 'scene.npz')
cx, cy = float(z['cx']), float(z['cy'])
pl = json.loads((out / 'place.json').read_text())
u0, y0, size = pl['u0'], pl['y0'], pl['size']
mx, my = u0 + size / 2, y0 + size / 2
rng = np.random.default_rng(5)
WIRE = {village.FENCE_KIND[k] for k in village.FENCE_KIND if k == 'mesh'}

# --- the ground of the picture
hn = pl['height_n']
H = np.fromfile(out / 'height.f32', np.float32).reshape(hn, hn)
X, Y, Z = (z[k][::2, ::2] for k in ('mesh_x', 'mesh_y', 'mesh_z'))       # (every 15 m: it is the skyline)
X, Y = X + cx, Y + cy


def ground(x, y):
    a, b = (np.asarray(x) - u0) / size * hn - 0.5, (y0 + size - np.asarray(y)) / size * hn - 0.5
    return ndi.map_coordinates(H, [b, a], order=1, mode='nearest')


# --- the houses
hb = z['house']
ex = dict(anchor=z['house_anchor'], wmat=z['house_wmat'], rmat=z['house_rmat'], rtint=z['house_rtint'],
          shape=z['house_shape'], main=z['house_main'], floors=z['house_floors'])
for k in ('wtint', 'wup', 'porch', 'lod', 'use', 'near'):
    if 'house_' + k in z.files:
        ex[k] = z['house_' + k]
asp = {}
for name, pic, tm, *_ in houses3d.MATS:                 # (each decal's proportions, as scene.py reads them)
    if pic and tm is None:
        f = pm / 'engine' / 'houses' / (pic + '.png')
        asp[name] = (lambda s: s[0] / s[1])(Image.open(f).size) if f.exists() else 0.7
m = houses3d.build(hb, z['house_x'], z['house_y'], z['house_z'], z['house_zc'], np.zeros((len(hb), 2)), asp, extra=ex)
V = np.frombuffer(m.v, np.float32).reshape(-1, 3) + np.array((cx, cy, 0), np.float32)
N = np.frombuffer(m.n, np.int32)
MAT = [houses3d.MATS[i][0] for i in np.frombuffer(m.mat, np.int32)]
kind_of = lambda s: (0 if s.startswith('wall') else 1 if 'roof' in s else 2 if s.startswith(('window', 'glass', 'sky'))
                     else 3 if s.startswith(('door', 'gate')) else 4)
rows = []


def face(p, kind):
    """a flat face as triangles from its first corner, with each corner's distances to the real edges"""
    k = len(p)
    for i in range(1, k - 1):
        t = p[[0, i, i + 1]]
        area = np.linalg.norm(np.cross(t[1] - t[0], t[2] - t[0]))
        if area < 1e-5:
            continue
        d = np.full((3, 3), 99.0, np.float32)
        for e, (a, b, c, real) in enumerate(((1, 2, 0, True), (0, 1, 2, i == 1), (0, 2, 1, i == k - 2))):
            if real:
                d[:, e] = 0
                d[c, e] = area / np.linalg.norm(t[a] - t[b])
        rows.append(np.c_[t, d, np.full(3, kind)])


s = 0
for n, mat in zip(N, MAT):
    p = V[s:s + n]
    s += n
    c = p.mean(0)
    far = max(abs(c[0] - mx), abs(c[1] - my))
    k = kind_of(mat)
    if far < size / 2 + 25 or (far < 900 and k in (0, 1)):     # (past the place: walls and roofs alone)
        face(p, k)
houses = len(rows)
# --- the fences
fp, fl, fk, fh = z['fence_pts'], z['fence_line'], z['fence_kind'], z['fence_h']
for i in range(len(fp) - 1):
    if fl[i] != fl[i + 1]:
        continue
    a, b = fp[i] + (cx, cy, 0), fp[i + 1] + (cx, cy, 0)
    if max(abs(a[0] - mx), abs(a[1] - my)) > size / 2 + 25:
        continue
    up = np.array((0, 0, float(fh[fl[i]])))
    face(np.array([a, b, b + up, a + up], np.float32), 6 if int(fk[fl[i]]) in WIRE else 5)
np.vstack(rows).astype(np.float32).tofile(out / 'solid.f32')

# --- the trees: each crown's points, thick on its outside and in clumps; its trunk
tx, ty, tz, tr, th = z['tree_x'] + cx, z['tree_y'] + cy, z['tree_z'], z['tree_r'], z['tree_h']
far = np.maximum(abs(tx - mx), abs(ty - my))
pts = []
for i in np.nonzero(far < 650)[0]:
    r, h = float(tr[i]), float(th[i])
    near = far[i] < size / 2 + 20
    n = int(min(900, 120 + 14 * r * h)) if near else int(min(60, 10 + 0.5 * r * h) * (1 if far[i] < 350 else 0.4))
    q = rng.normal(size=(n, 3))
    q /= np.linalg.norm(q, axis=1)[:, None]
    lump = 1 + 0.16 * np.sin(q @ rng.normal(size=3) * 5 + rng.uniform(0, 6)) + 0.12 * np.sin(q @ rng.normal(size=3) * 9)
    q *= (lump * rng.uniform(0.55, 1, n) ** 0.35)[:, None]
    low = min(0.28 * h, 2.6)
    q = q * (r, r, (h - low) / 2) + (tx[i], ty[i], tz[i] + (h + low) / 2)
    pts.append(q)
    if near:
        k = int(12 + 10 * low)
        a = rng.uniform(0, 6.283, k)
        w = 0.08 + 0.018 * h
        pts.append(np.c_[tx[i] + w * np.cos(a), ty[i] + w * np.sin(a), tz[i] + rng.uniform(0, low * 1.6, k)])
P = np.vstack(pts).astype(np.float32)
P = P[rng.permutation(len(P))]
MOST = 1_500_000                                        # (a whole forest is more than a laptop draws: thinned away from the roads)
if len(P) > MOST:
    far = ndi.distance_transform_edt(np.asarray(Image.open(out / 'surface.png')) == 0) * size / pl['top_n']
    r = np.clip(((y0 + size - P[:, 1]) / size * pl['top_n']).astype(int), 0, pl['top_n'] - 1)
    k = np.clip(((P[:, 0] - u0) / size * pl['top_n']).astype(int), 0, pl['top_n'] - 1)
    P = P[np.argsort(far[r, k] > 25, kind='stable')[:MOST]]
P.tofile(out / 'points.f32')

# --- the relief round it: the mesh's own corners, a hole where the place is, its edge a little under the place's own
inside = (X > u0) & (X < u0 + size) & (Y > y0) & (Y < y0 + size)
use = (abs(X - mx) < 1500) & (abs(Y - my) < 1500)
Zf = Z - 0.8 * ((X > u0 - 20) & (X < u0 + size + 20) & (Y > y0 - 20) & (Y < y0 + size + 20))
idx = -np.ones(X.shape, np.int32)
idx[use] = np.arange(use.sum())
np.c_[X[use], Y[use], Zf[use]].astype(np.float32).tofile(out / 'far.f32')
a, b, c, d = idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]
ok = (a >= 0) & (b >= 0) & (c >= 0) & (d >= 0) & ~(inside[:-1, :-1] & inside[1:, 1:] & inside[:-1, 1:] & inside[1:, :-1])
np.c_[a[ok], b[ok], c[ok], a[ok], c[ok], d[ok]].astype(np.int32).tofile(out / 'far.i32')

# --- the roads
KINDS = dict(primary=0, secondary=0, tertiary=0, residential=1, unclassified=1, track=1, service=1)     # (pack.py's)
from scipy.spatial import cKDTree  # noqa: E402
lines = [(k, float(w), np.asarray(q, float)) for k, w, q, *_ in
         lc.load_lines(pm / 'projects' / work.resolve().parts[-4] / 'lines.npz') if k in KINDS]
n = pl['top_n']
ax = u0 + (np.arange(n) + 0.5) * size / n
ay = y0 + size - (np.arange(n) + 0.5) * size / n
at = np.stack(np.meshgrid(ax, ay), -1).reshape(-1, 2)
chan = []
for c in (0, 1):                                        # (from the roads' own lines, no steps of a raster in it)
    best = np.full(len(at), -3.2)
    for w in {w for k, w, _ in lines if KINDS[k] == c}:
        p = []
        for k, w1, q in lines:
            if KINDS[k] == c and w1 == w:
                t = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
                v = np.arange(0, t[-1] + 0.2, 0.2)
                p.append(np.c_[np.interp(v, t, q[:, 0]), np.interp(v, t, q[:, 1])])
        d, _ = cKDTree(np.vstack(p)).query(at, distance_upper_bound=w / 2 + 3.3)
        best = np.maximum(best, w / 2 - np.minimum(d, 99))
    chan.append(np.clip((ndi.gaussian_filter(best.reshape(n, n), 2.5) + 3.2) * 40, 0, 255).astype(np.uint8))
Image.fromarray(np.dstack(chan + [chan[0] * 0])).save(out / 'roads.png', optimize=True)
marks = []
for kind, w, q, *_ in lc.load_lines(pm / 'projects' / work.resolve().parts[-4] / 'lines.npz'):
    if kind not in ('primary', 'secondary', 'tertiary'):
        continue
    q = np.asarray(q, float)
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
    at = lambda v: np.array((np.interp(v, t, q[:, 0]), np.interp(v, t, q[:, 1])))
    for v in np.arange(0, t[-1] - 3, 8.0):              # (3 m of every 8, each in three pieces: they bend with it)
        for e in range(3):
            p0, p1 = at(v + e), at(v + e + 1)
            if not (u0 + 1 < p0[0] < u0 + size - 1 and y0 + 1 < p0[1] < y0 + size - 1):
                continue
            dr = (p1 - p0) / max(np.hypot(*(p1 - p0)), 1e-6)
            sd_ = np.array((-dr[1], dr[0])) * 0.09
            c4 = [p0 - sd_, p1 - sd_, p1 + sd_, p0 + sd_]
            c4 = [np.r_[c, ground([c[0]], [c[1]])[0] + 0.05] for c in c4]
            marks += [c4[i] for i in (0, 1, 2, 0, 2, 3)]
np.array(marks, np.float32).reshape(-1, 3).tofile(out / 'marks.f32')
print('house faces %d, fences %d triangles, %d tree points, %d far triangles, %d dashes' % (
    houses, len(rows) - houses, len(P), 2 * ok.sum(), len(marks) // 18))
print({p.name: p.stat().st_size // 1024 for p in out.iterdir()})
