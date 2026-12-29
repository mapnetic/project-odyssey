#!/usr/bin/env python3
"""render.py's pictures and heights -> what the drive probe reads (drive/data/<place>/):

    python pack.py <painted-map> <chunk folder> <render.py's folder> <data folder>

map.jpg      the picture (painted-map's finish on it)        under.jpg   the same without trees, houses, fences (half size)
hide.png     8 bits, 0.1 m a step (or place.json's hide_step): how far south of the ground behind it the thing seen at a pixel stands (0: the ground)
ground_y.f32 the y (north, m) of the ground at each pixel of a picture of 0.4 m a pixel, float32
light.png    the sun on the ground at each pixel, the same size (255: full sun)
height.f32   the ground's height, 0.5 m, north first, float32            surface.png 0.25 m: 0 grass, 1 asphalt, 2 a street
solid.png    0.25 m: the distance to what stops a car (houses, fences, trunks), (d + 6.4) x 20, inside it below 6.4
place.json   the window, the sun, the roads, a loop for the car that drives itself
"""
import json
import math
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

pm, work, src, out = (Path(a) for a in sys.argv[1:5])
sys.path[:0] = [str(pm / 'engine'), str(pm / 'map3d' / 'diorama')]
import landcover as lc  # noqa: E402
import ortho  # noqa: E402

out.mkdir(parents=True, exist_ok=True)
pl = json.loads((src / 'place.json').read_text())
st = json.loads((work / '..' / '..' / 'state.json').read_text())
z = np.load(work / 'scene.npz')
cx, cy = float(z['cx']), float(z['cy'])
W, H = pl['px']
u0, v0, size, y0 = pl['u0'], pl['v0'], pl['size'], pl['y0']
SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))


def finished(name):
    im = np.asarray(Image.open(src / f'{name}.png'))[..., :3]
    st1 = dict(st, settings=dict(st['settings'], mpp=size / im.shape[1]))
    return Image.fromarray(ortho.finish(im, st1)[0])


finished('full').save(out / 'map.jpg', quality=93, subsampling=0)
# (the ground under a dense crown or a house gets no light at all, black: never darker than a third of its colour in the sun)
under = finished('under')
bare = np.asarray(finished('light_off').resize(under.size, Image.BICUBIC), np.float32)
Image.fromarray(np.maximum(np.asarray(under, np.float32), bare * np.array((.34, .36, .40))).astype(np.uint8)).save(
    out / 'under.jpg', quality=90, subsampling=0)

# --- the ground: its height, north first; the y of the ground at each pixel of the view
top = np.load(src / 'top_ground.npy')
n = top.shape[0]
top = np.where(np.isfinite(top) & (top > 1), top, np.nan)
if np.isnan(top).any():
    top = top[tuple(ndi.distance_transform_edt(np.isnan(top), return_distances=False, return_indices=True))]
