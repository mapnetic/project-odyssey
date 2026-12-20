#!/usr/bin/env python3
"""The trees and the buildings of a painted-map diorama for the cockpit view's LiDAR view (the world as the probe's
sensors see it: shapes, no light): each tree's place, height, crown and kind; each building's footprint, walls and
roof; how much of the ground the crowns cover, for the forests seen from afar; and the roads, tracks, paths and the
railway, drawn on the ground.

  python tools/export_lidar.py <painted-map> <project> <name>

  <painted-map>/projects/<project>/diorama/scene.npz (prep.py's: the trees and the houses, in the camera's frame)
  <painted-map>/projects/<project>/lines.npz (the poster's lines from OpenStreetMap: roads, tracks, paths, rail;
  in the scene's frame)
  and godot/data/<name>/scene.json (the flight scene: its ground's grid, the frame the game flies in)
  -> godot/data/<name>/lidar.json and five gzip files, read by the game (cockpit.gd) as textures:
     lidar_trees.bin.gz   two RGBA8 texels a tree, 4096 texels a row (2048 trees): [x, y] as uint16 of UNIT m from
                          the ground's x0 (east) and y1 (south), each two bytes, little end first; then h (u8 of
                          0.25 m), r (the crown's radius, u8 of 0.05 m), kind (0 broadleaf, 1 conifer, 2 a bush),
                          its species (prep's sp_names)
     lidar_houses.bin.gz  four RGBA8 texels a building, 4096 texels a row (1024 buildings): [x, y] as the trees';
                          [long side, short side] in cm; [walls' height, roof's rise] in cm; [direction as uint16
                          of a full turn, kind, the roof's shape]
     lidar_canopy.bin.gz  RG8 on the ground's own grid (rows from the north): the share of the ground under crowns
                          (255: all of it), their mean height (255: 64 m)
     lidar_road_cells.bin.gz  RGBA8 on a grid of ROAD_CELL m squares (rows from the north): each square's first
                          piece of road (24 bits, little end first) and its count of pieces: every piece of a road
                          that comes within its half-width and ROAD_MARGIN m of the square
     lidar_road_parts.bin.gz  RGBA32F, 4096 a row: a piece (a road's straight run, cut to its square and the reach
                          round it): its ends in m from the square's south-west corner, plus 64 (so all positive),
                          [ax + 256 kind, ay + 256 phase, bx, by]; kind: ROAD_KINDS' index, plus 8 when unpaved;
                          phase: how far along its road the piece starts, in quarters of a metre, modulo 12 m (the
                          dashes on its middle run on unbroken from piece to piece)
     lidar.json           the frame (x0, y1, unit), the rows' widths, the chunks (CHUNK m squares from the ground's
                          north-west corner, row by row: nx, ny), and per chunk its trees' and buildings' first
                          index and count and its heights (z low, z high: what it holds lies between); the roads'
                          grid (x0, y1, cell, nx, ny), their kinds and each kind's half-width (m)
  Within a chunk the trees (and the buildings) are in a random order: its first ones are a fair share of all of
  it, so a far chunk can be drawn with fewer.
"""
import gzip
import json
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
UNIT = 0.5                # m: a tree's or a building's place, to this
CHUNK = 500.0             # m: the chunks' side
ROW = 4096                # texels in a row of the textures
ROAD_CELL = 40.0          # m: the roads' squares
ROAD_MARGIN = 12.0        # m: a piece listed in the squares within its half-width and this (its edges, a far road's
                          # line kept a pixel wide)
ROAD_KINDS = ('primary', 'secondary', 'tertiary', 'unclassified', 'residential', 'track', 'path', 'rail')
ROAD_HALF = (4.0, 3.5, 3.0, 2.4, 2.4, 1.5, 0.6, 1.7)   # m: each kind's half-width (the asphalt; a single track's
                          # ballast), narrower than the poster's (painted to be seen from afar)
DASH = 12.0               # m: the dashes' period on a road's middle
KINDS = {'broadleaf': 0, 'oak': 0, 'birch': 0, 'willow': 0, 'poplar': 0,
         'spruce': 1, 'fir': 1, 'larch': 1, 'pine': 1,
         'bush': 2, 'juniper': 2}


