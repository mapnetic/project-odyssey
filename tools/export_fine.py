"""The ground round the eye at 2 m, as Blender draws it, for the game (Adrian, 9 Dec 2026: "yes, do it at 2 m
round the eye").

  python tools/export_fine.py <heights folder> <game scene folder> [--feather 300] [--edge 150]

In: tools/blender_heights.py's squares (heights_<x>_<y>_<side>.npy, 1 m, rows from the north, and their .json),
of one or more map projects; the game scene's ground (scene.json, ground.u16: its 20 m grid).

Out (<scene>/fine/): the heights on a grid ten times finer than the ground's and lying on it (every 10th point one
of the ground's corners: the two meet along its lines), in tiles of 250 x 250 points (some 500 m), each a lossless
WebP (r_<row>_c<col>.webp: R the low byte, G the high byte of the height in units of 0.1 m; 0: none there), which
the game reads as it is (Image.load_from_file; the same two bytes as ground.u16); and fine.json (the grid, the
tiles there, how to read them).

Each point is the mean of the 1 m pixels round it (2 x 2). Where two projects' squares lie over each other one
fades into the other over --feather m; towards the edge of them all the heights go over to the ground's own (20 m,
its squares cut as the game cuts them) over --edge m: where the fine ends, the game's ground goes on with no step.
So too round the airstrip (scene.json's strip, --strip_pad m round it): the game lays it on its own ground.
"""
import argparse
import io
import json
import time
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

TILE = 250          # points a tile's side
FINE = 10           # the ground's cell over the fine grid's
UNIT = 0.1          # m


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def coarse_at(g, gx, gy):
    """The game's ground (g: its corners' heights, rows from the north) at places on its grid (gx, gy: column and
    row, fractional), on the triangles the game draws: each square cut along the diagonal that climbs less."""
    ny, nx = g.shape
    cx = np.clip(np.floor(gx).astype(np.int64), 0, nx - 2)
    cy = np.clip(np.floor(gy).astype(np.int64), 0, ny - 2)
    fx = np.clip(gx - cx, 0.0, 1.0)
    fy = np.clip(gy - cy, 0.0, 1.0)
    nw, ne = g[cy, cx], g[cy, cx + 1]
    sw, se = g[cy + 1, cx], g[cy + 1, cx + 1]
    nw_se = np.abs(nw - se) <= np.abs(ne - sw)
    a = np.where(fx >= fy, nw + fx * (ne - nw) + fy * (se - ne), nw + fy * (sw - nw) + fx * (se - sw))
    b = np.where(fx + fy <= 1.0, nw + fx * (ne - nw) + fy * (sw - nw),
                 se + (1.0 - fx) * (sw - se) + (1.0 - fy) * (ne - se))
    return np.where(nw_se, a, b)


