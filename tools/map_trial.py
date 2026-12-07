"""A trial of the RTS map: one window of the land seen obliquely by a parallel camera, rendered by painted-map.

  python tools/map_trial.py <painted-map> <source project> <new project> <x,y> <side m> <pitch> <width> [width ...]

The camera is painted-map's game map camera (DIORAMA_TILE: looking north, <pitch> degrees down, every pixel the same
width on the ground), made for the first prototype's tiles and brought onto the latest realism on painted-map's
branch claude/magical-davinci-5b946l. The source project's data are copied (its local metres kept: <x,y> is the
window's middle in them), the telephoto camera the engine culls by is written as tile.py writes it, then prep,
Blender and the finish run as diorama.py runs them, at each width given (the studio's settings: Realistic, parcels
from the satellite; RTS_SUN=HH:MM, 09:30 unless given; no clouds: seen from above, those in the sky lie over the
land as white patches, RTS_CLOUDS=sky to have them). Writes projects/<new project>/rts_<W>px.png and .json.
painted-map must be on that branch (or one with DIORAMA_TILE) and its Python must have bpy.
"""
import json, math, os, shutil, subprocess, sys, time
from pathlib import Path
import numpy as np

pm, src_name, name = Path(sys.argv[1]).resolve(), sys.argv[2], sys.argv[3]
cx0, cy0 = (float(v) for v in sys.argv[4].split(','))
S, PITCH = float(sys.argv[5]), float(sys.argv[6])
widths = [int(w) for w in sys.argv[7:]]
MARGIN_M, CAM_M = 400.0, 10000.0
sys.path.insert(0, str(pm / 'engine'))
import panorama as pa
ENV = dict(os.environ, DIORAMA_NO_OPEN='1', PYTHONUNBUFFERED='1', DIORAMA_ROCK='1', DIORAMA_CREST='soft',
           DIORAMA_BIG='auto', DIORAMA_CLOUDS=os.environ.get('RTS_CLOUDS', '0'), DIORAMA_ROADS='1', DIORAMA_WATER='1', DIORAMA_MEADOW='natural',
           DIORAMA_FIELDS='parcels', DIORAMA_REALISM='1', DIORAMA_SUN=os.environ.get('RTS_SUN', '09:30'))


def run(cmd, env=ENV):
    print('  > ' + ' '.join(str(c) for c in cmd), flush=True)
    p = subprocess.run([str(c) for c in cmd], env=env, cwd=pm)
    if p.returncode:
        raise SystemExit(f'stopped: the step above failed (exit {p.returncode})')


src, pdir = pa.PROJECTS / src_name, pa.PROJECTS / name
pdir.mkdir(exist_ok=True)
for f in sorted(src.iterdir()):
    if f.is_file() and f.suffix in ('.npz', '.json', '.none') and not f.name.startswith(('camera', 'diorama', 'footprint')):
        shutil.copy2(f, pdir / f.name)
if (src / 'osm').is_dir():
    shutil.copytree(src / 'osm', pdir / 'osm', dirs_exist_ok=True)
for n in ('canopy.npz', 'real_trees.npz'):
    if (src / 'map3d' / n).exists():
        (pdir / 'map3d').mkdir(exist_ok=True)
        shutil.copy2(src / 'map3d' / n, pdir / 'map3d' / n)
area, loc, relief = pa.load_relief(pdir)
sp, cp = math.sin(math.radians(PITCH)), math.cos(math.radians(PITCH))
cot = cp / sp
# the window on the picture plane (u = x, v = y sin + z cos): centred on (cx0, cy0) at its ground's height
zc = float(relief.h(np.array([cx0]), np.array([cy0]))[0])
u0, v0 = cx0 - S / 2, (cy0 * sp + zc * cp) - S * sp / 2
ya = v0 / sp                                   # (the window's rows as ground at height 0: y = v / sin)
X, Y = np.meshgrid(np.linspace(u0 - 1000, u0 + S + 1000, 60), np.linspace(ya - 2500 - 3000 * cot, ya + S + 2500, 80))
H = relief.h(X.ravel(), Y.ravel())
zlo, zhi = float(np.nanmin(H)), float(np.nanmax(H))
gx0, gx1 = u0 - MARGIN_M, u0 + S + MARGIN_M
gy0, gy1 = ya - zhi * cot - MARGIN_M, ya + S - zlo * cot + MARGIN_M
cx, cy = (gx0 + gx1) / 2, (gy0 + gy1) / 2
print(f'{name}: window u {u0:.0f}..{u0 + S:.0f}, v {v0:.0f}..{v0 + S * sp:.0f} ({PITCH:g} degrees down); ground '
      f'{zlo:.0f}-{zhi:.0f} m; prepared {gx1 - gx0:.0f} x {gy1 - gy0:.0f} m', flush=True)
