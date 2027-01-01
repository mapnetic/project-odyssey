"""The roads gone under the grass (Adrian, 30 Dec 2026: "the roads... they no longer exist, they will appear bit by bit"), made from a large place's
pictures, nothing rendered: python tools/lost.py <painted-map> <project> <place folder> [i_j ...]
For each square with a road on it s/i_j_lost.webp: what lies there instead, the alpha where. The meadow's colour beside the road is spread over it, on it
the grass of the same square (from a few metres off), the shadows the road has now, some of its gravel, bushes that stand elsewhere on the map."""
import json
import math
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

pm, project, out = sys.argv[1:4]
only = sys.argv[4:]
sys.path[:0] = [pm + '/engine', pm + '/map3d/diorama']
import widths  # noqa: E402

SP, CP = .573576436, .819152044
N, LOW, M = 768, 192, 160                    # dots a side of a square, its ground's, what is seen of its neighbours
KINDS = ('primary', 'secondary', 'tertiary', 'residential', 'living_street', 'unclassified', 'track', 'service')
SHADE = np.array([.30, .34, .44])            # the shade against the sun, as painted
out = Path(out)
d = json.loads((out / 'place.json').read_text())
SIDE, HIDE = d['side'], d['hide_step']
LOW_ = [p for p in json.loads((out / 'h' / 'houses.json').read_text())['patches'] if p['stage'] == 2] if (out / 'h' / 'houses.json').exists() else []
PX = SIDE / N
W = N + 2 * M
g = lambda a, s: ndi.gaussian_filter(a, (s, s) + (0,) * (a.ndim - 2), mode='nearest')
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def read(k):
    f = out / 's' / ('%d_%d' % k)
    if not f.with_suffix('.bin').exists():
        return None
    im = [np.asarray(Image.open(p).convert('RGB').resize((N, N), Image.BOX if Image.open(p).width > N else Image.BICUBIC), np.float32) / 255
          for p in (f.with_suffix('.webp'), Path(str(f) + '_under.webp'))]
    b = zlib.decompress(f.with_suffix('.bin').read_bytes())
    gy = ndi.zoom(np.frombuffer(b[:LOW * LOW * 4], '<f4').reshape(LOW, LOW), N / LOW, order=1, grid_mode=True, mode='nearest')
    li = ndi.zoom(np.frombuffer(b[LOW * LOW * 4:], 'u1').reshape(LOW, LOW).astype(np.float32) / 255, N / LOW, order=1, grid_mode=True, mode='nearest')
    h = np.asarray(Image.open(f.with_suffix('.png')).convert('L').resize((N, N), Image.NEAREST), np.float32) * HIDE
    for p in LOW_:                                       # (where a house is built again its foundation alone stands: what it hid is seen)
        if tuple(p['square']) == tuple(k):
            a = np.asarray(Image.open(out / 'h' / (p['file'] + '.webp')).convert('RGBA'), np.float32) / 255
            b = np.asarray(Image.open(out / 'h' / (p['file'] + '.png')).convert('LA'), np.float32).repeat(2, 0).repeat(2, 1)
            x, y = p['at']
            q = np.s_[y:y + a.shape[0], x:x + a.shape[1]]
            im[0][q] += (a[..., :3] - im[0][q]) * a[..., 3:]
            h[q] = np.where(b[..., 1] > 127, b[..., 0] * HIDE, h[q])
    return im[0], im[1], gy, li, h


def around(k):
    """The square and a strip of its neighbours: picture, ground, the ground's y, its light, what stands; the first axis downwards"""
    a = [np.zeros((W, W, 3), np.float32), np.zeros((W, W, 3), np.float32), np.full((W, W), np.nan, np.float32), np.zeros((W, W), np.float32), np.zeros((W, W), np.float32)]
    for dj in (-1, 0, 1):
        for di in (-1, 0, 1):
            q = read((k[0] + di, k[1] + dj))
            if q is None:
                continue
            x, y = M + di * N, M - dj * N
            sx, sy = slice(max(0, x), min(W, x + N)), slice(max(0, y), min(W, y + N))
            for t, s in zip(a, q):
                t[sy, sx] = s[sy.start - y:sy.stop - y, sx.start - x:sx.stop - x]
    return a


