"""What is seen where no square is rendered (far.webp), made without Blender: the land under its forest, lit as the map is, its level water (for a place whose
whole was never rendered).    python tools/faraway.py <scene.npz> <a folder of renders, for the colours> <out folder> [m a dot: 2]"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

z, src, out = np.load(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
PX = float(sys.argv[4]) if len(sys.argv) > 4 else 2.0
SP, CP = .573576436, .819152044
x, y, h = z['mesh_x'][0] + float(z['cx']), z['mesh_y'][:, 0] + float(z['cy']), z['mesh_z'].astype(np.float64)
o = np.argsort(y)
y, h = y[o], h[o]
k = (x[1] - x[0]) / PX
h = ndi.zoom(h, k, order=1)
xs, ys = np.linspace(x[0], x[-1], h.shape[1]), np.linspace(y[0], y[-1], h.shape[0])
gy, gx = np.gradient(h, ys, xs)
n = np.stack([-gx, -gy, np.ones_like(h)], -1)
n /= np.linalg.norm(n, axis=-1, keepdims=True)
az, al = np.radians(float(z['sun_az'])), np.radians(float(z['sun_alt']))
lit = np.clip(n @ [np.sin(az) * np.cos(al), np.cos(az) * np.cos(al), np.sin(al)], 0, 1)
g = np.random.default_rng(3)
grain = ndi.gaussian_filter(g.normal(size=h.shape), 1.5) * 5 + ndi.gaussian_filter(g.normal(size=h.shape), 12) * 22
green = np.array([58, 74, 22.]) * (.45 + .95 * lit[..., None]) * (1 + .16 * grain[..., None])
level = ndi.maximum_filter(h, 9) - ndi.minimum_filter(h, 9) < .05                      # (a lake: dead level)
lab, c = ndi.label(level)
big = np.bincount(lab.ravel()) * PX * PX > 2e4
big[0] = False
col = np.where(ndi.binary_dilation(big[lab], iterations=4)[..., None], [84, 102, 102.], green)
v = ys[:, None] * SP + h * CP
v0, v1 = v.min(), v.max()
H = int((v1 - v0) / PX) + 1
im, top = np.zeros((H, h.shape[1], 3)), np.zeros((H, h.shape[1]), bool)
for r in range(len(ys) - 1, -1, -1):                       # (from the north on: what stands nearer covers)
    a = np.floor((v1 - v[r]) / PX).astype(int)
    for e in range(0, 4):
        q = np.clip(a + e, 0, H - 1)
        im[q, np.arange(len(xs))], top[q, np.arange(len(xs))] = col[r], True
at = ndi.distance_transform_edt(~top, return_distances=False, return_indices=True)
im = ndi.gaussian_filter(im[tuple(at)], (.6, .6, 0))
Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).save(out / 'base.webp', quality=80)
(out / 'map.json').write_text(json.dumps(dict(base=dict(file='base.webp', u0=float(x[0]), top=float(v1), w=h.shape[1], h=H, px=PX))))
print(im.shape)