def rows_of(data: np.ndarray, per: int) -> np.ndarray:
    """Records of per texels (4 bytes each) laid in rows of ROW texels, the last row filled with zeros."""
    n = len(data)
    each = ROW // per
    rows = max(1, math.ceil(n / each))
    out = np.zeros((rows * each, per * 4), np.uint8)
    out[:n] = data
    return out.reshape(rows, ROW * 4), rows


def _to_square(a: np.ndarray, b: np.ndarray, side: float) -> np.ndarray:
    """Each piece's (a to b) least distance to the square from 0 to side: its ends' to the square, the square's
    corners' to it (0 when it crosses the square: then an end lies in it, or it crosses a diagonal)."""
    def to_box(p):
        return np.hypot(np.maximum(np.maximum(-p[:, 0], p[:, 0] - side), 0), np.maximum(np.maximum(-p[:, 1], p[:, 1] - side), 0))

    def to_piece(q):
        d = b - a
        t = np.clip(((q - a) * d).sum(1) / np.maximum((d * d).sum(1), 1e-12), 0, 1)
        return np.hypot(*(a + t[:, None] * d - q).T)

    def crosses(p, q):          # the piece crosses the line from p to q (both ends of each on either side)
        def side_of(o, u, v):
            return (u[..., 0] - o[..., 0]) * (v[..., 1] - o[..., 1]) - (u[..., 1] - o[..., 1]) * (v[..., 0] - o[..., 0])
        p, q = np.broadcast_to(p, a.shape), np.broadcast_to(q, a.shape)
        return (side_of(a, b, p) * side_of(a, b, q) <= 0) & (side_of(p, q, a) * side_of(p, q, b) <= 0)

    corners = [np.array(c, float) for c in ((0, 0), (side, 0), (0, side), (side, side))]
    d = np.minimum(to_box(a), to_box(b))
    for c in corners:
        d = np.minimum(d, to_piece(c))
    d = np.where(crosses(corners[0], corners[3]) | crosses(corners[1], corners[2]), 0.0, d)
    return d


