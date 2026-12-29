#!/usr/bin/env python3
"""A trial look (Adrian, 28 Dec 2026: "can we make the render in the style of Dishonored?"): worn and heavy, painted by hand,
muted; real tiles, plaster and boards under a low warm sun and a cold sky; wet cobbles, dry grass, taller houses, some windows lit.

    <a python with bpy> dunwall.py <scene.blend> <data folder> <out.png> <u0> <v0> <size m> <px> [samples]

scene.blend as for strokes.py. The last step (brush()) gathers the picture in dabs that keep the edges, and grades it.
"""
import json
import math
import os
import sys
import time
from pathlib import Path

import bpy
import mathutils
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

blend, data, out = sys.argv[1:4]
u0, v0, size = (float(a) for a in sys.argv[4:7])
px, spp = int(sys.argv[7]), int(sys.argv[8]) if len(sys.argv) > 8 else 24
t0 = time.time()
R = np.random.default_rng(5)
SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))


def brush(src, dst, r):
    """dabs: of eight sectors round each pixel the calmest counts most (Kuwahara's, softened); then the grade"""
    a = np.asarray(Image.open(src).convert('RGB'), np.float32) / 255
    y, x = np.mgrid[-r:r + 1, -r:r + 1]
    d, th = np.hypot(x, y), np.arctan2(y, x)
    num = den = 0
    for i in range(8):
        k = np.exp(-(d / (r * .6)) ** 2) * (np.cos(th - i * math.pi / 4) > .70) * (d <= r)
        k[r, r] = 1
        k = (k / k.sum()).astype(np.float32)
        m = np.stack([ndi.convolve(a[..., c], k, mode='nearest') for c in range(3)], -1)
        s = sum(ndi.convolve(a[..., c] ** 2, k, mode='nearest') - m[..., c] ** 2 for c in range(3))
        w = (1 / (1e-4 + np.maximum(s, 0)) ** 2.5)[..., None]
        num, den = num + m * w, den + w
    p = num / den
    p = p + .55 * (p - ndi.gaussian_filter(p, (1.6, 1.6, 0)))                 # (the dabs' edges)
    l = (p @ np.array((.30, .59, .11), np.float32))[..., None]
    p = l + (p - l) * 1.04
    cold, warm = np.array((.86, 1.02, 1.08)), np.array((1.08, 1.0, .86))
    k = np.clip(l * 1.5, 0, 1)
    p = p * (cold * (1 - k) + warm * k)
    p = np.clip(p, 0, 1)
    p = p + (np.array((.035, .050, .055)) * (1 - p) ** 6)                    # (no black: a cold dark)
    Image.fromarray((np.clip(p, 0, 1) * 255 + .5).astype(np.uint8)).save(dst)


if blend == 'brush':                                             # (only the last step: brush <in.png> <out.png> 0 0 0 <radius>)
    brush(data, out, px)
    sys.exit()

bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
data = Path(data)
pl = json.loads((data / 'place.json').read_text())
lin = lambda c: np.where(np.asarray(c) <= .04045, np.asarray(c) / 12.92, ((np.asarray(c, float) + .055) / 1.055) ** 2.4)
rgb = lambda h: tuple(float(q) for q in lin(np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255))
n = int(pl['height_n'])
HG = np.fromfile(data / 'height.f32', np.float32).reshape(n, n)
SU = np.asarray(Image.open(data / 'surface.png'))


def height(x, y):
    c = pl['size'] / n
    return ndi.map_coordinates(HG, [(pl['y0'] + pl['size'] - np.asarray(y)) / c - .5, (np.asarray(x) - pl['u0']) / c - .5], order=1, mode='nearest')


def surface(x, y):
    c = pl['size'] / SU.shape[0]
    return SU[((pl['y0'] + pl['size'] - y) / c).astype(int).clip(0, SU.shape[0] - 1), ((x - pl['u0']) / c).astype(int).clip(0, SU.shape[1] - 1)]


