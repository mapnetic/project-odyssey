"""The trees that fall when the woods over a ruin are cleared (Adrian: "the trees... so that one sees them being cut?"):
    <a python with bpy> tools/fell.py <painted-map> <project> <the woods' scene.blend> <houses.json> <place folder>
scene.blend: tools/render.py's with DRIVE_PARTS=scene and the ruins' file with "wild". Each plant of wild.py stands in it as a point: which, where, how high.
<place>/h/fall.webp: a row a kind and side (KINDS, falling east then west), CELL dots a cell, 0.1 m a dot for a tree 10 m high: it stands, falls in six, lies as a log.
<place>/h/trees.json: {house: [[kind, x, y, z, height], ...]}, the project's metres."""
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np

pm, project, blend, houses, out = sys.argv[1:6]
KINDS = ('birch', 'spruce', 'aspen', 'hazel')
FORM = dict(birch='birch', spruce='spruce', aspen='broadleaf', hazel='shrub')
WIDE = dict(birch=.18, spruce=.18, aspen=.20, hazel=.42)
BARK = dict(birch=(.62, .60, .54), spruce=(.16, .10, .06), aspen=(.30, .28, .20), hazel=(.2, .15, .1))
LEAN = (0, 7, 17, 32, 52, 74, 86)
CELL, ZERO, PX = (300, 180), (180, 60), .1                # dots; the foot of it from the left, from below
tmp = Path(blend).parent / 'cells'
tmp.mkdir(exist_ok=True)

bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
z = np.load(f'{pm}/projects/{project}/maptiles/chunks/0_0/scene.npz')
cx, cy = float(z['cx']), float(z['cy'])
H = json.loads(Path(houses).read_text())
at = np.array([q[:2] for q in H.values()])
plants, tint = {n: [] for n in H}, {k: [] for k in KINDS}
for o in bpy.data.objects:
    if not o.name.startswith('pts_wild_'):
        continue
    kind = o.name.split('_')[2]
    n = len(o.data.vertices)
    p, s, c = np.empty(n * 3, np.float32), np.empty(n * 3, np.float32), np.empty(n * 4, np.float32)
    o.data.vertices.foreach_get('co', p)
    o.data.attributes['scl'].data.foreach_get('vector', s)
    o.data.attributes['col'].data.foreach_get('color', c)
    kind = 'hazel' if kind == 'elder' else kind
    tint[kind].append(c.reshape(-1, 4)[:, :3])
    for (x, y, h_), (_, _, high) in zip(p.reshape(-1, 3), s.reshape(-1, 3)):
        d = np.hypot(*(at - [x + cx, y + cy]).T)
        if d.min() < 45:
            plants[list(H)[int(d.argmin())]].append([KINDS.index(kind), round(float(x) + cx, 1), round(float(y) + cy, 1), round(float(h_) + .3, 1), round(float(high), 1)])
Path(out, 'h', 'trees.json').write_text(json.dumps(plants))
print({n: len(v) for n, v in plants.items()}, flush=True)

sys.path[:0] = [pm + '/engine', pm + '/map3d/diorama']
import assets  # noqa: E402
proto = {k: bpy.data.objects[FORM[k] + '1'] for k in KINDS}
keep = set(proto.values())
for o in list(bpy.data.objects):
    if o not in keep and o.type not in ('LIGHT', 'EMPTY'):
        bpy.data.objects.remove(o)
bpy.ops.outliner.orphans_purge(do_recursive=True)


def plain(name, col):
    m = bpy.data.materials.new(name)
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value, b.inputs['Roughness'].default_value = (*col, 1), .9
    return m


bpy.ops.mesh.primitive_plane_add(size=300)
floor = bpy.context.object
floor.data.materials.append(plain('floor', (.10, .13, .04)))
floor.is_shadow_catcher = True
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
sc.collection.objects.link(cam)
sc.camera = cam
SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))
cam.data.type, cam.data.ortho_scale, cam.data.clip_end = 'ORTHO', CELL[0] * PX, 2000
cam.rotation_euler = (math.radians(55), 0, 0)
u, v = (CELL[0] / 2 - ZERO[0]) * PX, (CELL[1] / 2 - ZERO[1]) * PX
cam.location = (u, v * SP - 300 * CP, v * CP + 300 * SP)
r = sc.render
r.resolution_x, r.resolution_y, r.resolution_percentage = *CELL, 100
r.pixel_aspect_x = r.pixel_aspect_y = 1
r.use_border = r.use_crop_to_border = False
r.film_transparent = True
r.image_settings.file_format, r.image_settings.color_mode, r.image_settings.color_depth = 'PNG', 'RGBA', '8'
r.use_compositing = False
sc.cycles.samples = 48
for i, k in enumerate(KINDS):
    col = np.concatenate(tint[k]).mean(0)
    ob = assets.instance_points('fall_' + k, proto[k], [(0, 0, -.05)], [(WIDE[k] * 10, WIDE[k] * 10, 10)], [col], np.array([.6]), sc.collection)
    ob.hide_render = False
    bark = plain('bark_' + k, BARK[k])
    for side in (0, 1):
        s = 1 - 2 * side
        parts = []
        if k != 'hazel':
            for r1, r2, l, place, turn in ((.17, .09, 7.0, (s * 4.1, .1, .17), (0, s * math.pi / 2, .04)), (.18, .17, .3, (0, 0, .15), (0, 0, 0))):
                bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=r1, radius2=r2, depth=l, location=place, rotation=turn)
                c = bpy.context.object
                c.data.materials.append(bark)
                c.data.materials.append(plain('cut', (.70, .52, .30)))
                for q in c.data.polygons:
                    q.material_index = int(len(q.vertices) > 4)
                parts.append(c)
        for f in range(8):
            ob.hide_render = f == 7
            for c in parts:
                c.hide_render = f < 7
            if f < 7:
                ob.rotation_euler = (0, s * math.radians(LEAN[f]), 0)
            r.filepath = str(tmp / f'{i * 2 + side}_{f}.png')
            bpy.ops.render.render(write_still=True)
        for c in parts:
            bpy.data.objects.remove(c)
    ob.hide_render = True
    print(k, flush=True)

from PIL import Image  # noqa: E402
import ortho  # noqa: E402
st = dict(ortho.load(project), levels=[0.48875245451927185, 1.0])
all_ = np.zeros((CELL[1] * len(KINDS) * 2, CELL[0] * 8, 4), np.uint8)
for a in range(len(KINDS) * 2):
    for f in range(8):
        q = np.asarray(Image.open(tmp / f'{a}_{f}.png').convert('RGBA')).copy()
        rgb = ortho.finish(np.where(q[..., 3:] > 8, q[..., :3], 70).astype(np.uint8), st)[0]
        dark = q[..., :3].max(2) < 10                     # (its shadow on the grass)
        q[..., :3] = np.where(dark[..., None], (12, 15, 20), rgb)
        q[..., 3] = np.where(dark, np.clip(q[..., 3].astype(float) - 40, 0, 255) * .95, q[..., 3])          # (not the faint shade all round it)
        all_[a * CELL[1]:(a + 1) * CELL[1], f * CELL[0]:(f + 1) * CELL[0]] = q
Image.fromarray(all_, 'RGBA').save(Path(out, 'h', 'fall.webp'), quality=88, method=6)
print('FELL', Path(out, 'h', 'fall.webp').stat().st_size, flush=True)
import os  # noqa: E402
os._exit(0)