def noise(k, scale, seed):
    """Soft noise 0..1 over a square and its strip, the same where two squares meet; scale in m"""
    n = 64
    t = np.random.default_rng(seed).random((n, n)).astype(np.float32)
    x = (k[0] * SIDE + (np.arange(W) - M + .5) * PX) / scale
    y = ((k[1] + 1) * SIDE - (np.arange(W) - M + .5) * PX) / scale
    return ndi.map_coordinates(t, np.meshgrid(y % n, x % n, indexing='ij'), order=1, mode='grid-wrap')


def roads():
    pts, half = [], []
    for kind, w, m, *_ in widths.lines(Path(pm), project):
        if kind in KINDS:
            m = np.asarray(m, float)
            t = np.r_[0, np.cumsum(np.hypot(*np.diff(m, axis=0).T))]
            q = np.linspace(0, t[-1], max(2, int(t[-1] / .5) + 1))
            pts.append(np.c_[np.interp(q, t, m[:, 0]), np.interp(q, t, m[:, 1])])
            half.append(np.full(len(q), w / 2))
    return np.vstack(pts), np.concatenate(half)


tree = half = bushes = None


def start(p, h, b):
    global tree, half, bushes
    tree, half, bushes = cKDTree(p), h, b


def road_of(k, gy):
    """How far inside a road's edge each dot's ground is (m; below 0: outside), and across it (0 its middle, 1 its edge)"""
    x = np.broadcast_to(k[0] * SIDE + (np.arange(W) - M + .5) * PX, (W, W))
    ok = np.isfinite(gy)
    r, c = np.full((W, W), -9., np.float32), np.full((W, W), 9., np.float32)
    dist, n = tree.query(np.c_[x[ok], gy[ok]], k=4, distance_upper_bound=9)
    hw = np.r_[half, 0][n]
    r[ok] = (hw - dist).max(1)
    c[ok] = np.min(dist / np.maximum(hw, .1), 1)
    return np.maximum(r, -9), c


def find(k):
    """Bushes that stand by themselves on the lit grass: their pictures, with their shadows"""
    q = read(k)
    if q is None:
        return []
    im, un, gy, li, h = q
    lab, n = ndi.label(ndi.binary_dilation(h > .25, iterations=2))
    got = []
    for a, (sy, sx) in enumerate(ndi.find_objects(lab), 1):
        H, L = (sy.stop - sy.start) * PX, (sx.stop - sx.start) * PX
        if not (.7 < H < 3.4 and .8 < L < 3.6):
            continue
        y0, y1, x0, x1 = sy.start - 14, sy.stop + 14, sx.start - 44, sx.stop + 14
        if min(y0, x0) < 0 or max(y1, x1) > N:
            continue
        sh, on = h[y0:y1, x0:x1], lab[y0:y1, x0:x1] == a
        c = im[y0:y1, x0:x1]
        if (sh[~on] > .25).any() or sh.max() > 3.2 or (sh[on] > .25).mean() < .45:
            continue
        m = c[(sh > .25) & on].mean(0)
        if m.mean() < .11 or not (m[1] > m[0] * 1.04 and m[1] > m[2] * 1.25):                      # (a bush, not a hen house)
            continue
        u = un[y0:y1, x0:x1]
        base = np.median(u[np.r_[0:6, -6:0]].reshape(-1, 3), 0)
        if u[np.r_[0:4, -4:0]].std() > .09:
            continue
        s = np.clip(g(u, 1.0).mean(2) / base.mean(), .3, 1)
        s = 1 - (1 - s) * smooth(.80, .62, s)
        a_ = np.clip(g(((sh > .25) & on).astype(np.float32), .6), 0, 1)
        got.append((c.astype(np.float16), a_.astype(np.float16), s.astype(np.float16)))
    return got


