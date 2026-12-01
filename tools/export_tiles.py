# A block of the game's map tiles from painted-map's tile projects (map3d/diorama/tile.py): for each tile its ground's
# data (what the team walks on, the heights, the old map's places and the state of their buildings) and, where it
# was rendered, its orbital photo. The game shows a tile's photo only once it has been "rendered" in the game.
#   python tools/export_tiles.py <painted-map folder> <name> <i0> <j0> <i1> <j1> <start i> <start j> [width]
#   e.g. python tools/export_tiles.py ../painted-map arad-tiles -143 11 -141 13 -142 12 960
# Writes game/data/<name>/: tileset.js (window.TILESET: the grid's geometry, the tiles, the landing in the start tile),
# t_<i>_<j>.js (window.TILE_DATA['<i>_<j>']: the walking grid of the tile's ground square, WALK_M cells, cost as a
# byte (0: no way through); the heights at VIEW_M nodes; the places) and p_<i>_<j>.jpg (the photo, when rendered).
# The tiles' geometry (tile.py): one origin for the country, one orthographic camera looking north PITCH degrees down;
# a place (x, y, z) shows on the mosaic at X = x / S * W, Y = -(y sin + z cos) / (S sin) * H, tile (i, j)'s photo at
# (i W, -(j + 1) H). Ground square (i, j): x in [i S, (i+1) S], y in [j S, (j+1) S].
import json
import math
import os
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from export_area import (GROUND_COST, ROAD_COST, OVERGROWN, WILD_KINDS, SLOPE_DEG, COST_SCALE, CONCRETE_M2,  # noqa
                         PLACE_M, ZONE_M, LANDING_FAR, STATES, CREDIT, b64, osm_places)

WALK_M, VIEW_M = 5.0, 10.0
LOCALITIES = ('city', 'town', 'village', 'hamlet', 'suburb', 'quarter', 'neighbourhood')
KINDS = dict(open=0, road=1, water=2, building=3, forest=4, scrub=5, rock=6)   # the old map's kinds (map.js OLD_MAP)


def tile_name(i, j):
    return 'tile_' + '_'.join(('m%d' % -k) if k < 0 else str(k) for k in (i, j))


def osm_localities(pdir, loc, box):
    """The old map's names in the box: OSM's place nodes (towns, villages, quarters): (name, kind, x, y)."""
    out, seen = [], set()
    for f in sorted((pdir / 'osm').glob('api_*.json')):
        for e in json.loads(f.read_text(encoding='utf-8')).get('elements', []):
            tg = e.get('tags') or {}
            if e['type'] != 'node' or tg.get('place') not in LOCALITIES or not tg.get('name') or e['id'] in seen:
                continue
            seen.add(e['id'])
            x, y = (float(v) for v in loc.xy(e['lat'], e['lon']))
            if box[0] <= x < box[2] and box[1] <= y < box[3]:
                out.append(dict(name=tg['name'], kind=tg['place'], x=round(x, 1), y=round(y, 1)))
    return out


