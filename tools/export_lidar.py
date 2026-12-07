#!/usr/bin/env python3
"""The trees and the buildings of a painted-map diorama for the cockpit view's LiDAR view (the world as the probe's
sensors see it: shapes, no light): each tree's place, height, crown and kind; each building's footprint, walls and
roof; and how much of the ground the crowns cover, for the forests seen from afar.

  python tools/export_lidar.py <painted-map> <project> <name>

  <painted-map>/projects/<project>/diorama/scene.npz (prep.py's: the trees and the houses, in the camera's frame)
  and godot/data/<name>/scene.json (the flight scene: its ground's grid, the frame the game flies in)
  -> godot/data/<name>/lidar.json and three gzip files, read by the game (cockpit.gd) as textures:
     lidar_trees.bin.gz   two RGBA8 texels a tree, 4096 texels a row (2048 trees): [x, y] as uint16 of UNIT m from
                          the ground's x0 (east) and y1 (south), each two bytes, little end first; then h (u8 of
                          0.25 m), r (the crown's radius, u8 of 0.05 m), kind (0 broadleaf, 1 conifer, 2 a bush),
                          its species (prep's sp_names)
     lidar_houses.bin.gz  four RGBA8 texels a building, 4096 texels a row (1024 buildings): [x, y] as the trees';
                          [long side, short side] in cm; [walls' height, roof's rise] in cm; [direction as uint16
                          of a full turn, kind, the roof's shape]
     lidar_canopy.bin.gz  RG8 on the ground's own grid (rows from the north): the share of the ground under crowns
                          (255: all of it), their mean height (255: 64 m)
     lidar.json           the frame (x0, y1, unit), the rows' widths, the chunks (CHUNK m squares from the ground's
                          north-west corner, row by row: nx, ny), and per chunk its trees' and buildings' first
                          index and count and its heights (z low, z high: what it holds lies between)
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

    for f, data in (('lidar_trees.bin.gz', trees), ('lidar_houses.bin.gz', houses), ('lidar_canopy.bin.gz', canopy)):
        (out / f).write_bytes(gzip.compress(data.tobytes(), 9, mtime=0))
    info = dict(source='painted-map diorama %s' % project, x0=x0, y1=y1, unit=UNIT,
                trees=dict(file='lidar_trees.bin.gz', count=int(len(t)), width=ROW, rows=int(tree_rows), per=2),
                houses=dict(file='lidar_houses.bin.gz', count=int(len(h)), width=ROW, rows=int(house_rows), per=4),
                canopy=dict(file='lidar_canopy.bin.gz', nx=gnx, ny=gny, height=64.0),
                chunk=dict(size=CHUNK, nx=nx, ny=ny,
                           trees=[[int(a_), int(b_)] for a_, b_ in zip(t_first, t_count)],
                           houses=[[int(a_), int(b_)] for a_, b_ in zip(h_first, h_count)],
                           z=[[int(math.floor(l_)), int(math.ceil(u_))] if k_ else [0, 0] for l_, u_, k_ in zip(lo, hi, has)]))
    (out / 'lidar.json').write_text(json.dumps(info, separators=(',', ':')))
    print('%d trees, %d buildings in %d x %d chunks of %d m (at most %d trees in one) -> %s' % (
        len(t), len(h), nx, ny, CHUNK, t_count.max(), out))
    for f in ('lidar_trees.bin.gz', 'lidar_houses.bin.gz', 'lidar_canopy.bin.gz', 'lidar.json'):
        print('  %s: %.1f MB' % (f, (out / f).stat().st_size / 1e6))


if __name__ == '__main__':
    main()
