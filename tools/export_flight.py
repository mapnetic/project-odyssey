#!/usr/bin/env python3
"""A painted-map view as a flight scene (flight/): the picture, each pixel's distance, the ground's heights, the camera
and the sun, so a glider flying in real metres is drawn into the picture where it truly is (behind a crest when it is
behind it, its shadow on the slope under it).

  python tools/export_flight.py <painted-map> <project> <name> [width] [--relief] [--strip x,y,heading,length]
                                [--wind from,speed] [--land <project of the land>]

  <painted-map>/projects/<project>: camera.json (the classic camera: a vertical picture plane, the real heights), and
  - the diorama (the default): diorama_<W>px.png, diorama_depth_<W>px.npy (editor_files.py's, from the render's mist
    pass), diorama/scene.npz (the mesh rendered, the sun); the largest diorama unless a width is given;
  - --relief: the relief alone (the DEM), drawn here by the engine's own quick render (panorama.render: seconds; no
    diorama needed), 3840 px wide unless given: to try a scene before its diorama is made.
  -> for the game (godot/): godot/data/<name>/scene.jpg, scene.json (all below but the grids' data) and the grids
     as raw little-endian uint16: depth.u16, ground.u16, ridge.u16; and the land seen from straight above, for
     the cockpit view (scene.json's land: x0, y1, px, nx, ny, and its pieces, land_<row>_<col>.jpg, where each lies):
     --land <project>: the diorama rendered straight down (tools/land_render.py's squares, land_rendered below),
     else the engine's colours on the relief, lit (land_of below);
     for the browser's flight test (flight/, the first one): flight/data/<name>/scene.jpg and scene.js (window.SCENE,
     the grids' data in it as base64 of the same uint16):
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
     air           the air over the scene (air_of below; --wind from,speed: degrees it blows from, m/s; 300,7 unless
                   given): wind, base (m: no thermal rises over it), sink (m/s: the air between the thermals),
                   thermals ([x, y, the foot's height, the core's rise in m/s, the radius, the top] each), ridge (the
                   wind's rise at the ground on a grid as the ground's: x0, y1, cell, nx, ny, unit, zero, data, and
                   scale: the height in m over which it fades)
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

LAND_PX = 10.0            # m per pixel: the land seen from straight above (the cockpit view lays it on the ground)
LAND_PIECE = 4096         # px: a piece of the land at most this wide and high (a texture every graphics card takes)
LAND_OVER = 32            # px: the pieces lie this much over each other (a corner of the ground reads one piece only)
LAND_EDGE = 16            # px: a rendered square's rim left out where another square has the place (the denoiser's)

# the air (air_of)
AIR_CELL = 60.0           # m: the air's grid
WARM = {                  # how much of the sun on it a ground gives to the air over it (dry, bare, dark: much)
    'water': 0.0, 'wetland': 0.1, 'alder, willow': 0.15, 'sessile oak': 0.22, 'beech': 0.22, 'fir': 0.3, 'spruce': 0.3,
    'dwarf pine': 0.45, 'shrubs': 0.5, 'orchard, vineyard': 0.5, 'meadow': 0.6, 'alpine meadow': 0.65, 'farmland': 0.8,
    'settlement': 0.9, 'scree': 0.95, 'rock wall': 1.0}
WARM_OTHER = 0.4          # a ground not in the list
THERMAL_CATCH = 250.0     # m: a thermal gathers the warmth of about this far round it
THERMAL_APART = 900.0     # m: two thermals at least this far apart
THERMAL_W = (1.2, 4.2)    # m/s: the rise in a thermal's core, the weakest kept and the strongest
THERMAL_R = (160.0, 50.0)  # m: a thermal's radius, and more per m/s of its rise
THERMAL_TOP = (900.0, 450.0)   # m: a thermal's height over its foot, and more per m/s of its rise
AIR_BASE = 3000.0         # m above the sea: no thermal rises over it
AIR_SINK = 0.3            # m/s: the air between the thermals comes down
RIDGE_SMOOTH = 150.0      # m: the slopes the wind feels
RIDGE_EFF = 0.7           # of the wind's own climb along the slope
RIDGE_W = (-3.5, 4.5)     # m/s: the wind's fall in the lee and its rise on the windward slope, at most
RIDGE_SCALE = 350.0       # m: the height above the ground over which the wind's rise fades (to 1/e)
VALLEY_WIND = 0.3         # of the wind, on the valley's floor (all of it from 60% of the relief up)


def b64(a):
    return base64.b64encode(np.ascontiguousarray(a).tobytes()).decode('ascii')


def air_of(pm, pdir, xs, ys, hh, cell, sun_az, sun_alt, wind_from, wind_speed, shown):
    """The air over the scene, from what makes it move: the ground drawn (hh on xs, ys: rows from the north), the sun
    in the picture, what covers the ground (the project's vegetation.npz) and the wind.
    - The thermals: the sun on each piece of ground (its slope against the sun; nothing in a cast shadow) times how
      much of it that ground gives to the air (WARM: rock, scree, houses and fields much; woods little; water none),
      gathered over THERMAL_CATCH: a thermal stands at each place warmer than all within THERMAL_APART, moved up the
      slope to the spur's top (where the warm air breaks off), the stronger the warmer. Only where the picture shows
      the ground (shown(x, y, z) -> bool).
    - The wind on the slopes: its speed times the slope it meets (rising on the windward side, falling in the lee),
      weaker on the valley's floor.
    -> the scene's 'air' (without its ridge's data) and the ridge's grid (uint16)."""
    from scipy import ndimage as ndi
    sys.path.insert(0, str(pm / 'engine'))
    import panorama as pa
    import rules
    k = max(1, int(round(AIR_CELL / cell)))
    h = ndi.gaussian_filter(hh, 0.5 * k)[::k, ::k]
    xa, ya, ca = xs[::k], ys[::k], cell * k
    X, Y = np.meshgrid(xa, ya)
    d_row, d_col = np.gradient(h, ca)
    gx, gy = d_col, -d_row                                  # to the east, to the north
    # the sun on the slope, nothing where a mountain stands between
    az, alt = math.radians(sun_az), math.radians(sun_alt)
    sx, sy, sz = math.sin(az) * math.cos(alt), math.cos(az) * math.cos(alt), math.sin(alt)
    lit = np.clip((-gx * sx - gy * sy + sz) / np.sqrt(1 + gx * gx + gy * gy), 0, None)
    shade = np.zeros(h.shape, bool)
    for t in np.arange(ca, 5000.0, ca):
        over = ndi.map_coordinates(h, [(ya[0] - (Y + math.cos(az) * t)) / ca, (X + math.sin(az) * t - xa[0]) / ca],
                                   order=1, mode='nearest')
        shade |= over > h + t * math.tan(alt) + 10
    lit[shade] = 0
    # what the ground gives to the air
    warm = np.full(h.shape, WARM_OTHER)
    if (pdir / 'vegetation.npz').exists():
        cls = pa.Layer(pdir / 'vegetation.npz').sample(X.ravel(), Y.ravel(), 0).reshape(h.shape).astype(int)
        table = np.array([WARM.get(name, WARM_OTHER) for name, _ in rules.VEG])
        ok = (cls > 0) & (cls < len(table))
        warm[ok] = table[cls[ok]]
    heat = ndi.gaussian_filter(lit * warm, THERMAL_CATCH / ca)
    # the thermals
    n = int(round(THERMAL_APART / ca))
    seen = shown(X, Y, h)
    peak = (heat == ndi.maximum_filter(heat, size=2 * n + 1)) & seen
    lo, hi = np.percentile(heat[seen], 55), heat[peak].max()
    hs = ndi.gaussian_filter(h, 2)
    thermals = []
    for i, j in zip(*np.nonzero(peak & (heat > lo))):
        w = THERMAL_W[0] + (THERMAL_W[1] - THERMAL_W[0]) * ((heat[i, j] - lo) / (hi - lo)) ** 0.8
        for _ in range(5):                                  # up the slope to the spur's top, 300 m at most
            a, b = max(i - 1, 0), max(j - 1, 0)
            win = hs[a:i + 2, b:j + 2]
            q = np.unravel_index(win.argmax(), win.shape)
            if win[q] < hs[i, j] + 3:
                break
            i, j = a + q[0], b + q[1]
        thermals.append([round(float(xa[j])), round(float(ya[i])), round(float(h[i, j])), round(float(w), 2),
                         round(THERMAL_R[0] + THERMAL_R[1] * w),
                         round(min(AIR_BASE, h[i, j] + THERMAL_TOP[0] + THERMAL_TOP[1] * w))])
    thermals.sort(key=lambda t: -t[3])
    # the wind on the slopes
    hs = ndi.gaussian_filter(h, RIDGE_SMOOTH / ca)
    d_row, d_col = np.gradient(hs, ca)
    wf = math.radians(wind_from)
    valley, crest = np.percentile(hs, 10), np.percentile(hs, 99)
    speed = wind_speed * np.clip(VALLEY_WIND + (1 - VALLEY_WIND) * (hs - valley) / (0.6 * (crest - valley)), VALLEY_WIND, 1)
    ridge = np.clip(RIDGE_EFF * speed * (-math.sin(wf) * d_col + math.cos(wf) * d_row), *RIDGE_W)
    #                                    (it blows to (-sin, -cos); to the north is -d_row)
    print(f'  the air: {len(thermals)} thermals ({sum(t[3] >= 3 for t in thermals)} of 3 m/s or more; the strongest '
          f'{thermals[0][3]:.1f} m/s at {thermals[0][:3]}), the ground in the sun {np.mean(lit[seen] > 0) * 100:.0f}% of '
          f'what is shown; the wind from {wind_from:g} degrees, {wind_speed:g} m/s: rising up to {ridge[seen].max():.1f} m/s, '
          f'falling to {ridge[seen].min():.1f} m/s')
    return dict(wind=dict(frm=wind_from, speed=wind_speed), base=AIR_BASE, sink=AIR_SINK, thermals=thermals,
                ridge=dict(x0=float(xa[0]), y1=float(ya[0]), cell=ca, nx=int(ridge.shape[1]), ny=int(ridge.shape[0]),
                           unit=0.01, zero=32768, scale=RIDGE_SCALE)), \
        np.clip(np.round(ridge / 0.01) + 32768, 0, 65535).astype('<u2')


