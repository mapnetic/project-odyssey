"""The trees that are laid over the map after its render: python sprites.py <painted-map> <out folder> <sun az> <sun alt>"""
import math, sys, json
from pathlib import Path
import bpy, mathutils
import numpy as np
pm, out, az, alt = sys.argv[1], Path(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
sys.path[:0] = [pm + '/engine', pm + '/map3d/diorama', pm + '/map3d']
import assets, look
KINDS = dict(birch=('birch', (150, 172, 72), (1.05, 1.05, 1.0), .17), spruce=('spruce', None, (1, 1, 1), .17), aspen=('broadleaf', (96, 134, 62), (1.02, 1.12, 1), .19), hazel=('shrub', (120, 140, 60), (1.3, 1.35, 1.1), .42),
             lime=('broadleaf', (116, 154, 60), (1, 1, 1), .40), beech=('broadleaf', (116, 158, 52), (1, 1, 1), .46))
lin = lambda c: np.where(np.asarray(c) / 255 <= .04045, np.asarray(c) / 255 / 12.92, ((np.asarray(c) / 255 + .055) / 1.055) ** 2.4)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
hid = bpy.data.collections.new('hid'); sc.collection.children.link(hid)
T = assets.build_trees(hid, lambda c: tuple(lin(c)))
for o in hid.objects: o.hide_render = True
a, h = math.radians(90 - az), math.radians(alt)
D = (math.cos(a) * math.cos(h), math.sin(a) * math.cos(h), math.sin(h))
sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 6.5; sun.angle = math.radians(1.2); sun.color = (1.0, .88, .74)
so = bpy.data.objects.new('sun', sun); sc.collection.objects.link(so)
so.rotation_mode = 'QUATERNION'; so.rotation_quaternion = mathutils.Vector([-q for q in D]).to_track_quat('-Z', 'Y')
sc.world = w = bpy.data.worlds.new('w')
sky = w.node_tree.nodes.new('ShaderNodeTexSky'); sky.sky_type = 'MULTIPLE_SCATTERING'; sky.sun_disc = False
sky.sun_elevation = h; sky.sun_rotation = math.pi / 2 - a
w.node_tree.links.new(sky.outputs['Color'], w.node_tree.nodes['Background'].inputs['Color'])
w.node_tree.nodes['Background'].inputs['Strength'].default_value = .12
bpy.ops.mesh.primitive_plane_add(size=300)
f = bpy.context.object; f.is_shadow_catcher = True
CELL, ZERO, PX = (320, 180), (200, 50), .1
SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type, cam.data.ortho_scale, cam.data.clip_end = 'ORTHO', CELL[0] * PX, 2000
cam.rotation_euler = (math.radians(55), 0, 0)
u, v = (CELL[0] / 2 - ZERO[0]) * PX, (CELL[1] / 2 - ZERO[1]) * PX
cam.location = (u, v * SP - 300 * CP, v * CP + 300 * SP)
r = sc.render; r.engine = 'CYCLES'; sc.cycles.samples = 40; sc.cycles.use_denoising = False
r.resolution_x, r.resolution_y, r.film_transparent = *CELL, True
r.image_settings.file_format, r.image_settings.color_mode = 'PNG', 'RGBA'
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Punchy'
rng = np.random.default_rng(4)
only = sys.argv[5:] 
for k, (fam, c, m, wide) in KINDS.items():
    c = c or (70, 92, 52)
    for n in range(12):
        name = f'{k}_{n}'
        if only and name not in only: continue
        col = np.clip(look.crown_colour(lin(c)) * m * rng.uniform(.82, 1.18) * rng.uniform(.93, 1.07, 3), 0, 1)
        W = wide * 10 * rng.uniform(.9, 1.25)
        o = assets.instance_points(name, T[(fam, n % 4)], [(0, 0, -.05)], [(W, W, 10)], [col], np.array([rng.uniform(0, 6.28)]), sc.collection)
        r.filepath = str(out / f'{name}.png'); bpy.ops.render.render(write_still=True)
        o.hide_render = True
print('done', flush=True)
