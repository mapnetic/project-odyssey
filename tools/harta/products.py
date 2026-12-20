"""The data of the products the Corporation's AI computes in the game from the Mother's radar (Adrian, 13 Dec 2026:
"from the menu we can compute, with the help of the corporation's AI, different outputs that then stay in the
game... roads, contours, railways"). The game draws them itself, as layers of their own over the radar; here only
what they are made of is prepared, for a map's area, into <data>/products/:

- roads_rails.json: the main roads (motorway, trunk, primary, secondary: what the radar resolves, DESIGN.md) and the
  railways, from Overture Maps' transportation (OpenStreetMap's): {made, rect, credit, lines: [{k, p}]}, k the
  class ('motorway' ... 'rail'), p the points as lon, lat, lon, lat ... (6 decimals: ~0.1 m).
- contours.json and contours.bin: the contours, every 50 m (every 250 m the major ones), from Copernicus DEM GLO-30
  (30 m; a surface model: smoothed over ~40 m so the forests' tops do not fray them), as segments (marching squares
  on its grid: no joining needed, the game draws them as one list of lines a level): the .bin holds float32 x1, y1,
  x2, y2 ... in the fixed grid's local metres (geo.ORIGIN), the .json its levels (z, major, the first segment, how
  many).
- water.json: the waters, from Overture Maps' water (OpenStreetMap's): {made, rect, credit, lines: [{k, p}],
  areas: [{r: [ring, ...]}]}, k 'river' (rivers, canals) or 'stream', the areas the lakes, reservoirs and the wide
  rivers' water (2000 m2 and more: what 10 m pixels resolve), their outer ring first, then the holes; points as in
  roads_rails.json.
- tiles/forest/v<FOREST_VERSION>/4km_8m/<id>.png: the forest, as the game's map shows the ground (the fixed grid's
  tiles, the same camera, each pixel the first ground its ray meets: the slopes hidden behind ridges hidden here
  too), 8 m a pixel, grey (255: tree cover), from ESA WorldCover 2021's tree cover (10 m), its edges softened.
- tiles/settlements/v<SETTLEMENTS_VERSION>/4km_8m/<id>.png: the built-up areas, laid as the forest's (grey, 255:
  built up), worked out from the buildings (their footprints' share of the ground round each place, over ~150 m:
  5% and more is a settlement, a farm alone is not).
- settlements.json: the towns, villages and hamlets' names (OpenStreetMap's, via Overture Maps' divisions):
  {made, rect, credit, places: [{c, n, pop, p: [lon, lat], z, hidden}]}, c the class (city, town, village, hamlet),
  z its ground (the radar's heights), hidden as the buildings'.
- buildings.bin and buildings.json: the buildings' outlines (their outer rings), from Overture Maps' buildings
  (OpenStreetMap's, and Microsoft's and others' found by machine learning where OSM has none): the .bin holds int32
  nb, np, then int32 the points of each building (nb), float32 its area in m2 (nb), float32 its ground's height
  (nb, the radar's heights), float32 hidden (nb: m the ground south of it rises over the Mother's look at it; over
  0 it is behind a ridge, not in the radar's picture), float32 x, y of every point (np) in the fixed grid's local
  metres; the .json what it is (made, rect, credit, counts).
"""
import json
import time
from pathlib import Path

import numpy as np

import geo
import sources

MINOR, MAJOR = 50.0, 250.0              # m between the contours, and between the major ones


def _grid(a):
    """a line's points (longitude, latitude) as the grid's local metres, x, y flat (tools/hide.py: no latitude or
    longitude in what the game reads)"""
    a = np.asarray(a, float)
    x, y = geo.Local(*geo.ORIGIN).xy(a[:, 1], a[:, 0])
    return [round(float(v), 1) for v in np.c_[x, y].ravel()]


