#!/usr/bin/env python3
"""The archive's map of a place, drawn (Adrian, 29 Dec 2026: "a very simple render at first... then with the LiDAR the zone is
scanned"), lying on the ground of the picture, and what the scanning asks:

    python paper.py <painted-map chunk folder (scene.npz)> <data folder, after pack.py and tops.py>

paper_ink.png    the black lines: houses, fences, roads' edges, trees; 1: ink
paper_tint.jpg   under them the paper: fields, roads, gardens, contour lines
scan.png         0.5 m, north first: what stops a ray (m x 5, red), the house there (green + 256 blue, 0 none)
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

work, out = Path(sys.argv[1]), Path(sys.argv[2])
z = np.load(work / 'scene.npz')
cx, cy = float(z['cx']), float(z['cy'])
pl = json.loads((out / 'place.json').read_text())
u0, v0, y0, size, hn = pl['u0'], pl['v0'], pl['y0'], pl['size'], pl['height_n']
SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))
H = np.fromfile(out / 'height.f32', np.float32).reshape(hn, hn)
W = 7560
WT = 2700


def ground(x, y):
    return ndi.map_coordinates(H, [(y0 + size - np.asarray(y)) / size * hn - .5, (np.asarray(x) - u0) / size * hn - .5], order=1, mode='nearest')


def on(p, w):                                            # points of the ground -> the picture, w wide
    p = np.asarray(p, float).reshape(-1, 2)
    v = p[:, 1] * SP + ground(p[:, 0], p[:, 1]) * CP
    return np.c_[(p[:, 0] - u0) / size * w, (size * SP - (v - v0)) / size * w]


def dense(p, step=2.0, close=False):                     # (it follows the ground between its corners)
    p = np.asarray(p, float)
    if close: p = np.r_[p, p[:1]]
    o = [p[:1]]
    for a, b in zip(p, p[1:]):
        n = max(1, int(math.hypot(*(b - a)) / step))
        o.append(a + (b - a) * (np.arange(1, n + 1) / n)[:, None])
    return np.concatenate(o)


def rect(x, y, a, b, t):
    c, s = math.cos(t), math.sin(t)
    q = np.array([[-a, -b], [a, -b], [a, b], [-a, b]])
    return np.c_[x + q[:, 0] * c - q[:, 1] * s, y + q[:, 0] * s + q[:, 1] * c]


def near(p, e=12):
    p = np.asarray(p).reshape(-1, 2)
    return ((p[:, 0] > u0 - e) & (p[:, 0] < u0 + size + e) & (p[:, 1] > y0 - e) & (p[:, 1] < y0 + size + 90)).any()


tup = lambda q: [tuple(v) for v in q]
ink = Image.new('L', (W, round(W * SP)), 0)
di = ImageDraw.Draw(ink)
tint = Image.new('RGB', (WT, round(WT * SP)), (236, 226, 200))
dt = ImageDraw.Draw(tint)
M = W / size                                             # dots a metre
wide = lambda m: max(1, round(m * M))

# --- the gardens, green, with a few rows
rows = z['plant'].astype(float)
gx, gy_ = rows[:, 0] + cx, rows[:, 1] + cy
ok = (gx > u0) & (gx < u0 + size) & (gy_ > y0) & (gy_ < y0 + size)
g = np.zeros((hn, hn), bool)
g[((y0 + size - gy_[ok]) / size * hn).astype(int), ((gx[ok] - u0) / size * hn).astype(int)] = True
g = ndi.binary_opening(ndi.binary_closing(g, iterations=4), iterations=2)
py, px = np.mgrid[0:tint.size[1], 0:WT]
qw, qh = pl['quarter']
back = np.fromfile(out / 'ground_y.f32', np.float32).reshape(qh, qw)
Y = np.asarray(Image.fromarray(back).resize(tint.size, Image.BILINEAR))
X = u0 + (px + .5) / WT * size
J = [(y0 + size - Y) / size * hn - .5, (X - u0) / size * hn - .5]
t = np.asarray(tint, np.float32).copy()
soft = ndi.gaussian_filter(g.astype(np.float32), 1.0)
k = np.clip((ndi.map_coordinates(soft, J, order=1) - .4) * 5, 0, 1)[..., None]
t += (np.array((205, 214, 170)) - t) * k
# --- the contour lines, brown: each metre, each fifth stronger
Hs = ndi.gaussian_filter(H, 5)
for step, half, c in ((1.0, 0.16, .32), (5.0, 0.28, .62)):
    h = ndi.map_coordinates(Hs, J, order=1)
    gx_, gy2 = np.gradient(Hs, size / hn)
    slope = np.maximum(ndi.map_coordinates(np.hypot(gx_, gy2), J, order=1), 0.004)
    d = np.abs((h / step + .5) % 1 - .5) * step / slope
    a = np.clip((half - d) / 0.2 + .5, 0, 1)[..., None] * c * ((Y > y0 + 1) & (Y < y0 + size - 1))[..., None]
    t += (np.array((168, 112, 66)) - t) * a
tint = Image.fromarray(t.clip(0, 255).astype(np.uint8))
dt = ImageDraw.Draw(tint)

# --- the roads: the asphalt ochre, the streets white, two thin edges
surf = np.asarray(Image.open(out / 'surface.png'))
sm = [ndi.gaussian_filter((surf == i).astype(np.float32), 1.5) for i in (1, 2)]
r_any = ndi.gaussian_filter((surf > 0).astype(np.float32), 1.5)
n2 = surf.shape[0]
J2 = [(y0 + size - Y) / size * n2 - .5, (X - u0) / size * n2 - .5]
t = np.asarray(tint, np.float32).copy()
for f, c in ((r_any, (250, 246, 232)), (sm[0], (231, 180, 104))):
    k = np.clip((ndi.map_coordinates(f, J2, order=1) - .5) * 6 + .5, 0, 1)[..., None]
    t += (np.array(c) - t) * k
rng = np.random.default_rng(5)                           # the paper's own unevenness: broad, and its grain
broad = ndi.zoom(rng.random((9, 16)), (t.shape[0] / 9, t.shape[1] / 16), order=3)[:t.shape[0], :t.shape[1]]
grain = ndi.gaussian_filter(rng.standard_normal(t.shape[:2]), (.6, .9))
t *= (.985 + .03 * (broad - .5) + .016 * grain)[..., None]
Image.fromarray(t.clip(0, 255).astype(np.uint8)).save(out / 'paper_tint.jpg', quality=92, subsampling=0)
from skimage import measure  # noqa: E402
for c in measure.find_contours(r_any, .5):
    p = np.c_[u0 + (c[:, 1] + .5) / n2 * size, y0 + size - (c[:, 0] + .5) / n2 * size]
    if len(p) > 20: di.line(tup(on(p[::3], W)), fill=200, width=wide(.14), joint='curve')

# --- the fences, thin and dashed; the trees, small rings; the graves, crosses
fp, fl = z['fence_pts'], z['fence_line']
for i in np.unique(fl):
    p = fp[fl == i][:, :2] + (cx, cy)
    if len(p) < 2 or not near(p): continue
    q = dense(p, 0.5)
    for a in range(0, len(q) - 2, 4): di.line(tup(on(q[a:a + 3], W)), fill=125, width=wide(.10))
for x, y, r, h in zip(z['tree_x'] + cx, z['tree_y'] + cy, z['tree_r'], z['tree_h']):
    if h > 4 and near((x, y), 3):
        a = np.linspace(0, TAU := 2 * math.pi, 22)
        rr = min(1.3, r * .45)
        di.line(tup(on(np.c_[x + rr * np.cos(a), y + rr * np.sin(a)], W)), fill=165, width=wide(.11))
        c = on((x, y), W)[0]
        di.ellipse((c[0] - 1.5, c[1] - 1.2, c[0] + 1.5, c[1] + 1.2), fill=165)
for x, y in z['grave'][:, :2] + (cx, cy) if 'grave' in z.files else []:
    if near((x, y), 0) and (int(x * 3) + int(y * 3)) % 5 == 0:
        for q in ([(x, y - .7), (x, y + .7)], [(x - .5, y + .25), (x + .5, y + .25)]): di.line(tup(on(q, W)), fill=170, width=wide(.1))

# --- the houses, hatched, flat on the ground; what stops a ray
hb = z['house']
b = Image.new('F', (hn, hn), 0)
db = ImageDraw.Draw(b)
ids = Image.new('I', (hn, hn), 0)
dn = ImageDraw.Draw(ids)
cell = lambda p: tup(np.c_[(p[:, 0] - u0) / size * hn, (y0 + size - p[:, 1]) / size * hn])
grp, names = z['house_grp'], {}
ch = [(float(a), float(c)) for a, c in z['church'][:, 2:4] + (cx, cy)] if 'church' in z.files else []
solid = np.fromfile(out / 'solid.f32', np.float32).reshape(-1, 21)
for tr in solid:                                         # the fences one cannot see through
    if tr[6] == 5:
        q = tr.reshape(3, 7)[:, :2]
        db.line(cell(np.r_[q, q[:1]]), fill=1.5, width=2)
for i in range(len(hb)):
    x, y, l, w, wall, roof, a = hb[i, :7]
    p = rect(x + cx, y + cy, l / 2, w / 2, a)
    if not near(p): continue
    q = on(dense(p, 1.5, True), W)
    di.polygon(tup(q), fill=95)
    c, s = math.cos(a + .8), math.sin(a + .8)
    di.line(tup(q), fill=255, width=wide(.24), joint='curve')
    no = names.setdefault(int(grp[i]), len(names) + 1)
    db.polygon(cell(p), fill=float(wall + roof * .7))
    dn.polygon(cell(rect(x + cx, y + cy, l / 2 + 1.1, w / 2 + 1.1, a)), fill=no)
for x, y in ch:
    for q in ([(x, y - 5), (x, y + 5)], [(x - 3, y + 1.8), (x + 3, y + 1.8)]): di.line(tup(on(dense(q), W)), fill=255, width=wide(.6))
ink = ink.resize((W, round(W * SP)))
Image.fromarray(ndi.gaussian_filter(np.asarray(ink, np.float32), .6).clip(0, 255).astype(np.uint8)).save(out / 'paper_ink.png', optimize=True)
no = np.asarray(ids, np.int32)
Image.fromarray(np.dstack([(np.asarray(b) * 5).clip(0, 255), no % 256, no // 256]).astype(np.uint8)).save(out / 'scan.png', optimize=True)
print('%d houses' % len(names), {n: (out / n).stat().st_size // 1024 for n in ('paper_ink.png', 'paper_tint.jpg', 'scan.png')})
