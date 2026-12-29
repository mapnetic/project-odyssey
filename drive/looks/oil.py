#!/usr/bin/env python3
"""A render painted over in oils (Adrian, 28 Dec 2026, with a painting of a moor from Dishonored's world): big dark shapes with a
wide brush, then narrower ones only where something is to be told; the light dry and chalky on the edges; its colours.

    python oil.py <render.png> <a painting to take the colours of> <out.png> [seed] [<data folder> <u0> <v0> <size m>]

with the place's data the street is kept plain and light: one drives there
LIKE=<painted.png>: the ground under what stands there (dunwall.py's UNDER=1), in the same light and colours as that one
"""
import math
import os
import sys
import time

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

t0 = time.time()
src, ref, out = sys.argv[1:4]
R = np.random.default_rng(int(sys.argv[4]) if len(sys.argv) > 4 else 3)
G = lambda a, s: ndi.gaussian_filter(a, (s, s, 0) if a.ndim == 3 else s)
M = np.array([[.4122214708, .5363325363, .0514459929], [.2119034982, .6806995451, .1073969566], [.0883024619, .2817188376, .6299787005]])
K = np.array([[.2104542553, .7936177850, -.0040720468], [1.9779984951, -2.4285922050, .4505937099], [.0259040371, .7827717662, -.8086757660]])


def lab(c):                                                      # (Oklab: light, green-red, blue-yellow)
    c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    return (np.cbrt(c @ M.T) @ K.T).astype(np.float32)


def rgb(l):
    c = np.clip(((l @ np.linalg.inv(K).T) ** 3) @ np.linalg.inv(M).T, 0, 1)
    return np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)


like = os.environ.get('LIKE')
pic = Image.open(src).convert('RGB')
if like:
    pic = pic.resize(Image.open(like).size, Image.LANCZOS)
a = np.asarray(pic, np.float32) / 255
if like:                                                         # (inside the houses it is black: the ground round them, in their shade)
    dark = ndi.binary_dilation(ndi.binary_opening(a.max(2) < .06, iterations=3), iterations=12)
    near = ndi.distance_transform_edt(dark, return_distances=False, return_indices=True)
    fill = G(a[near[0], near[1]], 26)
    grain = a - G(a, 26)
    k = G(dark.astype(np.float32), 5)[..., None]
    a = np.clip(a * (1 - k) + (fill * .8 + np.roll(grain * ~dark[..., None], 300, 1)) * k, 0, 1)
a = lab(a)
told = dict(np.load(like + '.npz')) if like else {}


def keep_(k, v):                                                 # (measured on the whole picture, used again for the ground under it)
    return told.setdefault(k, np.asarray(v))


H, W = a.shape[:2]
u = W / float(sys.argv[8]) / 20 if len(sys.argv) > 8 else W / 2200          # (the brushes are of a picture of 20 dots a metre)
p = Image.open(ref).convert('RGB')
p = p.crop((0, int(p.size[1] * .38), int(p.size[0] * .62), int(p.size[1] * .90)))      # (its land)
p = lab(np.asarray(p, np.float32) / 255).reshape(-1, 3)


def cloth(cell):
    n = R.normal(0, 1, (int(H / cell) + 4, int(W / cell) + 4))
    n = ndi.zoom(n, cell, order=3)[:H, :W]
    return (n / n.std()).astype(np.float32)