def roads_rails(data: Path, rect, log=print) -> dict:
    s, w, n, e = rect
    ls = sources.lines(s, w, n, e, data / 'cache', log)
    out = []
    for kind, a in ls:
        k = kind.split(':')[-1]
        out.append(dict(k=k, p=_grid(a)))
    d = data / 'products'
    d.mkdir(parents=True, exist_ok=True)
    doc = dict(made=time.strftime('%Y-%m-%d %H:%M'), frame='grid', credit=sources.OVERTURE_CREDIT, lines=out)
    tmp = d / 'roads_rails.tmp.json'
    tmp.write_text(json.dumps(doc, separators=(',', ':')), encoding='utf-8')
    tmp.replace(d / 'roads_rails.json')
    kinds = {}
    for x in out:
        kinds[x['k']] = kinds.get(x['k'], 0) + 1
    return dict(ok=True, lines=len(out), kinds=kinds, file=str(d / 'roads_rails.json'))


def water(data: Path, rect, log=print) -> dict:
    s, w, n, e = rect
    ws = sources.water(s, w, n, e, data / 'cache', log)
    flat = _grid
    lines = [dict(k=k, p=flat(rs[0])) for k, rs in ws if k != 'area']
    areas = [dict(r=[flat(r) for r in rs]) for k, rs in ws if k == 'area']
    d = data / 'products'
    d.mkdir(parents=True, exist_ok=True)
    doc = dict(made=time.strftime('%Y-%m-%d %H:%M'), frame='grid', credit=sources.OVERTURE_CREDIT, lines=lines,
               areas=areas)
    tmp = d / 'water.tmp.json'
    tmp.write_text(json.dumps(doc, separators=(',', ':')), encoding='utf-8')
    tmp.replace(d / 'water.json')
    kinds = {}
    for x in lines:
        kinds[x['k']] = kinds.get(x['k'], 0) + 1
    return dict(ok=True, lines=len(lines), kinds=kinds, areas=len(areas))


FOREST_VERSION = 2                       # 2: the grain off on every column (1 had it on past the 400th)
FOREST_MPP = 8.0


def forest_dir(data: Path, tile_m=4000.0):
    return data / 'tiles' / 'forest' / f'v{FOREST_VERSION}' / f'{int(tile_m / 1000)}km_{FOREST_MPP:g}m'


def _forest_image(gd, gx0, gy0, nx, ny):
    import radar
    ix = np.arange(nx) + int(round(gx0 / radar.G))
    iy = np.arange(ny) + int(round(gy0 / radar.G))
    X, Y = np.meshgrid(ix * radar.G, iy * radar.G)
    la, lo = gd.loc.ll(X, Y)
    h = radar._blur(gd.heights(la, lo), 1)
    f = radar._blur((gd.classes(la, lo) == 10).astype(np.float32), 1)     # (WorldCover's 10: tree cover)
    return np.repeat(f[..., None], 3, axis=2), h


def _layer_tiles(data: Path, rect, tile_m, out: Path, image, what, log=print, again=False) -> dict:
    """a product's tiles over a map's area, laid by the radar's camera (only the missing ones made, or all again)"""
    import radar
    from PIL import Image
    g = geo.plan(rect, tile_m, 1.0, data / 'cache' / 'dem')
    out.mkdir(parents=True, exist_ok=True)
    todo = [(t['r'], t['c']) for t in g['tiles'] if again or not (out / f"{t['id']}.png").exists()]
    if todo:
        log(f'  {what}: {len(todo)} tiles to make')
        gd = radar.Ground(todo, tile_m, data / 'cache', log)
        for r, c in todo:
            a = radar.render(gd, r, c, tile_m, FOREST_MPP, image=image, grain=False)
            Image.fromarray(a[..., 0]).save(out / f'{geo.tile_id(r, c)}.png', optimize=True)
    return dict(ok=True, tiles=len(g['tiles']), made=len(todo), dir=str(out))


def forest(data: Path, rect, tile_m=4000.0, log=print) -> dict:
    """the forest's tiles over a map's area (only the missing ones are made)"""
    return _layer_tiles(data, rect, tile_m, forest_dir(data, tile_m), _forest_image, 'the forest', log)


SETTLEMENTS_VERSION = 2                  # (2: as the forest's)
BUILT_CELL = 20.0                       # m: the built-up share's raster
BUILT_R = 4                             # its cells round a place (a box, twice: ~150 m)
BUILT_AT = (0.035, 0.07)                # the share of the ground under buildings: from nothing to built up