class Project:
    """One map project's squares, joined (1 m, NaN where none), and smoothed 2 x 2 for reading."""

    def __init__(self, name, squares):
        self.name = name
        self.squares = squares
        self.x0 = min(s['x0'] for s in squares)
        self.y1 = max(s['y1'] for s in squares)
        self.x1 = max(s['x0'] + s['n'] * s['mpp'] for s in squares)
        self.y0 = min(s['y1'] - s['n'] * s['mpp'] for s in squares)
        self._mean = None

    def mean(self):
        if self._mean is None:
            w = int(round(self.x1 - self.x0))
            h = int(round(self.y1 - self.y0))
            m = np.full((h, w), np.nan, np.float32)
            for s in self.squares:
                assert s['mpp'] == 1.0, 'squares of 1 m only'
                a = np.load(s['file'])
                j = int(round(s['x0'] - self.x0))
                i = int(round(self.y1 - s['y1']))
                m[i:i + a.shape[0], j:j + a.shape[1]] = a
            holes = int(np.isnan(m).sum())
            if holes:
                print(f'  {self.name}: {holes} pixels with no height (left out)')
            self._mean = ndi.uniform_filter(np.nan_to_num(m, nan=-1e6), 2)   # (its [k] the mean of k-1 and k)
            self._mean[self._mean < -1e3] = np.nan
        return self._mean

    def inside(self, x, y):
        """m inside its rectangle (below 0: outside)."""
        return np.minimum(np.minimum(x - self.x0, self.x1 - x), np.minimum(y - self.y0, self.y1 - y))

    def at(self, x, y):
        m = self.mean()
        col = (x - self.x0) - 0.5 + 0.5        # (the pixel's middle; the smoothed one half a pixel back)
        row = (self.y1 - y) - 0.5 + 0.5
        return ndi.map_coordinates(m, [row.ravel(), col.ravel()], order=1, mode='nearest',
                                   prefilter=False).reshape(x.shape)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('heights')
    ap.add_argument('scene')
    ap.add_argument('--feather', type=float, default=300.0)
    ap.add_argument('--edge', type=float, default=150.0)
    ap.add_argument('--strip_pad', type=float, default=30.0)
    a = ap.parse_args()
    t0 = time.time()
    scene_dir = Path(a.scene)
    sc = json.loads((scene_dir / 'scene.json').read_text())
    gr = sc['ground']
    g = (np.fromfile(scene_dir / 'ground.u16', '<u2').reshape(gr['ny'], gr['nx']).astype(np.float64) * gr['unit'])
    gx0, gy1, gcell = float(gr['x0']), float(gr['y1']), float(gr['cell'])
    cell = gcell / FINE

    by = {}
    for f in sorted(Path(a.heights).glob('heights_*.json')):
        s = json.loads(f.read_text())
        s['file'] = str(f.with_suffix('.npy'))
        if Path(s['file']).exists():
            by.setdefault(s['project'], []).append(s)
    projects = [Project(k, v) for k, v in sorted(by.items())]
    for p in projects:
        print(f'{p.name}: {len(p.squares)} squares, x {p.x0:.0f}..{p.x1:.0f}, y {p.y0:.0f}..{p.y1:.0f}')

    # how far inside them all (m): on a 5 m raster
    ux0 = min(p.x0 for p in projects) - 50
    uy1 = max(p.y1 for p in projects) + 50
    ux1 = max(p.x1 for p in projects) + 50
    uy0 = min(p.y0 for p in projects) - 50
    R = 5.0
    rx = ux0 + R * (np.arange(int((ux1 - ux0) / R) + 1) + 0.5)
    ry = uy1 - R * (np.arange(int((uy1 - uy0) / R) + 1) + 0.5)
    RX, RY = np.meshgrid(rx, ry)
    inside = np.zeros(RX.shape, bool)
    for p in projects:
        inside |= p.inside(RX, RY) > 0
    st = sc.get('strip')
    if st:                                                  # (the airstrip on the game's own ground)
        hd = np.radians(st['heading'])
        dx, dy = RX - st['x'], RY - st['y']
        along = np.abs(dx * np.sin(hd) + dy * np.cos(hd))
        across = np.abs(dx * np.cos(hd) - dy * np.sin(hd))
        inside &= ~((along <= st['length'] / 2 + a.strip_pad) & (across <= st.get('width', 30.0) / 2 + a.strip_pad))
    depth = ndi.distance_transform_edt(inside) * R

    # the tiles over them all
    j0 = int(np.floor((ux0 - gx0) / cell)) // TILE
    j1 = int(np.ceil((ux1 - gx0) / cell)) // TILE
    i0 = int(np.floor((gy1 - uy1) / cell)) // TILE
    i1 = int(np.ceil((gy1 - uy0) / cell)) // TILE
    out = scene_dir / 'fine'
    out.mkdir(exist_ok=True)
    for old in out.glob('r_*_c*.webp'):
        old.unlink()
    tiles, size, diffs = [], 0, []
    k = np.arange(TILE)
    for ti in range(i0, i1 + 1):
        for tj in range(j0, j1 + 1):
            J = tj * TILE + k
            I = ti * TILE + k
            X, Y = np.meshgrid(gx0 + J * cell, gy1 - I * cell)
            near = [p for p in projects if (p.inside(X, Y) > 0).any()]
            if not near:
                continue
            num = np.zeros(X.shape)
            den = np.zeros(X.shape)
            for p in near:
                d = p.inside(X, Y)
                w = smoothstep(0.0, a.feather, d) * (d > 0)
                v = p.at(X, Y)
                ok = np.isfinite(v) & (w > 0)
                num[ok] += (w * v)[ok]
                den[ok] += w[ok]
            have = den > 0
            if not have.any():
                continue
            blend = np.where(have, num / np.maximum(den, 1e-9), 0.0)
            c = coarse_at(g, J[None, :] / FINE + 0 * Y, I[:, None] / FINE + 0 * X)
            dep = ndi.map_coordinates(depth, [((uy1 - Y) / R - 0.5).ravel(), ((X - ux0) / R - 0.5).ravel()],
                                      order=1, mode='constant', cval=0.0).reshape(X.shape)
            t = smoothstep(0.0, a.edge, dep)
            h = c + t * (blend - c)
            q = np.where(have, np.clip(np.round(h / UNIT), 1, 65535), 0).astype(np.uint16)
            diffs.append((h - c)[have & (t >= 1.0)])
            rgb = np.zeros((TILE, TILE, 3), np.uint8)
            rgb[..., 0] = q & 255
            rgb[..., 1] = q >> 8
            buf = io.BytesIO()
            Image.fromarray(rgb).save(buf, 'WEBP', lossless=True, quality=100, method=4, exact=True)
            name = f'r_{ti}_c{tj}.webp'
            (out / name).write_bytes(buf.getvalue())
            size += len(buf.getvalue())
            tiles.append([ti, tj])
        print(f'  row {ti}: {len(tiles)} tiles so far, {size / 1e6:.1f} MB ({time.time() - t0:.0f} s)', flush=True)

    d = np.concatenate(diffs) if diffs else np.zeros(1)
    info = dict(note='The ground at 2 m as Blender draws it (tools/export_fine.py): a grid ten times finer than '
                     "the ground's, its point (0, 0) the ground's first corner; tiles of tile x tile points, "
                     'r_<row>_c<col>.webp (lossless; R the low byte, G the high byte of the height in units of '
                     'unit m; 0: none there), rows from the north.',
                x0=gx0, y1=gy1, cell=cell, per=FINE, unit=UNIT, tile=TILE, tiles=tiles,
                source=sorted(by), feather=a.feather, edge=a.edge, strip_pad=a.strip_pad if st else None)
    (out / 'fine.json').write_text(json.dumps(info, indent=1))
    import hide                                             # (no source named in the game: tools/scenes)
    hide.scrub(scene_dir)
    print(f'{len(tiles)} tiles, {size / 1e6:.1f} MB; over the ground: mean {d.mean():+.2f} m, RMS '
          f'{np.sqrt((d * d).mean()):.2f} m, {np.abs(d).max():.0f} m at most ({time.time() - t0:.0f} s)')


if __name__ == '__main__':
    main()