def roads(path: Path, x0: float, y1: float, x1: float, y0: float):
    """The roads (lines.npz) cut into pieces on a grid of ROAD_CELL m squares: (the squares' first piece and count,
    as RGBA8 rows from the north; the pieces, as float32 RGBA rows of ROW; the grid's nx, ny; the rows; counts)."""
    z = np.load(path)
    xy, n, kind, surface = z['xy'].astype(np.float64), z['n'], z['kind'], z['surface']
    names = [str(k) for k in z['kinds']]
    code_of = np.array([ROAD_KINDS.index(k) if k in ROAD_KINDS else -1 for k in names])
    start = np.concatenate([[0], np.cumsum(n)])
    a, b, code, along = [], [], [], []
    for i in range(len(n)):
        c = code_of[kind[i]]
        if c < 0 or n[i] < 2:
            continue
        p = xy[start[i]:start[i + 1]]
        run = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
        a.append(p[:-1])
        b.append(p[1:])
        code.append(np.full(n[i] - 1, c + (8 if surface[i] == 1 else 0)))
        along.append(run[:-1])
    a, b, code, along = np.concatenate(a), np.concatenate(b), np.concatenate(code), np.concatenate(along)
    reach = np.array(ROAD_HALF)[code & 7] + ROAD_MARGIN
    nx, ny = math.ceil((x1 - x0) / ROAD_CELL), math.ceil((y1 - y0) / ROAD_CELL)

    # the squares each piece may reach (its box, widened), then each pair cut (Liang-Barsky) to the square widened
    lo, hi = np.minimum(a, b) - reach[:, None], np.maximum(a, b) + reach[:, None]
    j0 = np.clip(np.floor((lo[:, 0] - x0) / ROAD_CELL), 0, nx - 1).astype(np.int64)
    j1 = np.clip(np.floor((hi[:, 0] - x0) / ROAD_CELL), 0, nx - 1).astype(np.int64)
    i0 = np.clip(np.floor((y1 - hi[:, 1]) / ROAD_CELL), 0, ny - 1).astype(np.int64)
    i1 = np.clip(np.floor((y1 - lo[:, 1]) / ROAD_CELL), 0, ny - 1).astype(np.int64)
    inside = (hi[:, 0] >= x0) & (lo[:, 0] <= x1) & (hi[:, 1] >= y0) & (lo[:, 1] <= y1)
    w, h = np.where(inside, j1 - j0 + 1, 0), np.where(inside, i1 - i0 + 1, 0)
    seg = np.repeat(np.arange(len(a)), w * h)
    k = np.arange(len(seg)) - np.repeat(np.cumsum(w * h) - w * h, w * h)
    cj, ci = j0[seg] + k % w[seg], i0[seg] + k // w[seg]
    sw = np.stack([x0 + cj * ROAD_CELL, y1 - (ci + 1) * ROAD_CELL], 1)      # the squares' south-west corners
    pa, pb, r = a[seg] - sw, b[seg] - sw, reach[seg]
    d = pb - pa
    t0, t1 = np.zeros(len(seg)), np.ones(len(seg))
    for axis in (0, 1):
        for q, edge in ((-d[:, axis], pa[:, axis] + r), (d[:, axis], ROAD_CELL + r - pa[:, axis])):
            par = np.abs(q) < 1e-12
            t1 = np.where(par & (edge < 0), -1.0, t1)
            u = np.where(par, 0.0, edge / np.where(par, 1.0, q))
            t0 = np.where(~par & (q < 0), np.maximum(t0, u), t0)
            t1 = np.where(~par & (q > 0), np.minimum(t1, u), t1)
    ca, cb = pa + t0[:, None] * d, pa + t1[:, None] * d
    # and kept where the piece comes within its reach of the square itself (not only of the widened square's corners)
    keep = (t1 >= t0) & (_to_square(ca, cb, ROAD_CELL) <= r)
    seg, ci, cj, ca, cb, t0 = seg[keep], ci[keep], cj[keep], ca[keep], cb[keep], t0[keep]
    phase = np.mod(along[seg] + t0 * np.hypot(*(b[seg] - a[seg]).T), DASH)
    phase = np.mod(np.round(phase / 0.25), DASH / 0.25)

    cell = ci * nx + cj
    order = np.lexsort((code[seg] & 7, cell))
    seg, cell, ca, cb, phase = seg[order], cell[order], ca[order], cb[order], phase[order]
    count = np.bincount(cell, minlength=nx * ny)
    if count.max() > 255:
        raise SystemExit('a square of the roads holds %d pieces (255 at most): a smaller ROAD_CELL' % count.max())
    first = np.concatenate([[0], np.cumsum(count)[:-1]])
    head = np.zeros((nx * ny, 4), np.uint8)
    head[:, 0], head[:, 1], head[:, 2], head[:, 3] = first & 255, (first >> 8) & 255, (first >> 16) & 255, count
    head = np.where(count[:, None] > 0, head, 0).astype(np.uint8)
    parts = np.stack([ca[:, 0] + 64 + 256 * code[seg], ca[:, 1] + 64 + 256 * phase, cb[:, 0] + 64, cb[:, 1] + 64],
                     1).astype(np.float32)
    rows = max(1, math.ceil(len(parts) / ROW))
    out = np.zeros((rows * ROW, 4), np.float32)
    out[:len(parts)] = parts
    return head.reshape(ny, nx, 4), out.reshape(rows, ROW * 4), nx, ny, rows, len(parts), int(count.max())