def settlements_dir(data: Path, tile_m=4000.0):
    return data / 'tiles' / 'settlements' / f'v{SETTLEMENTS_VERSION}' / f'{int(tile_m / 1000)}km_{FOREST_MPP:g}m'


def _box(a, r):
    """the mean over a (2r+1) square round each cell (by cumulative sums), twice: a soft, wide blur"""
    for _ in range(2):
        for ax in (0, 1):
            p = np.pad(a, [(r + 1, r) if k == ax else (0, 0) for k in (0, 1)], mode='constant')
            c = np.cumsum(p, axis=ax)
            a = (np.take(c, range(2 * r + 1, c.shape[ax]), axis=ax) - np.take(c, range(0, c.shape[ax] - 2 * r - 1),
                                                                               axis=ax)) / (2 * r + 1)
    return a


def _built_share(data: Path, s, w, n, e, log=print):
    """the share of the ground under buildings round every place of a box (the grid's local metres): (grid, x0, y0),
    rows from the south, BUILT_CELL m a cell"""
    counts, ll = sources.buildings(s, w, n, e, data / 'cache', log)
    loc = geo.Local(*geo.ORIGIN)
    x, y = loc.xy(ll[:, 1], ll[:, 0])
    (x0, y0), (x1, y1) = loc.xy(s, w), loc.xy(n, e)
    nx, ny = int((x1 - x0) / BUILT_CELL) + 1, int((y1 - y0) / BUILT_CELL) + 1
    grid = np.zeros((ny, nx))
    if len(counts):
        first = np.concatenate([[0], np.cumsum(counts)[:-1]]).astype(np.int64)
        nxt = np.arange(len(x)) + 1
        nxt[first + counts - 1] = first
        area = np.abs(np.add.reduceat(x * y[nxt] - x[nxt] * y, first) / 2.0)
        cx, cy = np.add.reduceat(x, first) / counts, np.add.reduceat(y, first) / counts
        i = np.clip(((cy - y0) / BUILT_CELL).astype(int), 0, ny - 1)
        j = np.clip(((cx - x0) / BUILT_CELL).astype(int), 0, nx - 1)
        np.add.at(grid, (i, j), np.minimum(area, 5000.0))
    return _box(grid / BUILT_CELL ** 2, BUILT_R), float(x0), float(y0)


