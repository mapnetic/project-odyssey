"""The files that tell painted-map how each house of a place is to stand, for the houses' stages (tools/houses.py): python tools/stages.py <painted-map> <project> <renders> <out folder> <i0,i1,j0,j1>
<renders>: looks/road.py's squares, the map as it is at the end; the houses in the squares i0..i1, j0..j1 among them are taken.
<out>/houses.json {name: [x, y, how ruined]}, squares.json (where they, their yards and their shadows are seen: ROAD_ONLY), <stage>.json (DIORAMA_DECAY_FILE) for each stage"""
import json
import math
import os
import sys

import numpy as np
from scipy.interpolate import RegularGridInterpolator

pm, project, src, out, box = sys.argv[1:6]
i0, i1, j0, j1 = map(int, box.split(','))
SP, CP, SIDE = math.sin(math.radians(35)), math.cos(math.radians(35)), 76.8
LEAST = .7                                               # forty years empty: between this and 1, each its own
z = np.load(f'{pm}/projects/{project}/maptiles/chunks/0_0/scene.npz')
c = np.array([float(z['cx']), float(z['cy'])])
x, y, h = z['mesh_x'][0], z['mesh_y'][:, 0], z['mesh_z']
if y[0] > y[-1]:
    y, h = y[::-1], h[::-1]
p = np.c_[z['house_x'], z['house_y']].astype(np.float64)
v = (p[:, 1] + c[1]) * SP + RegularGridInterpolator((y, x), h, bounds_error=False, fill_value=None)(p[:, ::-1]) * CP
u = p[:, 0] + c[0]
i, j = np.floor(u / SIDE).astype(int), np.floor(v / SIDE).astype(int)
there = lambda a, b: all(os.path.exists(f'{src}/{a}_{b}{s}') for s in ('.png', '_under.png', '.npy'))
take = (i >= i0) & (i <= i1) & (j >= j0) & (j <= j1)
take &= np.array([bool(t) and there(a, b) for t, a, b in zip(take, i, j)])
worn = lambda a: LEAST + (1 - LEAST) * (abs(math.sin(a[0] * 12.9898 + a[1] * 78.233) * 43758.5453) % 1)
A = z['house_anchor'].astype(np.float64)
homes = {'H%d' % n: [round(a[0], 2), round(a[1], 2), round(worn(a), 2)] for n, a in enumerate(np.unique(A[take], axis=0).tolist())}
need = sorted({(math.floor((a + d) / SIDE), math.floor((b + e) / SIDE)) for a, b in zip(u[take], v[take]) for d in (-14, 0, 14) for e in (-9, 0, 14)})
need = [q for q in need if there(*q)]
os.makedirs(out, exist_ok=True)
save = lambda n, q: json.dump(q, open(f'{out}/{n}.json', 'w'))
save('houses', homes)
save('squares', need)
U, n = np.unique(A, axis=0, return_index=True)
every = [(dict(at=[round(a[0], 2), round(a[1], 2)], see=[round(float(u[k]), 1), round(float(v[k]), 1)]), round(worn(a), 2)) for a, k in zip(U.tolist(), n)]        # (the others too: none whole beside a ruin)
save('ruin', dict(decay=0, houses=[dict(q, decay=d) for q, d in every]))
save('wild', dict(decay=0, houses=[dict(q, decay=d, wild=1) for q, d in every]))
for s in ('foundation', 'shell'):
    save(s, dict(decay=0, houses=[dict(q, stage=s) for q, _ in every]))
print(len(homes), 'houses,', len(need), 'squares')
