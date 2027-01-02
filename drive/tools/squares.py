#!/usr/bin/env python3
"""A large place for the car, its picture in squares that the game loads as one drives (scripts/wide.gd): looks/road.py's renders, painted-map's ground.

    python squares.py <painted-map> <project> <plan.json> <road.py's folder> <data folder> <middle x,y> [the glider's map: base.webp, map.json] [its 0.4 m pieces]

Run again whenever more squares are rendered: only what is new is packed.
place.json   the sun, the roads, a way for the car that drives itself, the squares there are ({"i_j": metres a dot}), the blocks of ground there are
far.webp     the whole, some 1.5 m a dot: seen where no square is rendered yet
land.bin     heights every 8 m, rows from the north, float32, deflated
stand.bin    the houses and the tall trees one by one (stand() below)
s/<i>_<j>.webp, _under.webp   the picture of a square of SIDE m (u = i SIDE, v = j SIDE), finished; the ground alone, half as fine
s/<i>_<j>.png                 every 0.1 m: how far south of the ground behind it the thing seen stands, HIDE m a step (0: the ground)
s/<i>_<j>.bin                 deflated: LOW x LOW float32, the y of the ground at each dot; LOW x LOW bytes, the sun on it
g/<a>_<b>.bin                 deflated: a block of ground of SIDE m (x = a SIDE, y = b SIDE), rows from the south, a cell more on each side:
                              heights (uint16, cm over `floor`), what it is (0 grass, 1 asphalt, 2 a street), what stops a car ((metres to it + 6.4) x 20)
"""
import json
import math
import os
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

pm, project, plan, src, out = sys.argv[1:6]
mid = np.array([float(v) for v in sys.argv[6].split(',')])
base, pieces = (sys.argv[7:9] + [None, None])[:2]
sys.path[:0] = [pm + '/engine', pm + '/map3d/diorama']
import ortho  # noqa: E402
import widths  # noqa: E402

Image.MAX_IMAGE_PIXELS = None
SIDE, HIDE, LOW, HN, FN = 76.8, 0.2, 192, 128, 256
TALL = 1.0                                               # m to the south: less than this is only the tall grass (as tools/houses.py)
SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))
src, out = Path(src), Path(out)
for d in ('s', 'g'):
    (out / d).mkdir(parents=True, exist_ok=True)
st = dict(ortho.load(project), levels=[0.48875245451927185, 1.0])          # (the drive probe's)
fin = lambda im: Image.fromarray(ortho.finish(np.asarray(im.convert('RGB')), st)[0])
z = np.load(f'{pm}/projects/{project}/maptiles/chunks/0_0/scene.npz')
cx, cy = float(z['cx']), float(z['cy'])
X, Y, Z = z['mesh_x'], z['mesh_y'], z['mesh_z']
gx, gy = X[0] + cx, Y[:, 0] + cy
Z = Z[np.argsort(gy)].astype(np.float64)
gy = np.sort(gy)


def high(x, y):
    a = np.interp(x, gx, np.arange(len(gx)))
    b = np.interp(y, gy, np.arange(len(gy)))
    return ndi.map_coordinates(Z, [b, a], order=1, mode='nearest')


# --- the pictures
def ready(i, j):
    return all((src / f'{i}_{j}{s}').exists() for s in ('.png', '.npy', '_under.png', '_under.npy'))


def lit(im):
    """Under a house and a dense crown no light comes at all: there the ground round it, in the shade."""
    a = np.asarray(im, np.float32)
    lum = a @ np.array((.2126, .7152, .0722), np.float32)
    dark = ndi.binary_dilation(ndi.gaussian_filter(lum, 1.5) < 26, iterations=3)
    if not dark.any() or dark.all():
        return im
    at = ndi.distance_transform_edt(dark, return_distances=False, return_indices=True)
    fill = ndi.gaussian_filter(a[tuple(at)], (9, 9, 0))
    fill *= np.minimum(1, 48 / np.maximum(fill @ np.array((.2126, .7152, .0722), np.float32), 1))[..., None]
    k = np.clip(ndi.gaussian_filter(dark.astype(np.float32), 2.5) * 1.6, 0, 1)[..., None]
    return Image.fromarray(np.clip(a * (1 - k) + fill * k, 0, 255).astype(np.uint8))


