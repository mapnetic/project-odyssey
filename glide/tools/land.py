#!/usr/bin/env python3
"""The ground of the glider's probe, from painted-map's prepared chunk: heights, what stands on it, meadows to land on.

    python land.py <painted-map's chunk folder> <out: glide/data> [x,y,reach,length,step,how many ...]

land.f32      heights every CELL m, rows from the north (float32, m above the sea)
land_top.u8   what stands there (trees, houses), its height in m
land.json     where they lie, and the best meadow round each place given: its middle, heading, length, the slope along it
"""
import json
import math
import sys

import numpy as np
from scipy import ndimage as ndi

CELL, WIDE = 8.0, 24.0
z = np.load(sys.argv[1] + '/scene.npz')
out = sys.argv[2]
X, Y, Z = z['mesh_x'], z['mesh_y'], z['mesh_z']
if abs(X[0, 1] - X[0, 0]) < 1e-3:
    X, Y, Z = X.T, Y.T, Z.T
if Y[0, 0] > Y[-1, 0]:
    X, Y, Z = X[::-1], Y[::-1], Z[::-1]
gx, gy = X[0], Y[:, 0]
nx, ny = int((gx[-1] - gx[0]) / CELL), int((gy[-1] - gy[0]) / CELL)
x0, y1 = float(gx[0]), float(gy[-1])
xs, ys = x0 + np.arange(nx) * CELL, y1 - np.arange(ny) * CELL
at = lambda a, x, y: ndi.map_coordinates(a, [np.interp(y, gy, np.arange(len(gy))), np.interp(x, gx, np.arange(len(gx)))], order=1)
mx, my = np.meshgrid(xs, ys)
h = at(Z, mx, my).astype('<f4')
top = np.zeros((ny, nx), np.float32)
i, j = ((z['tree_x'] - x0) / CELL + .5).astype(int), ((y1 - z['tree_y']) / CELL + .5).astype(int)
ok = (i >= 0) & (i < nx) & (j >= 0) & (j < ny)
np.maximum.at(top, (j[ok], i[ok]), z['tree_h'][ok])
i, j = ((z['house_x'] - x0) / CELL + .5).astype(int), ((y1 - z['house_y']) / CELL + .5).astype(int)
ok = (i >= 1) & (i < nx - 1) & (j >= 1) & (j < ny - 1)
for a in (-1, 0, 1):
    for b in (-1, 0, 1):
        np.maximum.at(top, (j[ok] + a, i[ok] + b), 7.0)
h.tofile(out + '/land.f32')
# what a meadow must be free of: the roads (roads.png lies on the mesh's own grid), the fences, the water
from PIL import Image  # noqa: E402

Image.MAX_IMAGE_PIXELS = None
FINE = 4.0
shut = np.zeros((int(ny * CELL / FINE), int(nx * CELL / FINE)), bool)


def close(x, y):
    a, b = ((np.asarray(x) - x0) / FINE + .5).astype(int), ((y1 - np.asarray(y)) / FINE + .5).astype(int)
    k = (a >= 0) & (a < shut.shape[1]) & (b >= 0) & (b < shut.shape[0])
    shut[b[k], a[k]] = True


r = np.asarray(Image.open(sys.argv[1] + '/roads.png'))[..., 3] > 0
d = ndi.distance_transform_edt(r)                # (the mask is wider than the road: its middle alone)
b, a = np.nonzero(r & (d >= .55 * ndi.maximum_filter(d, 9)))
close(np.interp(a / (r.shape[1] - 1) * (len(gx) - 1), np.arange(len(gx)), gx), np.interp((1 - b / (r.shape[0] - 1)) * (len(gy) - 1), np.arange(len(gy)), gy))
close(z['fence_pts'][:, 0], z['fence_pts'][:, 1])
Image.fromarray((shut * 255).astype(np.uint8)).save('/tmp/shut.png') if '--show' in sys.argv else None
np.clip(top, 0, 255).astype(np.uint8).tofile(out + '/land_top.u8')
meta = dict(x0=x0, y1=y1, cell=CELL, nx=nx, ny=ny, low=float(h.min()), high=float(h.max()), strips=[])
G = ndi.map_coordinates
get = lambda a, x, y, o=1: G(a, [(y1 - y) / CELL, (x - x0) / CELL], order=o, mode='nearest')
stand = ndi.maximum_filter(top, 3)
for arg in [a for a in sys.argv[3:] if a[0] != '-' or a[1].isdigit()]:
    px, py, reach, LONG, STEP, MANY = (float(v) for v in arg.split(','))
    best = []
    for cx in np.arange(px - reach, px + reach + 1, STEP):
        for cy in np.arange(py - reach, py + reach + 1, STEP):
            if get(stand, np.array([cx]), np.array([cy]), 0)[0] > 0:
                continue
            for hd in range(0, 180, 10):
                s, c = math.sin(math.radians(hd)), math.cos(math.radians(hd))
                a, b = np.meshgrid(np.linspace(-LONG / 2, LONG / 2, 40), np.linspace(-WIDE / 2, WIDE / 2, 7))
                qx, qy = cx + a * s + b * c, cy + a * c - b * s
                hh = get(h, qx, qy)
                along, across = np.polyfit(a[0], hh.mean(0), 1)[0], np.polyfit(b[:, 0], hh.mean(1), 1)[0]
                rough = (hh - along * a - across * b).std()
                n = (get(top, qx, qy, 0) > 0).sum() + 2 * ndi.map_coordinates(shut, [(y1 - qy) / FINE, (qx - x0) / FINE], order=0, mode='nearest').sum()
                best.append((abs(along) * 100 + abs(across) * 160 + rough * 4 + n * 4 , cx, cy, hd, along, across, rough, int(n)))
    best.sort()
    kept = []
    for q in best:                           # the best, 500 m apart
        if len(kept) < MANY and all(math.hypot(q[1] - k[1], q[2] - k[2]) > 500 for k in kept):
            kept.append(q)
    for q in kept:
        meta['strips'].append(dict(x=q[1], y=q[2], z=float(get(h, np.array([q[1]]), np.array([q[2]]))[0]), heading=q[3], length=LONG, width=WIDE,
                                   along=round(math.degrees(math.atan(q[4])), 1), across=round(math.degrees(math.atan(q[5])), 1)))
        print('strip', [round(float(v), 2) for v in q])
for a in sys.argv:                           # (--keep=0,1,4: these alone, in this order)
    if a.startswith('--keep='):
        meta['strips'] = [meta['strips'][int(k)] for k in a[7:].split(',')]
json.dump(meta, open(out + '/land.json', 'w'), indent=1)
print(nx, ny, meta['low'], meta['high'])
