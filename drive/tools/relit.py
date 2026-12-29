#!/usr/bin/env python3
"""render.py's sky, tint and face -> what lets the game put the light of any hour on the picture from above:

    python relit.py <render.py's folder> <data folder> [folder of top_solid.npy, if another]     (after pack.py, painted.py)

tint.jpg  under_tint.jpg     the colours of things without any light (these two may be finer than the light)
face.webp under_face.webp    where each surface looks (x east, y north, z up; 0.5 none), and in the alpha how much of the
                             sky reaches it (against its colour)
place.json gets "film": how the light becomes the picture's colours, fitted so that at the hour it was rendered for, the
game's picture is painted-map's own (map.jpg, with its finish)
"""
import json
import sys
from pathlib import Path

import numpy as np
import zlib
from PIL import Image
from scipy import ndimage as ndi
from scipy.optimize import least_squares

src, out = (Path(a) for a in sys.argv[1:3])
heights = Path(sys.argv[3]) if len(sys.argv) > 3 else src
Image.MAX_IMAGE_PIXELS = None
pl = json.loads((out / 'place.json').read_text())
SP, CP = np.sin(np.radians(35)), np.cos(np.radians(35))
LUM = np.array((.30, .59, .11), np.float32)
AO = 0.8                                                    # (the alpha's full: so much of the colour)
srgb = lambda a: np.where(a < .0031308, a * 12.92, 1.055 * np.clip(a, 1e-6, 1) ** (1 / 2.4) - .055)
lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
eight = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
# --- the light as the game will work it out, at the render's own hour
Hf, Wf = np.load(src / 'tint.npy', mmap_mode='r').shape[:2]             # (the finest: what is written)
H, W = np.load(src / 'sky.npy', mmap_mode='r').shape[:2]               # (the light's own: what the film is fitted at)
u0, v0, size, y0, n = pl['u0'], pl['v0'], pl['size'], pl['y0'], pl['top_n']
top = np.frombuffer(zlib.decompress((out / 'painted' / 'top.bin').read_bytes()), np.float16).reshape(n, n).astype(np.float32)
zmin = float(np.fromfile(out / 'height.f32', np.float32).min())
az, alt = np.radians(pl['sun'])
ds = np.array((np.sin(az) * np.cos(alt), np.cos(az) * np.cos(alt), np.sin(alt)))
S = np.full((n, n), -900, np.float32)
c = size / n
for d in np.arange(0.45, 60, 0.25):
    S = np.maximum(S, ndi.shift(top, (np.cos(az) * d / c, -np.sin(az) * d / c), order=1, cval=-900) - d * np.tan(alt))
gw, gh = pl['quarter']
gy = np.fromfile(out / 'ground_y.f32', np.float32).reshape(gh, gw)
hide = Image.open(out / 'hide.png')
# the crowns: painted-map's leaves look every way; here each looks as its dome does, and is marked by a shorter normal (0.7)
bare = np.load(heights / 'top_solid.npy')
bare = np.nan_to_num(bare - zmin).astype(np.float32)
crown = ndi.gaussian_filter(np.where(top - bare > 0.6, top, bare), 1.5)
gyy, gxx = np.gradient(crown, c)
dome = np.stack([-gxx, gyy, np.full_like(gxx, 0.8)], -1)
dome *= 0.7 / np.linalg.norm(dome, axis=2)[..., None]
leafy = (top - bare > 0.6).astype(np.float32)


def rows(im, w, h, a, b, how):
    """rows a..b of a picture brought to w x h"""
    return np.asarray(im.resize((w, b - a), how, box=(0, a * im.size[1] / h, im.size[0], b * im.size[1] / h)))


def where(w, h, a, b):
    """what stands at the pixels of the rows a..b: its place on the 0.25 m grid, its height, whether it is a crown"""
    y = rows(Image.fromarray(gy), w, h, a, b, Image.BILINEAR) - rows(hide, w, h, a, b, Image.NEAREST).astype(np.float32) * pl.get('hide_step', .1)
    x = np.broadcast_to((u0 + (np.arange(w, dtype=np.float32) + .5) / w * size), (b - a, w))
    v = (v0 + size * SP * (1 - (np.arange(a, b, dtype=np.float32) + .5) / h))[:, None]
    hz = ((v - y * SP) / CP - zmin).astype(np.float32)
    at = [(y0 + size - y) / c - .5, (x - u0) / c - .5]
    return at, hz, (ndi.map_coordinates(leafy, at, order=1, mode='nearest') > 0.5) & (
        hz > ndi.map_coordinates(bare, at, order=1, mode='nearest') + 0.8)


def domed(face, at, is_crown):
    pick = [a[is_crown] for a in at]
    face[is_crown] = np.stack([ndi.map_coordinates(dome[..., i], pick, order=1, mode='nearest') for i in range(3)], -1)


def length_one(face):
    return face / np.maximum(np.linalg.norm(face, axis=2)[..., None], 0.3)


def smaller(a, w, h):
    return a if a.shape[1] == w else np.stack([np.asarray(Image.fromarray(a[..., i]).resize((w, h), Image.BOX)) for i in range(3)], -1)


