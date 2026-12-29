#!/usr/bin/env python3
"""The picture of the glider's probe: painted-map's 2.5D render, finished with its own levels and cut into tiles.

    python map.py <painted-map> <project> <whole_raw.png> <u0> <v0> <width m> <pieces folder> <out: glide/data/map>

base.webp: the whole at some 1.5 m a pixel; <row>_<column>.webp: the fine one, as far as it is rendered; map.json
The pieces: <row>_<column>.png and meta.json (px, n, w, h, u0, top)
"""
import json
import os
import sys

import numpy as np
from PIL import Image

pm, project, whole, u0, v0, wide, pieces, out = sys.argv[1:9]
u0, v0, wide = float(u0), float(v0), float(wide)
sys.path[:0] = [pm + '/engine', pm + '/map3d/diorama']
import ortho  # noqa: E402

Image.MAX_IMAGE_PIXELS = None
LEVELS = [0.48875245451927185, 1.0]          # (the drive probe's)
TILE, Q = 1024, 82
st = dict(ortho.load(project), levels=LEVELS)
fin = lambda im: Image.fromarray(ortho.finish(np.asarray(im.convert('RGB')), st)[0])
os.makedirs(out, exist_ok=True)
for f in os.listdir(out):
    os.remove(os.path.join(out, f))
b = fin(Image.open(whole))
b.save(out + '/base.webp', quality=Q, method=6)
bp = wide / b.width
m = json.load(open(pieces + '/meta.json'))
z = np.load(pm + '/projects/%s/maptiles/chunks/0_0/scene.npz' % project)
fine = Image.new('RGB', (m['w'], m['h']))
have = np.zeros((m['ny'], m['nx']), bool)
for j in range(m['ny']):
    for i in range(m['nx']):
        f = pieces + '/%d_%d.png' % (j, i)
        if os.path.exists(f):
            fine.paste(fin(Image.open(f)), (i * m['n'], j * m['n']))
            have[j, i] = True
cols, rows, n = -(-m['w'] // TILE), -(-m['h'] // TILE), 0
for j in range(rows):
    for i in range(cols):
        x, y, x1, y1 = i * TILE, j * TILE, min(m['w'], (i + 1) * TILE), min(m['h'], (j + 1) * TILE)
        if have[y // m['n']:(y1 - 1) // m['n'] + 1, x // m['n']:(x1 - 1) // m['n'] + 1].all():
            fine.crop((x, y, x1, y1)).save(out + '/%d_%d.webp' % (j, i), quality=Q, method=4)
            n += 1
json.dump(dict(px=m['px'], tile=TILE, cols=cols, rows=rows, u0=m['u0'], top=m['top'], box=[-2930.0, v0 + 30, 2930.0, 2690.0],
               sun=[float(z['sun_az']), float(z['sun_alt'])], base=dict(file='base.webp', u0=u0, top=v0 + b.height * bp, px=bp, w=b.width, h=b.height)),
          open(out + '/map.json', 'w'), indent=1)
print(n, 'tiles of', rows * cols, '%.1f MB' % (sum(os.path.getsize(os.path.join(out, f)) for f in os.listdir(out)) / 1e6))
