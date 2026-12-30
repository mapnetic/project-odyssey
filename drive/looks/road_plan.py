#!/usr/bin/env python3
"""Which pieces of the picture a drive along the roads can show (Adrian, 29 Dec 2026: "do Magura, 0.05, and the woods at 0.07"):

    python road_plan.py <painted-map> <project> <out: plan.json> [the place's middle x,y: 0,0]

The picture's plane (u = x, v = y sin 35 + z cos 35) in squares of SIDE m, their numbers whole from 0,0. A square is wanted when the screen, round a car on
a road, can reach it. 0.05 m a dot where a house stands in it, 0.07 elsewhere (FINE, REST; since 30 Dec 2026 0.1 all: "go on at 10 cm"). Grouped in windows of 3 x 2 squares (7 x 4 did not fit in 16 GB in the village), each a Blender scene; the main road's
first, from the middle of the village outwards.
"""
import json
import math
import os
import sys

FINE, REST = .1, .1

import numpy as np

SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))
SIDE, NU, NV = 76.8, 3, 2
WIDE = 268.8                                              # a window's own width: only sin 35 of it is seen up the picture, and two rows need 153.6 m
SEE = 80.0, 45.0                                          # m of picture round the car: across, up and down
pm, project, out = sys.argv[1:4]
mid = [float(v) for v in (sys.argv[4] if len(sys.argv) > 4 else '0,0').split(',')]
sys.path[:0] = [os.path.join(pm, 'engine')]
import landcover as lc  # noqa: E402

pr = os.path.join(pm, 'projects', project)
z = np.load(os.path.join(pr, 'maptiles', 'chunks', '0_0', 'scene.npz'))
cx, cy = float(z['cx']), float(z['cy'])
X, Y, Z = z['mesh_x'], z['mesh_y'], z['mesh_z']
gx, gy = X[0] + cx, Y[:, 0] + cy
Z = Z[np.argsort(gy)]
gy = np.sort(gy)


def high(x, y):
    a = np.clip(np.interp(x, gx, np.arange(len(gx))), 0, len(gx) - 1.001)
    b = np.clip(np.interp(y, gy, np.arange(len(gy))), 0, len(gy) - 1.001)
    i, j = a.astype(int), b.astype(int)
    a, b = a - i, b - j
    return (Z[j, i] * (1 - a) + Z[j, i + 1] * a) * (1 - b) + (Z[j + 1, i] * (1 - a) + Z[j + 1, i + 1] * a) * b


MAIN = ('primary', 'secondary', 'tertiary')
kinds, want, length = {}, {}, {}
for kind, w, m, *_ in lc.load_lines(os.path.join(pr, 'lines.npz')):
    m = np.asarray(m, float)
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(m, axis=0).T))]
    q = np.arange(0, t[-1], 5.0)
    x, y = np.interp(q, t, m[:, 0]), np.interp(q, t, m[:, 1])
    ok = (x > gx[0] + 60) & (x < gx[-1] - 60) & (y > gy[0] + 60) & (y < gy[-1] - 60)
    kinds[kind] = kinds.get(kind, 0) + ok.sum() * 5 / 1000
    if kind not in MAIN + ('unclassified', 'residential', 'living_street', 'street', 'minor', 'road'):
        continue
    x, y = x[ok], y[ok]
    v = y * SP + high(x, y) * CP
    for a, b, c, d in zip(x, v, y, x):
        far = math.hypot(d - mid[0], c - mid[1])
        rank = (0 if kind in MAIN else 1, far)
        for i in range(math.floor((a - SEE[0]) / SIDE), math.floor((a + SEE[0]) / SIDE) + 1):
            for j in range(math.floor((b - SEE[1]) / SIDE), math.floor((b + SEE[1]) / SIDE) + 1):
                want[i, j] = min(want.get((i, j), (9, 0)), rank)
hx, hy = z['house_x'] + cx, z['house_y'] + cy
hv = hy * SP + high(hx, hy) * CP
homes = {(math.floor((a + da) / SIDE), math.floor((b + db) / SIDE)) for a, b in zip(hx, hv) for da in (-9, 9) for db in (-7, 9)}
if os.environ.get('PLAN_ALL'):                             # (since 30 Dec 2026, the walking machine: "we go on with the spider"; it needs no road: all of the map, from the middle outwards)
    want = {k: (1, r[1]) for k, r in want.items()}        # (what the roads want at the very edge stays)
    for i in range(math.ceil((gx[0] + 60) / SIDE), math.floor((gx[-1] - 60) / SIDE)):
        u = np.linspace(i * SIDE, (i + 1) * SIDE, 12)
        lo, hi = [np.full(12, y) * SP + high(u, np.full(12, y)) * CP for y in (gy[0] + 60, gy[-1] - 60)]
        for j in range(math.ceil(lo.max() / SIDE), math.floor(hi.min() / SIDE)):
            want[i, j] = 0, math.hypot((i + .5) * SIDE - mid[0], (j + .5) * SIDE - (mid[1] * SP + float(high(np.array(mid[0]), np.array(mid[1]))) * CP))
wins = {}
for (i, j), rank in want.items():
    wins.setdefault((i // NU, j // NV), []).append([i, j, FINE if (i, j) in homes else REST, rank[0], round(rank[1])])
order = sorted(wins, key=lambda k: min((q[3], q[4]) for q in wins[k]))
plan = [dict(u0=round(k[0] * NU * SIDE - (WIDE - NU * SIDE) / 2, 2), v0=round(k[1] * NV * SIDE, 2), size=WIDE, squares=sorted(wins[k], key=lambda q: (q[2], q[3], q[4]))) for k in order]
json.dump(dict(side=SIDE, windows=plan), open(out, 'w'), indent=1)
print('km by kind', {k: round(float(v), 1) for k, v in kinds.items()})
for name, f in (('main', lambda q: q[3] == 0), ('all', lambda q: True)):
    s = [q for w in plan for q in w['squares'] if f(q)]
    print(name, len(s), 'squares', sum((q[0], q[1]) in homes for q in s), 'with houses; windows', sum(any(f(q) for q in w['squares']) for w in plan))
