"""The houses of a large place at each stage of their building, as patches over its picture (Adrian: "every house is unique, I like that about them... at the end
the map must look exactly as it does now"): python tools/houses.py <painted-map> <project> <renders> <place folder>
<renders>: houses.json {name: [x, y, how ruined]} (their anchors in painted-map's scene.npz), a folder a stage (wild: the woods over the ruin, ruin, foundation, shell, finished) with looks/road.py's squares,
0.1 m a dot, all of the houses at that stage together. A house's patch: what lies near it and what changed because of it (its shadow, its fences, its yard); finished it has
none, the map itself is seen: the finished squares become the map's (their yards are mown now), passing into the old ones round them. Between two of them a patch of both: its fence stands as soon as the first of the two is finished.
<place>/h/: houses.json, <owner>_<stage>_<i>_<j>.webp (alpha: how far it covers), .png (what stands there, as s/i_j.png, its alpha: where)"""
import json
import math
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

pm, project, src, out = sys.argv[1:5]
sys.path[:0] = [pm + '/engine', pm + '/map3d/diorama']
import ortho  # noqa: E402

SP, CP, SIDE, N, LOW = math.sin(math.radians(35)), math.cos(math.radians(35)), 76.8, 768, 192
TALL = 1.0                                                # m to the south, less than this is only the tall grass
ROUND, SOFT = 8.0, 5.0                                   # m round the walls that are the house's own, then so much more to pass into the map
STAGES = ('wild', 'ruin', 'foundation', 'shell')
src, out = Path(src), Path(out)
place = json.loads((out / 'place.json').read_text())
HIDE = place['hide_step']
st = dict(ortho.load(project), levels=[0.48875245451927185, 1.0])           # (as tools/squares.py)
z = np.load(f'{pm}/projects/{project}/maptiles/chunks/0_0/scene.npz')
c0 = np.array([float(z['cx']), float(z['cy'])])
H = json.loads((src / 'houses.json').read_text())
names = list(H)

ks = sorted({tuple(map(int, f.stem.split('_'))) for f in (src / 'finished').glob('*.npy') if f.stem.count('_') == 1})
I, J = sorted({k[0] for k in ks}), sorted({k[1] for k in ks})
assert len(ks) == len(I) * len(J)
big = lambda get: np.vstack([np.hstack([get(i, j) for i in I]) for j in J[::-1]])
pic = lambda s: big(lambda i, j: ortho.finish(np.asarray(Image.open(src / s / f'{i}_{j}.png').convert('RGB')), st)[0]).astype(np.float32)
up = lambda a: np.repeat(np.repeat(a, 2, 0), 2, 1)
ground = big(lambda i, j: ndi.zoom(np.frombuffer(zlib.decompress((out / 's' / f'{i}_{j}.bin').read_bytes())[:LOW * LOW * 4], '<f4').reshape(LOW, LOW).astype(np.float64), 2, order=1, grid_mode=True, mode='nearest'))
front = lambda s: big(lambda i, j: np.load(src / s / f'{i}_{j}.npy').astype(np.float64))


def hides(f):
    d = np.where(ground - f < TALL, 0, ground - f)
    lab, n = ndi.label(d > 0, np.ones((3, 3)))            # (a tuft that stands out by itself hides nothing)
    size = np.bincount(lab.ravel())
    return np.clip(np.round(np.where(size[lab] < 25, 0, d) / HIDE), 0, 255).astype(np.uint8)


h, w = ground.shape                                      # (0.2 m a dot)
u = I[0] * SIDE + (np.arange(w) + .5) * .2
v = (J[-1] + 1) * SIDE - (np.arange(h) + .5) * .2
U, V = np.meshgrid(u, v)

# --- whose is each dot
b = zlib.decompress((out / 'stand.bin').read_bytes())
homes = np.frombuffer(b[12:12 + np.frombuffer(b[:4], '<i4')[0] * 24], '<f4').reshape(-1, 6).astype(np.float64)        # x, y, half length, half width, angle, height
at = z['house'][:, :2] + c0
own = np.full(len(homes), -1)
for n, (x, y, *_) in enumerate(H.values()):
    for p in at[np.hypot(*(z['house_anchor'] - [x, y]).T) < 1.5]:
        d = np.hypot(*(homes[:, :2] - p).T)
        if d.min() < 1.5:
            own[d.argmin()] = n