def main():
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(1)
    pm, project, name = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
    out = HERE.parent / 'godot' / 'data' / name
    scene = json.loads((out / 'scene.json').read_text())
    g = scene['ground']
    x0, y1, cell = float(g['x0']), float(g['y1']), float(g['cell'])
    gnx, gny = int(g['nx']), int(g['ny'])
    x1, y0 = x0 + (gnx - 1) * cell, y1 - (gny - 1) * cell
    nx, ny = math.ceil((x1 - x0) / CHUNK), math.ceil((y1 - y0) / CHUNK)
    z = np.load(pm / 'projects' / project / 'diorama' / 'scene.npz')
    cx, cy = float(z['cx']), float(z['cy'])
    rng = np.random.default_rng(45)

    # the trees: their places in the scene's frame (prep's are the camera's: the camera looks north from cx, cy)
    tx = z['tree_x'].astype(np.float64) + cx
    ty = z['tree_y'].astype(np.float64) + cy
    keep = (tx >= x0) & (tx < x1) & (ty > y0) & (ty <= y1)
    tx, ty = tx[keep], ty[keep]
    tz, th, tr, tsp = z['tree_z'][keep], z['tree_h'][keep], z['tree_r'][keep], z['tree_sp'][keep].astype(int)
    kind_of = np.array([KINDS.get(str(k), 0) for k in z['sp_kind']], np.uint8)
    tc = (np.floor((y1 - ty) / CHUNK) * nx + np.floor((tx - x0) / CHUNK)).astype(np.int64)
    order = np.lexsort((rng.random(len(tc)), tc))          # by chunk; within one, at random
    tx, ty, tz, th, tr, tsp, tc = (a[order] for a in (tx, ty, tz, th, tr, tsp, tc))
    t = np.zeros((len(tx), 8), np.uint8)
    for col, v in ((0, (tx - x0) / UNIT), (2, (y1 - ty) / UNIT)):
        q = np.clip(np.round(v), 0, 65535).astype(np.uint16)
        t[:, col], t[:, col + 1] = q & 255, q >> 8
    t[:, 4] = np.clip(np.round(th / 0.25), 1, 255)
    t[:, 5] = np.clip(np.round(tr / 0.05), 1, 255)
    t[:, 6] = kind_of[tsp]
    t[:, 7] = tsp
    trees, tree_rows = rows_of(t, 2)

    # the buildings: (x, y, long side, short side, walls, roof's rise, direction, kind) in the scene's frame already
    hb = z['house'].astype(np.float64)
    keep = (hb[:, 0] >= x0) & (hb[:, 0] < x1) & (hb[:, 1] > y0) & (hb[:, 1] <= y1)
    hb, hz = hb[keep], z['house_z'][keep]
    shape = z['house_shape'][keep] if 'house_shape' in z.files else np.zeros(len(hb), np.uint8)
    hc = (np.floor((y1 - hb[:, 1]) / CHUNK) * nx + np.floor((hb[:, 0] - x0) / CHUNK)).astype(np.int64)
    order = np.lexsort((rng.random(len(hc)), hc))
    hb, hz, shape, hc = hb[order], hz[order], shape[order], hc[order]
    h = np.zeros((len(hb), 16), np.uint8)
    for col, v in ((0, (hb[:, 0] - x0) / UNIT), (2, (y1 - hb[:, 1]) / UNIT), (4, hb[:, 2] * 100), (6, hb[:, 3] * 100),
                   (8, hb[:, 4] * 100), (10, hb[:, 5] * 100), (12, np.mod(hb[:, 6], 2 * math.pi) / (2 * math.pi) * 65536)):
        q = np.clip(np.round(v), 0, 65535).astype(np.uint16)
        h[:, col], h[:, col + 1] = q & 255, q >> 8
    h[:, 14] = np.clip(np.round(hb[:, 7]), 0, 255)
    h[:, 15] = shape
    houses, house_rows = rows_of(h, 4)

    # the chunks: their trees and buildings (first, count) and the heights between which these lie
    n = nx * ny
    t_count = np.bincount(tc, minlength=n)
    h_count = np.bincount(hc, minlength=n)
    t_first = np.concatenate([[0], np.cumsum(t_count)[:-1]])
    h_first = np.concatenate([[0], np.cumsum(h_count)[:-1]])
    lo = np.full(n, np.inf)
    hi = np.full(n, -np.inf)
    np.minimum.at(lo, tc, tz - 15.0)
    np.maximum.at(hi, tc, tz + th + 15.0)
    np.minimum.at(lo, hc, hz - 15.0)
    np.maximum.at(hi, hc, hz + hb[:, 4] + hb[:, 5] + 15.0)
    has = np.isfinite(lo)

    # the crowns' cover on the ground's grid (each tree's crown counted at its nearest point of the grid)
    gi = np.clip(np.round((y1 - ty) / cell), 0, gny - 1).astype(np.int64)
    gj = np.clip(np.round((tx - x0) / cell), 0, gnx - 1).astype(np.int64)
    area = np.minimum(math.pi * tr.astype(np.float64) ** 2, cell * cell)
    a = np.bincount(gi * gnx + gj, area, gnx * gny).reshape(gny, gnx)
    ah = np.bincount(gi * gnx + gj, area * th, gnx * gny).reshape(gny, gnx)
    cover = np.clip(a / (cell * cell), 0.0, 1.0)
    pad = np.pad(cover, 1, mode='edge')                    # a little softened: no crown falls between two points
    cover = sum(pad[1 + di:1 + di + gny, 1 + dj:1 + dj + gnx] for di in (-1, 0, 1) for dj in (-1, 0, 1)) / 9.0
    height = np.where(a > 0, ah / np.maximum(a, 1e-6), 0.0)
    canopy = np.zeros((gny, gnx, 2), np.uint8)
    canopy[..., 0] = np.clip(np.round(cover * 255), 0, 255)
    canopy[..., 1] = np.clip(np.round(height / 64.0 * 255), 0, 255)

    # the roads, on their own grid over the same land
    road_cells, road_parts, rnx, rny, road_rows, pieces, most = roads(pm / 'projects' / project / 'lines.npz',
                                                                      x0, y1, x1, y0)

    for f, data in (('lidar_trees.bin.gz', trees), ('lidar_houses.bin.gz', houses), ('lidar_canopy.bin.gz', canopy),
                    ('lidar_road_cells.bin.gz', road_cells), ('lidar_road_parts.bin.gz', road_parts)):
        (out / f).write_bytes(gzip.compress(np.ascontiguousarray(data).tobytes(), 9, mtime=0))
    info = dict(source='painted-map diorama %s' % project, x0=x0, y1=y1, unit=UNIT,
                trees=dict(file='lidar_trees.bin.gz', count=int(len(t)), width=ROW, rows=int(tree_rows), per=2),
                houses=dict(file='lidar_houses.bin.gz', count=int(len(h)), width=ROW, rows=int(house_rows), per=4),
                canopy=dict(file='lidar_canopy.bin.gz', nx=gnx, ny=gny, height=64.0),
                roads=dict(cells='lidar_road_cells.bin.gz', parts='lidar_road_parts.bin.gz', x0=x0, y1=y1,
                           cell=ROAD_CELL, nx=rnx, ny=rny, width=ROW, rows=int(road_rows), count=int(pieces),
                           kinds=list(ROAD_KINDS), half=list(ROAD_HALF), margin=ROAD_MARGIN, dash=DASH),
                chunk=dict(size=CHUNK, nx=nx, ny=ny,
                           trees=[[int(a_), int(b_)] for a_, b_ in zip(t_first, t_count)],
                           houses=[[int(a_), int(b_)] for a_, b_ in zip(h_first, h_count)],
                           z=[[int(math.floor(l_)), int(math.ceil(u_))] if k_ else [0, 0] for l_, u_, k_ in zip(lo, hi, has)]))
    (out / 'lidar.json').write_text(json.dumps(info, separators=(',', ':')))
    import hide                                             # (no source named in the game: tools/scenes)
    hide.scrub(out)
    print('%d trees, %d buildings in %d x %d chunks of %d m (at most %d trees in one) -> %s' % (
        len(t), len(h), nx, ny, CHUNK, t_count.max(), out))
    print('the roads: %d pieces in %d x %d squares of %d m (at most %d in one)' % (pieces, rnx, rny, ROAD_CELL, most))
    for f in ('lidar_trees.bin.gz', 'lidar_houses.bin.gz', 'lidar_canopy.bin.gz', 'lidar_road_cells.bin.gz',
              'lidar_road_parts.bin.gz', 'lidar.json'):
        print('  %s: %.1f MB' % (f, (out / f).stat().st_size / 1e6))


if __name__ == '__main__':
    main()
