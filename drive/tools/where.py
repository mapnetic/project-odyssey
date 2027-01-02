#!/usr/bin/env python3
"""where.json of a place that comes with the game: its name and the corners of its rendered ground, for the studio's list of the game's maps
(painted-map, tab Game map). Once for a place:  python tools/where.py <place> "<name>" <latitude,longitude of its 0,0 (painted-map's area.json)>"""
import json
import math
import sys
import zlib
from pathlib import Path

import numpy as np

place, name, org = Path(sys.argv[1]), sys.argv[2], [float(v) for v in sys.argv[3].split(',')]
d = json.loads((place / 'place.json').read_text())
x0, y1, step, w, h = d['land'][:5]
w, h = int(w), int(h)
raw = (place / 'land.bin').read_bytes()
try:
    raw = zlib.decompress(raw)
except zlib.error:
    raw = zlib.decompress(raw, -15)
z = np.frombuffer(raw, np.float32).reshape(h, w)
x, y = np.meshgrid(x0 + np.arange(w) * step, y1 - np.arange(h) * step)
u, v = np.floor(x / d['side']).astype(int), np.floor((y * math.sin(math.radians(35)) + z * math.cos(math.radians(35))) / d['side']).astype(int)
have = {tuple(map(int, k.split('_'))) for k in d['squares']}
on = np.array([c in have for c in zip(u.ravel(), v.ravel())]).reshape(u.shape)
kx, ky = 111320 * math.cos(math.radians(org[0])), 111142
rect = [round(float(t), 6) for t in (org[0] + y[on].min() / ky, org[1] + x[on].min() / kx, org[0] + y[on].max() / ky, org[1] + x[on].max() / kx)]
(place / 'where.json').write_text(json.dumps(dict(name=name, rect=rect)) + '\n')
print(name, rect, '%.1f x %.1f km' % (np.ptp(x[on]) / 1e3, np.ptp(y[on]) / 1e3))