# --- the street: its stones gone, its light and shade kept
road = np.zeros((H, W), np.float32)
stands = np.zeros((H, W), bool)
if len(sys.argv) > 8:
    import json
    from pathlib import Path
    d, (u0, v0, m_) = Path(sys.argv[5]), (float(q) for q in sys.argv[6:9])
    pl = json.loads((d / 'place.json').read_text())
    su = (np.asarray(Image.open(d / 'surface.png')) > 0).astype(np.float32)
    qw, qh = pl['quarter']
    gy = np.fromfile(d / 'ground_y.f32', np.float32).reshape(qh, qw)
    hide = np.asarray(Image.open(d / 'hide.png').convert('L'), np.float32)
    x = u0 + (np.arange(W) + .5) / W * m_
    v = v0 + (H - np.arange(H) - .5) / W * m_
    X, V = np.meshgrid(x, v)
    SP = math.sin(math.radians(35))
    fx, fy = (X - pl['u0']) / pl['size'], 1 - (V - pl['v0']) / (pl['size'] * SP)
    Y = ndi.map_coordinates(gy, [fy * qh - .5, fx * qw - .5], order=1, mode='nearest')
    c = pl['size'] / su.shape[0]
    road = ndi.map_coordinates(G(su, 1.2), [(pl['y0'] + pl['size'] - Y) / c - .5, (X - pl['u0']) / c - .5], order=1, mode='nearest')
    stands = ndi.map_coordinates(hide, [fy * hide.shape[0] - .5, fx * hide.shape[1] - .5], order=0, mode='nearest') > (999 if like else 4)
    road = np.clip((road - .4) * 5, 0, 1) * (1 - np.clip(G(stands.astype(np.float32), 3 * u) * 2, 0, 1))
    k = road[..., None]
    a = a * (1 - k) + G(a, 9 * u) * k
    a[..., 0] += .05 * road

own = a.copy()
SOFT = float(os.environ.get('SOFT', '0'))                         # (0..1: the render's own colours and small things kept)

# --- clouds pass: broad patches of light; then its values and its colours
sun = np.clip(.5 + .75 * cloth(520 * u) + .25 * cloth(170 * u), 0, 1)
a[..., 0] *= .74 + .36 * sun
L = a[..., 0]
q = np.linspace(0, 100, 41)
want = np.interp(L, keep_('l', np.percentile(L, q)), np.percentile(p[:, 0], q))
L2 = .35 * L + .65 * want
L2 = .13 + (L2 - .09) * 1.16                                      # (played on: a little lighter than the painting)
bins = np.linspace(p[:, 0].min(), p[:, 0].max(), 25)
at = np.digitize(p[:, 0], bins)
for c in (1, 2):
    th = np.array([np.median(p[at == i, c]) if (at == i).sum() > 50 else np.nan for i in range(26)])
    th = np.interp(np.arange(26), np.flatnonzero(np.isfinite(th)), th[np.isfinite(th)])
    base = np.interp(want, np.r_[bins, bins[-1] + .1], th)
    a[..., c] = base * 1.25 + .50 * (a[..., c] - keep_('m%d' % c, np.median(a[..., c])))
L2 = np.where(L2 > .72, .72 + (L2 - .72) * .45, L2)                    # (chalk, not white)
a[..., 0] = L2
shade = np.clip((.46 - L2) / .25, 0, 1)
red = np.clip((G(own, 2 * u)[..., 1] - .022) / .03, 0, 1) * (1 - road)  # (the tiles: burnt orange in the sun, plum in the shade)
a[..., 1] += red * (.034 * (1 - shade) + .018 * shade)
a[..., 2] += red * (.042 * (1 - shade) - .008 * shade)
a[..., 1] += .009 * shade
a[..., 2] -= .016 * shade
a[..., 1:] = a[..., 1:] * (1 - .6 * road[..., None]) + np.array((.004, -.002), np.float32) * .6 * road[..., None]
hue = cloth(95 * u)                                              # (violet and cold green wander through the greys, ochre through the light)
a[..., 1] += .010 * hue * shade - .004 * hue * (1 - shade)
a[..., 2] += -.012 * np.abs(hue) * shade + .016 * np.clip(cloth(60 * u), 0, 2) * (1 - shade)

if SOFT:
    mine = own.copy()
    mine[..., 0] = .07 + mine[..., 0] * (.99 + .12 * sun)            # (lighter: one drives in it)
    mine[..., 1:] *= 1.12
    a = a * (1 - SOFT) + mine * SOFT
    L2 = a[..., 0]