def land_of(pm, pdir, relief, xs, ys, sun_az, sun_alt):
    """The land seen from straight above, over the ground's grid (xs, ys: rows from the north): every place in the
    colour of what covers it (the project's vegetation.npz in the engine's own class colours, the classes' edges
    wavy as the engine reads them; the relief's colours by height, rock where steep, where it says nothing) and lit
    as the engine lights the relief (the sun in the picture on the slope, the cast shadows). The cockpit view lays
    it on the ground: from the seat the land looks as the engine paints it. (The land of a scene with no diorama
    rendered from above: land_rendered below is the other.)
    -> its description (x0, y1: the first pixel's middle; px: metres per pixel; nx, ny) and the picture."""
    from PIL import Image
    from scipy import ndimage as ndi
    sys.path.insert(0, str(pm / 'engine'))
    import panorama as pa
    import landcover as lc
    import rules
    az, alt = math.radians(sun_az), math.radians(sun_alt)
    L = np.array([math.sin(az) * math.cos(alt), math.cos(az) * math.cos(alt), math.sin(alt)], np.float32)
    for g in (relief.det, relief.wide):
        g.cast_shadow(L, 1.0, cell=max(30.0, g.res * 2))
    xa = np.arange(xs[0], xs[-1] + LAND_PX / 2, LAND_PX)
    ya = np.arange(ys[0], ys[-1] - LAND_PX / 2, -LAND_PX)
    layer = pa.Layer(pdir / 'vegetation.npz') if (pdir / 'vegetation.npz').exists() else None
    warp = pa.class_warp(layer) if layer is not None else None
    elev = np.array([p[0] for p in pa.PALETTE], np.float32)
    cols = np.array([p[1] for p in pa.PALETTE], np.float32)
    base = np.empty((len(ya), len(xa), 3), np.float32)
    shade = np.empty((len(ya), len(xa)), np.float32)
    for r in range(0, len(ya), 256):
        X, Y = np.meshgrid(xa, ya[r:r + 256])
        px, py = X.ravel(), Y.ravel()
        th, gx, gy, sh = (np.nan_to_num(v) for v in relief.fields(px, py, ('h', 'gx', 'gy', 'sh')))
        nrm = 1 / np.sqrt(gx * gx + gy * gy + 1)
        lam = np.clip((-gx * L[0] - gy * L[1] + L[2]) * nrm, 0, 1) * (1 - pa.SHADOW_DEPTH * sh)
        col = np.stack([np.interp(th, elev, cols[:, k]) for k in range(3)], 1)
        rock = 1 / (1 + np.exp(-(np.degrees(np.arctan(np.hypot(gx, gy))) - 38) / 4))
        col = col * (1 - rock[:, None]) + pa.ROCK * rock[:, None]
        if layer is not None:
            cls = layer.sample(*warp(px, py), lc.OUTSIDE)
            known = (cls != lc.OUTSIDE) & (cls > 0) & (cls < len(rules.VEG))
            col[known] = rules.colours(cls[known])
        base[r:r + 256] = col.reshape(X.shape + (3,))
        shade[r:r + 256] = (0.42 + 0.78 * lam + 0.10 * (nrm - 0.7)).reshape(X.shape)
    base = ndi.gaussian_filter(base, (0.8, 0.8, 0))         # the classes' edges a little soft, as paint is
    im = Image.fromarray(np.clip(base * shade[..., None], 0, 255).astype(np.uint8))
    return dict(x0=float(xa[0]), y1=float(ya[0]), px=LAND_PX, nx=len(xa), ny=len(ya)), im


