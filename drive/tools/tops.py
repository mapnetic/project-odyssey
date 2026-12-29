#!/usr/bin/env python3
"""How high what stands on a place is, seen from the picture alone, for the drone that flies over it:  python tops.py <data folder>
-> tops.png: 1 dot = 0.5 m of ground, its value / 5 = m over the ground (houses, trees, fences)"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

Image.MAX_IMAGE_PIXELS = None
d = Path(sys.argv[1])
pl = json.loads((d / 'place.json').read_text())
SP, CP, size = math.sin(math.radians(35)), math.cos(math.radians(35)), pl['size']
qw, qh = pl['quarter']
gy = np.fromfile(d / 'ground_y.f32', np.float32).reshape(qh, qw)
hide = np.asarray(Image.open(d / 'hide.png').convert('L').resize((qw, qh), Image.NEAREST), np.float32) * pl.get('hide_step', .1)
hn = pl['height_n']
hz = np.fromfile(d / 'height.f32', np.float32).reshape(hn, hn)
n = round(size / .5)
c = size / n
r, k = np.nonzero(hide > .3)
x = pl['u0'] + (k + .5) / qw * size
v = pl['v0'] + (1 - (r + .5) / qh) * size * SP
y = gy[r, k] - hide[r, k]                                        # (where the thing seen there stands)
z = (v - y * SP) / CP
i, j = ((pl['y0'] + size - y) / c).astype(int), ((x - pl['u0']) / c).astype(int)
ok = (i >= 0) & (i < n) & (j >= 0) & (j < n)
i, j, x, y, z = i[ok], j[ok], x[ok], y[ok], z[ok]
over = z - ndi.map_coordinates(hz, [(pl['y0'] + size - y) / size * hn - .5, (x - pl['u0']) / size * hn - .5], order=1, mode='nearest')
top = np.zeros((n, n), np.float32)
np.maximum.at(top, (i, j), np.clip(over, 0, 50))
top = ndi.grey_closing(top, size=(7, 5))                         # (the slopes that look away from the eye)
Image.fromarray((top * 5 + .5).clip(0, 255).astype(np.uint8)).save(d / 'tops.png')
print('highest %.1f m; over 2 m: %.0f %% of the ground' % (top.max(), (top > 2).mean() * 100))
