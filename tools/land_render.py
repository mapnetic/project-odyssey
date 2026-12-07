"""The land from straight above, as painted-map's diorama renders it: the picture the cockpit view lays on the ground.

  python tools/land_render.py <painted-map> <project> [metres per pixel = 4.2] [square px = 3840] [samples = 16]

painted-map's scene.py renders a prepared diorama straight down with an orthographic camera when DIORAMA_ORTHO is set
(its orthophoto probe: nothing leaned, every pixel the same on the ground). This runs it over the whole ground the
project's diorama was prepared for, in squares (one Blender session: the scene is built once, the camera moved from
square to square), and writes beside the project's diorama:

  projects/<project>/diorama/land/land_<row>_<col>.png   the squares (rows from the north, columns from the west)
  projects/<project>/diorama/land/land.json              where each lies, in the area's own metres (east, north)

tools/export_flight.py --land <project> joins them into the game's land picture.

The project must be prepared first, with the look wanted (the studio's settings are environment variables: see
painted-map's studio/picker.py, diorama_steps), and its Python must have bpy (painted-map's own requirement):

  python engine/panorama.py render <project> --style painted --width 3840 --depth-only --season summer
  python map3d/diorama/prep.py <project> <width>

The preparation leaves out what its camera does not see (the trees and houses behind a crest or out of the picture),
so the project of the land is not the game's scene but the same area under a camera high above it, looking steeply
down, the whole ground in its picture; DIORAMA_SUN=HH:MM gives it the scene's own sun.
"""
import json
import math
import os
import runpy
import shutil
import sys
import time
from pathlib import Path

import numpy as np

OVERLAP = 96           # px: the squares lie this much over each other (the denoiser treats a picture's edge apart)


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
    z = np.load(work / 'scene.npz', allow_pickle=True)
    x0, x1, y0, y1, cx, cy = (float(z[k]) for k in ('x0', 'x1', 'y0', 'y1', 'cx', 'cy'))
    top = float(np.nanmax(z['mesh_z'])) + 600.0             # (scene.py's own height for the camera)
    del z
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
    print(f'the land of {project}: {(x1 - x0) / 1000:.1f} x {(y1 - y0) / 1000:.1f} km at {mpp:g} m a pixel, '
          f'{ny} x {nx} squares of {wr} px ({side / 1000:.2f} km), {samples} samples', flush=True)
    squares, t0 = [], time.time()
    g = None
    for j in range(ny):
        for i in range(nx):
            name = f'land_{j}_{i}.png'
            sx, sy = xa[i] - cx, ya[j] - cy                 # the scene's metres: the camera's place is its origin
            t1 = time.time()
            if g is None:                                   # the scene built, the first square rendered
                os.environ['DIORAMA_ORTHO'] = repr(side)
                os.environ['DIORAMA_ORTHO_AT'] = f'{sx!r},{sy!r}'
                sys.argv = [str(pm / 'map3d' / 'diorama' / 'scene.py'), str(work), str(wr), str(samples)]
                g = runpy.run_path(sys.argv[0], run_name='__main__')
                shutil.move(str(work / f'ortho_{wr}.png'), str(out / name))
            else:                                           # the same scene, the camera over the next square
                import bpy
                sc, co = g['sc'], g['co']
                co.location = (sx, sy, top)
                sc.render.filepath = str(out / name)
                bpy.ops.render.render(write_still=True)
            squares.append(dict(file=name, row=j, col=i, cx=xa[i], cy=ya[j], size=side, px=wr))
            (out / 'land.json').write_text(json.dumps(dict(
                project=project, mpp=mpp, overlap=OVERLAP, rows=ny, cols=nx, squares=squares), indent=1))
            print(f'LAND {name}: {time.time() - t1:.0f} s ({time.time() - t0:.0f} s so far)', flush=True)
    print(f'LANDDONE {len(squares)} squares in {time.time() - t0:.0f} s -> {out}', flush=True)


if __name__ == '__main__':
    main()