def settlements(data: Path, rect, tile_m=4000.0, log=print) -> dict:
    """the built-up areas' tiles and the places' names over a map's area"""
    s, w, n, e = rect
    S, W, N, E = s - 0.06, w - 0.02, n + 0.02, e + 0.02      # (south: what the camera sees past the area's edge)
    out = settlements_dir(data, tile_m)
    made = (out / 'made.json')
    want = dict(rect=[S, W, N, E], version=SETTLEMENTS_VERSION)
    again = not made.exists() or json.loads(made.read_text()) != want
    built = None

    def image(gd, gx0, gy0, nx, ny):
        import radar
        nonlocal built
        if built is None:
            built = _built_share(data, S, W, N, E, log)
        b, bx0, by0 = built
        ix = np.arange(nx) + int(round(gx0 / radar.G))
        iy = np.arange(ny) + int(round(gy0 / radar.G))
        X, Y = np.meshgrid(ix * radar.G, iy * radar.G)
        la, lo = gd.loc.ll(X, Y)
        h = radar._blur(gd.heights(la, lo), 1)
        fx = np.clip((X - bx0) / BUILT_CELL - 0.5, 0, b.shape[1] - 1.001)
        fy = np.clip((Y - by0) / BUILT_CELL - 0.5, 0, b.shape[0] - 1.001)
        j, i = fx.astype(int), fy.astype(int)
        u, v = fx - j, fy - i
        sh = ((b[i, j] * (1 - u) + b[i, j + 1] * u) * (1 - v) + (b[i + 1, j] * (1 - u) + b[i + 1, j + 1] * u) * v)
        m = np.clip((sh - BUILT_AT[0]) / (BUILT_AT[1] - BUILT_AT[0]), 0, 1).astype(np.float32)
        return np.repeat(m[..., None], 3, axis=2), h
    t = _layer_tiles(data, rect, tile_m, out, image, 'the settlements', log, again)
    made.write_text(json.dumps(want))
    ps = sources.places(s, w, n, e, data / 'cache', log)
    loc = geo.Local(*geo.ORIGIN)
    places = []
    if ps:
        hts = _Heights(S, W, N, E, data / 'cache', log)
        lon = np.asarray([p[3] for p in ps])
        lat = np.asarray([p[4] for p in ps])
        x, y = loc.xy(lat, lon)
        z = hts(lat, lon).astype(np.float64)
        hid = _hidden(loc, hts, np.asarray(x, float), np.asarray(y, float), z)
        gx, gy = geo.Local(*geo.ORIGIN).xy(lat, lon)
        for p, zz, hh, xx, yy in zip(ps, z, hid, gx, gy):
            places.append(dict(c=p[0], n='', pop=p[2], p=[round(float(xx), 1), round(float(yy), 1)], z=round(float(zz), 1),   # (unnamed: Adrian,
                               hidden=round(float(hh), 1)))     # 20 Dec 2026, where it happens a mystery)
    d = data / 'products'
    d.mkdir(parents=True, exist_ok=True)
    doc = dict(made=time.strftime('%Y-%m-%d %H:%M'), frame='grid', credit=sources.OVERTURE_CREDIT, places=places)
    (d / 'settlements.json').write_text(json.dumps(doc, ensure_ascii=False), encoding='utf-8')
    kinds = {}
    for p in places:
        kinds[p['c']] = kinds.get(p['c'], 0) + 1
    return dict(ok=True, tiles=t['tiles'], made=t['made'], places=len(places), kinds=kinds)


class _Heights:
    """the radar's heights (as radar.Ground's: GLO-30, the sea where it has none) over a box of degrees"""

    def __init__(self, s, w, n, e, cache: Path, log=print):
        import radar
        self.rel = geo.Relief(cache / 'dem', s, w, n, e, z=radar.DEM_Z)
        self.dem = sources.dem(s, w, n, e, cache, log)

    def __call__(self, lat, lon):
        import radar
        h = self.rel.at(lat, lon).astype(np.float32)
        if self.dem is not None:
            g = radar._bilinear(self.dem, lat, lon)[..., 0]
            ok = np.isfinite(g)
            h[ok] = g[ok]
        return h


def _hidden(loc, hts, x, y, z, step=20.0):
    """how far (m, along the picture's up) the ground south of each place rises over the Mother's look at it, from
    the south, geo.PITCH down: more than 0 and the place is behind a ridge, not in the radar's picture"""
    p = np.radians(geo.PITCH)
    sp, cp = np.sin(p), np.cos(p)
    reach = float(np.max((geo.Z_HI - np.minimum(z, geo.Z_HI)) * cp / sp)) if len(z) else 0.0
    out = np.full(len(x), -np.inf, np.float32)
    ds = np.arange(step, reach + step, step)
    for a in range(0, len(x), 4000):
        xs, ys, zs = x[a:a + 4000], y[a:a + 4000], z[a:a + 4000]
        Y = ys[:, None] - ds[None, :]
        la, lo = loc.ll(np.broadcast_to(xs[:, None], Y.shape), Y)
        g = hts(la, lo)
        out[a:a + 4000] = np.max((g - zs[:, None]) * cp - ds[None, :] * sp, axis=1)
    return out