def noise_of(cell):
    g = R.uniform(0, 1, (300, 300))
    return lambda x, y: ndi.map_coordinates(g, [(x / cell) % 298, (y / cell) % 298], order=1)


zm = float(height([u0 + size / 2], [(v0 + size * SP / 2 - 133 * CP) / SP])[0])
x0, x1 = u0 - 5, u0 + size + 5
y0, y1 = (v0 - zm * CP) / SP - 8, (v0 + size * SP - zm * CP) / SP + 6

# --- taller houses
TALL = float(os.environ.get('TALL', '1.24'))                      # (1: as they stand in the game)
for o in bpy.data.objects:
    if o.name == 'houses' or o.name.startswith('pts_open'):
        me = o.data
        a = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get('co', a)
        a = a.reshape(-1, 3)
        g = height(a[:, 0], a[:, 1])
        near = (abs(a[:, 0] - u0 - size / 2) < 200) & (abs(a[:, 1] - (y0 + y1) / 2) < 200)
        a[near, 2] = g[near] + (a[near, 2] - g[near]) * TALL
        me.vertices.foreach_set('co', a.ravel())
        if o.name != 'houses':
            s = me.attributes['scl']
            b = np.empty(len(s.data) * 3, np.float32)
            s.data.foreach_get('vector', b)
            b.reshape(-1, 3)[:, 2] *= TALL
            s.data.foreach_set('vector', b)
        me.update()

# --- one coat over every material: muted, mottled by hand, dirt that runs down, dark in the corners
gr = bpy.data.node_groups.new('worn', 'ShaderNodeTree')
for nm, ty, dv in (('Color', 'NodeSocketColor', None), ('Dirt', 'NodeSocketFloat', .5), ('Sat', 'NodeSocketFloat', .6), ('Val', 'NodeSocketFloat', .8)):
    s = gr.interface.new_socket(nm, in_out='INPUT', socket_type=ty)
    if dv is not None:
        s.default_value = dv
gr.interface.new_socket('Color', in_out='OUTPUT', socket_type='NodeSocketColor')
N, L = gr.nodes, gr.links


def node(t, **k):
    q = N.new(t)
    for a, b in k.items():
        setattr(q, a, b)
    return q


def tex(scale, detail, squeeze=None):
    ge, mp, no = node('ShaderNodeNewGeometry'), node('ShaderNodeMapping'), node('ShaderNodeTexNoise')
    mp.inputs['Scale'].default_value = squeeze or (1, 1, 1)
    no.inputs['Scale'].default_value, no.inputs['Detail'].default_value = scale, detail
    L.new(ge.outputs['Position'], mp.inputs[0]); L.new(mp.outputs[0], no.inputs['Vector'])
    return no.outputs[0]


def ramp(v, a, b, c, d):
    q = node('ShaderNodeMapRange')
    for i, z in zip(('From Min', 'From Max', 'To Min', 'To Max'), (a, b, c, d)):
        q.inputs[i].default_value = z
    L.new(v, q.inputs['Value'])
    return q.outputs[0]


def mul(a, b):
    q = node('ShaderNodeMath', operation='MULTIPLY')
    L.new(a, q.inputs[0])
    if isinstance(b, float):
        q.inputs[1].default_value = b
    else:
        L.new(b, q.inputs[1])
    return q.outputs[0]


def mix(f, a, b, how='MIX'):
    q = node('ShaderNodeMix', data_type='RGBA', blend_type=how)
    if isinstance(f, float):
        q.inputs[0].default_value = f
    else:
        L.new(f, q.inputs[0])
    for i, z in ((6, a), (7, b)):
        if isinstance(z, tuple):
            q.inputs[i].default_value = (*z, 1)
        else:
            L.new(z, q.inputs[i])
    return q.outputs[2]


