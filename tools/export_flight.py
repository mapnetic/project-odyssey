#!/usr/bin/env python3
"""A painted-map view as a flight scene (flight/): the picture, each pixel's distance, the ground's heights, the camera
and the sun, so a glider flying in real metres is drawn into the picture where it truly is (behind a crest when it is
behind it, its shadow on the slope under it).

  python tools/export_flight.py <painted-map> <project> <name> [width] [--relief] [--strip x,y,heading,length]

  <painted-map>/projects/<project>: camera.json (the classic camera: a vertical picture plane, the real heights), and
  - the diorama (the default): diorama_<W>px.png, diorama_depth_<W>px.npy (editor_files.py's, from the render's mist
    pass), diorama/scene.npz (the mesh rendered, the sun); the largest diorama unless a width is given;
  - --relief: the relief alone (the DEM), drawn here by the engine's own quick render (panorama.render: seconds; no
    diorama needed), 3840 px wide unless given: to try a scene before its diorama is made.
  -> flight/data/<name>/scene.jpg and scene.js (window.SCENE):
     W, H          the picture
     cam           x, y, z (m, the project's local metres, z above the sea), fx, fy (forward), rx, ry (right), tanT,
                   f (px), shift, R (the earth's radius with refraction): a point (x, y, z) is drawn at
                   d = px fx + py fy, u = W/2 + f (px rx + py ry) / d, v = H (0.5 + shift) + f ((cam.z - z') / d - tanT),
                   z' = z - (px^2 + py^2) / (2 R), px = x - cam.x, py = y - cam.y (panorama.Camera.project_xy)
     depth         step (px), nx, ny, unit (m), data: base64 of uint16, the ray's length from the camera to what the
                   picture shows at every step-th pixel (65535: the sky)
     ground        x0, y1 (the first row's north-west corner), cell (m), nx, ny, unit (m), data: base64 of uint16, the
                   heights drawn (rows from the north)
     sun           az, alt (degrees: where the sun stands in the picture)
     strip         the airstrip, when given: x, y (its middle), heading (degrees), length (m), z
"""
import base64
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
DEPTH_UNIT = 2.0          # m: the depth's step (65534 units: 131 km)
GROUND_UNIT = 0.1         # m: the heights' step
GROUND_CELL = 30.0        # m: the heights' grid at least this coarse (the mesh's own cell when coarser)
DEPTH_W = 960             # px: the depth kept about this wide


