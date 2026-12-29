#!/usr/bin/env python3
"""painted-map's own render, nothing added (Adrian, 29 Dec 2026: "without any filter... the pure render, without the painting's effect"):

    <a python with bpy> pure.py <scene.blend> <out> <px> [samples]     -> <out>_raw.png, <out>_under_raw.png (half as fine: the ground alone,
                                                                         in the shade of what stands on it)
scene.blend: tools/render.py with DRIVE_PARTS=scene
"""
import sys
import time

import bpy

blend, out, px = sys.argv[1], sys.argv[2], int(sys.argv[3])
t = time.time()
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
r = sc.render
h = r.resolution_y / r.resolution_x
sc.cycles.samples = int(sys.argv[4]) if len(sys.argv) > 4 else 16
for o in bpy.data.objects:                                       # (the ground's folds every 0.15 m: finer did not fit in 16 GB)
    for m in o.modifiers:
        if m.type == 'SUBSURF' and m.use_adaptive_subdivision:
            m.adaptive_pixel_size *= 3
for name, w in (('_raw', px), ('_under_raw', px // 2)):
    if name == '_under_raw':
        for o in sc.collection.all_objects:
            if o.type in ('MESH', 'CURVE', 'CURVES', 'POINTCLOUD') and o.name.split('.')[0] not in ('ground', 'rock', 'roadbed') and 'water' not in o.name:
                o.visible_camera = False
    r.resolution_x, r.resolution_y, r.resolution_percentage = w, round(w * h), 100
    r.filepath = out + name + '.png'
    bpy.ops.render.render(write_still=True)
    print('PURE', name, w, r.resolution_y, '%.0f s' % (time.time() - t), flush=True)