h = ndi.gaussian_filter(top, 1.2)
half = h.reshape(n // 2, 2, n // 2, 2).mean((1, 3)).astype(np.float32)
half.tofile(out / 'height.f32')
ys = y0 + size - (np.arange(n) + 0.5) * size / n                       # (row 0 the north)
gw = min(W // 4, round(size / 0.4))
gh = round(H * gw / W)
vv = v0 + size * SP * (1 - (np.arange(gh) + 0.5) / gh)
gy = np.empty((gh, gw), np.float32)
for i in range(gw):
    c = min(n - 1, int((i + 0.5) / gw * n))
    v = ys * SP + h[:, c] * CP
    a, b = v[::-1], ys[::-1]                                           # (south to north, v growing)
    a = np.maximum.accumulate(a)
    y = np.interp(vv, a, b)
    lo, hi = vv < a[0], vv > a[-1]                                     # (past the square: as if flat)
    y[lo] = b[0] + (vv[lo] - a[0]) / SP
    y[hi] = b[-1] + (vv[hi] - a[-1]) / SP
    gy[:, i] = y
gy.tofile(out / 'ground_y.f32')
front = np.load(src / 'front.npy')
gfull = np.asarray(Image.fromarray(gy).resize((W, H), Image.BILINEAR))
d = np.nan_to_num(gfull - front, nan=0.0, posinf=0.0, neginf=0.0)
step = 0.1 if np.percentile(d, 99.5) < 25 else 0.4                     # (high woods on a slope reach farther)
hide = np.clip(np.round(np.where(d < 0.35, 0, d) / step), 0, 255).astype(np.uint8)
Image.fromarray(hide).save(out / 'hide.png', optimize=True)
print('hide: %.0f%% of the pixels' % (100 * (hide > 0).mean()))

# --- the sun on the ground
lum = lambda f: np.asarray(Image.open(src / f).convert('RGB').resize((gw, gh), Image.BILINEAR), np.float32) @ np.array((.2126, .7152, .0722), np.float32)
r = (lum('light_on.png') + 2) / (lum('light_off.png') + 2)
dark = float(np.percentile(r, 2))
light = np.clip((r - dark) / (0.95 - dark), 0, 1)
Image.fromarray((light * 255).astype(np.uint8)).save(out / 'light.png')

# --- the roads: the surfaces, and what stops a car
KINDS = dict(primary=1, secondary=1, tertiary=1, residential=2, unclassified=2, track=2, service=2)
px = lambda p: ((p[0] - u0) * n / size, (y0 + size - p[1]) * n / size)
surf = Image.new('L', (n, n), 0)
dr = ImageDraw.Draw(surf)
roads = []
for kind, w, m, *_ in lc.load_lines(pm / 'projects' / work.resolve().parts[-4] / 'lines.npz'):
    m = np.asarray(m, float)
    if kind not in KINDS or not ((m[:, 0] > u0) & (m[:, 0] < u0 + size) & (m[:, 1] > y0) & (m[:, 1] < y0 + size)).any():
        continue
    roads.append((KINDS[kind], float(w), m))
for k, w, m in sorted(roads, key=lambda r_: -r_[0]):
    q = [px(p) for p in m]
    rad = w * 0.5 * n / size
    dr.line(q, fill=k, width=max(1, round(2 * rad)))
    for a, b in q:
        dr.ellipse((a - rad, b - rad, a + rad, b + rad), fill=k)
surf.save(out / 'surface.png')
s = np.asarray(surf)
stop = np.nan_to_num(np.load(src / 'top_solid.npy') - np.load(src / 'top_ground.npy')) > 0.5
im = Image.new('L', (n, n), 0)
dr = ImageDraw.Draw(im)
fp, fl = z['fence_pts'], z['fence_line']
for i in range(len(fp) - 1):
    if fl[i] == fl[i + 1]:
        dr.line([px((fp[i][0] + cx, fp[i][1] + cy)), px((fp[i + 1][0] + cx, fp[i + 1][1] + cy))], fill=1, width=1)
tx, ty, th = z['tree_x'] + cx, z['tree_y'] + cy, z['tree_h']
for x, y, t in zip(tx, ty, th):
    if t > 3.5 and u0 < x < u0 + size and y0 < y < y0 + size:
        a, b = px((x, y))
        rr = min(0.45, 0.12 + 0.02 * t) * n / size
        dr.ellipse((a - rr, b - rr, a + rr, b + rr), fill=1)
soft = np.asarray(im) > 0
soft &= ~ndi.binary_dilation(s > 0, iterations=1)                      # (nothing on a road stops a car)
stop |= soft
sd = (ndi.distance_transform_edt(~stop) - ndi.distance_transform_edt(stop)) * size / n
Image.fromarray(np.clip((sd + 6.4) * 20, 0, 255).astype(np.uint8)).save(out / 'solid.png', optimize=True)

# --- a loop: the shortest way round over the streets through the points asked for (DRIVE_LOOP "x,y x,y ...")
loop = []
ask = [tuple(float(v) for v in p.split(',')) for p in os.environ.get('DRIVE_LOOP', '').split()]
if ask:
    from scipy.sparse import csr_matrix
    from scipy.sparse.csgraph import dijkstra
    pts = []
    link = []
    for _, w, m in roads:
        seg = np.hypot(*np.diff(m, axis=0).T)
        t = np.r_[0, np.cumsum(seg)]
        q = np.linspace(0, t[-1], max(2, int(t[-1] / 2) + 1))
        base = len(pts)
        pts += list(np.c_[np.interp(q, t, m[:, 0]), np.interp(q, t, m[:, 1])])
        link += [(base + i, base + i + 1) for i in range(len(q) - 1)]
    pts = np.array(pts)
    from scipy.spatial import cKDTree
    link += list(cKDTree(pts).query_pairs(3.0))
    a, b = np.array(link).T
    wt = np.hypot(*(pts[a] - pts[b]).T) + 0.01
    gr = csr_matrix((np.r_[wt, wt], (np.r_[a, b], np.r_[b, a])), shape=(len(pts),) * 2)
    at = [int(np.argmin(np.hypot(*(pts - p).T))) for p in ask]
    for a, b in zip(at, at[1:] + at[:1]):
        _, pre = dijkstra(gr, indices=a, return_predecessors=True)
        way = [b]
        while way[-1] != a:
            way.append(int(pre[way[-1]]))
        loop += [pts[i] for i in way[::-1][:-1]]
    loop = np.array(loop)
    loop = ndi.uniform_filter1d(loop, 5, axis=0, mode='wrap')
    print('loop: %.0f m' % np.hypot(*np.diff(np.r_[loop, loop[:1]], axis=0).T).sum())
(out / 'place.json').write_text(json.dumps(dict(
    u0=u0, v0=v0, size=size, px=[W, H], quarter=[gw, gh], y0=y0, height_n=n // 2, hide_step=step, top_n=n, sun=pl['sun'],
    loop=[[round(float(a), 2), round(float(b), 2)] for a, b in loop],
    roads=[[[round(float(a), 1), round(float(b), 1)] for a, b in m] for _, _, m in roads])))
print({p.name: p.stat().st_size // 1024 for p in out.iterdir()})
