#!/usr/bin/env python3
"""A map of the game joined of its tiles (game_tiles.py), each rendered by itself, all in the same metres:  python tools/join.py <the map's folder>

<map>/tiles/<id>/ is a place by itself (squares.py, firm.py, faraway.py) with made.json: its box on the picture, u0, v0, wide, tall. What is at two tiles' edge is in both:
it is taken from the one in whose box it is seen, and where no tile is made yet, from the nearest one. The squares and the ground's blocks are linked, not copied."""
import json
import math
import os
import subprocess
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

sys.path.insert(0, str(Path(__file__).resolve().parent))
import way as way_  # noqa: E402

Image.MAX_IMAGE_PIXELS = None
SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))
out = Path(sys.argv[1])
made = json.loads((out / 'made.json').read_text())


class Tile:
    def __init__(self, d):
        self.dir, self.d, self.m = d, json.loads((d / 'place.json').read_text()), json.loads((d / 'made.json').read_text())
        self.box = self.m['box']
        x0, y1, step, w, h = self.d['land']
        self.x0, self.y1, self.step, self.w, self.h = x0, y1, step, int(w), int(h)
        self.land = np.frombuffer(zlib.decompress((d / 'land.bin').read_bytes()), '<f4').reshape(self.h, self.w)

    def high(self, x, y):
        return ndi.map_coordinates(self.land, [(self.y1 - np.asarray(y, float)) / self.step, (np.asarray(x, float) - self.x0) / self.step], order=1, mode='nearest')

    def off(self, u, v):
        """how far from its box"""
        u0, v0, w, h = self.box
        return np.hypot(np.maximum(np.maximum(u0 - u, u - u0 - w), 0), np.maximum(np.maximum(v0 - v, v - v0 - h), 0))


tiles = [Tile(d) for d in sorted((out / 'tiles').iterdir()) if (d / 'place.json').exists() and (d / 'made.json').exists()]
assert tiles, 'no tile is ready'


def near(t):
    return [q for q in tiles if q is not t and t.off(q.box[0] + np.clip(t.box[0] - q.box[0], 0, q.box[2]), q.box[1] + np.clip(t.box[1] - q.box[1], 0, q.box[3])) < 8000]


def owns(t, x, y, out=np.inf):
    """which of these places (the map's metres) are this tile's to give, and no farther than `out` from the tiles there are"""
    x, y = np.asarray(x, float), np.asarray(y, float)
    v = y * SP + t.high(x, y) * CP
    mine, ok = t.off(x, v), np.ones(len(x), bool)
    for q in near(t):
        o = q.off(x, v)
        ok &= mine < o if tiles.index(q) < tiles.index(t) else mine <= o
    return ok & (mine <= out)


def write(name, data):
    (out / (name + '.t')).write_bytes(data)
    os.replace(out / (name + '.t'), out / name)


def link(a, b):
    if b.exists():
        if os.path.samefile(a, b):
            return
        b.unlink()
    try:
        os.link(a, b)
    except OSError:                                          # (a disk without links)
        b.write_bytes(a.read_bytes())


# --- the squares and the blocks of ground
for d in ('s', 'g'):
    (out / d).mkdir(exist_ok=True)
squares, keep = {}, set()
for t in tiles:
    for k, px in t.d['squares'].items():
        squares[k] = px
        for e in ('.webp', '_under.webp', '.png', '.bin'):
            link(t.dir / 's' / (k + e), out / 's' / (k + e))
            keep.add(('s', k + e))
S = tiles[0].d['side']
blocks = {}
for t in tiles:
    b = np.array(t.d['blocks'], float)[:, :2]
    on = owns(t, (b[:, 0] + .5) * S, (b[:, 1] + .5) * S)
    for (i, j), o in zip(b.astype(int).tolist(), on):
        if o or (i, j) not in blocks:
            blocks[i, j] = t, bool(o)
HN, FN = tiles[0].d['heights'] + 2, tiles[0].d['fine'] + 2
has = {}
for t in tiles:
    for b in t.d['blocks']:
        has.setdefault((b[0], b[1]), []).append(t)


def cells(i, j, n):
    """the middles of a block's cells, one more on each side"""
    c = S / (n - 2)
    return np.meshgrid((np.arange(n) - .5) * c + i * S, (np.arange(n) - .5) * c + j * S)


