#!/usr/bin/env python3
"""What makes a map of the studio's a place to play in (Adrian, 2 Jan 2027: "make the maps playable"), worked out from the map joined of its tiles (join.py runs it at its
end; the studio, when the place to begin is chosen):  python tools/life.py <the map's folder>

begin.json   ({"at": [lat, lon], "xy": [x, y]}, the studio's) where a game begins; not there: on the road by the middle of the first tile
bunker.json  the bunker with the parts, near that place
finds.json   what is found on the way, some five a tile (tales.py); each tile's are its own: they stay where they are when others are added
f/           the streams: blocks.json, <a>_<b>.bin. How high the water stands at each of four flows: by the height of the ground over the nearest stream's bed (the depth of
             each flow by the kind of stream and how steep it runs), so that the tiles meet whatever is added; no flood is reckoned here as at the dam (flood.py)
and in place.json: begin [x, y, its heading], ford [x, y]: water near there (F8)"""
import json
import math
import os
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import tales  # noqa: E402

SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))
out = Path(sys.argv[1])
d = json.loads((out / 'place.json').read_text())
made = json.loads((out / 'made.json').read_text())
S, HN = d['side'], d['heights'] + 2
floors = {(int(b[0]), int(b[1])): b[2] if len(b) > 2 else d['floor'] for b in d['blocks']}
LX, LY, LS, LW, LH = d['land']
land = np.frombuffer(zlib.decompress((out / 'land.bin').read_bytes()), '<f4').reshape(int(LH), int(LW))
high = lambda x, y: ndi.map_coordinates(land, [(LY - np.asarray(y, float)) / LS, (np.asarray(x, float) - LX) / LS], order=1, mode='nearest')
squares = {tuple(int(v) for v in k.split('_')) for k in d['squares']}
_g = {}


def block(a, b):
    """a block's heights, rows from the south, a cell more on each side; None"""
    if (a, b) not in _g:
        f = out / 'g' / f'{a}_{b}.bin'
        _g[a, b] = np.frombuffer(zlib.decompress(f.read_bytes())[:HN * HN * 2], '<u2').reshape(HN, HN) * .01 + floors[a, b] if (a, b) in floors and f.exists() else None
    return _g[a, b]


def ground(x, y):
    """the ground as it was drawn, where a block has it; else the heights every 8 m"""
    x, y = np.asarray(x, float), np.asarray(y, float)
    z = high(x, y)
    a, b = np.floor(x / S).astype(int), np.floor(y / S).astype(int)
    for q in {*zip(a.ravel().tolist(), b.ravel().tolist())}:
        h = block(*q)
        if h is not None:
            m = (a == q[0]) & (b == q[1])
            c = S / (HN - 2)
            z[m] = ndi.map_coordinates(h, [(y[m] - q[1] * S) / c + .5, (x[m] - q[0] * S) / c + .5], order=1, mode='nearest')
    return z


def seen(x, y, edge=0.0):
    """is it on the squares there are (and `edge` m from where they end)"""
    v = np.asarray(y) * SP + high(x, y) * CP
    ok = np.ones(np.shape(x), bool)
    for du, dv in ((0, 0), (edge, 0), (-edge, 0), (0, edge), (0, -edge)):
        a, b = np.floor((x + du) / S).astype(int), np.floor((v + dv) / S).astype(int)
        ok &= np.array([q in squares for q in zip(a.ravel().tolist(), b.ravel().tolist())]).reshape(np.shape(x))
    return ok


def along(m, step):
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(m, axis=0).T))]
    q = np.linspace(0, t[-1], max(2, int(t[-1] / step) + 1))
    return np.c_[np.interp(q, t, m[:, 0]), np.interp(q, t, m[:, 1])]


