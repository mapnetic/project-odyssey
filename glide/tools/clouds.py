#!/usr/bin/env python3
"""Fair-weather clouds for the glider's probe, seen as the map is (35 degrees down, from the south), lit by its sun:
a field of noise marched through, by numpy.    python clouds.py <out: glide/data/clouds>  -> cloud_<n>.png (RGBA)"""
import math
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

N = np.array([72, 120, 200])                 # up, north, east; a cell 3.5 m
W, H = 512, 320
CELL, PX = 3.5, 1.4
sun = np.array([math.sin(math.radians(37)), math.cos(math.radians(96)) * math.cos(math.radians(37)), math.sin(math.radians(96)) * math.cos(math.radians(37))])
s, c = math.sin(math.radians(35)), math.cos(math.radians(35))
for n in range(4):
    r = np.random.default_rng(20 + n)
    f = np.zeros(N, np.float32)
    for k, a in ((3, 1.0), (6, .55), (12, .32), (24, .18), (48, .09)):
        g = r.standard_normal(np.ceil(N * k / 72 + 4).astype(int)).astype(np.float32)
        q = np.meshgrid(*[np.arange(m) * k / 72 + 1.5 for m in N], indexing='ij', sparse=False)
        f += a * ndi.map_coordinates(g, q, order=2)
    z, y, x = np.meshgrid(*[(np.arange(m) - m / 2) / (m / 2) for m in N], indexing='ij')
    body = np.full(N, -9., np.float32)
    for _ in range(6):                       # heaps on a flat foot
        bx, by, br = r.uniform(-.5, .5), r.uniform(-.35, .35), r.uniform(.28, .5)
        bh = br * r.uniform(1.3, 2.2)
        body = np.maximum(body, 1 - np.sqrt(((x - bx) / br) ** 2 + ((y - by) / (br * 1.3)) ** 2 + ((z + .75) / bh) ** 2))
    d = np.clip((body * 2.1 + f * .42) * 1.5, 0, 1) * np.clip((z + .8) * 9, 0, 1) * np.clip((1 - np.abs(x)) * 8, 0, 1) * np.clip((1 - np.abs(y)) * 8, 0, 1) * np.clip((1 - z) * 5, 0, 1)
    light = np.zeros(N, np.float32)          # what stands between each place and the sun
    idx = np.meshgrid(*[np.arange(m, dtype=np.float32) for m in N], indexing='ij')
    for t in (1.5, 4, 8, 14, 22, 32):
        light += ndi.map_coordinates(d, [idx[a] + sun[a] * t for a in range(3)], order=1) * t * .55
    lit = np.exp(-light * .34) * .85 + np.exp(-light * .07) * .15
    u, v = np.meshgrid((np.arange(W) - W / 2) * PX / CELL, (H / 2 - np.arange(H)) * PX / CELL)
    seen, col, alb = np.ones((H, W)), np.zeros((H, W, 3)), np.zeros((H, W))
    sky, warm = np.array([.60, .68, .80]), np.array([1.0, .965, .90])
    for t in np.arange(-110, 110, 1.0):      # from the eye on: north by cos, down by sin
        p = [N[0] / 2 + v * c - t * s, N[1] / 2 + v * s + t * c, N[2] / 2 + u]
        a = 1 - np.exp(-ndi.map_coordinates(d, p, order=1) * .30)
        if a.max() < 1e-3:
            continue
        l = ndi.map_coordinates(lit, p, order=1)
        up = np.clip(p[0] / N[0], 0, 1)
        k = l[..., None] * warm * .72 + sky * (.42 + .22 * up[..., None])
        col += (seen * a)[..., None] * k
        seen *= 1 - a
    al = 1 - seen
    rgb = np.clip(col / np.maximum(al, 1e-3)[..., None], 0, 1)
    Image.fromarray((np.dstack([rgb, al]) * 255).round().astype(np.uint8)).save(sys.argv[1] + '/cloud_%d.png' % n)
    print(n, al.max(), al.mean(), flush=True)
