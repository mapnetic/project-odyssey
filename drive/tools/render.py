#!/usr/bin/env python3
"""One place of the drive probe, rendered by painted-map's own scene (scene.py, as it is: nothing in painted-map changes).

    <a python with bpy> render.py <painted-map> <chunk folder> <out> <u0> <v0> <size m> <px> [samples]

The scene is built once for the window (the map's parallel view: u = x, v = y sin 35 + z cos 35, in the project's
metres), then drawn several ways:
  top_ground, top_solid    straight down, 0.25 m: the height of the ground (roads and bridges with it), and of
                           everything solid on it (houses, fences, rails; no trees)      -> *.npy, float32, north first
  front                    the map's view: how far north (y) the thing seen at each pixel stands: what hides the car
  light_on, light_off      the ground alone, with and without the shadows of all that stands on it, a quarter size
  full                     the picture
  under                    the picture without trees, houses and fences but with their shadows, half size: shown round
                           the car where something hides it
  sky, tint, face          linear, half floats: the picture under the sky alone (no sun), the colours of things without any
                           light, and where each surface looks (x east, y north, z up); under_* the same without what
                           stands. The game puts the sun of any hour on them (pack.py, relit)
DRIVE_PARTS=relit: only these last
Finer than 0.1 m a pixel only what has edges is drawn so (front, tint, face); the light stays at 0.1 m (relit.py joins them)
"""
import json
import math
import os
import sys
import time

pm, work, out, u0, v0, size, px = sys.argv[1:8]
spp = int(sys.argv[8]) if len(sys.argv) > 8 else 16
u0, v0, size, px = float(u0), float(v0), float(size), int(px)
os.makedirs(out, exist_ok=True)
sys.path.insert(0, os.path.join(pm, 'map3d', 'diorama'))
import ortho  # noqa: E402

project = os.path.abspath(work).split(os.sep)[-4]
st = json.load(open(os.path.join(work, '..', '..', 'state.json')))
os.environ.update(ortho.env_for(st, dict(
    DIORAMA_TILE='%.3f,%.3f,%.3f,35.0,0' % (u0, v0, size), DIORAMA_TILE_OVER='0', DIORAMA_ORTHO_PAD='100',
    DIORAMA_ORTHO_LAYERS='-', DIORAMA_HEIGHTS='0')))
t00 = time.time()
scene = os.path.join(pm, 'map3d', 'diorama', 'scene.py')
sys.argv = [scene, os.path.abspath(work), str(px), str(spp)]
sys.path.insert(0, os.path.dirname(scene))
g = {'__name__': '__main__', '__file__': scene}
exec(compile(open(scene, encoding='utf-8').read(), scene, 'exec'), g)

import bpy  # noqa: E402
import numpy as np  # noqa: E402

sc, cx, cy = g['sc'], float(g['z']['cx']), float(g['z']['cy'])
cam = sc.camera
trees = set(g['TREE_OBJS_'])
DRAWN = ('MESH', 'CURVE', 'CURVES', 'POINTCLOUD')
objs = [o for o in sc.collection.all_objects if o.type in DRAWN and not o.hide_render]
base = lambda o: o.name.split('.')[0]
ground = [o for o in objs if base(o) in ('ground', 'rock', 'roadbed') or 'water' in base(o)]
stand = [o for o in objs if o not in ground]
print('DRIVE objects: ground', [o.name for o in ground], 'standing', [o.name for o in stand], flush=True)
W, H = sc.render.resolution_x, sc.render.resolution_y
LW = min(W, int(round(size / 0.1)))                      # the light's width
aspect = (sc.render.pixel_aspect_x, sc.render.pixel_aspect_y)
beauty = (sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.filter_width, sc.cycles.use_adaptive_sampling)
VIS = ('visible_camera',)
vis0 = {o.name: o.visible_camera for o in stand}