# --- the brushes: bristles, a dry end
stamps = {}


def stamp(w, l, k):
    if (w, l, k) not in stamps:
        r = np.random.default_rng(k * 97 + w)
        y = (np.arange(w) + .5) / w * 2 - 1
        x = np.linspace(0, 1, l)
        hair = ndi.gaussian_filter1d(r.normal(0, 1, w + 8), max(.6, w / 26))[4:-4]
        hair = hair / (hair.std() + 1e-6)
        long_ = ndi.gaussian_filter(r.normal(0, 1, (w, l)), (max(.5, w / 34), l / 7)); long_ /= long_.std() + 1e-6
        body = np.clip((1 - np.abs(y)) * 3.2, 0, 1)[:, None] * np.clip(x * 9, 0, 1)[None]
        dry = x[None] * 2.5 - 1.15 + .55 * hair[:, None] + .75 * long_          # (toward the end only some hairs still give paint)
        al = body * np.clip(1.15 - np.clip(dry, 0, 9) * 1.1, 0, 1)
        stamps[w, l, k] = al.astype(np.float32), (.55 * hair[:, None] + .6 * long_).astype(np.float32)
    return stamps[w, l, k]


ANG = 36
turned = {}


def brush(w, l, k, i):
    if (w, l, k, i) not in turned:
        al, re = stamp(w, l, k)
        d = int(math.ceil(math.hypot(w, l))) | 1
        c, s = math.cos(i * math.pi * 2 / ANG), math.sin(i * math.pi * 2 / ANG)
        yy, xx = np.mgrid[:d, :d] - (d - 1) / 2
        co = [(-xx * s + yy * c) + (w - 1) / 2, (xx * c + yy * s) + (l - 1) / 2]
        turned[w, l, k, i] = ndi.map_coordinates(al, co, order=1), ndi.map_coordinates(re, co, order=1)
    return turned[w, l, k, i]


canvas = np.empty_like(a)
canvas[:] = np.array((.20, .012, .020), np.float32)                # (umber under all)
gy, gx = ndi.sobel(G(a[..., 0], 1.2 * u), 0), ndi.sobel(G(a[..., 0], 1.2 * u), 1)
wild = cloth(210 * u) * .8
edge = G(np.hypot(gx, gy), 3 * u)
busy = np.clip(edge / keep_('e', np.percentile(edge, 93)), 0, 1)
count = []
for w, far, need, give in ((88, 3.0, -1, .95), (44, 3.6, .018, .88), (22, 4.2, .024, .85), (11, 4.6, .030, .85), (6, 4.5, .040, .9)) if not SOFT else (
        (44, 3.0, -1, .95), (22, 3.6, .016, .9), (11, 4.2, .018, .9), (6, 4.2, .020, .92), (4, 4.0, .022, .95)):
    w = max(3, round(w * u)); l = round(w * far)
    see = G(a, w * .20)
    s = w * .5
    jxx, jyy, jxy = G(gx * gx, s), G(gy * gy, s), G(gx * gy, s)
    th = .5 * np.arctan2(2 * jxy, jxx - jyy) + math.pi / 2          # (along the edge)
    sure = np.hypot(jxx - jyy, 2 * jxy) / (jxx + jyy + 1e-6) * np.clip(np.sqrt(jxx + jyy) / .05, 0, 1)
    off = G(np.sqrt(((canvas - see) ** 2 * (1, 2, 2)).sum(2)), w * .3)
    st = w * (.55 if need < 0 else .50)
    yy, xx = np.mgrid[0:H + st:st, 0:W + st:st]
    ys, xs = (np.clip(g.ravel() + R.uniform(-.5, .5, g.size) * st, 0, m - 1).astype(int) for g, m in ((yy, H), (xx, W)))
    keep = off[ys, xs] > need * (1.25 - .75 * busy[ys, xs])
    ys, xs = ys[keep], xs[keep]
    o = np.argsort(R.uniform(0, 1, len(ys)) + 1.6 * see[ys, xs, 0])   # (dark first, the light over it)
    n = 0
    for y, x in zip(ys[o], xs[o]):
        ang = th[y, x] if sure[y, x] > .28 else wild[y, x] if road[y, x] < .5 else 1.45
        ang += R.normal(0, .14) + (math.pi if R.random() < .5 else 0)
        i = int(round(ang / (2 * math.pi) * ANG)) % ANG
        ll = max(4, round(l * (1.0 if busy[y, x] < .5 else .7 if sure[y, x] > .5 else .42) / 4) * 4)       # (leaves: dabs)
        al, re = brush(w, ll, int(R.integers(5)), i)
        d = al.shape[0]
        a0, b0 = y - d // 2, x - d // 2
        a1, b1 = max(0, a0), max(0, b0)
        a2, b2 = min(H, a0 + d), min(W, b0 + d)
        cut = np.s_[a1 - a0:a2 - a0, b1 - b0:b2 - b0]
        k = al[cut][..., None] * give
        c = see[y, x] + R.normal(0, 1, 3) * (.016, .005, .006)
        pic = canvas[a1:a2, b1:b2]
        pic += (c + re[cut][..., None] * (.016, 0, .0015) - pic) * k
        n += 1
    count.append(n)