def finish_of(raw, finished):
    """What the diorama's finish (post.py: the air between the camera and the land, the grade) does to its render's
    colours, as one linear change: finished = raw M + c, by least squares over the picture's middle (its rim is
    darkened by the finish). raw, finished: the render as Blender wrote it and the picture made of it.
    -> (M 3 x 3, c 3), and how far the change leaves the finished picture's colours (rms, of 255)."""
    a = np.asarray(Image.open(raw).convert('RGB'), np.float32)
    b = np.asarray(Image.open(finished).convert('RGB'), np.float32)
    if a.shape != b.shape:
        raise SystemExit(f'{raw.name} is {a.shape[1]} x {a.shape[0]}, {finished.name} {b.shape[1]} x {b.shape[0]}')
    h, w = a.shape[:2]
    a, b = (v[int(0.2 * h):int(0.8 * h):3, int(0.2 * w):int(0.8 * w):3].reshape(-1, 3) for v in (a, b))
    A = np.c_[a, np.ones(len(a), np.float32)]
    sol = np.linalg.lstsq(A, b, rcond=None)[0]
    return (sol[:3], sol[3]), float(np.sqrt(((A @ sol - b) ** 2).mean()))


def land_rendered(pm, project, xs, ys, finish=None):
    """The land as the diorama renders it from straight above: tools/land_render.py's squares of <project> joined (in
    the strips where two lie over each other, one fades into the other) and cut to the ground's grid (xs, ys).
    finish: (M, c) of finish_of, the scene's own finish given to the land's colours (the squares are renders as
    Blender wrote them: no air, no grade), so the land from the seat has the colours of the land in the picture.
    -> its description (x0, y1: the first pixel's middle; px: metres per pixel; nx, ny) and the picture (an array)."""
    ldir = pm / 'projects' / project / 'diorama' / 'land'
    if not (ldir / 'land.json').exists():
        raise SystemExit(f'no {ldir / "land.json"}: render the land first (tools/land_render.py)')
    meta = json.loads((ldir / 'land.json').read_text())
    mpp, over, rows, cols = float(meta['mpp']), int(meta['overlap']), int(meta['rows']), int(meta['cols'])
    sq = {(q['row'], q['col']): q for q in meta['squares']}
    if len(sq) != rows * cols:
        raise SystemExit(f'the land of {project}: {len(sq)} of its {rows * cols} squares rendered')
    wr = int(sq[0, 0]['px'])
    step = wr - over
    acc = np.zeros((rows * wr - (rows - 1) * over, cols * wr - (cols - 1) * over, 3), np.float32)
    wsum = np.zeros(acc.shape[:2], np.float32)
    ramp = np.clip((np.arange(wr) - LAND_EDGE + 1) / max(1, over - 2 * LAND_EDGE), 1e-3, 1).astype(np.float32)
    ramp = np.minimum(ramp, ramp[::-1])                     # a square's weight: least at its rim, whole inside
    for (r, c), q in sq.items():
        a = np.asarray(Image.open(ldir / q['file']).convert('RGB'), np.float32)
        if a.shape[:2] != (wr, wr):
            raise SystemExit(f'{q["file"]} is {a.shape[1]} x {a.shape[0]}, not {wr} px a side')
        w = ramp[:, None] * ramp[None, :]
        acc[r * step:r * step + wr, c * step:c * step + wr] += a * w[..., None]
        wsum[r * step:r * step + wr, c * step:c * step + wr] += w
    acc /= wsum[..., None]
    del wsum
    mx0 = sq[0, 0]['cx'] - sq[0, 0]['size'] / 2             # the whole's west and north edges
    my1 = sq[0, 0]['cy'] + sq[0, 0]['size'] / 2
    ia = max(0, int(math.floor((xs[0] - mx0) / mpp)))
    ib = min(acc.shape[1], int(math.ceil((xs[-1] - mx0) / mpp)))
    ja = max(0, int(math.floor((my1 - ys[0]) / mpp)))
    jb = min(acc.shape[0], int(math.ceil((my1 - ys[-1]) / mpp)))
    if ib - ia < 2 or jb - ja < 2:
        raise SystemExit(f'the land of {project} does not lie over the scene\'s ground')
    short = max(mx0 + ia * mpp - xs[0], xs[-1] - (mx0 + ib * mpp), ys[0] - (my1 - ja * mpp), (my1 - jb * mpp) - ys[-1])
    if short > mpp:
        print(f'  (the land rendered ends {short:.0f} m before the ground\'s edge: its last pixels go on to it)')
    acc = acc[ja:jb, ia:ib]
    if finish is not None:
        for r in range(0, acc.shape[0], 512):               # (in bands: the whole is hundreds of MB)
            acc[r:r + 512] = acc[r:r + 512] @ finish[0] + finish[1]
    im = np.clip(acc + 0.5, 0, 255).astype(np.uint8)
    return dict(x0=mx0 + (ia + 0.5) * mpp, y1=my1 - (ja + 0.5) * mpp, px=mpp, nx=ib - ia, ny=jb - ja), im