def picture(name, w):
    sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.filter_width, sc.cycles.use_adaptive_sampling = beauty
    sc.render.resolution_x, sc.render.resolution_y = w, round(H * w / W)
    sc.render.resolution_percentage = 100
    sc.render.pixel_aspect_x, sc.render.pixel_aspect_y = 1.0, sc.render.resolution_x * (H * aspect[1] / W) / sc.render.resolution_y
    if sc.render.pixel_aspect_y < 1.0:
        sc.render.pixel_aspect_x, sc.render.pixel_aspect_y = 1.0 / sc.render.pixel_aspect_y, 1.0
    sc.render.filepath = os.path.join(out, name + '.png')
    t = time.time()
    bpy.ops.render.render(write_still=True)
    print('DRIVE %s %dx%d %.0f s (%.0f s in all)' % (name, w, sc.render.resolution_y, time.time() - t, time.time() - t00), flush=True)


_pos = []


def position(name, w, h, axes):
    """the place of what is seen at each pixel (Cycles' position pass, one sample), the project's metres"""
    t = time.time()
    sc.view_layers[0].use_pass_position = True
    ng = sc.compositing_node_group
    if not _pos:
        rl = ng.nodes.new('CompositorNodeRLayers')
        fo = ng.nodes.new('CompositorNodeOutputFile')
        fo.format.media_type = 'IMAGE'
        fo.format.file_format = 'OPEN_EXR'
        fo.format.color_mode, fo.format.color_depth = 'RGB', '32'
        fo.file_output_items.new('RGBA', 'pos')
        ng.links.new(rl.outputs['Position'], fo.inputs['pos'])
        _pos.append(fo)
    fo = _pos[0]
    fo.mute = False
    fo.directory, fo.file_name = out + os.sep, name + '_'
    sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.filter_width, sc.cycles.use_adaptive_sampling = 1, False, 0.01, False
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = w, h, 100
    sc.render.filepath = os.path.join(out, name + '_pic.png')
    bpy.ops.render.render(write_still=True)
    fo.mute = True
    ex = [f for f in os.listdir(out) if f.startswith(name + '_') and f.endswith('.exr')]
    im = bpy.data.images.load(os.path.join(out, ex[0]))
    a = np.empty(im.size[0] * im.size[1] * im.channels, np.float32)
    im.pixels.foreach_get(a)
    a = a.reshape(im.size[1], im.size[0], im.channels)[::-1]
    for k, ax in axes.items():
        np.save(os.path.join(out, k + '.npy'), (a[..., ax] + (0.0, cy, 0.0)[ax]).astype(np.float32))
        print('DRIVE %s %s %.1f..%.1f %.0f s' % (k, a.shape, np.nanmin(a[..., ax]), np.nanmax(a[..., ax]), time.time() - t), flush=True)
    bpy.data.images.remove(im)
    for f in ex:
        os.remove(os.path.join(out, f))
    os.remove(sc.render.filepath)


def layers(tag, w, h, of, spp, light):
    """passes of one render, linear: {socket: name}; light: with the sky's light, denoised (else what needs none)"""
    t = time.time()
    vl = sc.view_layers[0]
    vl.use_pass_diffuse_color = vl.use_pass_normal = True
    ng = sc.compositing_node_group
    rl = ng.nodes.new('CompositorNodeRLayers')
    fo = ng.nodes.new('CompositorNodeOutputFile')
    fo.format.media_type = 'IMAGE'
    fo.format.file_format = 'OPEN_EXR'
    fo.format.color_mode, fo.format.color_depth = 'RGB', '32'
    fo.directory, fo.file_name = out + os.sep, 'layer_'
    for a, b in of.items():
        fo.file_output_items.new('RGBA', b)
        ng.links.new(rl.outputs[a], fo.inputs[b])
    cy_ = sc.cycles
    was = (cy_.max_bounces, cy_.samples, cy_.use_denoising, cy_.filter_width, cy_.use_adaptive_sampling)
    cy_.samples, cy_.use_denoising, cy_.filter_width, cy_.use_adaptive_sampling = spp, light, beauty[2], light and beauty[3]
    if not light:
        cy_.max_bounces = 0
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = w, h, 100
    sc.render.filepath = os.path.join(out, 'layer_pic.png')
    bpy.ops.render.render(write_still=True)
    cy_.max_bounces, cy_.samples, cy_.use_denoising, cy_.filter_width, cy_.use_adaptive_sampling = was
    ng.nodes.remove(fo)
    ng.nodes.remove(rl)
    os.remove(sc.render.filepath)
    for b in of.values():
        f = [f for f in os.listdir(out) if f.startswith('layer_') and b in f and f.endswith('.exr')]
        im = bpy.data.images.load(os.path.join(out, f[0]))
        a = np.empty(im.size[0] * im.size[1] * im.channels, np.float32)
        im.pixels.foreach_get(a)
        a = a.reshape(im.size[1], im.size[0], im.channels)[::-1, :, :3]
        np.save(os.path.join(out, tag + b + '.npy'), a.astype(np.float16))
        print('DRIVE %s%s %s mean %s %.0f s' % (tag, b, a.shape, a.mean((0, 1)), time.time() - t), flush=True)
        bpy.data.images.remove(im)
        os.remove(os.path.join(out, f[0]))


