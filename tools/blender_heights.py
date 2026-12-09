"""The relief as Blender draws it, for the game (Adrian, 9 Dec 2026: "the Blender render makes the slopes steeper, maybe
more irregular... can we get a DEM from the Blender render?").

  python tools/blender_heights.py [--mpp 1] [--out <folder>] -- <painted-map> <map project> <x,y> <side m>
  python tools/blender_heights.py [--mpp 1] [--out <folder>] --rect=<west,north,east,south> -- <painted-map> <map project> <side m>

A square of the map project (painted-map's, as tools/map_render.py made it: its relief, rock, crest, roadbeds) seen
from straight above by scene.py's orthographic camera (DIORAMA_ORTHO, DIORAMA_ORTHO_AT), the ground alone
(DIORAMA_HEIGHTS: no trees, houses or anything standing on it), each pixel's world position written by Cycles (the
position pass): the heights of what Blender renders, its carved and displaced rock included, which the game's 20 m
grid does not have. x, y: the square's middle in the source project's local metres (the game's frame: east, north).

Out (--out, else the map project's diorama/heights/): heights_<x>_<y>_<side>.npy, float32 rows from the north, each
pixel's height (m above the sea) at its middle; and its .json (x0, y1: the north-west corner; mpp; n).

--rect: the rectangle (west, north, east, south: the local metres) covered by squares of that side, the last of each
row and column moved back to end on its edge; a square already made is kept (the run can be stopped and started
again). tools/export_fine.py joins them for the game.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
HOLES = 1e-3        # pixels with no ground hit, at most (of the square's): filled from round them
sys.path.insert(0, str(HERE))
from map_render import square_project, say   # noqa: E402  (the square's project: links, its scene cut)


def read_exr(path):
    """An EXR's pixels (rows from the top, RGBA float32), read by Blender's own Python module (bpy)."""
    import bpy
    im = bpy.data.images.load(str(path))
    w, h = im.size
    px = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(px)
    bpy.data.images.remove(im)
    return px.reshape(h, w, 4)[::-1]           # (Blender's rows from the bottom)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('painted_map')
    ap.add_argument('project', help='the map project (e.g. rts_map_m1_0)')
    ap.add_argument('at', nargs='?', help='x,y: the square\'s middle (the local metres)')
    ap.add_argument('side', type=float, help='m')
    ap.add_argument('--rect', help='x0,y1,x1,y0: squares covering this rectangle (the local metres)')
    ap.add_argument('--mpp', type=float, default=1.0)
    ap.add_argument('--out')
    a = ap.parse_args()
    pm = Path(a.painted_map).resolve()
    pdir = pm / 'projects' / a.project
    n = int(round(a.side / a.mpp))
    z = np.load(pdir / 'diorama' / 'scene.npz')
    cx, cy, exag = float(z['cx']), float(z['cy']), float(z['exag'])
    del z
    if abs(exag - 1.0) > 1e-6:
        raise SystemExit(f'{a.project}: its relief exaggerated x{exag}: not the land\'s own heights')
    if a.rect:
        x0, y1, x1, y0 = (float(v) for v in a.rect.split(','))
        def mids(lo, hi):
            k = max(1, int(np.ceil((hi - lo) / a.side - 1e-9)))
            return [min(lo + a.side * (i + 0.5), hi - a.side / 2) for i in range(k)]
        places = [(x, y) for y in mids(y0, y1)[::-1] for x in mids(x0, x1)]
    else:
        places = [tuple(float(v) for v in a.at.split(','))]
    out = Path(a.out) if a.out else pdir / 'diorama' / 'heights'
    out.mkdir(parents=True, exist_ok=True)
    sq = pm / 'projects' / (a.project + '_heights')
    made = False
    t_all = time.time()
    for k, (x, y) in enumerate(places):
        stem = f'heights_{x:.0f}_{y:.0f}_{a.side:.0f}'
        if (out / f'{stem}.npy').exists():
            say(f'{stem}: kept (made before)')
            continue
        if not made:
            square_project(pdir, sq, lambda zz: np.zeros(len(zz['tree_x']), bool))   # (no tree: the ground alone)
            made = True
        say(f'{a.project}: square {k + 1} of {len(places)}, round {x:.0f}, {y:.0f}')
        one(pm, sq, a.project, x, y, a.side, a.mpp, n, cx, cy, out, stem)
    if made:
        shutil.rmtree(sq)
    say(f'{a.project}: {len(places)} squares ({time.time() - t_all:.0f} s)')


def one(pm, sq, project, x, y, side, mpp, n, cx, cy, out, stem):
    """One square: scene.py from above over it, its heights read back, checked and saved."""
    env = dict(os.environ, DIORAMA_NO_OPEN='1', PYTHONUNBUFFERED='1', DIORAMA_ROCK='1', DIORAMA_CREST='soft',
               DIORAMA_BIG='auto', DIORAMA_CLOUDS='0', DIORAMA_ROADS='1', DIORAMA_WATER='1',
               DIORAMA_MEADOW='natural', DIORAMA_FIELDS='parcels', DIORAMA_REALISM='1', DIORAMA_SUN='09:30',
               DIORAMA_ORTHO=repr(side), DIORAMA_ORTHO_AT=f'{x - cx},{y - cy}', DIORAMA_HEIGHTS='1')
    env.pop('DIORAMA_TILE', None)
    t0 = time.time()
    cmd = [sys.executable, pm / 'map3d' / 'diorama' / 'scene.py', sq / 'diorama', str(n), '1']
    say('  > ' + ' '.join(str(c) for c in cmd))
    p = subprocess.run([str(c) for c in cmd], env=env, cwd=pm, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       text=True)
    if p.returncode:
        print(p.stdout[-3000:])
        raise SystemExit(f'scene.py failed (exit {p.returncode})')
    px = read_exr(sq / 'diorama' / f'heights_{n}.exr')
    h = px[:, :, 2].astype(np.float32)
    # (the pixels' world x, y: checked against the square asked for, the scene's frame back to the local metres)
    gx, gy = px[:, :, 0] + cx, px[:, :, 1] + cy
    x0, y1 = x - side / 2, y + side / 2
    want_x = x0 + (np.arange(n) + 0.5) * mpp
    want_y = y1 - (np.arange(n) + 0.5) * mpp
    hole = ~np.isfinite(h) | (h == 0)                  # (no ground hit: under water left out, a gap in a mesh)
    holes = int(hole.sum())
    ok = ~hole
    off = max(float(np.abs(gx - want_x[None, :])[ok].max()), float(np.abs(gy - want_y[:, None])[ok].max()))
    if off > 0.5 or holes > HOLES * n * n:
        raise SystemExit(f'{stem}: pixels off their place by {off:.2f} m, {holes} holes: not kept')
    if holes:                                           # a few: each the nearest height round it
        from scipy import ndimage as ndi
        near = ndi.distance_transform_edt(hole, return_distances=False, return_indices=True)
        h = h[near[0], near[1]]
        say(f'  {holes} pixels with no ground: filled from round them')
    np.save(out / f'{stem}.npy', h)
    (out / f'{stem}.json').write_text(json.dumps(dict(project=project, x0=x0, y1=y1, mpp=mpp, n=n,
                                                      note='rows from the north; each pixel\'s height at its middle'),
                                                 indent=1))
    say(f'  {stem}: {n} x {n} px, {float(np.nanmin(h)):.0f} to {float(np.nanmax(h)):.0f} m ({time.time() - t0:.0f} s)')


if __name__ == '__main__':
    main()