# --- the streams: their beds, going down
#        m over the bed at each flow after the first (the machine minds from 1.2 m, and hardly moves in 4.5: a stream in flood is to be gone round or waited out); how far to each side at most; how deep its bed is under the water in the picture
KIND = dict(river=((1.2, 2.8, 4.6), 110.0, 2.2), canal=((.3, .6, .9), 30.0, 1.2), stream=((.8, 1.9, 3.3), 45.0, .35), seasonal=((.3, .8, 1.3), 30.0, .05))
DRY, NC = -1000.0, 32
lines, areas, had = [], [], set()
for t in sorted((out / 'tiles').iterdir()) if (out / 'tiles').is_dir() else []:
    w = json.loads((t / 'water.json').read_text()) if (t / 'water.json').exists() else {}
    for what, into in ((w.get('lines', []), lines), (w.get('areas', []), areas)):
        for q in what:
            k = json.dumps(q)
            if k not in had:
                had.add(k)
                into.append(q)
gx0, gy0 = min(a for a, _ in floors) * S, min(b for _, b in floors) * S
gx1, gy1 = (max(a for a, _ in floors) + 1) * S, (max(b for _, b in floors) + 1) * S
P = []                                                       # x, y, bed, kind, half its width, runs (unit x, y), how steep, how full (little by its spring)
names = list(KIND)
for k, wide, m in lines:
    p = along(np.array(m, float), 3.0)
    if len(p) < 4:
        continue
    on = (p[:, 0] > gx0 - 200) & (p[:, 0] < gx1 + 200) & (p[:, 1] > gy0 - 200) & (p[:, 1] < gy1 + 200)
    if not on.any():
        continue
    i0, i1 = np.nonzero(on)[0][[0, -1]]
    p = p[i0:i1 + 1]
    if len(p) < 4:
        continue
    go = np.gradient(p, axis=0)
    go /= np.maximum(np.hypot(*go.T), 1e-6)[:, None]
    side = np.c_[-go[:, 1], go[:, 0]]
    z = np.min([ground(*(p + side * o).T) for o in (-2.4, -1.2, 0, 1.2, 2.4)], axis=0)
    if z[-1] > z[0] + 1.5:                                   # (drawn upstream)
        p, go, z = p[::-1], -go[::-1], z[::-1]
    z = (np.minimum.accumulate(z) + np.maximum.accumulate(z[::-1])[::-1]) / 2      # (a culvert's road, a hole in the heights: neither dams nor drains it)
    z = ndi.gaussian_filter1d(z, 3.0, mode='nearest')
    steep = np.clip(-np.gradient(ndi.gaussian_filter1d(z, 8.0, mode='nearest'), 3.0), .002, .3)
    P.append(np.c_[p, z, np.full(len(p), names.index(k)), np.full(len(p), wide / 2), go, steep, np.ones(len(p))])
for i, q in enumerate(P):                                    # (where none comes into it, it begins: thin there, full 90 m on)
    if not any(np.hypot(*(o[:, :2] - q[0, :2]).T).min() < 12 for j, o in enumerate(P) if j != i):
        q[:, 8] = np.clip(.25 + np.arange(len(q)) * 3.0 / 120, 0, 1)
P = np.vstack(P) if P else np.zeros((0, 9))
rings, shore = [], []
for hole, flowing, m in areas:
    m = np.array(m, float)
    if len(m) > 2 and m[:, 0].max() > gx0 and m[:, 0].min() < gx1 and m[:, 1].max() > gy0 and m[:, 1].min() < gy1:
        rings.append((hole, flowing, m))
        shore.append(along(np.vstack([m, m[:1]]), 2.0))
shore = cKDTree(np.vstack(shore)) if shore else None
tree = cKDTree(P[:, :2]) if len(P) else None
DEPTH = np.array([KIND[k][0] for k in names])
REACH, BED = np.array([KIND[k][1] for k in names]), np.array([KIND[k][2] for k in names])


