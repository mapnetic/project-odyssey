"""The streams and the lakes of a tile of the game's map, as painted-map has them (OpenStreetMap's), for life.py:  python tools/streams.py <painted-map> <project> <tile folder>
water.json: lines [[kind, its width in m, [[x, y], ...]], ...] as they run; areas [[hole 0/1, flowing 0/1, [[x, y], ...]], ...]"""
import json
import os
import sys
from pathlib import Path

import numpy as np

pm, project, out = Path(sys.argv[1]).resolve(), sys.argv[2], Path(sys.argv[3]).resolve()
sys.path[:0] = [str(pm / 'map3d' / 'diorama'), str(pm / 'engine'), str(pm / 'gamemap')]
import geo  # noqa: E402

pr = pm / 'projects' / project
z = np.load(pr / 'maptiles' / 'chunks' / '0_0' / 'scene.npz')
cx, cy = float(z['cx']), float(z['cy'])
box = tuple(float(v) for v in (z['mesh_x'].min() + cx, z['mesh_y'].min() + cy, z['mesh_x'].max() + cx, z['mesh_y'].max() + cy))
r2 = lambda p: [[round(float(x), 1), round(float(y), 1)] for x, y in p]
q = np.load(pr / 'lines.npz')
kinds, cut = [str(k) for k in q['kinds']], np.r_[0, np.cumsum(q['n'])]
lines = []
for a in range(len(q['n'])):
    k, m = kinds[int(q['kind'][a])], q['xy'][cut[a]:cut[a + 1]].astype(float)
    if k in ('river', 'canal', 'stream', 'seasonal') and len(m) > 1 and m[:, 0].max() > box[0] and m[:, 0].min() < box[2] and m[:, 1].max() > box[1] and m[:, 1].min() < box[3]:
        lines.append([k, round(float(q['width'][a]), 1), r2(m)])
areas = []
try:
    os.chdir(pm)
    import water
    loc = geo.Local(*geo.ORIGIN)
    areas = [[int(hole), int(flowing), r2(m)] for m, hole, flowing in water.areas(water._elements(pr, loc, box), loc, box)]
except Exception as ex:                                      # noqa: BLE001 (the streams are there all the same)
    print('the lakes could not be read: %s: %s' % (type(ex).__name__, ex))
(out / 'water.json').write_text(json.dumps(dict(lines=lines, areas=areas)))
print('water: %d streams and rivers, %d areas' % (len(lines), len(areas)))