def buildings(data: Path, rect, log=print) -> dict:
    s, w, n, e = rect
    counts, ll = sources.buildings(s, w, n, e, data / 'cache', log)
    loc = geo.Local(*geo.ORIGIN)
    x, y = loc.xy(ll[:, 1], ll[:, 0])
    xy = np.stack([x, y], 1)
    nb = len(counts)
    first = np.concatenate([[0], np.cumsum(counts)[:-1]]).astype(np.int64) if nb else np.zeros(0, np.int64)
    nxt = np.arange(len(xy)) + 1                      # (each point's next one, round its own ring)
    if nb:
        nxt[first + counts - 1] = first
    cross = xy[:, 0] * xy[nxt, 1] - xy[nxt, 0] * xy[:, 1]
    area = np.abs(np.add.reduceat(cross, first) / 2.0) if nb else np.zeros(0)
    cx = np.add.reduceat(xy[:, 0], first) / counts if nb else np.zeros(0)
    cy = np.add.reduceat(xy[:, 1], first) / counts if nb else np.zeros(0)
    log(f'  the buildings: {nb}, their ground and whether the radar sees them...')
    hts = _Heights(s - 0.05, w - 0.01, n + 0.01, e + 0.01, data / 'cache', log)   # (south: the ridges in front)
    if nb:
        la, lo = loc.ll(cx, cy)
        z = hts(la, lo).astype(np.float64)
        hid = _hidden(loc, hts, cx, cy, z)
    else:
        z = hid = np.zeros(0)
    d = data / 'products'
    d.mkdir(parents=True, exist_ok=True)
    head = np.asarray([nb, len(xy)], '<i4')
    blob = (head.tobytes() + counts.astype('<i4').tobytes() + area.astype('<f4').tobytes() + z.astype('<f4').tobytes()
            + hid.astype('<f4').tobytes() + xy.astype('<f4').tobytes())
    (d / 'buildings.tmp.bin').write_bytes(blob)
    (d / 'buildings.tmp.bin').replace(d / 'buildings.bin')
    doc = dict(made=time.strftime('%Y-%m-%d %H:%M'), frame='grid', credit=sources.BUILDINGS_CREDIT, pitch=geo.PITCH, buildings=int(nb), points=int(len(xy)),
               hidden=int((hid > 0).sum()),
               note='buildings.bin: int32 nb, np; then for each building int32 its points, float32 its area (m2), '
                    'float32 its ground (m), float32 hidden (m: over 0, behind a ridge from the radar); then '
                    'float32 x, y of every point (np), the grid\'s local metres')
    (d / 'buildings.json').write_text(json.dumps(doc), encoding='utf-8')
    return dict(ok=True, buildings=int(nb), hidden=int((hid > 0).sum()), mb=round(len(blob) / 1e6, 1))


def _blur(a, n):
    for _ in range(n):
        p = np.pad(a, 1, mode='edge')
        a = (p[:-2, :-2] + p[:-2, 1:-1] + p[:-2, 2:] + p[1:-1, :-2] + p[1:-1, 1:-1] + p[1:-1, 2:] + p[2:, :-2]
             + p[2:, 1:-1] + p[2:, 2:]) / 9.0
    return a


def iso_segments(h, L):
    """the segments where a grid's values cross L (marching squares, the saddles by the cell's mean): (n, 4) array of
    i1, j1, i2, j2 (rows, columns; fractional)"""
    a, b, c, d = h[:-1, :-1], h[:-1, 1:], h[1:, 1:], h[1:, :-1]     # a cell's corners: (i, j), (i, j+1), (i+1, j+1), (i+1, j)
    ok = ~(np.isnan(a) | np.isnan(b) | np.isnan(c) | np.isnan(d))
    A, B, C, D = a > L, b > L, c > L, d > L
    ii, jj = np.mgrid[0:a.shape[0], 0:a.shape[1]].astype(np.float32)

    def t(p, q):
        with np.errstate(divide='ignore', invalid='ignore'):
            return np.clip(np.where(q != p, (L - p) / (q - p), 0.5), 0, 1)
    # the four edges' crossings: top (a-b), right (b-c), bottom (d-c), left (a-d), each a point (i, j)
    E = [(ii, jj + t(a, b)), (ii + t(b, c), jj + 1), (ii + 1, jj + t(d, c)), (ii + t(a, d), jj)]
    X = [A != B, B != C, D != C, A != D]
    n = X[0].astype(np.int8) + X[1] + X[2] + X[3]
    out = []
    two = ok & (n == 2)
    if two.any():                       # one segment: between its two crossed edges
        first = np.full(a.shape, -1, np.int8)
        second = np.full(a.shape, -1, np.int8)
        for k in range(4):
            m = two & X[k]
            second[m & (first >= 0)] = k
            first[m & (first < 0)] = k
        sel = np.nonzero(two)
        f, s_ = first[sel], second[sel]
        P = np.stack([np.stack([E[k][0][sel], E[k][1][sel]], 1) for k in range(4)], 0)   # (4, n, 2)
        idx = np.arange(len(f))
        out.append(np.concatenate([P[f, idx], P[s_, idx]], 1))
    four = ok & (n == 4)
    if four.any():                      # a saddle: two segments, as the cell's mean says
        sel = np.nonzero(four)
        mid = ((a + b + c + d) / 4.0)[sel] > L
        ac = A[sel]                     # a and c over L (else b and d)
        cut_bd = mid == ac              # the high corners joined across the middle: b's and d's corners cut off
        P = [np.stack([E[k][0][sel], E[k][1][sel]], 1) for k in range(4)]
        s1 = np.where(cut_bd[:, None], np.concatenate([P[0], P[1]], 1), np.concatenate([P[0], P[3]], 1))
        s2 = np.where(cut_bd[:, None], np.concatenate([P[3], P[2]], 1), np.concatenate([P[1], P[2]], 1))
        out += [s1, s2]
    return np.concatenate(out, 0) if out else np.zeros((0, 4), np.float32)