def water(X, Y):
    """at these places: the water's height at the four flows, how it runs (x, y), how deep the bed lies under the water the picture shows"""
    n = X.shape
    W, V, B = np.full((*n, 4), DRY), np.zeros((*n, 2)), np.zeros(n)
    if tree is not None:
        D, I = tree.query(np.c_[X.ravel(), Y.ravel()], k=min(6, len(P)), distance_upper_bound=REACH.max() + 10)
        ok = np.isfinite(D[:, 0])
        if ok.any():
            D, I = D[ok], I[ok]
            w = np.where(np.isfinite(D), 1 / (np.where(np.isfinite(D), D, 0) ** 2 + 9), 0)
            q = P[np.minimum(I, len(P) - 1)]
            mean = lambda v: (v * (w if v.ndim == 2 else w[..., None])).sum(1) / (w.sum(1) if v.ndim == 2 else w.sum(1)[:, None])
            k = q[..., 3].astype(int)
            bed, far = mean(q[..., 2]), D[:, 0] - q[:, 0, 4]
            less = np.clip((.03 / q[..., 7]) ** .3, .6, 1.3)
            deep = mean(DEPTH[k] * (less * q[..., 8])[..., None])
            reach = mean(REACH[k])
            z = ground(X.ravel()[ok], Y.ravel()[ok])
            top = bed[:, None] + deep - np.maximum(far - reach * .6, 0)[:, None] * .12
            out_ = (far > reach) | (z < bed - 1.5)           # (below its bed: another valley, or the slope under a stream that runs across it)
            top = np.where(out_[:, None], DRY, top)
            top = np.where(top < z[:, None] - 4, DRY, top)
            lev = np.full((len(ok), 4), DRY)
            lev[ok, 1:] = np.sort(top, 1)
            W = lev.reshape(*n, 4)
            fast = np.clip(deep[:, 1] ** (2 / 3) * np.sqrt(mean(q[..., 7])) / .055, .2, 5.0)
            fast = fast * np.clip(1.2 - np.maximum(far, 0) / reach, .15, 1)
            v, b = np.zeros((len(ok), 2)), np.zeros(len(ok))
            v[ok] = mean(q[..., 5:7]) * fast[:, None]
            b[ok] = np.where(far < 0, mean(BED[k]), 0)
            V, B = v.reshape(*n, 2), b.reshape(n)
    x0, y0, c = X[0, 0], Y[0, 0], X[0, 1] - X[0, 0]
    in_, flows = np.zeros(n, bool), np.zeros(n, bool)
    for hole, flowing, m in sorted(rings, key=lambda r: r[0]):
        if m[:, 0].max() < x0 or m[:, 0].min() > X[0, -1] or m[:, 1].max() < y0 or m[:, 1].min() > Y[-1, 0]:
            continue
        im = Image.new('1', n[::-1])
        ImageDraw.Draw(im).polygon([((x - x0) / c, (y - y0) / c) for x, y in m], fill=1)
        im = np.asarray(im)
        in_ = in_ & ~im if hole else in_ | im
        flows = flows & ~im if hole else (flows | im if flowing else flows)
    if in_.any():
        s = shore.query(np.c_[X[in_], Y[in_]])[0]
        B[in_] = np.maximum(B[in_], np.minimum(s * .3, np.where(flows[in_], 2.2, 9.0)))
    return W, V, B


(out / 'f').mkdir(exist_ok=True)
c, keep, sq, wet = S / NC, {'blocks.json'}, {}, 0
for a, b in sorted(floors):
    X, Y = np.meshgrid(a * S + (np.arange(NC) + .5) * c, b * S + (np.arange(NC) + .5) * c)
    if tree is None and not rings:
        break
    if tree is not None and not rings and tree.query([(a + .5) * S, (b + .5) * S])[0] > REACH.max() + S:
        continue
    W, V, B = water(X, Y)
    if (W < -500).all() and not B.any():
        continue
    raw = np.concatenate([np.concatenate([W, V, B[..., None] * 0, B[..., None]], -1)[::-1]]).astype('<f4')          # (rows from the north)
    (out / 'f' / f'{a}_{b}.bin').write_bytes(zlib.compress(raw[..., :4].tobytes() + raw[..., 4:].tobytes(), 9))
    keep.add(f'{a}_{b}.bin')
    wet += 1
    on = W[..., 3] > -500
    if on.any():                                             # (the squares of the picture it is seen in)
        lo, hi = float(high(X, Y)[on].min()) - 3, float(W[..., 3][on].max()) + 1
        for j in range(math.floor((b * S * SP + lo * CP) / S), math.floor(((b + 1) * S * SP + hi * CP) / S) + 1):
            if (a, j) in squares:
                q = sq.setdefault(f'{a}_{j}', [b, b])
                q[0], q[1] = min(q[0], b), max(q[1], b)
