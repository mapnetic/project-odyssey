#!/usr/bin/env python3
"""Where one can stop: the houses one can enter and a place for the petrol station.   (after pack.py; no Blender)

    python stops.py <painted-map> <chunk folder> <render.py's folder> <data folder>

stops.json   houses: [{at, angle, half (along, across), floor (z), wall (its height), door (along, side), step (where one
             stands before the door)}], those of one floor whose real door (houses3d.py's) can be walked to from a road;
             way_out: {at, angle}: where the asphalt leaves the place in the east, and where it heads
             station: {at, angle, z}: the freest ground by the asphalt, its front to the road
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

exec((Path(__file__).parent / 'lidar.py').read_text().split("rows = []")[0].split('"""', 2)[2])     # (its reading of the scene)
n = pl['top_n']
free = np.asarray(Image.open(out / 'solid.png'), float) / 20 - 6.4
surf = np.asarray(Image.open(out / 'surface.png'))
ij = lambda p: (int(np.clip((y0 + size - p[1]) / size * n, 0, n - 1)), int(np.clip((p[0] - u0) / size * n, 0, n - 1)))
lab, _ = ndi.label(free > 0.32)
roads_ = np.bincount(lab[surf > 0].ravel(), minlength=lab.max() + 1)
roads_[0] = 0
walk = lab == roads_.argmax()

doors = []
s = 0
for k, mat in zip(N, MAT):
    p = V[s:s + k]
    s += k
    if mat.startswith('door'):
        q = np.cross(p[1] - p[0], p[2] - p[0])
        doors.append((p.mean(0), q / np.linalg.norm(q), p[:, 2].min()))
houses, why = [], {}
for i, h in enumerate(hb):
    c, half, ang = h[:2].astype(float), h[2:4].astype(float) / 2, float(h[6])
    if max(abs(c[0] - mx), abs(c[1] - my)) > size / 2 - 12 or not ex['main'][i]:
        continue
    a, b = np.array((np.cos(ang), np.sin(ang))), np.array((-np.sin(ang), np.cos(ang)))
    got = 'no door'
    for d, nn, low in doors:
        r = d[:2] - c
        la, lb = r @ a, r @ b
        if abs(la) > half[0] + 0.3 or abs(lb) > half[1] + 0.3:
            continue
        got = 'faces away'
        if abs(nn[:2] @ b) < 0.9:
            got = 'door at the end'
            continue
        side = np.sign(lb)
        got = 'too large or small'
        if ex['floors'][i] > 1.5 or not (6.5 < 2 * half[0] < 17 and 5 < 2 * half[1] < 12):
            continue
        got = 'no way to it'
        for t in np.arange(0.5, 3.0, 0.1):
            q = d[:2] + b * side * t
            if walk[ij(q)]:
                houses.append(dict(at=[round(v, 2) for v in c], angle=round(ang, 4), half=[round(v, 2) for v in half],
                                   floor=round(float(low), 2), wall=round(float(h[4]), 2), door=[round(float(la), 2), int(side)],
                                   step=[round(float(v), 2) for v in q]))
                got = 'open'
                break
        break
    why[got] = why.get(got, 0) + 1
print(why, len(houses))

# the station: 15 x 11 m, level, near the asphalt, its long side along it
gz = np.repeat(np.repeat(H, 2, 0), 2, 1)
near = ndi.distance_transform_edt(surf != 1, return_indices=True)
other = ndi.distance_transform_edt(surf != 2) * size / n
best = None
for j in range(60, n - 60, 4):
    for i in range(60, n - 60, 4):
        d = near[0][j, i] * size / n
        if not 7.5 < d < 11 or free[j, i] < 3:
            continue
        vj, vi = near[1][0][j, i] - j, near[1][1][j, i] - i
        f = np.array((vi, -vj)) / np.hypot(vi, vj)                       # toward the road (x, y)
        g = np.array((f[1], -f[0]))
        c = np.array((u0 + (i + .5) * size / n, y0 + size - (j + .5) * size / n))
        pts = [c + g * x + f * y for x in np.linspace(-8, 8, 9) for y in np.linspace(-6, 7, 8)]
        at = [ij(p) for p in pts]
        fr = min(free[a] for a in at)
        zs = np.array([gz[a] for a in at])
        if fr < 0.4 or min(other[a] for a in at) < 1:
            continue
        score = np.ptp(zs) - 0.1 * min(fr, 3)
        if best is None or score < best[0]:
            best = (score, c, float(np.arctan2(g[1], g[0])), float(np.median(zs)), float(np.ptp(zs)))
print('station', best)
# the way out: the asphalt's last point in the east
way = None
for r in pl['roads']:
    r = np.array(r, float)
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(r, axis=0).T))]
    q = np.arange(0, t[-1], 1.0)
    q = np.c_[np.interp(q, t, r[:, 0]), np.interp(q, t, r[:, 1])]
    ok = [i for i in range(1, len(q)) if u0 < q[i][0] < u0 + size - 8 and y0 + 8 < q[i][1] < y0 + size - 8 and surf[ij(q[i])] == 1]
    if ok:
        i = max(ok, key=lambda k: q[k][0])
        if way is None or q[i][0] > way[0][0]:
            d = (q[i] - q[i - 1]) * (1 if q[i][0] > q[i - 1][0] else -1)
            way = (q[i], float(np.arctan2(d[1], d[0])))
print('way out', way)
(out / 'stops.json').write_text(json.dumps(dict(houses=houses, way_out=way and dict(at=[round(float(v), 2) for v in way[0]], angle=round(way[1], 4)), station=best and dict(
    at=[round(float(v), 2) for v in best[1]], angle=round(best[2], 4), z=round(best[3], 2)))))
