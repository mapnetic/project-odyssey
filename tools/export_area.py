# One area of the game from a painted-map project: the orbital photo (the project's decayed diorama render) and what
# the coordinator's tools and the team's walking need, in the game's own files.
#   python tools/export_area.py <painted-map folder> <project> <area name> [width] [years]
#   e.g. python tools/export_area.py ../painted-map decay_near cluj-west 1920 30
# Reads the project's diorama render of that width (diorama_<W>px.png, its scene.npz and editor json: render it
# first with DIORAMA_DECAY_YEARS = years) and writes game/data/<area>/:
#   map.jpg   the orbital photo;
#   area.js   window.AREA = {...}: the photo's size; the world grid (metres, x east, y north, the project's local
#             projection) with the walking cost of each WALK_M cell (0: no way through: water, a building, a cliff),
#             the real height and the photo's pixel of each VIEW_M cell (world -> photo; the game inverts it for a
#             click); the places from the old map (OSM: pharmacies, hospitals, hardware, industry, fuel, food, water)
#             with the state of the building they stood in (intact, damaged, collapsed); the landing point.
# Everything in metres and pixels; the game needs nothing else from the engine.
import base64
import json
import math
import sys
from pathlib import Path

import numpy as np

WALK_M = 5.0                  # m: the walking grid's cells
VIEW_M = 10.0                 # m: the world -> photo grid's cells
# the walking cost of each kind of ground (1 = a good road; the slope's factor on top), from the engine's classes
GROUND_COST = {'none': 1.6, 'meadow': 1.6, 'alpine meadow': 1.8, 'farmland': 1.6, 'orchard, vineyard': 1.8,
               'settlement': 1.5, 'wetland': 3.5, 'shrubs': 3.0, 'sessile oak': 2.4, 'beech': 2.4, 'fir': 2.6,
               'spruce': 2.6, 'alder, willow': 2.8, 'dwarf pine': 5.0, 'scree': 4.0, 'rock wall': 0.0, 'water': 0.0}
ROAD_COST = {'main asphalt': 1.0, 'local asphalt': 1.0, 'cobbled': 1.05, 'gravel road': 1.1, 'dirt track': 1.2,
             'paved walk': 1.05, 'steps': 1.4, 'footpath': 1.3}
OVERGROWN = (20.0, 1.3)       # years: from this many, the local roads (all but the main) cost this much more
WILD_KINDS = ('farmland', 'orchard, vineyard', 'settlement')   # meadow after 3 years (painted-map's decay.py)
SLOPE_DEG = (15.0, 40.0)      # the slope's factor 1 + (slope / a)^2; steeper than b no way through
COST_SCALE = 20.0             # the cost stored as a byte: cost x this (1..255)
CONCRETE_M2 = 600.0           # a building beyond the picture this large or larger: a concrete block (decay's times x2)
PLACE_M, ZONE_M = 12.0, 40.0  # m: a place in the building whose footprint's edge is this near (an industrial zone's)
LANDING_FAR = 600.0           # m: the landing at least this far from every medical place
# the old map's places: kind -> OSM tags (key, values)
PLACES = {
    'medical': [('amenity', ('pharmacy', 'hospital', 'clinic', 'doctors', 'dentist')), ('healthcare', None)],
    'tools': [('shop', ('hardware', 'doityourself', 'car_repair', 'car_parts', 'trade')), ('craft', None),
              ('man_made', ('works',)), ('landuse', ('industrial',))],
    'fuel': [('amenity', ('fuel',))],
    'food': [('shop', ('supermarket', 'convenience', 'greengrocer', 'bakery', 'butcher', 'general'))],
    'water': [('amenity', ('drinking_water', 'water_point')), ('man_made', ('water_tower', 'water_well')),
              ('natural', ('spring',))],
}
STATES = ('intact', 'damaged', 'collapsed')
CREDIT = ('Map data © OpenStreetMap contributors (ODbL); relief and colours: contains modified Copernicus data; '
          'canopy height © Meta and World Resources Institute (CC BY 4.0)')


def b64(a):
    return base64.b64encode(np.ascontiguousarray(a).tobytes()).decode('ascii')