for f in (out / 'f').iterdir():
    if f.name not in keep:
        f.unlink()
(out / 'f' / 'blocks.json').write_text(json.dumps(dict(n=NC, cell=c, squares=sq)))


def watery(x, y):
    """how near any water is (m)"""
    x, y = np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(y, float))
    o = np.full(x.shape, 1e4)
    if tree is not None:
        q, i = tree.query(np.c_[x, y])
        o = np.minimum(o, q - P[i, 4])
    for hole, _, m in rings:
        im = Image.new('1', (1, 1))
        if not hole:
            n, j = np.zeros(x.shape, int), len(m) - 1
            for i in range(len(m)):                          # (inside: as if at its shore)
                cr = (m[i, 1] > y) != (m[j, 1] > y)
                n += cr & (x < (m[j, 0] - m[i, 0]) * (y - m[i, 1]) / np.where(m[j, 1] == m[i, 1], 1e-9, m[j, 1] - m[i, 1]) + m[i, 0])
                j = i
            o = np.where(n % 2 == 1, 0, o)
    if shore is not None:
        o = np.minimum(o, shore.query(np.c_[x, y])[0])
    return o


# --- what stands there
raw = zlib.decompress((out / 'stand.bin').read_bytes())
nh, nt, _ = np.frombuffer(raw[:12], '<i4')
homes = np.frombuffer(raw[12:12 + nh * 24], '<f4').reshape(-1, 6)
trees = np.frombuffer(raw[12 + nh * 24:12 + nh * 24 + nt * 12], '<f4').reshape(-1, 3)
road = np.vstack([along(np.array(r, float), 4.0) for r in d['roads'] if len(r) > 1] or [np.full((1, 2), 1e7)])
HT, TT, RT = (cKDTree(q if len(q) else np.full((1, 2), 1e7)) for q in (homes[:, :2].astype(float), trees[:, :2].astype(float), road))
size = np.hypot(homes[:, 2], homes[:, 3]) if nh else np.zeros(1)


def house(x, y):
    q, i = HT.query(np.c_[x, y])
    return q - size[np.minimum(i, len(size) - 1)]


def level(x, y, r):
    """how uneven it is within r (m from the highest to the lowest)"""
    z = np.array([ground(x + r * math.cos(t), y + r * math.sin(t)) for t in np.arange(0, 2 * math.pi, math.pi / 4)] + [ground(x, y)])
    return z.max(0) - z.min(0)


# --- where it begins
mid = np.array(d['middle'], float)
way = np.array(d['loop'], float)
chosen = json.loads((out / 'begin.json').read_text()).get('xy') if (out / 'begin.json').exists() else None
if chosen:
    at = np.array(chosen, float)
    gx, gy = (v.ravel() for v in np.meshgrid(at[0] + np.arange(-60, 61, 6.0), at[1] + np.arange(-60, 61, 6.0)))
    if not seen(at[:1], at[1:], 30)[0]:                      # (outside what is made so far: the nearest place inside)
        q = np.array([[(a + .5) * S, 0.0, b] for a, b in squares])
        y = np.full(len(q), at[1])
        for _ in range(8):
            y = ((q[:, 2] + .5) * S - high(q[:, 0], y) * CP) / SP
        i = np.argmin(np.hypot(q[:, 0] - at[0], y - at[1]))
        gx, gy = (v.ravel() for v in np.meshgrid(q[i, 0] + np.arange(-30, 31, 6.0), y[i] + np.arange(-30, 31, 6.0)))
    cost = np.hypot(gx - at[0], gy - at[1]) + 400 * ~seen(gx, gy) + 200 * (watery(gx, gy) < 12) + 200 * (house(gx, gy) < 9)
    at = np.array([gx[cost.argmin()], gy[cost.argmin()]])
else:
    at = way[int(d['start'])]
