#!/usr/bin/env python3
"""strip.py's columns -> the game's picture of a road (after pack.py, relit.py, tops.py, paper.py of the same place, whose own picture is coarse):

    python strip_join.py <painted-map> <project> <strip folder> <render.py's folder> <data folder> <from: the loop's point> <levels: as the neighbour's picture, a,b>

oil.jpg, oil_under.jpg, oil.json: the road's picture, round it the coarse one; strip.png: 0.5 m, 255 where the picture is fine (elsewhere scripts/archive.gd
lets only the LiDAR's points show; STRIP_WHOLE=1: none is written, the coarse picture shows too); and the place's other pictures made as large as 0.05 m asks (scripts/bake.gd paints at their size)
"""
import json
import math
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
pm, project = Path(sys.argv[1]), sys.argv[2]
src, base, out = (Path(a) for a in sys.argv[3:6])
levels = [float(v) for v in sys.argv[7].split(',')]
sys.path[:0] = [str(pm / 'engine'), str(pm / 'map3d' / 'diorama')]
import ortho  # noqa: E402

SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))
pl = json.loads((out / 'place.json').read_text())
u0, v0, y0, size, n = pl['u0'], pl['v0'], pl['y0'], pl['size'], pl['height_n']
W = round(size / .05)
st = ortho.load(project)
cols = json.loads((src / 'strip.json').read_text())
sizes = {c['file']: Image.open(src / c['file']).size for c in cols}
fine = [c for c in cols if '_under' not in c['file']]
top = max(c['top'] for c in fine) + 12                   # (the game fades its picture's upper and lower edge into the coarse one)
low = min(c['top'] - sizes[c['file']][1] * c['m'] for c in fine) - 12
tall = v0 + size * SP
top, low = min(top, tall), max(low, v0)                       # (no further than the place's own picture)
for tag, m, coarse in (('', .05, 'full'), ('_under', .1, 'under')):
    w, h = round(size / m), round((top - low) / m)
    im = Image.open(base / (coarse + '.png')).convert('RGB')
    k = im.width / size
    pic = np.asarray(im.resize((w, h), Image.BICUBIC, box=(0, (tall - top) * k, im.width, min(im.height, (tall - low) * k)))).copy()
    for c in cols:
        if ('_under' in c['file']) == bool(tag):
            a = np.asarray(Image.open(src / c['file']))
            i, j = round((top - c['top']) / m), round((c['u'] - u0) / m)
            a, i = a[max(0, -i):], max(0, i)
            a = a[:h - i, :w - j]
            pic[i:i + len(a), j:j + a.shape[1]] = a
    pic = ortho.finish(pic, dict(st, levels=levels, settings=dict(st['settings'], mpp=m)))[0]
    if tag:                                                   # (never quite black where a crown or a house stood)
        pic = np.maximum(pic, np.array((46, 50, 44), np.uint8))
    Image.fromarray(pic).save(out / ('oil%s.jpg' % tag), quality=90 if tag else 93, subsampling=0)
    print(tag or 'picture', pic.shape)
(out / 'oil.json').write_text(json.dumps(dict(
    hour=9.5, file='oil.jpg', under='oil_under.jpg', win=[0.0, (tall - top) / (size * SP), 1.0, (top - low) / (size * SP)],
    sun=[round(v) for v in pl['sun']], paint=False, **{'from': int(sys.argv[6])})))

H = np.fromfile(out / 'height.f32', np.float32).reshape(n, n)
x = u0 + (np.arange(n) + .5) * size / n
v = (y0 + size - (np.arange(n) + .5) * size / n)[:, None] * SP + H * CP
ok = np.zeros((n, n), np.uint8)
for c in fine:
    a, b = sizes[c['file']]
    q = (x >= c['u']) & (x < c['u'] + a * c['m'])
    ok[:, q] = np.where((v[:, q] < c['top'] - 6) & (v[:, q] > c['top'] - b * c['m'] + 1), 255, 0)
if not os.environ.get('STRIP_WHOLE'):
    Image.fromarray(ok).save(out / 'strip.png', optimize=True)
print('fine: %.0f %% of the ground' % (100 * (ok > 0).mean()))

if pl['px'][0] < W:
    h = round(pl['px'][1] * W / pl['px'][0])
    for f, k, how, q in (('tint.jpg', 1, Image.BICUBIC, dict(quality=80)), ('face.webp', 1, Image.BICUBIC, dict(quality=80)),
                         ('under_tint.jpg', 2, Image.BICUBIC, dict(quality=80)), ('under_face.webp', 2, Image.BICUBIC, dict(quality=80)),
                         ('hide.png', 1, Image.NEAREST, dict(optimize=True))):
        Image.open(out / f).resize((W // k, h // k), how).save(out / f, **q)
    pl['px'] = [W, h]
    (out / 'place.json').write_text(json.dumps(pl))
print({p.name: p.stat().st_size // 1024 for p in out.iterdir() if p.is_file()})
