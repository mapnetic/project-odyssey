"""The land from straight above, as painted-map's diorama renders it: the picture the cockpit view lays on the ground.

  python tools/land_render.py <painted-map> <project> [metres per pixel = 4.2] [square px = 3840] [samples = 16]

painted-map's scene.py renders a prepared diorama straight down with an orthographic camera when DIORAMA_ORTHO is set
(its orthophoto probe: nothing leaned, every pixel the same on the ground). This runs it over the whole ground the
project's diorama was prepared for, in squares, and writes beside the project's diorama:

  projects/<project>/diorama/land/land_<row>_<col>.png   the squares (rows from the north, columns from the west)
  projects/<project>/diorama/land/land.json              where each lies, in the area's own metres (east, north)

tools/export_flight.py --land <project> joins them into the game's land picture.

Each square is rendered by a Blender of its own, from a copy of the scene that holds only the trees standing in the
square or near it (PAD: their shadows reach in): a whole scene of millions of trees seen from above does not fit in
15 GB of memory, a square's does. The ground, the houses and everything else stay whole in every copy; a tree's look
comes from its place, so it is the same tree in every square. A square already rendered is kept (delete it to
render it again).

The project must be prepared first, with the look wanted (the studio's settings are environment variables: see
painted-map's studio/picker.py, diorama_steps), and its Python must have bpy (painted-map's own requirement):

  python engine/panorama.py render <project> --style painted --width 3840 --depth-only --season summer
  python map3d/diorama/prep.py <project> <width>

The preparation leaves out what its camera does not see (the trees and houses behind a crest or out of the picture),
so the project of the land is not the game's scene but the same area under a camera high above it, looking steeply
down, the whole ground in its picture (tools/land_project.py makes it); DIORAMA_SUN=HH:MM gives it the scene's own
sun.
"""
import json
import math
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

import numpy as np

OVERLAP = 96           # px: the squares lie this much over each other (the denoiser treats a picture's edge apart)
PAD = 300.0            # m: the trees this far round a square stay in its scene (a tree's shadow, a crown over the edge)


def square_scene(work, tmp, z, keep):
    """A diorama folder for one square: the prepared one's files (links) and its scene with the trees in `keep` only."""
    if tmp.exists():
        shutil.rmtree(tmp)
    tmp.mkdir(parents=True)
    for f in work.iterdir():
        if f.is_file() and f.name != 'scene.npz':
            os.symlink(f, tmp / f.name)
    nt = len(z['tree_x'])
    d = {}
    for k in z.files:
        a = z[k]
        per_tree = a.ndim > 0 and a.shape[0] == nt
        if per_tree and not k.startswith('tree_'):
            raise SystemExit(f'scene.npz: {k} is as long as the trees ({nt}) but is not one of theirs: not cut')
        d[k] = a[keep] if per_tree else a
    np.savez(tmp / 'scene.npz', **d)


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    pm, project = Path(sys.argv[1]).resolve(), sys.argv[2]
    mpp = float(sys.argv[3]) if len(sys.argv) > 3 else 4.2
    wr = int(sys.argv[4]) if len(sys.argv) > 4 else 3840
    samples = int(sys.argv[5]) if len(sys.argv) > 5 else 16
    work = pm / 'projects' / project / 'diorama'
    if not (work / 'scene.npz').exists():
        raise SystemExit(f'no {work / "scene.npz"}: prepare the diorama first (prep.py)')
    z = np.load(work / 'scene.npz')
    x0, x1, y0, y1, cx, cy = (float(z[k]) for k in ('x0', 'x1', 'y0', 'y1', 'cx', 'cy'))
    tx, ty = z['tree_x'].astype(np.float64) + cx, z['tree_y'].astype(np.float64) + cy
    side = mpp * wr
    step = side - OVERLAP * mpp
    nx = max(1, math.ceil((x1 - x0 - OVERLAP * mpp) / step))
    ny = max(1, math.ceil((y1 - y0 - OVERLAP * mpp) / step))
    # the squares' middles: the whole of them centred on the ground
    wx, wy = (nx - 1) * step + side, (ny - 1) * step + side
    xa = [0.5 * (x0 + x1) - wx / 2 + side / 2 + i * step for i in range(nx)]
    ya = [0.5 * (y0 + y1) + wy / 2 - side / 2 - j * step for j in range(ny)]      # rows from the north
    out = work / 'land'
    out.mkdir(exist_ok=True)
    meta = dict(project=project, mpp=mpp, overlap=OVERLAP, rows=ny, cols=nx, squares=[])
    old = json.loads((out / 'land.json').read_text()) if (out / 'land.json').exists() else {}
    same = all(old.get(k) == meta[k] for k in ('mpp', 'overlap', 'rows', 'cols')) and (
        old.get('squares') or [{}])[0].get('px') == wr
    print(f'the land of {project}: {(x1 - x0) / 1000:.1f} x {(y1 - y0) / 1000:.1f} km at {mpp:g} m a pixel, '
          f'{ny} x {nx} squares of {wr} px ({side / 1000:.2f} km), {samples} samples', flush=True)
    t0 = time.time()
    env = dict(os.environ, DIORAMA_ORTHO=repr(side), PYTHONUNBUFFERED='1')
    for j in range(ny):
        for i in range(nx):
            name = f'land_{j}_{i}.png'
            meta['squares'].append(dict(file=name, row=j, col=i, cx=xa[i], cy=ya[j], size=side, px=wr))
            if same and (out / name).exists():
                print(f'LAND {name}: kept (rendered before)', flush=True)
                continue
            t1 = time.time()
            keep = (np.abs(tx - xa[i]) < side / 2 + PAD) & (np.abs(ty - ya[j]) < side / 2 + PAD)
            tmp = out / 'square'
            square_scene(work, tmp, z, keep)
            print(f'LAND {name}: {int(keep.sum())} of the scene\'s {len(keep)} trees', flush=True)
            # (the scene's metres: the camera's place is its origin)
            env['DIORAMA_ORTHO_AT'] = f'{xa[i] - cx!r},{ya[j] - cy!r}'
            p = subprocess.run([sys.executable, str(pm / 'map3d' / 'diorama' / 'scene.py'), str(tmp), str(wr),
                                str(samples)], env=env)
            if p.returncode or not (tmp / f'ortho_{wr}.png').exists():
                raise SystemExit(f'LAND {name}: the render failed (exit {p.returncode})')
            shutil.move(str(tmp / f'ortho_{wr}.png'), str(out / name))
            shutil.rmtree(tmp)
            (out / 'land.json').write_text(json.dumps(meta, indent=1))
            print(f'LAND {name}: {time.time() - t1:.0f} s ({time.time() - t0:.0f} s so far)', flush=True)
    (out / 'land.json').write_text(json.dumps(meta, indent=1))
    print(f'LANDDONE {len(meta["squares"])} squares in {time.time() - t0:.0f} s -> {out}', flush=True)


if __name__ == '__main__':
    main()
