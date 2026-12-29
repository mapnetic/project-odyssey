#!/usr/bin/env python3
"""Only what the screen can show round a road, rendered (Adrian, 29 Dec 2026: "as in Euro Truck Simulator, we keep to the road"):

    <a python with bpy> strip.py <painted-map> <project> <scene.blend> <out folder> <u0> <v0> <size m> <columns> [m of picture above and below the road: 38] [samples: 12]

scene.blend: tools/render.py's with DRIVE_PARTS=scene, for the same window. 0.05 m a dot; the ground under what stands: 0.1 m. In columns, each as high as
the road in it asks: <u>_raw.png, <u>_under_raw.png and strip.json (where each lies, how long it took). Painted-map's own light, as pure.py.
STRIP_ONLY=3: only that column. STRIP_Y=-362,178: only the road between these y (the place's own ground). A high column is drawn in pieces.
"""
import json
import math
import os
import sys
import time

import bpy
import numpy as np

pm, project, blend, out = sys.argv[1:5]
u0, v0, size, cols = float(sys.argv[5]), float(sys.argv[6]), float(sys.argv[7]), int(sys.argv[8])
half = float(sys.argv[9]) if len(sys.argv) > 9 else 38.0
spp = int(sys.argv[10]) if len(sys.argv) > 10 else 12
SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))
PX, OVER = 0.05, 24                                       # (over: dots more on each side, for the denoiser)
sys.path[:0] = [os.path.join(pm, 'engine')]
import landcover as lc  # noqa: E402

pr = os.path.join(pm, 'projects', project)
z = np.load(os.path.join(pr, 'maptiles', 'chunks', '0_0', 'scene.npz'))
tx, ty, tz = z['tree_x'] + z['cx'], z['tree_y'] + z['cy'], z['tree_z']
only = [float(v_) for v_ in os.environ.get('STRIP_Y', '-1e9,1e9').split(',')]
road = []                                                 # the main road's points in the window, every 5 m: u, v
for kind, w, m, *_ in lc.load_lines(os.path.join(pr, 'lines.npz')):
    if kind not in ('primary', 'secondary'):
        continue
    m = np.asarray(m, float)
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(m, axis=0).T))]
    q = np.arange(0, t[-1], 5.0)
    for x, y in zip(np.interp(q, t, m[:, 0]), np.interp(q, t, m[:, 1])):
        if u0 - 5 <= x <= u0 + size + 5 and only[0] <= y <= only[1]:
            i = np.argsort(np.hypot(tx - x, ty - y))[:5]  # (its height: that of the trees nearest to it)
            road.append((x, y * SP + float(np.median(tz[i])) * CP))
road = np.array(road)
road = road[(road[:, 1] > v0) & (road[:, 1] < v0 + size * SP)]
print('STRIP road %d points, v %.0f..%.0f' % (len(road), road[:, 1].min(), road[:, 1].max()), flush=True)

os.makedirs(out, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
r = sc.render
tall = r.resolution_y / r.resolution_x
sc.cycles.samples = spp
r.use_persistent_data = True
beds = []                                                 # (but the roads' beds: every 0.2 m, or the level road slumps at its edges)
for o in bpy.data.objects:                                # (as pure.py: finer folds do not fit in 16 GB)
    for m in o.modifiers:
        if m and m.type == 'SUBSURF' and m.use_adaptive_subdivision:
            m.adaptive_pixel_size *= 3
            if o.name.split('.')[0] == 'roadbed':
                beds.append(m)
f = os.path.join(out, 'strip.json')
done = json.load(open(f)) if os.path.exists(f) else []
for under in (False, True):
    if under:
        for o in sc.collection.all_objects:
            if o.type in ('MESH', 'CURVE', 'CURVES', 'POINTCLOUD') and o.name.split('.')[0] not in ('ground', 'rock', 'roadbed') and 'water' not in o.name:
                o.visible_camera = False
    k = 2 if under else 1
    for m in beds:
        m.adaptive_pixel_size = 0.2 / (PX * k)
    W = round(size / PX / k)
    H = round(W * tall)
    r.resolution_x, r.resolution_y, r.resolution_percentage = W, H, 100
    top = v0 + size * SP
    for c in range(cols):
        if os.environ.get('STRIP_ONLY') and str(c) not in os.environ['STRIP_ONLY'].split(','):
            continue
        a, b = u0 + size * c / cols, u0 + size * (c + 1) / cols
        q = road[(road[:, 0] >= a - 6) & (road[:, 0] <= b + 6)]
        if not len(q):
            continue
        lo, hi = max(v0, q[:, 1].min() - half), min(top, q[:, 1].max() + half)
        y0, y1 = round((top - hi) / PX / 2) * 2 // k, round((top - lo) / PX / 2) * 2 // k      # rows from the top, whole in both sizes
        x0, x1 = round((a - u0) / PX / 2) * 2 // k, round((b - u0) / PX / 2) * 2 // k
        y1 = min(y1, H)
        name = '%d%s_raw.png' % (round(a), '_under' if under else '')
        if os.path.exists(os.path.join(out, name)):
            continue
        from PIL import Image
        t = time.time()
        whole = Image.new('RGB', (x1 - x0, y1 - y0))
        kn = int(math.ceil((y1 - y0) / 1700))                  # (more than some 3 million dots at once did not fit in 16 GB)
        cut = [y0 + (y1 - y0) * i // kn for i in range(kn + 1)]
        for ya, yb in zip(cut, cut[1:]):
            part = os.path.join(out, 'part_%s_%d.png' % (name[:-4], ya))
            if not os.path.exists(part):
                X0, X1, Y0, Y1 = max(0, x0 - OVER), min(W, x1 + OVER), max(0, ya - OVER), min(H, yb + OVER)
                r.use_border = r.use_crop_to_border = True
                r.border_min_x, r.border_max_x = (X0 + .3) / W, min(1.0, (X1 + .3) / W)
                r.border_min_y, r.border_max_y = (H - Y1 + .3) / H, min(1.0, (H - Y0 + .3) / H)
                r.filepath = os.path.join(out, 'tmp_' + name)
                tp = time.time()
                bpy.ops.render.render(write_still=True)
                im = Image.open(r.filepath).convert('RGB')
                assert im.size == (X1 - X0, Y1 - Y0), (im.size, X1 - X0, Y1 - Y0)
                im.crop((x0 - X0, ya - Y0, x1 - X0, yb - Y0)).save(part)
                os.remove(r.filepath)
                print('STRIP   %s %d..%d %.0f s' % (name, ya, yb, time.time() - tp), flush=True)
            whole.paste(Image.open(part), (0, ya - y0))
        whole.save(os.path.join(out, name))
        t = time.time() - t
        done.append(dict(file=name, u=u0 + x0 * PX * k, top=top - y0 * PX * k, m=PX * k, s=round(t)))
        json.dump(done, open(f, 'w'))
        print('STRIP %s %dx%d %.0f s, %.1f million dots' % (name, x1 - x0, y1 - y0, t, (x1 - x0) * (y1 - y0) / 1e6), flush=True)