o, i = RT.query(at)
ahead = way[(int(d['start']) + 2) % len(way)] - way[int(d['start'])]
if o < 40:
    j = min(i + 1, len(road) - 1) if np.hypot(*(road[min(i + 1, len(road) - 1)] - road[i])) < 9 else max(i - 1, 0)
    ahead = road[j] - road[i]
    if ahead @ (mid - at) < 0:
        ahead = -ahead
d['begin'] = [round(float(at[0]), 1), round(float(at[1]), 1), round(math.atan2(ahead[1], ahead[0]), 3)]

# --- the bunker, near there: level ground off the road, clear of houses, trees and water, its doors to the south where one sees them
# (17 m by 30 of it; its doors on its +x side, scripts/bunker.gd)
gx, gy = (v.ravel() for v in np.meshgrid(at[0] + np.arange(-150, 151, 8.0), at[1] + np.arange(-150, 151, 8.0)))
o = np.hypot(gx - at[0], gy - at[1])
k = (o > 42) & (o < 150) & seen(gx, gy, 20)
if not k.any():
    k = (o > 42) & seen(gx, gy)
bunker, kept = None, {}
for t in (out / 'tiles').iterdir() if (out / 'tiles').is_dir() else []:
    if (t / 'finds.json').exists():                          # (a whole tile's, laid out before)
        kept[t.name] = json.loads((t / 'finds.json').read_text(encoding='utf-8'))
old = np.array([f['at'] for q in kept.values() for f in q] or [[1e7, 1e7]], float)
if k.any():
    gx, gy, o = gx[k], gy[k], o[k]
    q = np.c_[gx, gy]
    near_ = np.array([len(v) for v in TT.query_ball_point(q, 17.0)])
    cost = o * .15 + level(gx, gy, 15) * 5 + near_ * 2.5 + 3 * np.maximum(30 - house(gx, gy), 0) + 4 * np.maximum(26 - RT.query(q)[0], 0) + 4 * np.maximum(30 - watery(gx, gy), 0) + 3 * np.maximum(90 - cKDTree(old).query(q)[0], 0)
    i = int(cost.argmin())
    to = math.degrees(math.atan2(at[1] - gy[i], at[0] - gx[i]))
    yaw = min((-110, -90, -66, -41, -25), key=lambda v: abs((to - v + 180) % 360 - 180))
    bunker = dict(at=[round(float(gx[i]), 1), round(float(gy[i]), 1)], yaw=yaw, before=[32, 16] if yaw > -60 else [22, -32])
    (out / 'bunker.json').write_text(json.dumps(bunker))