near = np.nonzero((homes[:, 0] > u[0] - 60) & (homes[:, 0] < u[-1] + 60) & (np.abs(homes[:, 1] - ground.mean()) < 160))[0]
az, alt = math.radians(float(z['sun_az'])), math.radians(float(z['sun_alt']))
sun = np.array([math.sin(az) * math.cos(alt), math.cos(az) * math.cos(alt), math.sin(alt)])


def wall(k, x, y):
    c, s = math.cos(homes[k, 4]), math.sin(homes[k, 4])
    a, e = x - homes[k, 0], y - homes[k, 1]
    q = np.abs(a * c + e * s) - homes[k, 2], np.abs(-a * s + e * c) - homes[k, 3]
    return np.hypot(np.maximum(q[0], 0), np.maximum(q[1], 0)) + np.minimum(np.maximum(*q), 0)


F = front('finished')
Zs = (V - F * SP) / CP
floor = {}
for k in near:                                           # (a house's floor: the ground at its middle)
    i = min(w - 1, max(0, int((homes[k, 0] - u[0]) / .2)))
    r = np.abs(ground[:, i] - homes[k, 1]).argmin()
    floor[k] = (v[r] - ground[r, i] * SP) / CP
dist = np.stack([wall(k, U, F) for k in near])
who = near[dist.argmin(0)]                               # the house nearest to it ...
least = dist.min(0)
hit = np.full(who.shape, -1)
for t in np.arange(0, 40, .4):                           # ... but where one stands between it and the sun, or is it: that one
    x, y, q = U + sun[0] * t, F + sun[1] * t, Zs + sun[2] * t
    for k in near:
        m = (hit < 0) & (q < floor[k] + homes[k, 5] + .4)
        m[m] = wall(k, x[m], y[m]) < .5
        hit[m] = k
who = np.where(hit >= 0, hit, who)
mine = own[who]                                          # a house of the trial, -1: another's
other = np.full((len(names),) + who.shape, 1e9)
for n, k in enumerate(near):
    if own[k] >= 0:
        other[own[k]] = np.minimum(other[own[k]], dist[n])
order = np.argsort(other, 0)                            # (what lies as near to two of them, but not at the walls of one)
pair = np.where((hit < 0) & (least > 2.0) & (np.take_along_axis(other, order[1:2], 0)[0] - np.take_along_axis(other, order[:1], 0)[0] < 5.0), order[1], -1)

fin = pic('finished')
pics = {s: pic(s) for s in STAGES}
WOOD = .0125                                             # m3 of timber a m2 of young wood forty years old (125 m3 a hectare)
Fw = front('wild')
grown = ndi.binary_opening(np.abs(Fw - front('ruin')) > .8)        # where the woods are seen: they are the house's they stand nearest to
dw = np.stack([wall(k, U, Fw) for k in near])
dw[own[near] < 0] = 1e9
tree = near[dw.argmin(0)]
other = np.where(grown & (least > 2.0), 1e9, other)
for n, k in enumerate(near):
    if own[k] >= 0:
        other[own[k]] = np.where(grown & (least > 2.0), np.minimum(other[own[k]], dw[n]), other[own[k]])
order = np.argsort(other, 0)
pair = np.where(grown & (least > 2.0), np.where(np.take_along_axis(other, order[1:2], 0)[0] - np.take_along_axis(other, order[:1], 0)[0] < 5.0, order[1], -1), pair)
mine = np.where(grown & (least > 2.0), own[tree], mine)
now = big(lambda i, j: np.asarray(Image.open(out / 's' / f'{i}_{j}.webp').convert('RGB').resize((N, N), Image.BOX))).astype(np.float32)
smooth = lambda a, e, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (e - a), 0, 1))
changed = np.zeros(who.shape, bool)
for s in STAGES:
    d = np.abs(ndi.uniform_filter(pics[s], (3, 3, 0)) - ndi.uniform_filter(fin, (3, 3, 0))).max(2)
    changed |= d.reshape(h, 2, w, 2).max((1, 3)) > 20
changed = ndi.binary_opening(changed, iterations=1) & (np.min(other, 0) < 45)
mine = np.where(changed & (mine < 0), order[0], mine)     # (what changes is one of the trial's doing, whoever's ground it is)
cover = np.maximum(1 - smooth(ROUND, ROUND + SOFT, least), ndi.gaussian_filter(ndi.binary_dilation(changed, iterations=6).astype(np.float64), 4))
cover *= mine >= 0
# the owners: each house, each two of them
owners = {}
for n in range(len(names)):
    owners[(n,)] = (mine == n) & (pair < 0)
