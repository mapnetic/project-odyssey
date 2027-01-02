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
DRIVE_PARTS=relit: only these last (DRIVE_PARTS=top: only the two heights, when they are not there;
DRIVE_PARTS=shape: these and front; DRIVE_PARTS=picture: only the picture; DRIVE_PARTS=sun DRIVE_SUNS=15,17.5: the sun's light alone at these hours). DRIVE_LOOK=miniature: in that look of painted-map's
Finer than 0.1 m a pixel only what has edges is drawn so (front, tint, face); the light stays at 0.1 m (relit.py joins them)
"""
import json
import math
import os
import sys
import time

if '--' in sys.argv:                                      # (run inside Blender: blender -b -P render.py -- ...)
    sys.argv = [__file__] + sys.argv[sys.argv.index('--') + 1:]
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
for k in [k for k, m in sys.modules.items() if (getattr(m, '__file__', None) or '').startswith(os.path.join(pm, 'map3d'))]:
    del sys.modules[k]                                   # (they read the look as they are loaded: anew, now that it is set)
if os.environ.get('DRIVE_LOOK'):                         # (painted-map's looks.py: another look than the project's)
    os.environ['DIORAMA_LOOK'] = os.environ['DRIVE_LOOK']
t00 = time.time()
scene = os.path.join(pm, 'map3d', 'diorama', 'scene.py')
sys.argv = [scene, os.path.abspath(work), str(px), str(spp)]
sys.path.insert(0, os.path.dirname(scene))
g = {'__name__': '__main__', '__file__': scene}
exec(compile(open(scene, encoding='utf-8').read(), scene, 'exec'), g)

import bmesh  # noqa: E402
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
if os.environ.get('DRIVE_PARTS') == 'scene':             # (the scene as it stands, for the trial looks: looks/strokes.py, dunwall.py)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.abspath(out), 'scene.blend'), compress=False)
    os._exit(0)
W, H = sc.render.resolution_x, sc.render.resolution_y
LW = min(W, int(round(size / float(os.environ.get('DRIVE_LIGHT', '0.1')))))     # the light's width (DRIVE_LIGHT: m a dot, where only the shape of the place is wanted)
aspect = (sc.render.pixel_aspect_x, sc.render.pixel_aspect_y)
beauty = (sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.filter_width, sc.cycles.use_adaptive_sampling)
# (the ground's own folds, cut by the picture's pixels: at 0.05 m they took more than 16 GB: there every 0.3 m)
for o in objs:
    for m_ in o.modifiers:
        if m_.type == 'SUBSURF' and m_.use_adaptive_subdivision and m_.adaptive_space == 'PIXEL':
            k_ = max(1.0, 0.2 * W / size) if W / size > 10.5 or os.environ.get('DRIVE_PARTS') == 'sun' else 1.0
            k_ = float(os.environ.get('DRIVE_DICE', k_))        # (DRIVE_DICE=4: a coarse picture over a large window, in less memory)
            print('DRIVE dicing', o.name, m_.name, round(m_.adaptive_pixel_size, 2), 'px x', round(k_, 2), flush=True)
            m_.adaptive_pixel_size *= k_


def bed(dot):
    """the roads' beds folded every 0.2 m whatever the picture's dot (m): coarser, the level road cut into a slope slumps at its edges"""
    for o in objs:
        for m_ in o.modifiers:
            if base(o) == 'roadbed' and m_.type == 'SUBSURF' and m_.use_adaptive_subdivision:
                m_.adaptive_pixel_size = max(1.0, 0.2 / dot)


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


AT_ONCE = 3e6 if os.environ.get('DRIVE_PARTS') == 'sun' else 6e6                                            # pixels: more did not fit in 16 GB; so in pieces, each kept as it is
#                                                          done (parts/): begun again, only those that lack are drawn


def strips(name, w, h, over, draw):
    """draw(rows, columns) -> {name: array}, over the whole picture or piece by piece (over: pixels more on each side, for
    the denoiser); two or more side by side past 8192 pixels, the widest Blender gives"""
    kx = int(math.ceil(w / 8000))
    ky = int(math.ceil(w * h / kx / AT_ONCE))
    if kx * ky == 1:
        return draw(h, w)
    r_ = sc.render
    parts = os.path.join(out, 'parts')
    os.makedirs(parts, exist_ok=True)
    rows, cols = [round(h * i / ky) for i in range(ky + 1)], [round(w * i / kx) for i in range(kx + 1)]
    file = lambda i, j: os.path.join(parts, '%s_%d_%d_%d.npz' % (name, h, i, j))
    for i in range(ky):
        for j in range(kx):
            f = file(i, j)
            if os.path.exists(f):
                continue
            t = time.time()
            a, b = max(0, rows[i] - over), min(h, rows[i + 1] + over)              # (rows from the top)
            c, d = max(0, cols[j] - over), min(w, cols[j + 1] + over)
            r_.use_border = r_.use_crop_to_border = True
            r_.border_min_x, r_.border_max_x = (c + .3) / w, min(1.0, (d + .3) / w)        # (Blender cuts them to whole pixels)
            r_.border_min_y, r_.border_max_y = (h - b + .3) / h, min(1.0, (h - a + .3) / h)
            got = draw(b - a, d - c)
            r_.use_border = r_.use_crop_to_border = False
            np.savez(f + '.tmp.npz', **{n_: v[rows[i] - a:rows[i + 1] - a, cols[j] - c:cols[j + 1] - c] for n_, v in got.items()})
            os.replace(f + '.tmp.npz', f)
            print('DRIVE   %s piece %d of %d %.0f s' % (name, i * kx + j + 1, kx * ky, time.time() - t), flush=True)
    zs = [[np.load(file(i, j)) for j in range(kx)] for i in range(ky)]
    return {n_: np.concatenate([np.concatenate([z_[n_] for z_ in q], 1) for q in zs]) for n_ in zs[0][0].files}


def exr(f, rows, w):
    """an EXR's pixels, its first row the top"""
    im = bpy.data.images.load(os.path.join(out, f))
    assert (im.size[0], im.size[1]) == (w, rows), (f, tuple(im.size), w, rows)
    a = np.empty(im.size[0] * im.size[1] * im.channels, np.float32)
    im.pixels.foreach_get(a)
    a = a.reshape(im.size[1], im.size[0], im.channels)[::-1]
    bpy.data.images.remove(im)
    os.remove(os.path.join(out, f))
    return a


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

    def draw(rows, columns):
        bpy.ops.render.render(write_still=True)
        ex = [f for f in os.listdir(out) if f.startswith(name + '_') and f.endswith('.exr')]
        a = exr(ex[0], rows, columns)
        os.remove(sc.render.filepath)
        return {k: (a[..., ax] + (0.0, cy, 0.0)[ax]).astype(np.float32) for k, ax in axes.items()}
    got = strips(name, w, h, 0, draw)
    fo.mute = True
    for k, a in got.items():
        np.save(os.path.join(out, k + '.npy'), a)
        print('DRIVE %s %s %.1f..%.1f %.0f s' % (k, a.shape, np.nanmin(a), np.nanmax(a), time.time() - t), flush=True)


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

    def draw(rows, columns):
        bpy.ops.render.render(write_still=True)
        got = {}
        for b in of.values():
            f = [f for f in os.listdir(out) if f.startswith('layer_') and b in f and f.endswith('.exr')]
            got[b] = exr(f[0], rows, columns)[..., :3].astype(np.float16)
        os.remove(sc.render.filepath)
        return got
    got = strips(tag + '_'.join(of.values()), w, h, 24 if light else 0, draw)
    cy_.max_bounces, cy_.samples, cy_.use_denoising, cy_.filter_width, cy_.use_adaptive_sampling = was
    ng.nodes.remove(fo)
    ng.nodes.remove(rl)
    for b, a in got.items():
        np.save(os.path.join(out, tag + b + '.npy'), a)
        print('DRIVE %s%s %s mean %s %.0f s' % (tag, b, a.shape, a[::7, ::7].astype(np.float32).mean((0, 1)), time.time() - t), flush=True)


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


if os.environ.get('DRIVE_PARTS') == 'picture':
    picture('full', W)
    os._exit(0)
# the sun of some moments of the day, for good (Adrian, 28 Dec 2026: "take the dynamic shadows out, put the shadows rendered
# in Blender, they are much more realistic... 5 renders a day"): its light alone, white, with what it bounces, no sky
if os.environ.get('DRIVE_PARTS') == 'sun':
    import mathutils
    LAT, DECL, NOON = 46.52, -5.0, 13.0                  # (scripts/day.gd's)
    for l_ in sc.world.node_tree.nodes['Background'].outputs['Background'].links[:]:
        sc.world.node_tree.links.remove(l_)
    for h_ in os.environ['DRIVE_SUNS'].split(','):
        a_, l_, d_ = math.radians((float(h_) - NOON) * 15), math.radians(LAT), math.radians(DECL)
        to = mathutils.Vector((-math.cos(d_) * math.sin(a_), math.cos(l_) * math.sin(d_) - math.sin(l_) * math.cos(d_) * math.cos(a_),
                               math.sin(l_) * math.sin(d_) + math.cos(l_) * math.cos(d_) * math.cos(a_))).normalized()
        for o in sc.collection.all_objects:
            if o.type == 'LIGHT':
                assert o.data.type == 'SUN', o.name
                o.rotation_mode = 'QUATERNION'
                o.rotation_quaternion = (-to).to_track_quat('-Z', 'Y')
                o.data.color, o.data.energy, o.data.angle = (1, 1, 1), math.pi, math.radians(0.6)
        print('DRIVE sun at', h_, 'height %.1f degrees' % math.degrees(math.asin(to.z)), flush=True)
        layers('sun%s_' % h_.replace('.', 'p'), LW, round(H * LW / W), {'Image': 'lit'}, spp, True)
    os._exit(0)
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
if not all(os.path.exists(os.path.join(out, f)) for f in ('top_ground.npy', 'top_solid.npy')):
    cam.location = (u0 + size / 2 - cx, y0 + size / 2 - cy, 3000.0)
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.data.ortho_scale, cam.data.clip_start, cam.data.clip_end = size, 1.0, 6000.0
    sc.render.pixel_aspect_x = sc.render.pixel_aspect_y = 1.0
    for o in stand:
        o.hide_render = True
    bed(0.25)
    position('top_ground', n, n, {'top_ground': 2})
    for o in stand:
        o.hide_render = o.name in trees or base(o) == 'wires'           # (a cable stops no car)
    whole = []                                             # (nor the streets' own: painted-map's life.py, by their material)
    for o in stand:
        if o.type == 'MESH' and any(m and 'cable' in m.name for m in o.data.materials):
            thin = {i for i, m in enumerate(o.data.materials) if m and 'cable' in m.name}
            bm = bmesh.new()
            bm.from_mesh(o.data)
            gone = [f for f in bm.faces if f.material_index in thin]
            print('DRIVE no cables: %s, %d of %d faces' % (o.name, len(gone), len(bm.faces)), flush=True)
            bmesh.ops.delete(bm, geom=gone, context='FACES')
            whole.append((o, o.data))
            o.data = o.data.copy()
            bm.to_mesh(o.data)
            bm.free()
    position('top_solid', n, n, {'top_solid': 2})
    for o, m in whole:
        o.data = m
    for o in stand:
        o.hide_render = False
if os.environ.get('DRIVE_PARTS') == 'top':
    print('DRIVE done %.0f s' % (time.time() - t00), flush=True)
    os._exit(0)
cam.location, cam.rotation_euler, cam.data.ortho_scale, cam.data.clip_start, cam.data.clip_end = keep
# --- the map's view
sc.render.pixel_aspect_x, sc.render.pixel_aspect_y = aspect
bed(size / W)
position('front', W, H, {'front': 1})
if os.environ.get('DRIVE_PARTS') == 'shape':
    print('DRIVE done %.0f s' % (time.time() - t00), flush=True)
    os._exit(0)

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
