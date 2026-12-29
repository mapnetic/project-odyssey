#!/usr/bin/env python3
"""The trees that stand right by a road, taken out of a prepared chunk (before render.py; Adrian, 29 Dec 2026: the woods stay whole, only the roadside is clear).

    python roadside.py <painted-map> <chunk folder> <m from the road's middle>          (scene.npz; the old one is kept as scene_all.npz)
"""
import shutil
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

pm, work, far = Path(sys.argv[1]), Path(sys.argv[2]), float(sys.argv[3])
sys.path[:0] = [str(pm / 'engine')]
import landcover as lc  # noqa: E402

whole = work / 'scene_all.npz'
if not whole.exists():
    shutil.copy(work / 'scene.npz', whole)
z = dict(np.load(whole))
pts = []
for kind, w, m, *_ in lc.load_lines(work.resolve().parents[2] / 'lines.npz'):
    if kind in ('motorway', 'trunk', 'primary', 'secondary', 'tertiary', 'residential', 'unclassified', 'living_street'):
        m = np.asarray(m, float)
        t = np.r_[0, np.cumsum(np.hypot(*np.diff(m, axis=0).T))]
        q = np.arange(0, t[-1] + 1, 1.0)
        pts.append(np.c_[np.interp(q, t, m[:, 0]), np.interp(q, t, m[:, 1])])
n = len(z['tree_x'])
keep = cKDTree(np.concatenate(pts)).query(np.c_[z['tree_x'] + z['cx'], z['tree_y'] + z['cy']])[0] >= far
for k in z:
    if k.startswith('tree_'):
        assert len(z[k]) == n, k
        z[k] = z[k][keep]
np.savez(work / 'scene.npz', **z)
print('trees by the roads taken out: %d of %d' % (n - keep.sum(), n))