def b64(a):
    return base64.b64encode(np.ascontiguousarray(a).tobytes()).decode('ascii')


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if len(args) < 3:
        raise SystemExit(__doc__)
    pm, project, name = Path(args[0]).resolve(), args[1], args[2]
    strip = None
    if '--strip' in sys.argv:
        strip = [float(v) for v in sys.argv[sys.argv.index('--strip') + 1].split(',')]
        args = [a for a in args if a != sys.argv[sys.argv.index('--strip') + 1]]
    sys.path.insert(0, str(pm / 'engine'))
    import panorama as pa
    pdir = pm / 'projects' / project
    cj = json.loads((pdir / 'camera.json').read_text(encoding='utf-8'))
    if cj.get('photo') or cj.get('ground_view'):
        raise SystemExit('the flight scene takes the classic camera (panorama.py lock), not the photo camera')
    area, loc, relief = pa.load_relief(pdir)
    cam = pa.Camera(cj, loc)
    if abs(cam.exag - 1) > 1e-6:
        raise SystemExit('the flight scene needs the real heights (vertical_exaggeration 1)')
    out = HERE.parent / 'flight' / 'data' / name
    out.mkdir(parents=True, exist_ok=True)
    from scipy import ndimage as ndi
    if '--relief' in sys.argv:
        # the relief alone: the engine's quick render and its own depth (the forward distance), its side light
        W = int(args[3]) if len(args) > 3 else 3840
        heading = cj.get('from_deg', 0) + 180
        sun_az = min(((heading - 110) % 360, (heading + 110) % 360), key=lambda v: abs(((v - 180 + 180) % 360) - 180))
        sun_alt, source = 28.0, 'the relief alone (painted-map\'s engine)'
        im, d = pa.render(cam, relief, W, ss=2, sun=sun_az, sun_alt=sun_alt, haze_from=pa.area_far_depth(cam, area))
        im = im.convert('RGB')
        W, H = im.size
        f = cam.f(W)
        d = np.asarray(d, np.float64)
        if d.shape != (H, W):
            raise SystemExit(f'the relief\'s depth is {d.shape}, the picture {(H, W)}')
        vv, uu = np.mgrid[0:H, 0:W].astype(np.float64)
        a = (uu + 0.5 - W / 2) / f
        L = d * np.sqrt(1 + a * a + ((vv + 0.5 - H * (0.5 + cam.shift)) / f + cam.tan_t) ** 2)
        # the ground: the relief's heights on a grid over what the picture shows, a margin round it
        fin = np.isfinite(d)
        X = cam.x + d[fin] * (cam.fx + cam.rx * a[fin])
        Y = cam.y + d[fin] * (cam.fy + cam.ry * a[fin])
        cell = GROUND_CELL
        xs = np.arange(math.floor(X.min() / cell) * cell - 1500, X.max() + 1500 + cell, cell)
        ys = np.arange(math.ceil(Y.max() / cell) * cell + 1500, Y.min() - 1500 - cell, -cell)
        gx, gy = np.meshgrid(xs, ys)
        hh = relief.h(gx.ravel(), gy.ravel()).reshape(gx.shape)
        bad = ~np.isfinite(hh)
        if bad.any():
            hh = hh[tuple(ndi.distance_transform_edt(bad, return_distances=False, return_indices=True))]
        del vv, uu, gx, gy
    else:
        sizes = sorted(int(p.name.split('_')[1][:-6]) for p in pdir.glob('diorama_*px.png') if p.name.split('_')[1][:-6].isdigit())
        W = int(args[3]) if len(args) > 3 else (sizes[-1] if sizes else 0)
        pic = pdir / f'diorama_{W}px.png'
        if not pic.exists():
            raise SystemExit(f'no {pic}: make the diorama first (or --relief: the relief alone)')
        im = Image.open(pic).convert('RGB')
        W, H = im.size
        f = cam.f(W)
        # each pixel's distance: the ray's length (editor_files.py keeps the length over sqrt(1 + a^2), a the column's)
        d = np.load(pdir / f'diorama_depth_{W}px.npy').astype(np.float64)
        if d.shape != (H, W):
            raise SystemExit(f'diorama_depth_{W}px.npy is {d.shape}, the picture {(H, W)}')
        a = (np.arange(W)[None, :] + 0.5 - W / 2) / (W / 2) * cam.tan_half
        L = d * np.sqrt(1 + a * a)
        # the ground as rendered: scene.npz's mesh (drawn heights relative to the camera: the earth's curve put back)
        z = np.load(pdir / 'diorama' / 'scene.npz', allow_pickle=True)
        mx, my, mz = (z[k].astype(np.float64) for k in ('mesh_x', 'mesh_y', 'mesh_z'))
        hh = mz + (mx * mx + my * my) / (2 * pa.R_EFF)
        xs, ys = mx[0] + cam.x, my[:, 0] + cam.y              # (columns to the east, rows to the south)
        cell = float(xs[1] - xs[0])
        k = max(1, int(round(GROUND_CELL / cell)))
        hh, xs, ys = hh[::k, ::k], xs[::k], ys[::k]
        cell *= k
        sun_az, sun_alt, source = float(z['sun_az']), float(z['sun_alt']), 'painted-map diorama'
    im.save(out / 'scene.jpg', quality=90)
    step = max(1, int(round(W / DEPTH_W)))
    Ls = L[step // 2::step, step // 2::step]
    q = np.where(np.isfinite(Ls), np.clip(np.round(Ls / DEPTH_UNIT), 0, 65534), 65535).astype('<u2')
    g = np.clip(np.round(hh / GROUND_UNIT), 0, 65535).astype('<u2')

    # the check: the ground's height read from the picture's own distance against the mesh's, where the picture shows
    # open ground (the render and the game's projection agree when these do)
    vv, uu = np.mgrid[step // 2:H:step, step // 2:W:step].astype(np.float64)
    au = (uu + 0.5 - W / 2) / f
    bv = (vv + 0.5 - H * (0.5 + cam.shift)) / f + cam.tan_t
    dfw = Ls / np.sqrt(1 + au * au + bv * bv)
    X = cam.x + dfw * (cam.fx + cam.rx * au)
    Y = cam.y + dfw * (cam.fy + cam.ry * au)
    Z = cam.z - dfw * bv + ((X - cam.x) ** 2 + (Y - cam.y) ** 2) / (2 * pa.R_EFF)
    ok = np.isfinite(Ls)
    gi, gj = (ys[0] - Y[ok]) / cell, (X[ok] - xs[0]) / cell
    inside = (gi >= 0) & (gi <= hh.shape[0] - 1) & (gj >= 0) & (gj <= hh.shape[1] - 1)
    hm = ndi.map_coordinates(hh, [gi[inside], gj[inside]], order=1)
    diff = Z[ok][inside] - hm
    print(f'  the picture\'s distance against the ground\'s heights: the difference\'s median {np.median(diff):.1f} m, '
          f'half of them within {np.percentile(np.abs(diff - np.median(diff)), 50):.1f} m, 90% within '
          f'{np.percentile(np.abs(diff - np.median(diff)), 90):.1f} m ({inside.mean() * 100:.0f}% of the pixels on the mesh)')

    scene = dict(name=name, title=area.get('title') or area.get('name') or project, W=W, H=H,
                 cam=dict(x=cam.x, y=cam.y, z=cam.z, fx=cam.fx, fy=cam.fy, rx=cam.rx, ry=cam.ry, tanT=cam.tan_t, f=f,
                          shift=cam.shift, R=pa.R_EFF, from_deg=cj.get('from_deg'), tilt_deg=cj.get('tilt_deg')),
                 origin=[float(area['center'][0]), float(area['center'][1])] if 'center' in area else None,
                 depth=dict(step=step, nx=int(q.shape[1]), ny=int(q.shape[0]), unit=DEPTH_UNIT, data=b64(q)),
                 ground=dict(x0=float(xs[0]), y1=float(ys[0]), cell=cell, nx=int(g.shape[1]), ny=int(g.shape[0]),
                             unit=GROUND_UNIT, data=b64(g)),
                 sun=dict(az=sun_az, alt=sun_alt), source=source,
                 credit='Scene: ' + source + '. Map data © OpenStreetMap contributors (ODbL); relief and colours '
                        'contain modified Copernicus data; canopy height © Meta and World Resources Institute (CC BY 4.0).')
    if strip:
        sx, sy, hd, ln = strip
        sz = float(ndi.map_coordinates(hh, [[(ys[0] - sy) / cell], [(sx - xs[0]) / cell]], order=1)[0])
        scene['strip'] = dict(x=sx, y=sy, heading=hd, length=ln, z=round(sz, 1))
    (out / 'scene.js').write_text('window.SCENE = ' + json.dumps(scene, separators=(',', ':')) + ';\n', encoding='utf-8')
    print(f'  {out}: scene.jpg {W} x {H}, scene.js {(out / "scene.js").stat().st_size / 1e6:.1f} MB (the depth '
          f'{q.shape[1]} x {q.shape[0]}, the ground {g.shape[1]} x {g.shape[0]} at {cell:g} m; the sun from '
          f'{scene["sun"]["az"]:.0f} degrees, {scene["sun"]["alt"]:.0f} high)')


if __name__ == '__main__':
    main()
