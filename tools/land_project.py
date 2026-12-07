"""The project the land from above is rendered from: a project's own data under a camera high above it.

  python tools/land_project.py <painted-map> <project> [new project = <project>_top] [km south = 60]

painted-map's diorama leaves out of a scene what its camera does not see (the trees and houses behind a crest or
out of the picture). From the glider's seat everything is seen, so the land (tools/land_render.py) is rendered from
a second project: the same area's data, and a camera far in the south and high up, looking steeply down, the whole
detail ground in its picture. This makes that project in <painted-map>/projects: the data copied (the relief, the
vegetation, the houses, OpenStreetMap's files, the trees' maps), the camera written. Then, in painted-map, with the
studio's settings as for the scene (README, "The scene") and DIORAMA_SUN=HH:MM, the scene's own hour:

  python engine/panorama.py render <new project> --style painted --width 3840 --depth-only --season summer
  python map3d/diorama/prep.py <new project> 7680
  python <here>/land_render.py <painted-map> <new project> 4.2 2688 16

(7680: the diorama thins its trees by how large they are in the picture; at this width a pixel is about as much
ground as in a scene of 3840 px seen from near, so the same trees stay.)
"""
import datetime
import json
import math
import shutil
import sys
from pathlib import Path

import numpy as np

ASPECT = 0.5           # the picture: twice as high as wide (the ground's depth fills its height)
MARGIN = 1.10          # the ground's box this much inside the picture


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    pm, project = Path(sys.argv[1]).resolve(), sys.argv[2]
    new = sys.argv[3] if len(sys.argv) > 3 else project + '_top'
    south = float(sys.argv[4]) * 1000 if len(sys.argv) > 4 else 60000.0
    sys.path.insert(0, str(pm / 'engine'))
    import panorama as pa
    src, dst = pa.PROJECTS / project, pa.PROJECTS / new
    if not (src / 'area.json').exists():
        raise SystemExit(f'there is no project {src}')
    # the data: what the area's download and the engine made of it; not the camera, not the renders and not what
    # the diorama's preparation writes (it makes its own)
    dst.mkdir(exist_ok=True)
    n = 0
    for f in sorted(src.iterdir()):
        if f.is_file() and f.suffix in ('.npz', '.json', '.none') and not f.name.startswith(
                ('camera', 'diorama', 'footprint')):
            shutil.copy2(f, dst / f.name)
            n += 1
    if (src / 'osm').is_dir():
        shutil.copytree(src / 'osm', dst / 'osm', dirs_exist_ok=True)
    for name in ('canopy.npz', 'real_trees.npz'):
        if (src / 'map3d' / name).exists():
            (dst / 'map3d').mkdir(exist_ok=True)
            shutil.copy2(src / 'map3d' / name, dst / 'map3d' / name)
    # the camera (the classic one: a vertical picture plane): in the south, over the middle's meridian
    area, loc, relief = pa.load_relief(dst)
    g = relief.det
    cx, cy = 0.5 * (g.x0 + g.x1), 0.5 * (g.y0 + g.y1)
    hw, hh = 0.5 * (g.x1 - g.x0), 0.5 * (g.y1 - g.y0)
    h_t = float(relief.h(np.array([cx]), np.array([cy]))[0])
    d1, d2 = south - hh, south + hh                                  # to the ground's near edge and its far one
    tan_half = MARGIN * hw / d1
    up = (2 * tan_half / ASPECT) / MARGIN / (1 / d1 - 1 / d2)        # so high that the box's depth fills the height
    fov = 2 * math.degrees(math.atan(tan_half))
    # the picture's middle: between the near edge's row and the far edge's
    shift = 0.5 * ((1 / d1 - 1 / south) - (1 / south - 1 / d2)) * up / (2 * tan_half / ASPECT)
    pl, po = loc.ll(cx, cy - south)
    tl, to = loc.ll(cx, cy)
    data = dict(position=dict(lat=float(pl), lon=float(po), alt=round(h_t + up, 1)),
                target=dict(lat=float(tl), lon=float(to), alt=round(h_t, 1)), fov_horizontal_deg=fov, aspect=ASPECT,
                vertical_shift=-shift, vertical_exaggeration=1.0, from_deg=180.0,
                tilt_deg=round(math.degrees(math.atan(up / south)), 1), distance_km=round(south / 1000, 2),
                project=area['name'], version=1, format='1x2',
                locked=datetime.datetime.now().isoformat(timespec='seconds'),
                note='position and target in WGS84 (lat, lon) and metres above sea level')
    (dst / 'camera.json').write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding='utf-8')
    # what it sees: the whole ground must lie in the picture
    cam = pa.Camera(data, loc)
    W = 3840
    H = cam.size(W)[1]
    X, Y = np.meshgrid(np.linspace(g.x0, g.x1, 400), np.linspace(g.y0, g.y1, 400))
    u, v, d = cam.project_xy(X.ravel(), Y.ravel(), relief.h(X.ravel(), Y.ravel()), W)
    inside = u.min() >= 0 and u.max() <= W and v.min() >= 0 and v.max() <= H
    print(f'{dst}: {n} files of data, the camera {south / 1000:g} km south and {up / 1000:.1f} km up, fov {fov:.1f}, '
          f'looking {math.degrees(math.atan(up / d2)):.0f} to {math.degrees(math.atan(up / d1)):.0f} degrees down')
    print(f'  the ground {(g.x1 - g.x0) / 1000:.1f} x {(g.y1 - g.y0) / 1000:.1f} km in its picture: across '
          f'{u.min() / W:.2f} to {u.max() / W:.2f}, down {v.min() / H:.2f} to {v.max() / H:.2f}'
          f'{"" if inside else "  NOT ALL OF IT INSIDE"}; a pixel at 7680 px: '
          f'{d.min() * 2 * cam.tan_half / 7680:.1f} to {d.max() * 2 * cam.tan_half / 7680:.1f} m of ground')
    if not inside:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