def relit(tag, w, h):
    lamps = [o for o in sc.collection.all_objects if o.type == 'LIGHT' and not o.hide_render]
    layers(tag, w, h, {'Diffuse Color': 'tint', 'Normal': 'face'}, 12 if LW == W else 8, False)
    for o in lamps:
        o.hide_render = True
    layers(tag, w * LW // W, round(h * LW / W), {'Image': 'sky'}, spp, True)
    for o in lamps:
        o.hide_render = False


def camera_sees(on):
    for o in stand:
        o.visible_camera = vis0[o.name] if on else False


if os.environ.get('DRIVE_PARTS') == 'relit':
    relit('', W, H)
    camera_sees(False)
    relit('under_', W // 2, H // 2)
    print('DRIVE done %.0f s' % (time.time() - t00), flush=True)
    os._exit(0)

# --- straight down over the window's ground: x u0..u0+size, y y0..y0+size, 0.25 m
y0 = float(os.environ.get('DRIVE_Y0', '-300'))
keep = (cam.location.copy(), cam.rotation_euler.copy(), cam.data.ortho_scale, cam.data.clip_start, cam.data.clip_end)
n = int(round(size / 0.25))
cam.location = (u0 + size / 2 - cx, y0 + size / 2 - cy, 3000.0)
cam.rotation_euler = (0.0, 0.0, 0.0)
cam.data.ortho_scale, cam.data.clip_start, cam.data.clip_end = size, 1.0, 6000.0
sc.render.pixel_aspect_x = sc.render.pixel_aspect_y = 1.0
for o in stand:
    o.hide_render = True
position('top_ground', n, n, {'top_ground': 2})
for o in stand:
    o.hide_render = o.name in trees or base(o) == 'wires'           # (a cable stops no car)
position('top_solid', n, n, {'top_solid': 2})
for o in stand:
    o.hide_render = False
cam.location, cam.rotation_euler, cam.data.ortho_scale, cam.data.clip_start, cam.data.clip_end = keep
# --- the map's view
sc.render.pixel_aspect_x, sc.render.pixel_aspect_y = aspect
position('front', W, H, {'front': 1})

json.dump(dict(u0=u0, v0=v0, size=size, px=[W, H], y0=y0, top=0.25,
               sun=[float(g['z']['sun_az']), float(g['z']['sun_alt'])]), open(os.path.join(out, 'place.json'), 'w'))
camera_sees(False)
picture('light_on', LW // 4)
for o in stand:
    o.hide_render = True
picture('light_off', LW // 4)
for o in stand:
    o.hide_render = False
camera_sees(True)
picture('full', LW if LW == W else LW // 2)               # (then only to fit the light by, and the small map)
relit('', W, H)
camera_sees(False)
picture('under', LW // 2 if LW == W else LW // 4)
relit('under_', W // 2, H // 2)
print('DRIVE done %.0f s' % (time.time() - t00), flush=True)