I, O = node('NodeGroupInput'), node('NodeGroupOutput')
hs = node('ShaderNodeHueSaturation')
L.new(I.outputs['Color'], hs.inputs['Color']); L.new(I.outputs['Sat'], hs.inputs['Saturation']); L.new(I.outputs['Val'], hs.inputs['Value'])
c = mix(.12, hs.outputs[0], rgb('6f746a'))                                      # (all of one paint box)
c = mix(ramp(tex(.55, 3), .35, .65, 0, .30), c, mix(1.0, c, rgb('b9a07a'), 'MULTIPLY'))
bo = node('ShaderNodeCombineColor')
big = ramp(tex(2.2, 4, (1, 1, .6)), .25, .75, .70, 1.28)                        # (the brush)
for i in range(3):
    L.new(big, bo.inputs[i])
c = mix(1.0, c, bo.outputs[0], 'MULTIPLY')
run = ramp(tex(3.2, 4, (1, 1, .10)), .50, .68, 0, 1)
c = mix(mul(run, I.outputs['Dirt']), c, rgb('3a3630'))
ao = node('ShaderNodeAmbientOcclusion', samples=4)
ao.inputs['Distance'].default_value = 1.1
c = mix(mul(ramp(ao.outputs['AO'], .35, .95, 1, 0), .72), c, rgb('201f1f'))
L.new(c, O.inputs[0])


def worn(m, dirt, sat, val):
    if not m.node_tree:
        return
    for b in [q for q in m.node_tree.nodes if q.bl_idname == 'ShaderNodeBsdfPrincipled']:
        i = b.inputs['Base Color']
        g = m.node_tree.nodes.new('ShaderNodeGroup')
        g.node_tree = gr
        if i.links:
            m.node_tree.links.new(i.links[0].from_socket, g.inputs[0])
        else:
            g.inputs[0].default_value = i.default_value
        g.inputs[1].default_value, g.inputs[2].default_value, g.inputs[3].default_value = dirt, sat, val
        m.node_tree.links.new(g.outputs[0], i)


for m in list(bpy.data.materials):
    k = m.name
    if k.startswith(('h_roof', 'h_vroof')):
        worn(m, .50, 1.0, .86)
    elif k.startswith('h_wall') or k == 'h_stone':
        worn(m, .66, 1.15, .86)
    elif k in ('d_crop', 'd_leafy', 'd_yard_leaf', 'd_yard_hay', 'd_yard_cloth', 'b_leaf', 'b_petal', 'b_clay'):   # (gardens and what gives the
        continue                                                 # yards their colours: as painted-map makes them)
    elif k.startswith(('fence', 'd_', 'h_')):
        worn(m, .5, .55, .72)
    elif k.startswith('ground'):
        worn(m, .22, .95, .86)
    elif k in ('trunk', 'bark_birch', 'o_frame', 'o_trim', 'o_slat', 'o_sill'):
        worn(m, .3, .6, .66)
    elif k == 'crown':
        q = m.node_tree
        for s in q.nodes:
            if s.bl_idname in ('ShaderNodeBsdfPrincipled', 'ShaderNodeBsdfTranslucent'):
                i = s.inputs[0]
                h_ = q.nodes.new('ShaderNodeHueSaturation')
                h_.inputs['Hue'].default_value, h_.inputs['Saturation'].default_value, h_.inputs['Value'].default_value = .465, .92, .95
                q.links.new(i.links[0].from_socket, h_.inputs['Color']); q.links.new(h_.outputs[0], i)
    elif k == 'o_glass':                                         # (someone is at home)
        q = m.node_tree
        if os.environ.get('RAW'):                                # (dark panes: they are to be read under the brush)
            q.nodes.clear()
            b_, o_ = q.nodes.new('ShaderNodeBsdfPrincipled'), q.nodes.new('ShaderNodeOutputMaterial')
            b_.inputs['Base Color'].default_value, b_.inputs['Roughness'].default_value = (*rgb('2b2a33'), 1), .7
            q.links.new(b_.outputs[0], o_.inputs[0])
            continue
        oo = next(s for s in q.nodes if s.bl_idname == 'ShaderNodeOutputMaterial')
        at, gt, em, mx = (q.nodes.new(t) for t in ('ShaderNodeAttribute', 'ShaderNodeMath', 'ShaderNodeEmission', 'ShaderNodeMixShader'))
        at.attribute_name, at.attribute_type = 'rnd', 'INSTANCER'
        gt.operation = 'GREATER_THAN'; gt.inputs[1].default_value = float(os.environ.get('DARK', '.66'))
        em.inputs[0].default_value, em.inputs[1].default_value = (*rgb('ffb45a'), 1), 2.6
        src = oo.inputs[0].links[0].from_socket
        q.links.new(at.outputs['Fac'], gt.inputs[0]); q.links.new(gt.outputs[0], mx.inputs[0])
        q.links.new(src, mx.inputs[1]); q.links.new(em.outputs[0], mx.inputs[2]); q.links.new(mx.outputs[0], oo.inputs[0])