def square(i, j):
    fin(Image.open(src / f'{i}_{j}.png')).save(out / 's' / f'{i}_{j}.webp', quality=82, method=6)
    under = lit(fin(Image.open(src / f'{i}_{j}_under.png')))
    under.save(out / 's' / f'{i}_{j}_under.webp', quality=78, method=6)
    g = np.load(src / f'{i}_{j}_under.npy').astype(np.float64)
    n = len(g)
    assert np.isfinite(g).all() and np.abs(g).max() < 1e5, (i, j)
    g = ndi.gaussian_filter(ndi.median_filter(g, 3), 1.0, mode='nearest')
    f = np.load(src / f'{i}_{j}.npy').astype(np.float64)
    d = np.nan_to_num(g - f, nan=0.0, posinf=0.0, neginf=0.0)
    lab, _ = ndi.label(d >= TALL, np.ones((3, 3)))           # (the tall grass hides nothing, nor a tuft that stands out by itself)
    hide = np.clip(np.round(np.where((d < TALL) | (np.bincount(lab.ravel())[lab] < 25), 0, d) / HIDE), 0, 255).astype(np.uint8)
    Image.fromarray(hide).save(out / 's' / f'{i}_{j}.png', optimize=True)
    at = (np.arange(LOW) + .5) * n / LOW - .5
    low = ndi.map_coordinates(g, np.meshgrid(at, at, indexing='ij'), order=1, mode='nearest')
    # (the sun on the ground: how bright it is against the brightest near it)
    lum = np.asarray(under.resize((LOW, LOW), Image.BOX), np.float32) @ np.array((.2126, .7152, .0722), np.float32)
    top = ndi.gaussian_filter(ndi.percentile_filter(ndi.zoom(lum, .25, order=1), 85, 13), 3)
    top = ndi.zoom(top, LOW / len(top), order=1)
    sun = np.clip((lum / np.maximum(top, 30) - .45) / .35, 0, 1)
    # (rounded to 1/64 m: it packs far better)
    (out / 's' / f'{i}_{j}.bin').write_bytes(zlib.compress((np.round(low * 64) / 64).astype('<f4').tobytes() + (sun * 255).astype(np.uint8).tobytes(), 9))


squares, new = {}, set()
was = json.loads((out / 'place.json').read_text()) if (out / 'place.json').exists() else {}
wanted = [q for w in json.load(open(plan))['windows'] for q in w['squares']]
for i, j, px, *_ in wanted:
    if ready(i, j):
        done = out / 's' / f'{i}_{j}.bin'
        if not done.exists() or done.stat().st_mtime < (src / f'{i}_{j}_under.png').stat().st_mtime:
            square(i, j)
            new.add((i, j))
        squares[f'{i}_{j}'] = px
    elif (out / 's' / f'{i}_{j}.bin').exists():                             # (rendered once, the render itself gone)
        squares[f'{i}_{j}'] = px
    elif (out / 's' / f'{i}_{j}.webp').exists() and f'{i}_{j}' in was.get('squares', {}):          # (the glider's, from before)
        squares[f'{i}_{j}'] = was['squares'][f'{i}_{j}']