def osm_places(pdir, loc, box):
    """The old map's places in the box: (kind, what, name, x, y) from the project's cached OSM answers (osm/api_*)."""
    nodes, ways = {}, {}
    for f in sorted((pdir / 'osm').glob('api_*.json')):
        for e in json.loads(f.read_text(encoding='utf-8')).get('elements', []):
            if e['type'] == 'node':
                nodes[e['id']] = e
            elif e['type'] == 'way':
                ways[e['id']] = e
    out = []

    def kind_of(tags):
        for kind, rules in PLACES.items():
            for key, vals in rules:
                v = tags.get(key)
                if v is not None and (vals is None or v in vals):
                    return kind, v
        return None, None
    for e in list(nodes.values()) + list(ways.values()):
        tags = e.get('tags') or {}
        kind, what = kind_of(tags)
        if kind is None:
            continue
        if e['type'] == 'node':
            lat, lon = e['lat'], e['lon']
        else:
            pts = [nodes[n] for n in e.get('nodes', []) if n in nodes]
            if not pts:
                continue
            lat, lon = np.mean([p['lat'] for p in pts]), np.mean([p['lon'] for p in pts])
        x, y = (float(v) for v in loc.xy(lat, lon))
        if box[0] <= x <= box[2] and box[1] <= y <= box[3]:
            out.append((kind, what, tags.get('name') or tags.get('operator') or '', x, y))
    return out