def main():
    if len(sys.argv) < 9:
        raise SystemExit('python tools/export_tiles.py <painted-map> <name> <i0> <j0> <i1> <j1> <start i> <start j> [width]')
    eng, name = Path(sys.argv[1]).resolve(), sys.argv[2]
    i0, j0, i1, j1, si, sj = (int(v) for v in sys.argv[3:9])
    W = int(sys.argv[9]) if len(sys.argv) > 9 else 960
    for p in ('engine', 'map3d', 'map3d/diorama'):
        sys.path.insert(0, str(eng / p))
    import panorama as pa
    import rules
    import roads
    import landcover as lc
    from PIL import Image
    from scipy import ndimage as ndi
    from scipy.spatial import cKDTree
    out = Path(__file__).resolve().parents[1] / 'game' / 'data' / name
    out.mkdir(parents=True, exist_ok=True)
    meta, tiles, all_places = None, [], []
    names = {v: k for k, v in rules.V.items()}
    for j in range(j0, j1 + 1):
        for i in range(i0, i1 + 1):
            pdir = eng / 'projects' / tile_name(i, j)
            if not (pdir / 'tile.json').exists() or not (pdir / 'vegetation.npz').exists():
                print(f'  ({tile_name(i, j)}: not prepared, left out)')
                continue
            tj = json.loads((pdir / 'tile.json').read_text())
            S, pitch, years = float(tj['tile_m']), float(tj['pitch']), float(tj['years'])
            if meta is None:
                os.environ['DIORAMA_DECAY_YEARS'] = '%g' % years
                import decay
                import village
                meta = dict(origin=tj['origin'], S=S, pitch=pitch, years=years, W=W, H=int(round(W * math.sin(math.radians(pitch)))))
            area, loc, relief = pa.load_relief(pdir)
            x0, y0, x1, y1 = i * S, j * S, (i + 1) * S, (j + 1) * S
            n = int(round(S / WALK_M))
            X, Y = np.meshgrid(x0 + (np.arange(n) + 0.5) * WALK_M, y1 - (np.arange(n) + 0.5) * WALK_M)
            # the ground's kind (the wild ground a meadow), the slope, the rivers, the roads, the buildings
            veg = pa.Layer(pdir / 'vegetation.npz')
            cls = veg.sample(X.ravel(), Y.ravel(), rules.V['meadow']).reshape(n, n).astype(int)
            cost = np.full((n, n), 1.6)
            for v, k in names.items():
                cost[cls == v] = GROUND_COST.get('meadow' if years >= 3 and k in WILD_KINDS else k, 1.6)
            hgt = relief.h(X.ravel(), Y.ravel()).reshape(n, n)
            gy, gx = np.gradient(hgt, WALK_M)
            slope = np.degrees(np.arctan(np.hypot(gx, gy)))
            cost = np.where(slope > SLOPE_DEG[1], 0.0, cost * (1 + (slope / SLOPE_DEG[0]) ** 2))
            # the old map's kind of each cell, for the game's 2D old map (KINDS)
            okind = np.zeros((n, n), np.uint8)
            okind[np.isin(cls, [rules.V[k] for k in ('beech', 'sessile oak', 'fir', 'spruce', 'alder, willow')])] = KINDS['forest']
            okind[np.isin(cls, [rules.V[k] for k in ('shrubs', 'wetland', 'dwarf pine')])] = KINDS['scrub']
            okind[np.isin(cls, [rules.V[k] for k in ('rock wall', 'scree')]) | (slope > SLOPE_DEG[1])] = KINDS['rock']
            okind[cls == rules.V['water']] = KINDS['water']

            def cells(q):
                c = ((q[:, 0] - x0) / WALK_M).astype(int)
                r = ((y1 - q[:, 1]) / WALK_M).astype(int)
                ok = (r >= 0) & (r < n) & (c >= 0) & (c < n)
                return r[ok], c[ok]

            def along(m, step):
                m = np.asarray(m, np.float64)
                seg = np.hypot(*np.diff(m, axis=0).T)
                s = np.concatenate([[0], np.cumsum(seg)])
                t = np.arange(0, s[-1] + 1e-6, step)
                return np.c_[np.interp(t, s, m[:, 0]), np.interp(t, s, m[:, 1])]
            wet = np.zeros((n, n), bool)
            for kind, w_, m, *_ in lc.load_lines(pdir / 'lines.npz') if (pdir / 'lines.npz').exists() else []:
                if kind not in ('river', 'canal', 'stream') or len(m) < 2:
                    continue
                one = np.zeros((n, n), bool)
                one[cells(along(m, WALK_M / 2))] = True
                rr = int(round(w_ / 2 / WALK_M))
                wet |= ndi.binary_dilation(one, iterations=rr) if rr > 0 and one.any() else one
            cost[wet] = 0.0
            okind[wet] = KINDS['water']
            net, _ = roads.network(pdir, loc, (x0 - 200, y0 - 200, x1 + 200, y1 + 200), pdir / 'lines.npz')
            if net is not None:
                road = np.zeros((n, n))
                off = net['link_off']
                for li in range(len(net['link_cls'])):
                    cl = roads.CLASSES[int(net['link_cls'][li])]
                    c_ = ROAD_COST[cl] * (OVERGROWN[1] if years >= OVERGROWN[0] and cl != 'main asphalt' else 1.0)
                    r, c = cells(along(net['pts'][off[li]:off[li + 1]], WALK_M / 2))
                    cur = road[r, c]
                    road[r, c] = np.where((cur == 0) | (cur > c_), c_, cur)
                on = road > 0
                cost[on] = road[on] * np.maximum(1.0, 1 + (np.minimum(slope[on], 30) / 25.0) ** 2)
                okind[on] = KINDS['road']
            # the buildings: the render's own (their parts, their roofs' state as rendered), then the project's others
            # (a square of their area, their state by decay.py's rule from where they stand)
            hb, dec = [], []
            seen = set()
            if (pdir / 'diorama' / 'scene.npz').exists():
                z = np.load(pdir / 'diorama' / 'scene.npz')
                hb = list(z['house'].astype(np.float64))
                dec = list(z['house_decay']) if 'house_decay' in z.files else [0] * len(hb)
                if 'house_anchor' in z.files:
                    seen = {(round(float(a), 1), round(float(b), 1)) for a, b in z['house_anchor']}
            bz = np.load(pdir / 'buildings.npz')
            for bx, by, ba, bg in zip(bz['x'], bz['y'], bz['area'], bz['ang']):
                if (round(float(bx), 1), round(float(by), 1)) in seen or not (x0 - 50 <= bx <= x1 + 50 and y0 - 50 <= by <= y1 + 50):
                    continue
                sd = math.sqrt(max(float(ba), 9.0))
                hb.append(np.array([bx, by, sd, sd, 0, 0, bg, 0], np.float64))
                dec.append(decay.roof_state(village.rand(float(bx), float(by), decay.SALT_ROOF), float(ba) >= CONCRETE_M2))
            hb, dec = np.array(hb, np.float64).reshape(-1, 8), np.array(dec, np.uint8)
            for (bx, by, L, B, _, _, a, _) in hb:
                ca, sa = math.cos(a), math.sin(a)
                rad = math.hypot(L, B) / 2
                c0, c1 = max(int((bx - rad - x0) / WALK_M), 0), min(int((bx + rad - x0) / WALK_M) + 1, n)
                r0, r1 = max(int((y1 - by - rad) / WALK_M), 0), min(int((y1 - by + rad) / WALK_M) + 1, n)
                if c0 >= c1 or r0 >= r1:
                    continue
                dx, dy = X[r0:r1, c0:c1] - bx, Y[r0:r1, c0:c1] - by
                inside = (np.abs(dx * ca + dy * sa) < L / 2 - 0.5) & (np.abs(-dx * sa + dy * ca) < B / 2 - 0.5)
                cost[r0:r1, c0:c1][inside] = 0.0
                okind[r0:r1, c0:c1][inside] = KINDS['building']
            code = np.where(cost > 0, np.clip(np.round(cost * COST_SCALE), 1, 255), 0).astype(np.uint8)
            m = int(round(S / VIEW_M)) + 1
            HX, HY = np.meshgrid(x0 + np.arange(m) * VIEW_M, y1 - np.arange(m) * VIEW_M)
            hv = np.round(relief.h(HX.ravel(), HY.ravel()).reshape(m, m)).astype(np.int16)
            # the old map's places in the square, each with the state of the building it stood in
            tree = cKDTree(hb[:, :2]) if len(hb) else None
            places = []
            for kind, what, nm, px, py in osm_places(pdir, loc, (x0, y0, x1, y1)):
                st = 'open ground'
                if tree is not None:
                    best, bk = np.inf, -1
                    for k_ in np.atleast_1d(tree.query([px, py], k=min(8, len(hb)))[1]):
                        bx, by, L, B, _, _, a, _ = hb[k_]
                        u = (px - bx) * math.cos(a) + (py - by) * math.sin(a)
                        v = -(px - bx) * math.sin(a) + (py - by) * math.cos(a)
                        e = math.hypot(max(abs(u) - L / 2, 0.0), max(abs(v) - B / 2, 0.0))
                        if e < best:
                            best, bk = e, k_
                    if best <= (ZONE_M if what == 'industrial' else PLACE_M):
                        st = STATES[int(dec[bk])]
                places.append(dict(kind=kind, what=what, name=nm, x=round(px, 1), y=round(py, 1), state=st))
            all_places += [(p['x'], p['y'], p['kind']) for p in places]
            key = f'{i}_{j}'
            doc = dict(i=i, j=j, walk=dict(n=n, cell=WALK_M, scale=COST_SCALE, cost=b64(code), kind=b64(okind)),
                       h=dict(n=m, cell=VIEW_M, h=b64(hv)), places=places,
                       names=osm_localities(pdir, loc, (x0, y0, x1, y1)))
            (out / f't_{key}.js').write_text(f"window.TILE_DATA = window.TILE_DATA || {{}}; window.TILE_DATA['{key}'] = "
                                            + json.dumps(doc, ensure_ascii=False, separators=(',', ':')) + ';\n',
                                            encoding='utf-8')
            ph = pdir / f'diorama_{W}px.png'
            photo = ph.exists() and Image.open(ph).size == (W, meta['H'])
            if photo:
                Image.open(ph).convert('RGB').save(out / f'p_{key}.jpg', quality=88)
            tiles.append(dict(i=i, j=j, photo=photo, cells=dict(code=code, X=X, Y=Y)))
            print(f'  {tile_name(i, j)}: {len(places)} places, {100 * (code == 0).mean():.0f}% no way through, '
                  f'{"photo" if photo else "no photo yet"}')
    if meta is None:
        raise SystemExit('no tile of that block is prepared')
    # the landing: open, gentle ground in the start tile, at least LANDING_FAR from every medical place (else the
    # farthest it can be), the nearest to the tile's middle
    st = next((t for t in tiles if (t['i'], t['j']) == (si, sj)), None)
    if st is None:
        raise SystemExit('the start tile is not in the block')
    c, X, Y = st['cells']['code'], st['cells']['X'], st['cells']['Y']
    good = (c > 0) & (c <= round(2.0 * COST_SCALE))
    good &= ndi.binary_erosion(good, iterations=3)
    med = np.array([(x, y) for x, y, k in all_places if k == 'medical'])
    if len(med) and good.any():
        dm = cKDTree(med).query(np.c_[X.ravel(), Y.ravel()])[0].reshape(X.shape)
        good &= dm >= min(LANDING_FAR, 0.8 * float(dm[good].max()))
    S = meta['S']
    d2 = np.where(good, (X - (si + 0.5) * S) ** 2 + (Y - (sj + 0.5) * S) ** 2, np.inf)
    r, k = np.unravel_index(int(np.argmin(d2)), d2.shape)
    meta.update(kinds=KINDS, name=name, credit=CREDIT, start=[si, sj], landing=dict(x=round(float(X[r, k]), 1), y=round(float(Y[r, k]), 1)),
                tiles=[dict(i=t['i'], j=t['j'], photo=t['photo']) for t in tiles])
    (out / 'tileset.js').write_text('window.TILESET = ' + json.dumps(meta, separators=(',', ':')) + ';\n', encoding='utf-8')
    print(f'{name}: {len(tiles)} tiles ({sum(t["photo"] for t in tiles)} with a photo), {len(all_places)} places, '
          f'landing at {meta["landing"]} in tile {si}, {sj} -> {out}')


if __name__ == '__main__':
    main()