# the telephoto camera (what the engine culls by): looking north PITCH down at the window's middle, CAM_M away
tx = cx
zt = float(relief.h(np.array([cx]), np.array([ya + S / 2]))[0])
ty = ya + S / 2 - zt * cot
zt = float(relief.h(np.array([tx]), np.array([ty]))[0])
camx, camy, camz = tx, ty - CAM_M, zt + CAM_M * math.tan(math.radians(PITCH))
c = dict(position=dict(zip(('lat', 'lon'), (float(v) for v in loc.ll(camx, camy))), alt=camz),
         target=dict(zip(('lat', 'lon'), (float(v) for v in loc.ll(tx, ty))), alt=zt),
         fov_horizontal_deg=2 * math.degrees(math.atan((gx1 - gx0) / 2 / CAM_M)), aspect=1.0, vertical_shift=0.0,
         vertical_exaggeration=1.0, from_deg=180.0, tilt_deg=PITCH, distance_km=round(CAM_M / 1000, 2),
         project=area['name'], version=1, format='tile', locked='tile',
         note='position and target in WGS84 (lat, lon) and metres above sea level; the RTS trial\'s telephoto')
cam = pa.Camera(c, loc)
Wc = 1000
xs = np.array([gx0, gx1, gx0, gx1, cx]); ys = np.array([gy0, gy0, gy1, gy1, cy])
# the near side is nearer the camera than its target, so wider in its picture: the view widened till all the ground
# prepared is in it (else the engine leaves the window's near corners out)
uu = np.concatenate([cam.project_xy(xs, ys, np.full(xs.size, zz), Wc)[0] for zz in (zlo, zhi)])
r = float(np.max(np.abs(uu - Wc / 2))) / (Wc / 2)
c['fov_horizontal_deg'] = 2 * math.degrees(math.atan(math.tan(math.radians(c['fov_horizontal_deg'] / 2)) * r * 1.03))
cam = pa.Camera(c, loc)
vv = []
for zz in (zlo, zhi):
    _, v_, _ = cam.project_xy(xs, ys, np.full(xs.size, zz), Wc)
    vv.append(v_)
vv = np.concatenate(vv)
c['aspect'] = Wc / (2 * float(np.max(np.abs(vv - Wc / 2))) * 1.05)
(pdir / 'camera.json').write_text(json.dumps(c, indent=2), encoding='utf-8')
t0 = time.time()
run([sys.executable, pm / 'engine' / 'panorama.py', 'render', name, '--style', 'painted', '--width', '3840',
     '--depth-only', '--season', 'summer'])
env = dict(ENV, DIORAMA_TILE=f'{u0},{v0},{S},{PITCH}')
HERE = pm / 'map3d' / 'diorama'
sys.path.insert(0, str(HERE))
import diorama as dio
from PIL import Image
for W in widths:
    t1 = time.time()
    run([sys.executable, HERE / 'prep.py', name, str(W)], env)
    work = pdir / 'diorama'
    run([sys.executable, HERE / 'scene.py', work, str(W), '16'], env)
    dio.full_size(work, str(W), False)
    run([sys.executable, HERE / 'post.py', name, str(W)], env)
    im = Image.open(pdir / f'diorama_{W}px.png')
    o = (im.width - W) // 2
    Hh = int(round(W * sp))
    im.crop((o, o, o + W, o + Hh)).save(pdir / f'rts_{W}px.png')
    json.dump(dict(u0=u0, v0=v0, size=S, pitch=PITCH, width=W, height=Hh), open(pdir / f'rts_{W}px.json', 'w'))
    print(f'RTS {W}px: {S / W:.2f} m a pixel, {time.time() - t1:.0f} s -> {pdir / f"rts_{W}px.png"}', flush=True)
print(f'RTSDONE {time.time() - t0:.0f} s', flush=True)