if pieces:                                                                  # meanwhile the glider's, 0.4 m: the picture alone
    m = json.load(open(pieces + '/meta.json'))
    n, wide, got = round(SIDE / m['px']), m['n'] * m['px'], {}

    def piece(r, c):
        if (r, c) not in got:
            f = f'{pieces}/{r}_{c}.png'
            got[r, c] = fin(Image.open(f)) if os.path.exists(f) else None
        return got[r, c]

    for i, j, *_ in wanted:
        k = f'{i}_{j}'
        if k in squares:
            continue
        u, t = i * SIDE - m['u0'], m['top'] - (j + 1) * SIDE
        im = Image.new('RGB', (n + 4, n + 4))                               # (it may begin between two dots: a little more, then cut there)
        u0, t0 = math.floor(u / m['px'] + 1e-6) - 1, math.floor(t / m['px'] + 1e-6) - 1
        ok = True
        for r in range(int(t // wide), int((t + SIDE + m['px']) // wide) + 1):
            for c in range(int(u // wide), int((u + SIDE + m['px']) // wide) + 1):
                p = piece(r, c)
                ok = ok and p is not None
                if ok:
                    im.paste(p, (c * m['n'] - u0, r * m['n'] - t0))
        if ok:
            a, b = u / m['px'] - u0, t / m['px'] - t0
            im.transform((n, n), Image.EXTENT, (a, b, a + n, b + n), Image.BICUBIC).save(out / 's' / f'{k}.webp', quality=82, method=4)
            squares[k] = m['px']
print(len(squares), 'squares,', len(new), 'new,', sum(v < .2 for v in squares.values()), 'fine')

# --- the roads
KINDS = dict(primary=1, secondary=1, tertiary=1, residential=2, living_street=2, unclassified=2, track=2, service=2)
CAR = ('primary', 'secondary', 'tertiary', 'unclassified', 'residential', 'living_street')
roads = [(k, float(w), np.asarray(m, float)) for k, w, m, *_ in widths.lines(pm, project) if k in KINDS]


def along(m, step):
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(m, axis=0).T))]
    q = np.linspace(0, t[-1], max(2, int(t[-1] / step) + 1))
    return np.c_[np.interp(q, t, m[:, 0]), np.interp(q, t, m[:, 1])]


edge = 60.0
inside = lambda p: (p[:, 0] > gx[0] + edge) & (p[:, 0] < gx[-1] - edge) & (p[:, 1] > gy[0] + edge) & (p[:, 1] < gy[-1] - edge)
blocks = set()
for k, w, m in roads:
    if k in CAR:
        p = along(m, 5.0)
        for x, y in p[inside(p)]:
            blocks |= {(math.floor((x + a) / SIDE), math.floor((y + b) / SIDE)) for a in (-45, 0, 45) for b in (-45, 0, 45)}

if json.load(open(plan)).get('ground'):                                     # (a place one walks all over, not along its roads: the ground of every square)
    for i, j, *_ in wanted:
        if ready(i, j):
            ys = np.load(src / f'{i}_{j}_under.npy')[::16, ::16]
            blocks |= {(i, b) for b in range(math.floor(float(ys.min()) / SIDE), math.floor(float(ys.max()) / SIDE) + 1)}

# --- the ground, block by block
FLOOR = math.floor(Z.min()) - 20.0
under = {}


def seen(i, j):                                          # a square's ground: the y at each dot of its picture
    if (i, j) not in under:
        f = src / f'{i}_{j}_under.npy'
        under[i, j] = np.load(f).astype(np.float64)[::-1] if f.exists() and ready(i, j) else None        # (v growing)
    return under[i, j]


def heights(x, y):
    """The mesh's own, and where squares are rendered the ground as it is drawn there (the roads cut into the slopes), one passing into the other."""
    h = high(*np.meshgrid(x, y))
    diff = np.full(h.shape, np.nan)
    for c, u in enumerate(x):
        i = math.floor(u / SIDE)
        v = y * SP + h[:, c] * CP
        for j in range(math.floor((v.min() - 4) / SIDE), math.floor((v.max() + 4) / SIDE) + 1):
            g = seen(i, j)
            if g is None:
                continue
            n = len(g)
            ys = np.maximum.accumulate(ndi.median_filter(g[:, min(n - 1, int((u / SIDE - i) * n))], 5))
            vs = (j + (np.arange(n) + .5) / n) * SIDE
            ok = (y > ys[0]) & (y < ys[-1])
            diff[ok, c] = (np.interp(y[ok], ys, vs) - y[ok] * SP) / CP - h[ok, c]
    if np.isfinite(diff).any():
        lack = ~np.isfinite(diff)
        d, at = ndi.distance_transform_edt(lack, return_indices=True)
        diff = diff[tuple(at)] * np.exp(-d * (x[1] - x[0]) / 5.0)
        h = h + ndi.gaussian_filter(np.clip(diff, -8, 8), .6)
    return h


hb = z['house']
tx, ty, th = z['tree_x'] + cx, z['tree_y'] + cy, z['tree_h']
big = th > 3.5
tx, ty, th = tx[big], ty[big], th[big]
bins = {}
for a, b, n in zip(np.floor(tx / SIDE).astype(int), np.floor(ty / SIDE).astype(int), range(len(tx))):
    bins.setdefault((a, b), []).append(n)
walls = [(z['fence_pts'][:, :2], z['fence_line'])] + ([(z['road_wall_pts'][:, :2], z['road_wall_line'])] if 'road_wall_pts' in z.files else [])
sticks = []
for p, line in walls:
    k = np.nonzero(line[1:] == line[:-1])[0]
    sticks.append(np.c_[p[k], p[k + 1]] + [cx, cy, cx, cy])
sticks = np.vstack(sticks)
road_box = [(np.r_[m.min(0) - w, m.max(0) + w]) for _, w, m in roads]


def stand():
    """What stands higher than a walking machine steps (scripts/spider.gd): int32 houses, trees, tiles; houses (x, y, half length, half width, angle, height),
    trees (x, y, height) by tiles, float32; the tiles' (a, b, first, last), int32."""
    k = th > 5
    x, y, h = tx[k], ty[k], th[k]
    t = np.c_[np.floor(x / SIDE), np.floor(y / SIDE)].astype(int)
    o = np.lexsort((t[:, 1], t[:, 0]))
    x, y, h, t = x[o], y[o], h[o], t[o]
    cut = np.r_[0, np.nonzero((np.diff(t, axis=0) != 0).any(1))[0] + 1, len(t)]
    tiles = np.c_[t[cut[:-1]], cut[:-1], cut[1:]]
    homes = np.c_[hb[:, 0] + cx, hb[:, 1] + cy, hb[:, 2] / 2, hb[:, 3] / 2, hb[:, 6], hb[:, 4] + hb[:, 5]]
    (out / 'stand.bin').write_bytes(zlib.compress(np.array([len(homes), len(x), len(tiles)], '<i4').tobytes() + np.round(homes, 2).astype('<f4').tobytes() +
                                                  np.round(np.c_[x, y, h], 1).astype('<f4').tobytes() + tiles.astype('<i4').tobytes(), 9))


def block(a, b):
    c = SIDE / HN
    h = heights((np.arange(-1, HN + 1) + .5) * c + a * SIDE, (np.arange(-1, HN + 1) + .5) * c + b * SIDE)
    f, over = SIDE / FN, 32                              # (what stops a car: known for 32 cells round it too, else its distances end at the edge)
    n = FN + 2 * over
    x0, y0 = a * SIDE - over * f, b * SIDE - over * f
    px = lambda p: ((p[0] - x0) / f - .5, (p[1] - y0) / f - .5)
    box = x0 - 2, y0 - 2, x0 + n * f + 2, y0 + n * f + 2
    surf = Image.new('L', (n, n), 0)
    dr = ImageDraw.Draw(surf)
    here = [r for r, q in zip(roads, road_box) if q[0] < box[2] and q[2] > box[0] and q[1] < box[3] and q[3] > box[1]]
    for k, w, m in sorted(here, key=lambda r: -KINDS[r[0]]):
        q, rad = [px(p) for p in m], w * .5 / f
        dr.line(q, fill=KINDS[k], width=max(1, round(2 * rad)))
        for u, v in q:
            dr.ellipse((u - rad, v - rad, u + rad, v + rad), fill=KINDS[k])
    s = np.asarray(surf)
    hard, soft = Image.new('L', (n, n), 0), Image.new('L', (n, n), 0)
    dh, ds = ImageDraw.Draw(hard), ImageDraw.Draw(soft)
    for x, y, L, W, _, _, an, *_ in hb[(np.abs(hb[:, 0] + cx - x0 - n * f / 2) < n * f / 2 + 30) & (np.abs(hb[:, 1] + cy - y0 - n * f / 2) < n * f / 2 + 30)]:
        co, si = math.cos(an), math.sin(an)
        dh.polygon([px((x + cx + co * p * L / 2 - si * q * W / 2, y + cy + si * p * L / 2 + co * q * W / 2)) for p, q in ((-1, -1), (1, -1), (1, 1), (-1, 1))], fill=1)
    k = (np.minimum(sticks[:, 0], sticks[:, 2]) < box[2]) & (np.maximum(sticks[:, 0], sticks[:, 2]) > box[0]) & \
        (np.minimum(sticks[:, 1], sticks[:, 3]) < box[3]) & (np.maximum(sticks[:, 1], sticks[:, 3]) > box[1])
    for p in sticks[k]:
        ds.line([px(p[:2]), px(p[2:])], fill=1, width=1)
    for q in [q for i in (-1, 0, 1) for j in (-1, 0, 1) for q in bins.get((a + i, b + j), ())]:
        u, v = px((tx[q], ty[q]))
        rr = min(.45, .12 + .02 * th[q]) / f
        ds.ellipse((u - rr, v - rr, u + rr, v + rr), fill=1)
    road = ndi.binary_dilation(s > 0, iterations=1)      # (nothing on a road stops a car; of a house, no more than its corner)
    stop = (np.asarray(soft) > 0) & ~road | (np.asarray(hard) > 0) & ~(s > 0)
    far = ndi.distance_transform_edt(~stop) if stop.any() else np.full((n, n), 99.0)
    sd = (far - (ndi.distance_transform_edt(stop) if stop.any() else 0)) * f
    cut = slice(over - 1, over + FN + 1)
    (out / 'g' / f'{a}_{b}.bin').write_bytes(zlib.compress(
        np.clip(np.round((h - FLOOR) * 100), 0, 65535).astype('<u2').tobytes() + s[cut, cut].tobytes() +
        np.clip((sd[cut, cut] + 6.4) * 20, 0, 255).astype(np.uint8).tobytes(), 9))


def touched(a, b):
    if not (out / 'g' / f'{a}_{b}.bin').exists():
        return True
    if not new:
        return False
    xs, ys = np.meshgrid(np.linspace(a * SIDE - 8, (a + 1) * SIDE + 8, 5), np.linspace(b * SIDE - 8, (b + 1) * SIDE + 8, 9))
    v = ys * SP + high(xs, ys) * CP
    return any((math.floor(u / SIDE), math.floor((w + o) / SIDE)) in new for u, w in zip(xs.ravel(), v.ravel()) for o in (-5, 5))


def homes():
    b = zlib.decompress((out / 'stand.bin').read_bytes())
    return np.frombuffer(b[12:12 + np.frombuffer(b[:4], '<i4')[0] * 24], '<f4').reshape(-1, 6)


old = homes() if (out / 'stand.bin').exists() else None
stand()
if old is not None and (out / 'h' / 'houses.json').exists():              # (the trial's houses are known by their number: the map prepared again may count otherwise)
    h, now = json.loads((out / 'h' / 'houses.json').read_text()), homes()
    for q in h['houses']:
        for n, k in enumerate(q['homes']):
            d = np.hypot(*(now[:, :2] - old[k, :2]).T)
            assert d.min() < 1, (q['name'], d.min())
            q['homes'][n] = int(d.argmin())
    (out / 'h' / 'houses.json').write_text(json.dumps(h))
redo = [q for q in sorted(blocks) if touched(*q)]
for q in redo:
    block(*q)
print(len(blocks), 'blocks,', len(redo), 'made')

# --- far off, and the way of the car that drives itself: the main road, as far as it goes on from the middle to both sides
if base:
    m = json.load(open(base + '/map.json'))['base']
    Image.open(f"{base}/{m['file']}").save(out / 'far.webp', quality=82, method=6)
    far = [m['u0'], m['top'] - m['h'] * m['px'], m['w'] * m['px'], m['h'] * m['px']]
else:
    far = json.loads((out / 'place.json').read_text())['far']
gw, gh = int((gx[-1] - gx[0]) / 8) + 1, int((gy[-1] - gy[0]) / 8) + 1
(out / 'land.bin').write_bytes(zlib.compress(np.round(high(*np.meshgrid(gx[0] + np.arange(gw) * 8.0, gy[-1] - np.arange(gh) * 8.0)), 2).astype('<f4').tobytes(), 9))
from scipy.sparse import csr_matrix  # noqa: E402
from scipy.sparse.csgraph import dijkstra  # noqa: E402
from scipy.spatial import cKDTree  # noqa: E402

pts, link = [], []
MAIN = ('primary', 'secondary', 'tertiary')
if not any(k in MAIN and inside(m).any() for k, _, m in roads):            # (a valley with a forest road alone)
    MAIN = CAR
if not any(k in MAIN and inside(m).any() for k, _, m in roads):            # (nor that: its tracks)
    MAIN = tuple(KINDS)
if not any(k in MAIN and inside(m).any() for k, _, m in roads):            # (nothing at all: a line over the land, for the machine walks anywhere)
    roads, MAIN = roads + [('none', 4.0, mid + np.array([[-60.0, 0], [60.0, 0]]))], ('none',)
for k, w, m in roads:
    if k in MAIN:
        p = along(m, 2.0)
        n = len(pts)
        pts += list(p)
        link += [(n + i, n + i + 1) for i in range(len(p) - 1)]
pts = np.array(pts)
link += list(cKDTree(pts).query_pairs(2.0))
a, b = np.array(link).T
wt = np.hypot(*(pts[a] - pts[b]).T) + .01
gr = csr_matrix((np.r_[wt, wt], (np.r_[a, b], np.r_[b, a])), shape=(len(pts),) * 2)
s = int(np.argmin(np.hypot(*(pts - mid).T)))
dist, pre = dijkstra(gr, indices=s, return_predecessors=True)
dist = np.where(np.isfinite(dist) & inside(pts), dist, -1)


def back(e):
    w = [e]
    while w[-1] != s:
        w.append(int(pre[w[-1]]))
    return w


one = back(int(np.argmax(dist)))                         # from the farthest to the middle
first = {q: n for n, q in enumerate(one)}
two = back(max((q for q in np.argsort(-dist)[:len(dist)] if dist[q] > 0 and (len(one) < 60 or not set(back(int(q))[-60:-20]) & set(one[-60:]))), key=lambda q: dist[q], default=s))
way = np.array([pts[q] for q in one + two[::-1][1:]])
start = len(one) - 1
way = ndi.uniform_filter1d(way, 5, axis=0, mode='nearest')
t = np.r_[0, np.cumsum(np.hypot(*np.diff(way, axis=0).T))]
q = np.arange(0, t[-1], 2.0)
start, way = int(t[start] / 2), np.c_[np.interp(q, t, way[:, 0]), np.interp(q, t, way[:, 1])]
print('the way: %.0f m, from %.0f' % (t[-1], start * 2))
r2 = lambda m: [[round(float(x), 1), round(float(y), 1)] for x, y in m]
gate = {'gate': int(np.hypot(*(way - was['loop'][was['gate']]).T).argmin())} if 'gate' in was else {}
(out / 'place.json').write_text(json.dumps(dict(
    side=SIDE, hide_step=HIDE, low=LOW, heights=HN, fine=FN, floor=FLOOR, sun=[float(z['sun_az']), float(z['sun_alt'])], far=far, middle=list(map(float, mid)),
    land=[float(gx[0]), float(gy[-1]), 8.0, gw, gh], start=start, loop=r2(way), roads=[r2(m) for k, _, m in roads if k in CAR], squares=squares, **gate,
    blocks=[list(q) for q in sorted(blocks)], **{k: was[k] for k in ('gates', 'ford') if k in was})))
print('%.1f MB' % (sum(f.stat().st_size for f in out.rglob('*') if f.is_file()) / 1e6))