for a in range(len(names)):
    for e in range(a + 1, len(names)):
        m = (mine >= 0) & (pair >= 0) & (np.minimum(order[0], order[1]) == a) & (np.maximum(order[0], order[1]) == e)
        if (m & (cover > .05)).sum() > 200:
            owners[(a, e)] = m
            continue
        for n in (a, e):                                  # (too small: whose it is nearer to)
            owners[(n,)] |= m & (mine == n)
share = {o: ndi.gaussian_filter(m.astype(np.float64), 2.0) for o, m in owners.items()}
left = np.ones(who.shape)
(out / 'h').mkdir(exist_ok=True)
js, size = dict(houses=[dict(name=n, at=H[n][:2], wood=round(float((grown & (order[0] == i)).sum() * .04 / SP * WOOD), 1), homes=[int(k) for k in np.nonzero(own == i)[0]]) for i, n in enumerate(names)], patches=[]), 0
all_hides = {s: hides(front(s)) for s in STAGES}
for o, m in share.items():
    a = np.where(m > .004, cover * m, 0)
    k = np.clip(a / np.maximum(left, .05), 0, 1)          # (laid one over the other they sum to the whole)
    left -= a
    k = ndi.zoom(k, 2, order=1, grid_mode=True, mode='nearest')
    name = ''.join(names[n] for n in o)
    for s in STAGES:
        for i, j in ks:
            x0, y0 = (i - I[0]) * N, (J[-1] - j) * N
            q = k[y0:y0 + N, x0:x0 + N]
            r, c = np.nonzero(q.max(1) > .02)[0], np.nonzero(q.max(0) > .02)[0]
            if not len(r):
                continue
            t, l, e, g = r[0] // 2 * 2, c[0] // 2 * 2, min(N, r[-1] // 2 * 2 + 2), min(N, c[-1] // 2 * 2 + 2)
            rgb = pics[s][y0 + t:y0 + e, x0 + l:x0 + g]
            f = out / 'h' / f'{name}_{s}_{i}_{j}'
            Image.fromarray(np.dstack([rgb, q[t:e, l:g] * 255]).round().clip(0, 255).astype(np.uint8), 'RGBA').save(f.with_suffix('.webp'), quality=82, alpha_quality=80, method=6)
            hd = all_hides[s][(y0 + t) // 2:(y0 + e) // 2, (x0 + l) // 2:(x0 + g) // 2]
            Image.fromarray(np.dstack([hd, (q[t:e:2, l:g:2] > .4) * 255]).astype(np.uint8), 'LA').save(f.with_suffix('.png'), optimize=True)
            size += f.with_suffix('.webp').stat().st_size + f.with_suffix('.png').stat().st_size
            js['patches'].append(dict(of=list(o), stage=STAGES.index(s), square=[i, j], at=[int(l), int(t)], file=f.name))
# --- the map's own squares there: the finished ones; at the edge of them all they pass into those round them, as they were rendered before
FADE = 60                                                 # dots
edge = np.minimum.outer(np.minimum(np.arange(h * 2), np.arange(h * 2)[::-1]), np.full(w * 2, 1 << 20))
edge = np.minimum(edge, np.minimum(np.arange(w * 2), np.arange(w * 2)[::-1])[None])
k = smooth(0, FADE, edge.astype(np.float64))[..., None]
base = fin * k + now * (1 - k)
hd = np.repeat(np.repeat(hides(F), 2, 0), 2, 1)
for i, j in ks:
    x0, y0 = (i - I[0]) * N, (J[-1] - j) * N
    Image.fromarray(base[y0:y0 + N, x0:x0 + N].round().clip(0, 255).astype(np.uint8)).save(out / 's' / f'{i}_{j}.webp', quality=88, method=6)
    Image.fromarray(hd[y0:y0 + N, x0:x0 + N]).save(out / 's' / f'{i}_{j}.png', optimize=True)
(out / 'h' / 'houses.json').write_text(json.dumps(js))
print(len(names), 'houses,', len(owners), 'owners,', len(js['patches']), 'patches, %.0f KB a house' % (size / 1024 / len(names)))