def mesh(name, co, faces, mat, col=None):
    me = bpy.data.meshes.new(name)
    f = np.asarray(faces)
    me.vertices.add(len(co)); me.loops.add(f.size); me.polygons.add(len(f))
    me.vertices.foreach_set('co', np.asarray(co, np.float32).ravel())
    me.loops.foreach_set('vertex_index', f.ravel().astype(np.int32))
    me.polygons.foreach_set('loop_start', np.arange(len(f), dtype=np.int32) * f.shape[1])
    if col is not None:
        me.attributes.new('paint', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', np.c_[col, np.ones(len(col))].astype(np.float32).ravel())
    me.update()
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    return o


# --- the street: cobbles, worn round, wet in the hollows
m = bpy.data.materials.new('cobbles'); m.use_nodes = True
N, L = m.node_tree.nodes, m.node_tree.links
b = N['Principled BSDF']
ge = node('ShaderNodeNewGeometry')
vo, ve = node('ShaderNodeTexVoronoi', voronoi_dimensions='2D'), node('ShaderNodeTexVoronoi', voronoi_dimensions='2D', feature='DISTANCE_TO_EDGE')
for q in (vo, ve):
    q.inputs['Scale'].default_value, q.inputs['Randomness'].default_value = 2.9, .62
    L.new(ge.outputs['Position'], q.inputs['Vector'])
sx = node('ShaderNodeSeparateColor'); L.new(vo.outputs['Color'], sx.inputs[0])
stone = mix(ramp(sx.outputs[0], 0, 1, 0, 1), rgb('5d6164'), rgb('8c857a'))
edge = ramp(ve.outputs[0], .02, .11, 0, 1)
col = mix(edge, rgb('2b2a28'), stone)
col = mix(ramp(tex(.35, 4), .50, .62, 0, .75), col, rgb('5e503e'))                 # (mud)
wet = ramp(tex(.45, 3), .52, .60, 0, 1)
col = mix(mul(wet, .55), col, rgb('26292b'))
g = N.new('ShaderNodeGroup'); g.node_tree = gr
g.inputs[1].default_value, g.inputs[2].default_value, g.inputs[3].default_value = .2, .8, .95
L.new(col, g.inputs[0]); L.new(g.outputs[0], b.inputs['Base Color'])
L.new(ramp(wet, 0, 1, .62, .16), b.inputs['Roughness'])
bu = node('ShaderNodeBump'); bu.inputs['Distance'].default_value = .07
L.new(ramp(wet, 0, 1, .9, .25), bu.inputs['Strength'])
L.new(ramp(ve.outputs[0], 0, .16, 0, 1), bu.inputs['Height']); L.new(bu.outputs[0], b.inputs['Normal'])
# (every street and asphalt of the place's surface.png in the window, however they lie; a little round in the middle)
c = pl['size'] / SU.shape[0]
way = ndi.gaussian_filter((SU > 0).astype(np.float32), 2.2)              # (its edge even)
far_in = np.minimum(ndi.distance_transform_edt(way > .5) * c, 2.5) / 2.5
g_ = .5                                                                  # m a square
xs, ys = np.arange(x0 - 5, x1 + 5, g_), np.arange(y0 - 12, y1 + 12, g_)
gx, gy = np.meshgrid(xs, ys)
ij = [(pl['y0'] + pl['size'] - gy) / c - .5, (gx - pl['u0']) / c - .5]
wy = ndi.map_coordinates(way, ij, order=1, mode='constant')
fi = ndi.map_coordinates(ndi.gaussian_filter(far_in.astype(np.float32), 1.5), ij, order=1, mode='constant')
# the corners outside are drawn in to the edge, along the way's own slope
dy, dx = np.gradient(wy, g_)
sl = np.maximum(np.hypot(dx, dy), 1e-3)
out_ = np.where(wy < .5, np.clip((.5 - wy) / sl, 0, g_ * 1.2), 0)
gx, gy = gx + dx / sl * out_, gy + dy / sl * out_
gz = height(gx, gy) + .025 + .065 * np.sqrt(np.clip(fi, 0, 1))
q = np.arange(gx.size).reshape(gx.shape)
f = np.stack([q[:-1, :-1], q[:-1, 1:], q[1:, 1:], q[1:, :-1]], -1).reshape(-1, 4)
f = f[(wy.ravel()[f] > .5).any(1)]
u_, i_ = np.unique(f, return_inverse=True)
mesh('street', np.c_[gx.ravel(), gy.ravel(), gz.ravel()][u_], i_.reshape(-1, 4), m).data.shade_smooth()
print('the streets', len(f), 'faces', flush=True)

# --- dry grass, in clumps; none in the street, on the paths, in the houses
UT = np.asarray(Image.open(data / 'under_tint.jpg'), np.float32) / 255
solid = np.asarray(Image.open(data / 'solid.png').convert('L'))      # (how far from a wall, a fence, a trunk: 128 at it, 20 a metre)
k = int(os.environ.get('CLUMPS', '110000'))
x, y = R.uniform(x0, x1, k), R.uniform(y0, y1, k)
z = height(x, y)
hh, ww = UT.shape[:2]
c = UT[((1 - (y * SP + z * CP - pl['v0']) / (pl['size'] * SP)) * hh).astype(int).clip(0, hh - 1), ((x - pl['u0']) / pl['size'] * ww).astype(int).clip(0, ww - 1)]
cl = pl['size'] / solid.shape[0]
st = solid[((pl['y0'] + pl['size'] - y) / cl).astype(int).clip(0, solid.shape[0] - 1), ((x - pl['u0']) / cl).astype(int).clip(0, solid.shape[1] - 1)]
p1, p2 = noise_of(9)(x, y), noise_of(2.2)(x, y)
keep = (c.mean(1) < .50) & (st > 136) & (surface(x, y) == 0) & (R.random(k) < np.clip((p1 * .7 + p2 * .6 - .34) * 2.6, .05, 1))
x, y, z, p1 = x[keep], y[keep], z[keep], p1[keep]
k, B = len(x), 9
print('clumps of grass', k, flush=True)
tall = R.lognormal(math.log(.27), .38, k) * (.7 + .8 * p1)
an, le = R.uniform(0, 2 * np.pi, (k, B)), R.uniform(.25, 1.0, (k, B))
hb = tall[:, None] * R.uniform(.6, 1.1, (k, B))
root = np.stack([x[:, None] + np.cos(an) * .13, y[:, None] + np.sin(an) * .13, np.repeat(z[:, None], B, 1)], -1)
way = np.stack([np.cos(an), np.sin(an), 0 * an], -1)
side = np.stack([-np.sin(an), np.cos(an), 0 * an], -1) * .022
v = np.empty((k, B, 5, 3), np.float32)
v[:, :, 0], v[:, :, 1] = root - side, root + side
half = root + way * (hb * le * .30)[..., None] + np.array((0, 0, 1.0)) * (hb * .62)[..., None]
v[:, :, 2], v[:, :, 3] = half + side * .8, half - side * .8
v[:, :, 4] = root + way * (hb * le * .85)[..., None] + np.array((0, 0, 1.0)) * (hb * .95)[..., None]
i = np.arange(k * B)[:, None] * 5
f = np.concatenate([i + np.array((0, 1, 2)), i + np.array((0, 2, 3)), i + np.array((3, 2, 4))])
pal = np.array([rgb(h) for h in ('7c7748', '8d8150', '5f6640', 'a08d5a', '6b5f3e', '4f5a3c')])
cc = pal[R.integers(0, 6, k)] * R.normal(1, .12, (k, 1))
cc = np.repeat(cc[:, None], B * 5, 1).reshape(k, B, 5, 3) * np.array((.45, .45, .9, .9, 1.25))[None, None, :, None]
m = bpy.data.materials.new('blades'); m.use_nodes = True
a = m.node_tree.nodes.new('ShaderNodeAttribute'); a.attribute_name = 'paint'
m.node_tree.links.new(a.outputs['Color'], m.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .8
mesh('blades', v.reshape(-1, 3), f, m, np.clip(cc, 0, 1).reshape(-1, 3))

# --- the light: a low sun through smoke, a cold sky
s = bpy.data.objects['sun']
s.data.color, s.data.energy, s.data.angle = (1.0, .80, .56), 5.2, math.radians(1.4)
az, al = math.radians(-118), math.radians(24)                                   # (from the west and a little south)
to = mathutils.Vector((math.sin(az) * math.cos(al), math.cos(az) * math.cos(al), math.sin(al)))
if os.environ.get('HOUR'):                                       # (the game's own sun, scripts/day.gd: its car throws its shade the same way)
    h_, la, de = math.radians((float(os.environ['HOUR']) - 13) * 15), math.radians(46.52), math.radians(-5)
    to = mathutils.Vector((-math.cos(de) * math.sin(h_), math.cos(la) * math.sin(de) - math.sin(la) * math.cos(de) * math.cos(h_),
                           math.sin(la) * math.sin(de) + math.cos(la) * math.cos(de) * math.cos(h_)))
s.rotation_mode = 'QUATERNION'
s.rotation_quaternion = (-to).to_track_quat('-Z', 'Y')
N, L = sc.world.node_tree.nodes, sc.world.node_tree.links
N.clear()
bg, wo = N.new('ShaderNodeBackground'), N.new('ShaderNodeOutputWorld')
bg.inputs[0].default_value, bg.inputs[1].default_value = (*rgb('86adbd'), 1), 1.15
L.new(bg.outputs[0], wo.inputs[0])
sc.view_settings.view_transform, sc.view_settings.exposure = 'AgX', .35
sc.view_settings.look = 'AgX - Medium High Contrast'
sc.compositing_node_group = None
sc.render.use_compositing = False
if os.environ.get('CLOSE'):
    sc.render.use_border = sc.render.use_crop_to_border = True
    sc.render.border_min_x, sc.render.border_min_y, sc.render.border_max_x, sc.render.border_max_y = (float(a) for a in os.environ['CLOSE'].split(','))
sc.cycles.samples, sc.cycles.use_denoising = spp, True
sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = px, round(px * SP), 100
sc.render.image_settings.file_format = 'PNG'
sc.render.filepath = out.replace('.png', '_raw.png')
for o in bpy.data.objects:
    for m_ in o.modifiers:
        if m_.type == 'SUBSURF' and m_.use_adaptive_subdivision:
            m_.adaptive_pixel_size *= 3
bpy.ops.render.render(write_still=True)
if os.environ.get('UNDER'):                                      # (and what is under all that stands there, in its shade: half as fine)
    for o in bpy.data.objects:
        if o.type in ('MESH', 'CURVE') and o.name not in ('ground', 'roadbed', 'street'):
            o.visible_camera = False
    sc.render.resolution_x, sc.render.resolution_y = px // 2, round(px // 2 * SP)
    sc.render.filepath = out.replace('.png', '_under_raw.png')
    bpy.ops.render.render(write_still=True)
if os.environ.get('RAW'):                                        # (only the render, for oil.py: DARK=2 no lamp in the windows, CLUMPS=2000 the grass left to it)
    os._exit(0)
brush(sc.render.filepath, out, max(3, round(px / 400)))
print('done %.0f s' % (time.time() - t0), flush=True)