kept = {}
BAND = 256
for tag in ('', 'under_'):
    tint, face = (np.load(src / f'{tag}{k}.npy', mmap_mode='r') for k in ('tint', 'face'))
    sky = np.nan_to_num(np.load(src / f'{tag}sky.npy').astype(np.float32))
    h, w = tint.shape[:2]
    lh, lw = sky.shape[:2]
    lt, lf = (smaller(np.nan_to_num(a.astype(np.float32)), lw, lh) for a in (tint, face))
    lf = length_one(lf)
    ao = (sky @ LUM) / np.maximum(lt @ LUM, 0.004)
    hue = np.median((sky / np.maximum(lt, 0.01) / np.maximum(ao, 0.01)[..., None]).reshape(-1, 3)[::97], 0)
    print(tag or 'full', tint.shape, 'sky on it', sky.shape, np.percentile(ao, (5, 50, 99)).round(2), 'its hue', hue.round(2), flush=True)
    t8, f8 = np.empty((h, w, 3), np.uint8), np.empty((h, w, 4), np.uint8)
    for a in range(0, h, BAND):
        b = min(h, a + BAND)
        f = length_one(np.nan_to_num(face[a:b].astype(np.float32)))
        if w == lw:
            o = ao[a:b]
        else:                                                      # (of the light's four pixels round, those that look the same way)
            i, j = (np.arange(a, b) + .5) * lh / h - .5, (np.arange(w) + .5) * lw / w - .5
            i0, j0 = np.floor(i).astype(int), np.floor(j).astype(int)
            o = tot = 0
            for di in (0, 1):
                for dj in (0, 1):
                    q = np.ix_(np.clip(i0 + di, 0, lh - 1), np.clip(j0 + dj, 0, lw - 1))
                    k = (abs(1 - di - (i - i0))[:, None] * abs(1 - dj - (j - j0))[None] + .02) * np.exp(-6 * ((lf[q] - f) ** 2).sum(2)) + 1e-6
                    o, tot = o + ao[q] * k, tot + k
            o = o / tot
        if not tag:
            at, _, is_crown = where(w, h, a, b)
            domed(f, at, is_crown)
        t8[a:b] = eight(srgb(np.nan_to_num(tint[a:b].astype(np.float32))))
        f8[a:b] = np.dstack([eight(f * .5 + .5), eight(o / AO)])
    Image.fromarray(t8).save(out / f'{tag}tint.jpg', quality=92, subsampling=0)
    Image.fromarray(f8, 'RGBA').save(out / f'{tag}face.webp', quality=82, alpha_quality=80, method=4)
    if not tag:
        at, hz, is_crown = where(lw, lh, 0, lh)
        domed(lf, at, is_crown)
        kept = dict(tint=lt, face=lf, ao=np.clip(ao, 0, AO), hue=hue)

f = kept['face']
wall = (abs(f[..., 2]) < .5) & ~is_crown
s = ndi.map_coordinates(S, [at[0] - f[..., 1] * .85 * wall / c, at[1] + f[..., 0] * .85 * wall / c], order=1, mode='nearest')
q = np.where(is_crown, np.clip((hz - s + 2.5) / 4, 0, 1), np.clip((hz - s + .28) / .65, 0, 1))
sun = q * q * (3 - 2 * q)
ndl = np.clip((f @ ds.astype(np.float32) + .06) / 1.06, 0, None)
A = kept['tint'] * kept['ao'][..., None] * kept['hue']
B = kept['tint'] * (ndl * sun)[..., None]
want = lin(np.asarray(Image.open(out / 'map.jpg').resize((W, H), Image.LANCZOS), np.float32) / 255)
r = np.random.default_rng(1)
i, j = r.integers(0, H, 60000), r.integers(0, W, 60000)
a, b, w = A[i, j], B[i, j], want[i, j]


def film(k, a, b):                                           # (place.gdshader's)
    l = a + b * k[:3]
    m = np.maximum(l @ (np.eye(3) + k[3:12].reshape(3, 3)).T, 0) * k[12]
    m = m ** k[13]
    return np.clip(m * (1 + m * k[14]) / (1 + m), 0, 1.2)


k0 = np.r_[2.0, 1.9, 1.6, np.zeros(9), 6.0, 1.1, 0.8]
err = lambda k: np.r_[((film(k, a, b) + 1e-3) ** .4545 - (w + 1e-3) ** .4545).ravel(), 0.6 * k[3:12] * 10]
fit = least_squares(err, k0, loss='soft_l1', f_scale=.05, bounds=(np.r_[[.3] * 3, [-.5] * 9, .5, .6, .02], np.r_[[8] * 3, [.5] * 9, 60, 2.2, 1.0]))
got = film(fit.x, A.reshape(-1, 3), B.reshape(-1, 3)).reshape(H, W, 3)
print('film', fit.x.round(3), 'off by (median, of 255)', np.median(abs(srgb(got) - srgb(want))) * 255)
pl['film'] = [round(float(t), 4) for t in np.r_[fit.x, kept['hue']]]
(out / 'place.json').write_text(json.dumps(pl))
o = np.vstack([eight(srgb(got)), eight(srgb(want))])
Image.fromarray(o).resize((min(W, 1600), int(2 * H * min(W, 1600) / W))).save(src / 'fit.jpg', quality=90)
print({p.name: p.stat().st_size // 1024 for p in out.iterdir() if 'tint' in p.name or 'face' in p.name})