# --- what is found
T = float(made.get('tile', 1000.0))
apart = max(45.0, min(150.0, T * .15))
finds = []
for t in sorted((out / 'tiles').iterdir()) if (out / 'tiles').is_dir() else []:
    if t.name in kept:
        finds += kept[t.name]
        continue
    first = len(finds)
    try:
        r, c_ = (int(v) for v in t.name.split('-'))
        m_ = json.loads((t / 'made.json').read_text())
        u0, v0, wu, wv = m_['box']
    except (OSError, ValueError, KeyError):
        continue
    rng = np.random.default_rng([r, c_, 2027])
    u, v = rng.uniform(u0 + 25, u0 + wu - 25, 900), rng.uniform(v0 + 25, v0 + wv - 25, 900)
    y = np.full(900, float(np.median(way[:, 1])))
    for _ in range(14):                                      # (the ground seen there)
        y = .5 * y + .5 * (v - high(u, y) * CP) / SP
    k = (abs(y * SP + high(u, y) * CP - v) < 3) & seen(u, y, 12)
    x, y = u[k], y[k]
    if not len(x):
        continue
    q = np.c_[x, y]
    hs, rd, tr, wa, lv = house(x, y), RT.query(q)[0], TT.query(q)[0], watery(x, y), level(x, y, 5)
    bad = 60 * np.maximum(9 - hs, 0) + 20 * np.maximum(7 - tr, 0) + 20 * np.maximum(14 - wa, 0) + 12 * np.maximum(lv - 2.2, 0)
    n = (r * 5 + c_ * 2) % len(tales.TALES)
    mine = ([tales.MAST] if (r + c_) % 2 == 0 else [tales.TALES[(n + 9) % len(tales.TALES)]]) + [tales.TALES[n], tales.TALES[(n + 1) % len(tales.TALES)]]
    mine += [('box', '-...', 'A lost container', None)] * 2
    taken, nb = [], 0
    for m, one in enumerate(mine):
        kind = one[0]
        like = {'mast': -(high(x, y) - high(x, y).mean()) * 1.2 + 6 * np.maximum(25 - rd, 0), 'car': 3 * abs(rd - 7), 'truck': 3 * abs(rd - 8), 'post': 2 * abs(rd - 7) + .5 * np.maximum(hs - 30, 0),
                'recorder': .6 * np.maximum(hs - 45, 0) + 4 * np.maximum(6 - rd, 0), 'tent': np.maximum(70 - rd, 0) + .7 * np.maximum(tr - 18, 0) + .4 * np.maximum(60 - hs, 0),
                'box': np.maximum(50 - rd, 0) + .5 * np.maximum(50 - hs, 0)}[kind]
        far = np.min([np.hypot(x - p[0], y - p[1]) for p in taken] + [np.full(len(x), 1e4)], axis=0)
        if bunker:
            far = np.minimum(far, np.hypot(x - bunker['at'][0], y - bunker['at'][1]) + apart - 90)           # (E before its doors is the bunker's)
        cost = like + bad + 400 * (far < apart) + rng.uniform(0, 40, len(x))
        i = int(cost.argmin())
        if cost[i] > 300:                                    # (no room for it)
            continue
        taken.append((x[i], y[i]))
        text = one[3]
        if kind == 'box':
            text = 'Number %d of 40. %s' % (1 + (r * 7 + c_ * 11 + nb * 19) % 40, tales.BOX[(r + c_ + nb * 2) % len(tales.BOX)])
            nb += 1
        o, j = RT.query([x[i], y[i]])
        yaw = float(rng.integers(0, 360))
        if kind in ('car', 'truck') and o < 30:
            e = road[min(j + 1, len(road) - 1)] - road[max(j - 1, 0)]
            yaw = math.degrees(math.atan2(e[1], e[0])) + float(rng.integers(-14, 15))
        f = dict(id='%s-%d' % (t.name, m), kind=kind, at=[round(float(x[i]), 1), round(float(y[i]), 1)], yaw=round(yaw), call=one[1], title=one[2], text=text)
        if len(one) > 4:
            f['timber'] = one[4]
        finds.append(f)
    if m_.get('done'):
        (t / 'finds.json').write_text(json.dumps(finds[first:], ensure_ascii=False), encoding='utf-8')
(out / 'finds.json').write_text(json.dumps(finds, indent=0, ensure_ascii=False), encoding='utf-8')

# --- water to be tried (F8): the biggest stream's nearest place
d.pop('ford', None)
if len(P):
    k = seen(P[:, 0], P[:, 1], 15)
    if k.any():
        q = P[k]
        t_ = np.arange(0, 2 * math.pi, math.pi / 4)          # (in its valley, not where the map lays it on a slope: as deep in flood all round)
        x, y = q[:, :1] + np.r_[0, 4 * np.cos(t_)], q[:, 1:2] + np.r_[0, 4 * np.sin(t_)]
        deep = np.maximum(water(x, y)[0][..., 3] - ground(x, y), 0).mean(1)
        i = np.argmin(np.hypot(q[:, 0] - at[0], q[:, 1] - at[1]) - 150 * (q[:, 3] == 0) + 150 * (q[:, 3] == 3) - 200 * np.minimum(deep, 1.5))
        d['ford'] = [round(float(q[i, 0]), 1), round(float(q[i, 1]), 1)]
(out / 'place.json.t').write_text(json.dumps(d))
os.replace(out / 'place.json.t', out / 'place.json')
print('to play in: it begins at %s%s, %s, %d things to find, %d streams in %d blocks' % (d['begin'][:2], ' (chosen)' if chosen else '', 'the bunker at %s' % bunker['at'] if bunker else 'no room for the bunker', len(finds),
                                                                                         len(lines), wet))