def land_pieces(land, im, folder):
    """The land's picture written in pieces a graphics card takes whole (LAND_PIECE px at most), each a little over
    its neighbours: land_<row>_<col>.jpg, and in the description cols_at, rows_at (the pixels where one piece's part of
    the ground ends and the next one's begins) and pieces (rows of: file, i, j: its first pixel's column and row in the
    whole, nx, ny); and colour, the land's own colour on the whole (the game's flat land beyond the scene)."""
    for old in folder.glob('land*.jpg'):
        old.unlink()
    im = np.asarray(im)
    ny, nx = im.shape[:2]
    nc, nr = math.ceil(nx / (LAND_PIECE - 2 * LAND_OVER)), math.ceil(ny / (LAND_PIECE - 2 * LAND_OVER))
    land['colour'] = [round(float(v) / 255, 3) for v in im[::4, ::4].reshape(-1, 3).mean(0)]   # the whole's own
    land['cols_at'] = [round(k * nx / nc) for k in range(nc + 1)]
    land['rows_at'] = [round(k * ny / nr) for k in range(nr + 1)]
    land['pieces'] = []
    for r in range(nr):
        row = []
        for c in range(nc):
            i0, i1 = max(0, land['cols_at'][c] - LAND_OVER), min(nx, land['cols_at'][c + 1] + LAND_OVER)
            j0, j1 = max(0, land['rows_at'][r] - LAND_OVER), min(ny, land['rows_at'][r + 1] + LAND_OVER)
            name = f'land_{r}_{c}.jpg'
            Image.fromarray(im[j0:j1, i0:i1]).save(folder / name, quality=88)
            row.append(dict(file=name, i=i0, j=j0, nx=i1 - i0, ny=j1 - j0))
        land['pieces'].append(row)
    return land


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if len(args) < 3:
        raise SystemExit(__doc__)
    pm, project, name = Path(args[0]).resolve(), args[1], args[2]
    strip, wind = None, [300.0, 7.0]
    if '--strip' in sys.argv:
        strip = [float(v) for v in sys.argv[sys.argv.index('--strip') + 1].split(',')]
        args = [a for a in args if a != sys.argv[sys.argv.index('--strip') + 1]]
    if '--wind' in sys.argv:
        wind = [float(v) for v in sys.argv[sys.argv.index('--wind') + 1].split(',')]
        args = [a for a in args if a != sys.argv[sys.argv.index('--wind') + 1]]
    land_project = None
    if '--land' in sys.argv:
        land_project = sys.argv[sys.argv.index('--land') + 1]
        args = [a for a in args if a != land_project]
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
    out, gd = HERE.parent / 'flight' / 'data' / name, HERE.parent / 'godot' / 'data' / name
    out.mkdir(parents=True, exist_ok=True)
    gd.mkdir(parents=True, exist_ok=True)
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
    im.save(gd / 'scene.jpg', quality=90)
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
                 depth=dict(step=step, nx=int(q.shape[1]), ny=int(q.shape[0]), unit=DEPTH_UNIT),
                 ground=dict(x0=float(xs[0]), y1=float(ys[0]), cell=cell, nx=int(g.shape[1]), ny=int(g.shape[0]),
                             unit=GROUND_UNIT),
                 sun=dict(az=sun_az, alt=sun_alt), source=source,
                 credit='Scene: ' + source + '. Map data © OpenStreetMap contributors (ODbL); relief and colours '
                        'contain modified Copernicus data; canopy height © Meta and World Resources Institute (CC BY 4.0).')
    if strip:
        sx, sy, hd, ln = strip
        sz = float(ndi.map_coordinates(hh, [[(ys[0] - sy) / cell], [(sx - xs[0]) / cell]], order=1)[0])
        scene['strip'] = dict(x=sx, y=sy, heading=hd, length=ln, z=round(sz, 1))

    def shown(x, y, z):                                     # the picture shows the ground there (in its frame)
        px, py = x - cam.x, y - cam.y
        dd = px * cam.fx + py * cam.fy
        u = W / 2 + f * (px * cam.rx + py * cam.ry) / dd
        v = H * (0.5 + cam.shift) + f * ((cam.z - (z - (px * px + py * py) / (2 * pa.R_EFF))) / dd - cam.tan_t)
        return (dd > 0) & (u > 0.02 * W) & (u < 0.98 * W) & (v > 0.02 * H) & (v < 0.98 * H)
    scene['air'], ridge = air_of(pm, pdir, xs, ys, hh, cell, sun_az, sun_alt, wind[0], wind[1], shown)
    # the game's: the scene without the grids' data, the grids beside it
    if land_project:
        finish, raw = None, pdir / 'diorama' / f'cycles_{W}.png'
        if '--relief' not in sys.argv and raw.exists():
            finish, off = finish_of(raw, pdir / f'diorama_{W}px.png')
            print(f'  the finish of the picture given to the land (it follows the picture\'s colours within {off:.1f} of 255)')
        scene['land'], land = land_rendered(pm, land_project, xs, ys, finish)
    else:
        scene['land'], land = land_of(pm, pdir, relief, xs, ys, sun_az, sun_alt)
    land_pieces(scene['land'], land, gd)
    (gd / 'scene.json').write_text(json.dumps(scene, indent=1), encoding='utf-8')
    import hide                                             # (no name, source or origin in the game: tools/scenes)
    hide.scrub(gd)
    for file, grid in (('depth.u16', q), ('ground.u16', g), ('ridge.u16', ridge)):
        np.ascontiguousarray(grid).tofile(gd / file)
    land_desc = scene.pop('land')                           # (the browser's scene does not use it)
    # the browser's: the grids' data in the scene
    scene['depth']['data'], scene['ground']['data'], scene['air']['ridge']['data'] = b64(q), b64(g), b64(ridge)
    (out / 'scene.js').write_text('window.SCENE = ' + json.dumps(scene, separators=(',', ':')) + ';\n', encoding='utf-8')
    lp = [p for row in land_desc['pieces'] for p in row]
    print(f'  {gd}: scene.jpg, scene.json, depth.u16, ground.u16, ridge.u16, the land {land_desc["nx"]} x '
          f'{land_desc["ny"]} at {land_desc["px"]:g} m a pixel in {len(lp)} piece{"s" if len(lp) > 1 else ""} '
          f'({sum(f.stat().st_size for f in gd.iterdir()) / 1e6:.1f} MB)')
    print(f'  {out}: scene.jpg {W} x {H}, scene.js {(out / "scene.js").stat().st_size / 1e6:.1f} MB (the depth '
          f'{q.shape[1]} x {q.shape[0]}, the ground {g.shape[1]} x {g.shape[0]} at {cell:g} m; the sun from '
          f'{scene["sun"]["az"]:.0f} degrees, {scene["sun"]["alt"]:.0f} high)')


if __name__ == '__main__':
    main()