def sewn(i, j, ts):
    """a block that the edge of two tiles goes through: each cell from the tile it is seen in (only there is the ground as it was drawn); or None"""
    def split(n):
        X, Y = cells(i, j, n)
        o = np.array([t.off(X, Y * SP + t.high(X, Y) * CP) for t in ts])
        return o.argmin(0), o.min(0)
    a, far = split(HN)
    if len(np.unique(a)) < 2 or far.min() > 0:
        return None
    b, _ = split(FN)
    raw = [zlib.decompress((t.dir / 'g' / f'{i}_{j}.bin').read_bytes()) for t in ts]
    low = min(t.d['floor'] for t in ts)
    k = HN * HN * 2
    h = np.choose(a, [np.frombuffer(r[:k], '<u2').reshape(HN, HN) + round((t.d['floor'] - low) * 100) for r, t in zip(raw, ts)])
    fine = [np.choose(b, [np.frombuffer(r[k + q * FN * FN:k + (q + 1) * FN * FN], np.uint8).reshape(FN, FN) for r in raw]) for q in (0, 1)]
    return low, zlib.compress(np.clip(h, 0, 65535).astype('<u2').tobytes() + fine[0].tobytes() + fine[1].tobytes(), 9)


floors, sew = {}, 0
for (i, j), (t, _) in blocks.items():
    f = out / 'g' / f'{i}_{j}.bin'
    two = sewn(i, j, has[i, j]) if len(has[i, j]) > 1 else None
    if two:
        floors[i, j] = two[0]
        f.unlink(missing_ok=True)                            # (it may be a link to a tile's own: never written through)
        f.write_bytes(two[1])
        sew += 1
    else:
        floors[i, j] = t.d['floor']
        link(t.dir / 'g' / f'{i}_{j}.bin', f)
    keep.add(('g', f.name))

