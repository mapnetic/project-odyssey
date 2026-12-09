"""The relief as Blender draws it, for the game (Adrian, 9 Dec 2026: "the Blender render makes the slopes steeper, maybe
more irregular... can we get a DEM from the Blender render?").

  python tools/blender_heights.py <painted-map> <map project> <x,y> <side m> [--mpp 1] [--out <folder>]

A square of the map project (painted-map's, as tools/map_render.py made it: its relief, rock, crest, roadbeds) seen
from straight above by scene.py's orthographic camera (DIORAMA_ORTHO, DIORAMA_ORTHO_AT), the ground alone
(DIORAMA_HEIGHTS: no trees, houses or anything standing on it), each pixel's world position written by Cycles (the
position pass): the heights of what Blender renders, its carved and displaced rock included, which the game's 20 m
grid does not have. x, y: the square's middle in the source project's local metres (the game's frame: east, north).

Out (--out, else the map project's diorama/heights/): heights_<x>_<y>_<side>.npy, float32 rows from the north, each
pixel's height (m above the sea) at its middle; and its .json (x0, y1: the north-west corner; mpp; n).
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
    ap.add_argument('at', help='x,y: the square\'s middle (the local metres)')
    ap.add_argument('side', type=float, help='m')
    ap.add_argument('--mpp', type=float, default=1.0)
    ap.add_argument('--out')
    a = ap.parse_args()
    pm = Path(a.painted_map).resolve()
    pdir = pm / 'projects' / a.project
    x, y = (float(v) for v in a.at.split(','))
    n = int(round(a.side / a.mpp))
    z = np.load(pdir / 'diorama' / 'scene.npz')
    cx, cy, exag = float(z['cx']), float(z['cy']), float(z['exag'])
    del z
    if abs(exag - 1.0) > 1e-6:
        raise SystemExit(f'{a.project}: its relief exaggerated x{exag}: not the land\'s own heights')
    sq = pm / 'projects' / (a.project + '_heights')
    square_project(pdir, sq, lambda zz: np.zeros(len(zz['tree_x']), bool))   # (no tree: the ground alone)
    env = dict(os.environ, DIORAMA_NO_OPEN='1', PYTHONUNBUFFERED='1', DIORAMA_ROCK='1', DIORAMA_CREST='soft',
               DIORAMA_BIG='auto', DIORAMA_CLOUDS='0', DIORAMA_ROADS='1', DIORAMA_WATER='1',
               DIORAMA_MEADOW='natural', DIORAMA_FIELDS='parcels', DIORAMA_REALISM='1', DIORAMA_SUN='09:30',
               DIORAMA_ORTHO=repr(a.side), DIORAMA_ORTHO_AT=f'{x - cx},{y - cy}', DIORAMA_HEIGHTS='1')
    env.pop('DIORAMA_TILE', None)
    t0 = time.time()
    cmd = [sys.executable, pm / 'map3d' / 'diorama' / 'scene.py', sq / 'diorama', str(n), '1']
    say('  > ' + ' '.join(str(c) for c in cmd))
    p = subprocess.run([str(c) for c in cmd], env=env, cwd=pm)
    if p.returncode:
        raise SystemExit(f'scene.py failed (exit {p.returncode})')
    px = read_exr(sq / 'diorama' / f'heights_{n}.exr')
    h = px[:, :, 2].astype(np.float32)
    # (the pixels' world x, y: checked against the square asked for, the scene's frame back to the local metres)
    gx, gy = px[:, :, 0] + cx, px[:, :, 1] + cy
    x0, y1 = x - a.side / 2, y + a.side / 2
    want_x = x0 + (np.arange(n) + 0.5) * a.mpp
    want_y = y1 - (np.arange(n) + 0.5) * a.mpp
    off = max(float(np.nanmax(np.abs(gx - want_x[None, :]))), float(np.nanmax(np.abs(gy - want_y[:, None]))))
    holes = int((~np.isfinite(h) | (h == 0)).sum())
    out = Path(a.out) if a.out else pdir / 'diorama' / 'heights'
    out.mkdir(parents=True, exist_ok=True)
    stem = f'heights_{x:.0f}_{y:.0f}_{a.side:.0f}'
    np.save(out / f'{stem}.npy', h)
    (out / f'{stem}.json').write_text(json.dumps(dict(project=a.project, x0=x0, y1=y1, mpp=a.mpp, n=n,
                                                      note='rows from the north; each pixel\'s height at its middle'),
                                                 indent=1))
    shutil.rmtree(sq)
    say(f'heights: {n} x {n} px, {a.mpp:g} m a pixel, {float(np.nanmin(h)):.0f} to {float(np.nanmax(h)):.0f} m; '
        f'pixels off their place by {off:.2f} m at most; {holes} holes ({time.time() - t0:.0f} s) -> {out / stem}.npy')


if __name__ == '__main__':
    main()