print('strokes', count, '%.0f s' % (time.time() - t0), flush=True)

# --- the last touches: chalk on the lit edges; dry stalks scratched into the grass
fine = a[..., 0] - G(a[..., 0], 7 * u)
lit = np.argwhere((fine > keep_('f', np.percentile(fine, 95))) & (G(sure, 5 * u) > .55) & (road < .1) & (a[..., 0] > keep_('t', np.percentile(a[..., 0], 70))))
for y, x in lit[R.choice(len(lit), min(len(lit), int(5200)), replace=False)]:
    w = max(2, round(4 * u))
    al, re = brush(w, w * 5, int(R.integers(5)), int(round((th[y, x] + R.normal(0, .1)) / (2 * math.pi) * ANG)) % ANG)
    d = al.shape[0]; a0, b0 = y - d // 2, x - d // 2
    if a0 < 0 or b0 < 0 or a0 + d > H or b0 + d > W:
        continue
    pic = canvas[a0:a0 + d, b0:b0 + d]
    pic += (a[y, x] + np.array((.075, -.002, .004)) - pic) * al[..., None] * .75
ok = (busy < .30) & (road < .05) & (red < .1) & (L2 > keep_('d', np.percentile(L2, 30)))
ok &= G(stands.astype(np.float32), 5 * u) < .1                    # (none on the roofs)
where = np.argwhere(ok[::4, ::4]) * 4
where = where[cloth(130 * u)[where[:, 0], where[:, 1]] > .35]
for y, x in where[R.choice(len(where), min(len(where), 3800), replace=False)]:
    n = int(R.uniform(12, 34) * u)
    t = np.linspace(0, 1, n * 2)
    an = -math.pi / 2 + R.normal(0, .55)
    b = R.normal(0, .5)
    px = x + n * (t * math.cos(an) + b * t ** 2 * .6)
    py = y + n * t * math.sin(an) * .8
    if px.min() < 2 or px.max() > W - 3 or py.min() < 2 or py.max() > H - 3:
        continue
    c = a[y, x] + np.array((R.choice((.07, .05, -.06)), .004, .022))
    i, j = py.astype(int), px.astype(int)
    fade = (.75 * (1 - t * .6))[:, None]
    canvas[i, j] += (c - canvas[i, j]) * fade
    canvas[i, j + 1] += (c - canvas[i, j + 1]) * fade * .45
Image.fromarray((np.clip(rgb(canvas), 0, 1) * 255 + .5).astype(np.uint8)).save(out)
if not like:
    np.savez(out + '.npz', **told)
print('done %.0f s' % (time.time() - t0), flush=True)