def light(un, li, r, there):
    """The sun on the ground, 0..1, each dot against the brightest grass near it: squares.py's own takes the pale road for that, and the grass beside it for shade"""
    lum, off = un @ np.array((.2126, .7152, .0722), np.float32), (r > -2.0) | ~there
    if off.all() or not off.any():
        return li
    at = ndi.distance_transform_edt(off, return_distances=False, return_indices=True)
    lum = g(lum, 1.5)[tuple(at)]                                                # (across the road: as at its edges)
    low = lum[::8, ::8]
    top = ndi.zoom(g(ndi.percentile_filter(low, 85, 25), 4), W / len(low), order=1, grid_mode=True, mode='nearest')
    return ndi.grey_closing(np.clip((lum / np.maximum(top, .1) - .45) / .35, 0, 1), (13, 13))     # (a tuft's own shade is none of it)


def square(k):
    f = out / 's' / ('%d_%d.webp' % k)
    to = f.with_name(f.stem + '_lost.webp')
    if not only and to.exists() and to.stat().st_mtime > f.stat().st_mtime:      # (made before)
        return to.stat().st_size
    im, un, gy, li, h = around(k)
    r, c = road_of(k, gy)
    core = r[M:-M, M:-M] > -.3
    if not core.any():
        return None
    there = np.isfinite(gy)
    wob = noise(k, 1.7, 1) - .5
    region = smooth(-.95, -.35, r + wob * .5)                                   # what is to be covered: the road and its worn edge
    clean = (r < -1.2) & there
    lit = np.clip(g(light(un, li, r, there), 2), 0, 1)
    full = SHADE + (1 - SHADE) * lit[..., None]
    near = ndi.binary_dilation(h > .3, iterations=12)                           # a house, a tree, a fence: no grass to be had from their feet
    w = clean * (.02 + smooth(.9, 1., lit)) * np.where(near, .02, 1.)
    flat = im / full                                                            # (the picture itself: the ground alone has no tall grass on it)
    base, sure = 0, 1e-6
    for s, a in ((18, 1.), (45, .05), (110, .002)):                             # the meadow's colour, from near by if there is any
        base, sure = base + a * g(flat * w[..., None], s), sure + a * g(w, s)[..., None]
    base = base / sure
    # the grass itself: from a few metres off, one place passing into another
    good = clean & (lit > .97) & ~near
    good = ndi.binary_erosion(good, iterations=3)
    own = g(np.where(good[..., None], im, 0), 14) / np.maximum(g(good.astype(np.float32), 14), 1e-3)[..., None]
    odd = g(im, .8).mean(2) < .58 * own.mean(2)                                 # (a low fence, a post, a stump: lower than squares.py tells of)
    good &= ~ndi.binary_dilation(ndi.binary_opening(odd, iterations=1), iterations=5)
    fine = np.where(good[..., None], im / np.maximum(own, .02), 1.)
    rng = np.random.default_rng(5)
    best, blade = np.full((W, W), 1e-4, np.float32), np.ones((W, W, 3), np.float32)
    for n in range(40):
        a, dist = rng.uniform(0, 2 * math.pi), rng.uniform(45, 150)
        off = int(dist * math.sin(a)), int(dist * math.cos(a))
        ok = np.roll(good, off, (0, 1)).astype(np.float32)
        s = ok * noise(k, 2.6, 100 + n)
        t = s > best
        best = np.where(t, s, best)
        blade = np.where(t[..., None], np.roll(fine, off, (0, 1)), blade)
    # what throws its shadow on the road throws it on the grass
    way = (r > .2) & there
    grey = g(un, 1.2)
    lw = (way & (lit > .97)).astype(np.float32)
    first = np.median(un[lw > 0], 0) if lw.sum() > 200 else np.array([.55, .49, .40])
    ref = (g(grey * lw[..., None], 25) + first * .02) / (g(lw, 25) + .02)[..., None]
    rel = np.clip(grey / ref, .22, 1.).mean(2)
    dark = smooth(.90, .66, rel)
    inside = smooth(.1, .5, r)
    edge = r < .7                                                               # (the dark of the verge, its tall grass's own foot, is no shadow: as it is further in)
    if not edge.all():
        at = ndi.distance_transform_edt(edge, return_distances=False, return_indices=True)
        rel, dark = rel[tuple(at)], dark[tuple(at)]
    sh = SHADE + (1 - SHADE) * (1 - smooth(.95, .45, rel) * dark)[..., None]
    sh = sh * inside[..., None] + full * (1 - inside[..., None])
    # wilder than the meadow: taller, in patches, two old ruts, some gravel left
    tall, big = noise(k, .45, 2) * .6 + noise(k, .2, 12) * .4, noise(k, 4.5, 3)
    t = smooth(.42, .80, tall * .65 + big * .45)[..., None]
    grass = base * blade * (1 - t * np.array([.14, .08, .16])) * (.96 + .10 * noise(k, .35, 4)[..., None])
    rut = smooth(.30, .12, abs(c - .52)) * smooth(.40, .70, noise(k, 2.2, 6) * .6 + noise(k, .5, 7) * .5)
    bare = np.clip(rut * .55 + .5 * smooth(.76, .92, noise(k, 1.1, 8) * .6 + noise(k, .4, 9) * .5), 0, .65)[..., None] * inside[..., None]
    grass = grass * (1 - bare) + first * np.array([.86, .84, .78]) * bare
    new = np.clip(grass * sh, 0, 1)
    al = region.copy()
    # bushes, in their places by the road's own points
    u0, v1 = k[0] * SIDE - M * PX, (k[1] + 1) * SIDE + M * PX
    x = u0 + (np.arange(W) + .5) * PX
    for q in np.unique(tree.query_ball_point(np.c_[np.repeat(np.linspace(x[0], x[-1], 8), 12), np.tile(np.linspace(np.nanmin(gy), np.nanmax(gy), 12), 8)], 14).sum() or []).astype(int):
        z = np.random.default_rng(q)
        if z.random() > .035 or not bushes:
            continue
        p = tree.data[q] + z.uniform(-.75, .75, 2) * half[q]
        i = int((p[0] - u0) / PX)
        if not 0 <= i < W:
            continue
        col = gy[:, i]
        if not np.isfinite(col).any():
            continue
        j = int(np.nanargmin(abs(col - p[1])))
        if abs(col[j] - p[1]) > .5 or r[j, i] < .2 or h[j, i] > .3 or lit[j, i] < .9:
            continue
        cb, ab, sb = bushes[int(z.integers(len(bushes)))]
        H, L = ab.shape
        y0, x0 = j - (H - 14), i - 44 - (L - 58) // 2
        if y0 < 0 or x0 < 0 or y0 + H > W or x0 + L > W:
            continue
        o = slice(y0, y0 + H), slice(x0, x0 + L)
        sb, ab, cb = (v.astype(np.float32) for v in (sb, ab, cb))
        new[o] = new[o] * sb[..., None] * (1 - ab[..., None]) + cb * ab[..., None]
        al[o] = np.maximum(al[o], ab)
    cut = slice(M, -M)
    new, al = new[cut, cut], al[cut, cut]
    rest = np.clip(base * full, 0, 1)[cut, cut]                                 # (under no alpha: what the smaller sizes may mix in)
    e = smooth(0, .05, al)[..., None]
    rgba = np.dstack([new * e + rest * (1 - e), al])
    Image.fromarray((rgba * 255 + .5).astype(np.uint8), 'RGBA').save(out / 's' / ('%d_%d_lost.webp' % k), quality=80, method=4, exact=True)
    return (out / 's' / ('%d_%d_lost.webp' % k)).stat().st_size


if __name__ == '__main__':
    p, hw = roads()
    ks = sorted(tuple(map(int, f.stem.split('_'))) for f in (out / 's').glob('*.bin'))
    with ProcessPoolExecutor(4) as ex:
        found = [b for q in ex.map(find, ks[::4]) for b in q]
    print(len(found), 'bushes', flush=True)
    want = [tuple(map(int, q.split('_'))) for q in only] or ks
    with ProcessPoolExecutor(4, initializer=start, initargs=(p, hw, found)) as ex:
        got = list(ex.map(square, want))
    print(len(want), 'squares,', sum(v is not None for v in got), 'with a road, %.1f MB' % (sum(v or 0 for v in got) / 1e6))