# --- the heights between and round them
STEP = 8.0
x0 = math.floor(min(t.x0 for t in tiles) / STEP) * STEP
y1 = math.ceil(max(t.y1 for t in tiles) / STEP) * STEP
W = int((max(t.x0 + (t.w - 1) * t.step for t in tiles) - x0) // STEP) + 1
H = int((y1 - min(t.y1 - (t.h - 1) * t.step for t in tiles)) // STEP) + 1
land, best = np.zeros((H, W), np.float32), np.full((H, W), np.inf, np.float32)
for t in tiles:
    a, b = math.ceil((t.x0 - x0) / STEP), math.ceil((y1 - t.y1) / STEP)
    c, e = int((t.x0 + (t.w - 1) * t.step - x0) // STEP) + 1, int((y1 - t.y1 + (t.h - 1) * t.step) // STEP) + 1
    X, Y = np.meshgrid(x0 + np.arange(a, c) * STEP, y1 - np.arange(b, e) * STEP)
    z = t.high(X, Y)
    o = t.off(X, Y * SP + z * CP)
    q = np.s_[b:e, a:c]
    m = o < best[q]
    land[q][m], best[q][m] = z[m], o[m]
none = ~np.isfinite(best)
if none.any():
    land = land[tuple(ndi.distance_transform_edt(none, return_distances=False, return_indices=True))]
write('land.bin', zlib.compress(np.round(land, 2).astype('<f4').tobytes(), 9))
high = lambda x, y: ndi.map_coordinates(land, [(y1 - np.asarray(y, float)) / STEP, (np.asarray(x, float) - x0) / STEP], order=1, mode='nearest')

# --- where it is rock
cell = 4.0
RW, RH = int(W * STEP / cell), int(H * STEP / cell)
firm, far_ = np.zeros((RH, RW), np.uint8), np.full((RH, RW), np.inf, np.float32)
for t in tiles:
    b = zlib.decompress((t.dir / 'firm.bin').read_bytes())
    (fx, fy, fc), (fw, fh) = np.frombuffer(b[:12], '<f4').astype(float), np.frombuffer(b[12:20], '<i4')
    f = np.frombuffer(b[20:], np.uint8).reshape(fh, fw)
    a, c = max(0, math.ceil((fx - x0) / cell)), min(RW, int((fx + fw * fc - x0) // cell))
    b_, e = max(0, math.ceil((y1 - fy) / cell)), min(RH, int((y1 - fy + fh * fc) // cell))
    X, Y = np.meshgrid(x0 + (np.arange(a, c) + .5) * cell, y1 - (np.arange(b_, e) + .5) * cell)
    o = t.off(X, Y * SP + t.high(X, Y) * CP)
    v = f[np.clip(((fy - Y) / fc).astype(int), 0, fh - 1), np.clip(((X - fx) / fc).astype(int), 0, fw - 1)]
    q = np.s_[b_:e, a:c]
    m = o < far_[q]
    firm[q][m], far_[q][m] = v[m], o[m]
write('firm.bin', zlib.compress(np.array([x0, y1, cell], '<f4').tobytes() + np.array([RW, RH], '<i4').tobytes() + firm.tobytes(), 9))

# --- what stands on it: the houses, the trees
homes, trees = [], []
for t in tiles:
    b = zlib.decompress((t.dir / 'stand.bin').read_bytes())
    nh, nt, _ = np.frombuffer(b[:12], '<i4')
    h = np.frombuffer(b[12:12 + nh * 24], '<f4').reshape(-1, 6)
    r = np.frombuffer(b[12 + nh * 24:12 + nh * 24 + nt * 12], '<f4').reshape(-1, 3)
    homes.append(h[owns(t, h[:, 0], h[:, 1], 30)])
    trees.append(r[owns(t, r[:, 0], r[:, 1], 60)])
homes, trees = np.vstack(homes), np.vstack(trees)
at = np.c_[np.floor(trees[:, 0] / S), np.floor(trees[:, 1] / S)].astype(int)
o = np.lexsort((at[:, 1], at[:, 0]))
trees, at = trees[o], at[o]
cut = np.r_[0, np.nonzero((np.diff(at, axis=0) != 0).any(1))[0] + 1, len(at)] if len(at) else np.zeros(1, int)
index = np.c_[at[cut[:-1]], cut[:-1], cut[1:]]
write('stand.bin', zlib.compress(np.array([len(homes), len(trees), len(index)], '<i4').tobytes() + homes.astype('<f4').tobytes() + trees.astype('<f4').tobytes() +
                                 index.astype('<i4').tobytes(), 9))

# --- the whole from afar
far = [json.loads((t.dir / 'map.json').read_text())['base'] for t in tiles]
fu0, fu1 = min(f['u0'] for f in far), max(f['u0'] + f['w'] * f['px'] for f in far)
ft, fb = max(f['top'] for f in far), min(f['top'] - f['h'] * f['px'] for f in far)
px = max(2.0, max(fu1 - fu0, ft - fb) / 8000)
FW, FH = int((fu1 - fu0) / px), int((ft - fb) / px)
im, near_ = np.zeros((FH, FW, 3), np.uint8), np.full((FH, FW), np.inf, np.float32)
for t, f in zip(tiles, far):
    a, b = int((f['u0'] - fu0) / px), int((ft - f['top']) / px)
    w, h = min(FW - a, int(f['w'] * f['px'] / px)), min(FH - b, int(f['h'] * f['px'] / px))
    p = np.asarray(Image.open(t.dir / f['file']).convert('RGB').resize((w, h), Image.BOX))
    o = t.off(*np.meshgrid(fu0 + (a + np.arange(w) + .5) * px, ft - (b + np.arange(h) + .5) * px))
    q = np.s_[b:b + h, a:a + w]
    m = o < near_[q]
    im[q][m], near_[q][m] = p[m], o[m]
none = ~np.isfinite(near_)
im[none] = np.median(im[~none][::97], axis=0)
Image.fromarray(im).save(out / 'far.t.webp', quality=82, method=4)
os.replace(out / 'far.t.webp', out / 'far.webp')

# --- the roads, each stretch from the tile it is in; the way of the car that drives itself, where the machine begins
roads = []
for t in tiles:
    for k, w, m in json.loads((t.dir / 'roads.json').read_text()):
        m = way_.along(np.array(m, float), 20.0) if len(m) > 1 else np.array(m, float)
        if len(m) < 2:
            continue
        on = owns(t, m[:, 0], m[:, 1], 60)
        i = 0
        while i < len(m):
            if on[i]:
                j = i
                while j + 1 < len(m) and on[j + 1]:
                    j += 1
                r = m[max(0, i - 1):j + 2]                   # (a point more at each end: it meets its other part)
                if len(r) > 1:
                    roads.append((k, w, r))
                i = j + 1
            i += 1
mid = np.array(made['mid'], float)


def inside(p):
    v = p[:, 1] * SP + high(p[:, 0], p[:, 1]) * CP
    return np.min([t.off(p[:, 0], v) for t in tiles], axis=0) <= 0


way, start = way_.way(roads, mid, inside)
r2 = lambda m: [[round(float(x), 1), round(float(y), 1)] for x, y in m]
d = tiles[0].d
write('place.json', json.dumps(dict(
    side=S, hide_step=d['hide_step'], low=d['low'], heights=d['heights'], fine=d['fine'], floor=min(t.d['floor'] for t in tiles), sun=d['sun'],
    far=[fu0, ft - FH * px, FW * px, FH * px], middle=mid.tolist(), land=[x0, y1, STEP, W, H], start=start, loop=r2(way),
    roads=[r2(m) for k, _, m in roads if k in way_.CAR], squares=squares,
    blocks=[[i, j, floors[i, j]] for i, j in sorted(blocks)])).encode())
for s in ('s', 'g'):                                         # (of a tile taken away, or made anew)
    for f in (out / s).iterdir():
        if (s, f.name) not in keep:
            f.unlink()
subprocess.run([sys.executable, str(Path(__file__).with_name('mid.py')), str(out)], check=True)
subprocess.run([sys.executable, str(Path(__file__).with_name('life.py')), str(out)], check=True)      # (its water, its bunker, what is found there)
print('joined: %d tiles, %d squares, %d blocks of ground (%d sewn of two), %d houses, %d trees, far %d x %d at %.1f m' % (len(tiles), len(squares), len(blocks), sew, len(homes), len(trees), FW, FH, px))