def contours(data: Path, rect, log=print) -> dict:
    s, w, n, e = rect
    r = sources.dem(s - 0.01, w - 0.01, n + 0.01, e + 0.01, data / 'cache', log)
    if r is None:
        return dict(error='no relief over this area')
    h, (lon0, lat0), (dx, dy) = r
    h = _blur(np.where(np.isnan(h), np.nanmean(h), h).astype(np.float64), 3)   # (~40 m: the canopy's fraying gone)
    loc = geo.Local(*geo.ORIGIN)
    x0, y0 = loc.xy(lat0, lon0)
    kx, ky = dx * loc.kx, dy * loc.ky   # m a column (east), a row (south)
    lo, hi = np.floor(np.nanmin(h) / MINOR) * MINOR + MINOR, np.nanmax(h)
    levels, chunks, at = [], [], 0
    z = lo
    while z < hi:
        sg = iso_segments(h, z)
        if len(sg):
            xy = np.empty_like(sg, dtype=np.float32)
            xy[:, 0] = float(x0) + sg[:, 1] * kx
            xy[:, 1] = float(y0) - sg[:, 0] * ky
            xy[:, 2] = float(x0) + sg[:, 3] * kx
            xy[:, 3] = float(y0) - sg[:, 2] * ky
            chunks.append(xy)
            levels.append(dict(z=float(z), major=bool(z % MAJOR == 0), start=at, count=len(sg)))
            at += len(sg)
        z += MINOR
    d = data / 'products'
    d.mkdir(parents=True, exist_ok=True)
    allxy = np.concatenate(chunks, 0).astype('<f4') if chunks else np.zeros((0, 4), '<f4')
    (d / 'contours.tmp.bin').write_bytes(allxy.tobytes())
    (d / 'contours.tmp.bin').replace(d / 'contours.bin')
    doc = dict(made=time.strftime('%Y-%m-%d %H:%M'), frame='grid', credit=sources.DEM_CREDIT, minor=MINOR, major=MAJOR, segments=at, levels=levels,
               note='contours.bin: float32 x1, y1, x2, y2 per segment, the grid\'s local metres')
    (d / 'contours.json').write_text(json.dumps(doc), encoding='utf-8')
    return dict(ok=True, levels=len(levels), segments=at, mb=round(allxy.nbytes / 1e6, 1))


if __name__ == '__main__':              # python products.py <data> [roads|contours|water|forest|buildings] [s w n e]
    import sys
    data = Path(sys.argv[1])
    what = sys.argv[2] if len(sys.argv) > 2 else 'roads'
    rect = [float(v) for v in sys.argv[3:7]] if len(sys.argv) >= 7 else [45.36, 25.10, 45.70, 25.72]
    print(dict(roads=roads_rails, contours=contours, water=water, forest=forest, buildings=buildings,
               settlements=settlements)[what](data, rect))