def main():
    if len(sys.argv) < 4:
        raise SystemExit('python tools/export_area.py <painted-map folder> <project> <area name> [width] [years]')
    eng, project, name = Path(sys.argv[1]).resolve(), sys.argv[2], sys.argv[3]
    W = int(sys.argv[4]) if len(sys.argv) > 4 else 1920
    years = float(sys.argv[5]) if len(sys.argv) > 5 else 30.0
    for p in ('engine', 'map3d', 'map3d/diorama'):
        sys.path.insert(0, str(eng / p))
    import panorama as pa
    import rules
    import roads
    import live
    from PIL import Image
    from scipy import ndimage as ndi
    pdir = eng / 'projects' / project
    z = np.load(pdir / 'diorama' / 'scene.npz')
    if int(z['out_w']) != W:
        raise SystemExit(f'the scene was made for {int(z["out_w"])} px, not {W}: render the diorama at {W} px again')
    ed = json.loads((pdir / f'diorama_editor_{W}px.json').read_text(encoding='utf-8'))
    cam = live.camera(z, W, float(ed['data']['settings']['tan_half']))
    H = cam['H']
    area = json.loads((pdir / 'area.json').read_text(encoding='utf-8'))
    loc = pa.Local(*area['origin'])
    _, _, relief = pa.load_relief(pdir)
    box = tuple(float(z[k]) for k in ('x0', 'y0', 'x1', 'y1'))
    cx, cy = float(z['cx']), float(z['cy'])
    out = Path(__file__).resolve().parents[1] / 'game' / 'data' / name
    out.mkdir(parents=True, exist_ok=True)

    # the orbital photo
    Image.open(pdir / f'diorama_{W}px.png').convert('RGB').save(out / 'map.jpg', quality=88)

    # the walking grid: the ground's kind (the vegetation map, the wild ground a meadow), the slope, the water, the
    # roads (over the water: bridges, fords), the buildings
    nx, ny = int(math.ceil((box[2] - box[0]) / WALK_M)), int(math.ceil((box[3] - box[1]) / WALK_M))
    X, Y = np.meshgrid(box[0] + (np.arange(nx) + 0.5) * WALK_M, box[3] - (np.arange(ny) + 0.5) * WALK_M)
    veg = pa.Layer(pdir / 'vegetation.npz')
    cls = veg.sample(X.ravel(), Y.ravel(), rules.V['meadow']).reshape(ny, nx).astype(int)
    names = {v: k for k, v in rules.V.items()}
    cost = np.full((ny, nx), 1.6)
    for v, k in names.items():
        k2 = 'meadow' if years >= 3 and k in WILD_KINDS else k
        cost[cls == v] = GROUND_COST.get(k2, 1.6)
    hgt = relief.h(X.ravel(), Y.ravel()).reshape(ny, nx)
    gy, gx = np.gradient(hgt, WALK_M)
    slope = np.degrees(np.arctan(np.hypot(gx, gy)))
    cost = np.where(slope > SLOPE_DEG[1], 0.0, cost * (1 + (slope / SLOPE_DEG[0]) ** 2))
    if (pdir / 'lines.npz').exists():          # the rivers and streams at their width
        import landcover as lc
        wet = np.zeros((ny, nx), bool)
        for kind, w_, m, *_ in lc.load_lines(pdir / 'lines.npz'):
            if kind not in ('river', 'canal', 'stream') or len(m) < 2:
                continue
            q = live.resample(np.asarray(m, np.float64), WALK_M / 2)
            j = ((q[:, 0] - box[0]) / WALK_M).astype(int)
            i = ((box[3] - q[:, 1]) / WALK_M).astype(int)
            ok = (i >= 0) & (i < ny) & (j >= 0) & (j < nx)
            r = int(round(w_ / 2 / WALK_M))
            if r > 0:                          # (a wide river: its whole width)
                one = np.zeros((ny, nx), bool)
                one[i[ok], j[ok]] = True
                wet |= ndi.binary_dilation(one, iterations=r)
            else:
                wet[i[ok], j[ok]] = True
        cost[wet] = 0.0
    net, _ = roads.network(pdir, loc, box, pdir / 'lines.npz')
    n_road = 0
    if net is not None:
        road = np.zeros((ny, nx))
        off = net['link_off']
        for li in range(len(net['link_cls'])):
            cl = roads.CLASSES[int(net['link_cls'][li])]
            c_ = ROAD_COST[cl] * (OVERGROWN[1] if years >= OVERGROWN[0] and cl != 'main asphalt' else 1.0)
            q = live.resample(net['pts'][off[li]:off[li + 1]].astype(np.float64), WALK_M / 2)
            j = ((q[:, 0] - box[0]) / WALK_M).astype(int)
            i = ((box[3] - q[:, 1]) / WALK_M).astype(int)
            ok = (i >= 0) & (i < ny) & (j >= 0) & (j < nx)
            cur = road[i[ok], j[ok]]
            road[i[ok], j[ok]] = np.where((cur == 0) | (cur > c_), c_, cur)
        on = road > 0
        cost[on] = road[on] * np.maximum(1.0, 1 + (np.minimum(slope[on], 30) / 25.0) ** 2)   # (a road: its own slope)
        n_road = int(on.sum())
    # the buildings: those the render shows (scene.npz: their real parts, their roofs' state as rendered), then the
    # project's others (buildings.npz, beyond the picture: a square of their area, their roof's state by decay.py's
    # rule from where they stand, concrete from CONCRETE_M2)
    hb = z['house'].astype(np.float64)
    dec = z['house_decay'] if 'house_decay' in z.files else np.zeros(len(hb), np.uint8)
    hb, dec = list(hb), list(dec)
    bz = np.load(pdir / 'buildings.npz')
    import os
    os.environ['DIORAMA_DECAY_YEARS'] = '%g' % years
    import decay
    import village
    seen = {(round(float(a), 1), round(float(b), 1)) for a, b in z['house_anchor']} if 'house_anchor' in z.files else set()
    n_seen = len(hb)
    for x_, y_, a_, g_ in zip(bz['x'], bz['y'], bz['area'], bz['ang']):
        if (round(float(x_), 1), round(float(y_), 1)) in seen or not (box[0] <= x_ <= box[2] and box[1] <= y_ <= box[3]):
            continue
        side = math.sqrt(max(float(a_), 9.0))
        hb.append(np.array([x_, y_, side, side, 0, 0, g_, 0], np.float64))
        dec.append(decay.roof_state(village.rand(float(x_), float(y_), decay.SALT_ROOF), float(a_) >= CONCRETE_M2))
    hb, dec = np.array(hb).reshape(-1, 8), np.array(dec, np.uint8)
    for (x_, y_, L, B, _, _, ang, _) in hb:   # no way through a building (the cells whose middle is inside)
        ca, sa = math.cos(ang), math.sin(ang)
        r = math.hypot(L, B) / 2
        j0, j1 = int((x_ - r - box[0]) / WALK_M), int((x_ + r - box[0]) / WALK_M) + 1
        i0, i1 = int((box[3] - y_ - r) / WALK_M), int((box[3] - y_ + r) / WALK_M) + 1
        j0, j1, i0, i1 = max(j0, 0), min(j1, nx), max(i0, 0), min(i1, ny)
        if j0 >= j1 or i0 >= i1:
            continue
        dx, dy = X[i0:i1, j0:j1] - x_, Y[i0:i1, j0:j1] - y_
        a, b = dx * ca + dy * sa, -dx * sa + dy * ca
        inside = (np.abs(a) < L / 2 - 0.5) & (np.abs(b) < B / 2 - 0.5)
        cost[i0:i1, j0:j1][inside] = 0.0
    code = np.where(cost > 0, np.clip(np.round(cost * COST_SCALE), 1, 255), 0).astype(np.uint8)

    # world -> photo (VIEW_M cells, on the drawn relief as the render's camera sees it) and the real heights there
    vx, vy = int(math.ceil((box[2] - box[0]) / VIEW_M)) + 1, int(math.ceil((box[3] - box[1]) / VIEW_M)) + 1
    VX, VY = np.meshgrid(box[0] + np.arange(vx) * VIEW_M, box[3] - np.arange(vy) * VIEW_M)
    sx, sy = VX - cx, VY - cy
    px, py, _, ok = live.project(cam, sx, sy, live.ground(z)(sx, sy))
    pu = np.where(ok, np.clip(np.round(px * 4), -32000, 32000), -32768).astype(np.int16)
    pv = np.where(ok, np.clip(np.round(py * 4), -32000, 32000), -32768).astype(np.int16)
    vh = np.round(relief.h(VX.ravel(), VY.ravel()).reshape(vy, vx)).astype(np.int16)

    # the old map's places, each with the state of the building it stood in: the nearest footprint's edge within
    # PLACE_M (a shop's point often lies on the pavement before its block), an industrial zone's within ZONE_M
    from scipy.spatial import cKDTree
    tree = cKDTree(hb[:, :2]) if len(hb) else None
    places = []
    for kind, what, nm, x_, y_ in osm_places(pdir, loc, box):
        st = 'open ground'
        if tree is not None:
            best, bk = np.inf, -1
            for k_ in np.atleast_1d(tree.query([x_, y_], k=min(8, len(hb)))[1]):
                bx, by, L, B, _, _, a, _ = hb[k_]
                u = (x_ - bx) * math.cos(a) + (y_ - by) * math.sin(a)
                v = -(x_ - bx) * math.sin(a) + (y_ - by) * math.cos(a)
                e = math.hypot(max(abs(u) - L / 2, 0.0), max(abs(v) - B / 2, 0.0))
                if e < best:
                    best, bk = e, k_
            if best <= (ZONE_M if what == 'industrial' else PLACE_M):
                st = STATES[int(dec[bk])]
        places.append(dict(kind=kind, what=what, name=nm, x=round(x_, 1), y=round(y_, 1), state=st))

    # the landing point: open, gentle ground (a meadow) in the picture, at least LANDING_FAR m from every medical
    # place (the first mission is to find one), the nearest to a point below the photo's middle
    ui, vi = np.clip(((X - box[0]) / VIEW_M).round().astype(int), 0, vx - 1), \
        np.clip(((box[3] - Y) / VIEW_M).round().astype(int), 0, vy - 1)
    U, V = pu[vi, ui] / 4.0, pv[vi, ui] / 4.0
    good = (code > 0) & (code <= round(2.0 * COST_SCALE)) & (U > 0.1 * W) & (U < 0.9 * W) & (V > 0.1 * H) & (V < 0.85 * H)
    good &= ndi.binary_erosion(good, iterations=3)
    med = np.array([(p['x'], p['y']) for p in places if p['kind'] == 'medical'])
    if len(med):
        dmed = cKDTree(med).query(np.c_[X.ravel(), Y.ravel()])[0].reshape(X.shape)
        far = min(LANDING_FAR, 0.8 * float(dmed[good].max())) if good.any() else 0.0   # (a small area: its farthest)
        good &= dmed >= far
    d2 = np.where(good, (U - 0.5 * W) ** 2 + (V - 0.75 * H) ** 2, np.inf)
    li, lj = np.unravel_index(int(np.argmin(d2)), d2.shape)
    landing = dict(x=round(float(X[li, lj]), 1), y=round(float(Y[li, lj]), 1))

    tg = json.loads((pdir / 'camera.json').read_text(encoding='utf-8'))['target']
    doc = dict(version=1, name=name, years=years, credit=CREDIT, photo=dict(file='map.jpg', W=W, H=H),
               geo=dict(lat=round(float(tg['lat']), 5), lon=round(float(tg['lon']), 5), origin=area['origin']),
               walk=dict(x0=box[0], y1=box[3], cell=WALK_M, nx=nx, ny=ny, scale=COST_SCALE, cost=b64(code)),
               view=dict(x0=box[0], y1=box[3], cell=VIEW_M, nx=vx, ny=vy, u=b64(pu), v=b64(pv), h=b64(vh)),
               places=places, landing=landing)
    (out / 'area.js').write_text('window.AREA = ' + json.dumps(doc, ensure_ascii=False, separators=(',', ':'))
                                 + ';\n', encoding='utf-8')
    kinds = {k: sum(p['kind'] == k for p in places) for k in PLACES}
    print(f'(landing {float(dmed[li, lj]) if len(med) else 0:.0f} m from the nearest medical place)')
    print(f'{name}: photo {W} x {H}; walking grid {nx} x {ny} ({WALK_M:g} m, {100 * (code == 0).mean():.0f}% no way '
          f'through, {n_road} road cells); {len(places)} places {kinds}; landing at {landing}; '
          f'{(out / "area.js").stat().st_size / 1e6:.1f} MB -> {out}')


if __name__ == '__main__':
    main()
