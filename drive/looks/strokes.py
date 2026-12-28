#!/usr/bin/env python3
"""A trial look (Adrian, 28 Dec 2026, with a picture of the village in thick brush strokes: "what if you do this effect but in
Blender, so that it looks more realistic?"): the strokes are things of the scene, not a filter. Each is a small curved strip of
thick paint that lies on the ground, on a roof or on a wall; the crowns are daubs; Cycles' sun lights them and they cast shade.

    <a python with bpy> strokes.py <scene.blend> <data folder> <out.png> <u0> <v0> <size m> <px> [samples]

scene.blend: render.py's scene of that window, saved as it stands before the first picture.
"""
import json
import math
import sys
import time
from pathlib import Path

import bpy
import numpy as np
from PIL import Image

blend, data, out = sys.argv[1:4]
u0, v0, size = (float(a) for a in sys.argv[4:7])
px, spp = int(sys.argv[7]), int(sys.argv[8]) if len(sys.argv) > 8 else 24
t0 = time.time()
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
data = Path(data)
pl = json.loads((data / 'place.json').read_text())
Image.MAX_IMAGE_PIXELS = None
R = np.random.default_rng(7)
SP, CP = math.sin(math.radians(35)), math.cos(math.radians(35))
SEEN = np.array((0.0, -CP, SP))                                  # toward the eye
lin = lambda c: np.where(np.asarray(c) <= .04045, np.asarray(c) / 12.92, ((np.asarray(c, float) + .055) / 1.055) ** 2.4)
hexes = lambda s: lin(np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in s.split()]) / 255)

# --- the ground's height, and what lies on it
n = int(pl['height_n'])
HG = np.fromfile(data / 'height.f32', np.float32).reshape(n, n)
UT = Image.open(data / 'under_tint.jpg')
UT = np.asarray(UT, np.float32) / 255
SU = np.asarray(Image.open(data / 'surface.png'))


def bil(a, i, j):
    i, j = np.clip(i, 0, a.shape[0] - 1.001), np.clip(j, 0, a.shape[1] - 1.001)
    i0, j0 = i.astype(int), j.astype(int)
    f, g = i - i0, j - j0
    return (a[i0, j0] * (1 - f) + a[i0 + 1, j0] * f) * (1 - g) + (a[i0, j0 + 1] * (1 - f) + a[i0 + 1, j0 + 1] * f) * g


def height(x, y):
    c = pl['size'] / n
    return bil(HG, (pl['y0'] + pl['size'] - y) / c - .5, (x - pl['u0']) / c - .5)


def colour_of(x, y, z):                                          # the ground's own colour there, sRGB
    h, w = UT.shape[:2]
    j = ((x - pl['u0']) / pl['size'] * w).astype(int).clip(0, w - 1)
    i = ((1 - (y * SP + z * CP - pl['v0']) / (pl['size'] * SP)) * h).astype(int).clip(0, h - 1)
    return UT[i, j]


def surface(x, y):
    c = pl['size'] / SU.shape[0]
    return SU[((pl['y0'] + pl['size'] - y) / c).astype(int).clip(0, SU.shape[0] - 1), ((x - pl['u0']) / c).astype(int).clip(0, SU.shape[1] - 1)]


class Noise:
    """a smooth field, -1..1, bumps of so many metres"""
    def __init__(self, m):
        self.m, self.g = m, R.uniform(-1, 1, (256, 256))

    def __call__(self, x, y):
        a, b = (x / self.m) % 254, (y / self.m) % 254
        i, j = a.astype(int), b.astype(int)
        f, g = (q * q * (3 - 2 * q) for q in (a - i, b - j))
        G = self.g
        return (G[i, j] * (1 - f) + G[i + 1, j] * f) * (1 - g) + (G[i, j + 1] * (1 - f) + G[i + 1, j + 1] * f) * g


# --- the strokes: strips of thick paint
ALONG = 8
parts = []


def strokes(p, nrm, along, length, width, col, lift, bend=0.10):
    """p the middles, nrm the surface's normals, along the ways (on the surface), col linear"""
    k = len(p)
    if not k:
        return
    side = np.cross(nrm, along)
    t = np.linspace(0, 1, ALONG)
    prof = np.minimum(1, np.minimum(t * 5 + .35, (1 - t) * 3.2 + .12))
    off = (t - .5)[None] * length[:, None]
    arc = (R.normal(0, bend, k)[:, None] * length[:, None]) * (4 * (t - .5) ** 2 - .35)[None]
    v = np.empty((k, ALONG, 3, 3), np.float32)
    thick = np.minimum(width * .16, .035)
    for s in range(3):
        w = (s - 1) * .5 * width[:, None] * prof[None] * (1 + R.normal(0, .10, (k, ALONG)))
        up = lift[:, None] + (thick[:, None] * (1.0 if s == 1 else -.55)) + .010 * np.sin(t * 9 + R.uniform(0, 6, (k, 1)))
        v[:, :, s] = p[:, None] + along[:, None] * off[..., None] + side[:, None] * (w + arc)[..., None] + nrm[:, None] * up[..., None]
    uv = np.empty((k, ALONG, 3, 2), np.float32)
    uv[..., 0] = off[..., None] + R.uniform(0, 500, (k, 1, 1))
    uv[..., 1] = (np.arange(3) - 1)[None, None] * .5 * width[:, None, None] + R.uniform(0, 500, (k, 1, 1))
    parts.append((v.reshape(-1, 3), uv.reshape(-1, 2), np.repeat(col, ALONG * 3, 0).astype(np.float32)))


def paint(name, strip=True):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    b = N['Principled BSDF']
    b.inputs['Roughness'].default_value = .5
    b.inputs['Specular IOR Level'].default_value = .35
    a = N.new('ShaderNodeAttribute')
    a.attribute_name = 'paint'
    if not strip:
        L.new(a.outputs['Color'], b.inputs['Base Color'])
        return m
    u, mp, no = N.new('ShaderNodeUVMap'), N.new('ShaderNodeMapping'), N.new('ShaderNodeTexNoise')
    u.uv_map = 'uv'
    mp.inputs['Scale'].default_value = (.9, 34, 1)                 # the bristles: long and thin
    no.inputs['Scale'].default_value, no.inputs['Detail'].default_value = 1.0, 2.0
    mr, mu, bu = N.new('ShaderNodeMapRange'), N.new('ShaderNodeVectorMath'), N.new('ShaderNodeBump')
    mr.inputs['From Min'].default_value, mr.inputs['From Max'].default_value = .3, .7
    mr.inputs['To Min'].default_value, mr.inputs['To Max'].default_value = .74, 1.22
    mu.operation = 'SCALE'
    bu.inputs['Strength'].default_value, bu.inputs['Distance'].default_value = .55, .03
    L.new(u.outputs[0], mp.inputs[0]); L.new(mp.outputs[0], no.inputs['Vector'])
    L.new(no.outputs[0], mr.inputs['Value']); L.new(a.outputs['Color'], mu.inputs[0]); L.new(mr.outputs[0], mu.inputs['Scale'])
    L.new(mu.outputs[0], b.inputs['Base Color']); L.new(no.outputs[0], bu.inputs['Height']); L.new(bu.outputs[0], b.inputs['Normal'])
    return m


def mesh(name, co, faces, col, mat, uv=None):
    me = bpy.data.meshes.new(name)
    f = np.asarray(faces)
    me.vertices.add(len(co)); me.loops.add(f.size); me.polygons.add(len(f))
    me.vertices.foreach_set('co', np.asarray(co, np.float32).ravel())
    me.loops.foreach_set('vertex_index', f.ravel().astype(np.int32))
    me.polygons.foreach_set('loop_start', np.arange(len(f), dtype=np.int32) * f.shape[1])
    a = me.attributes.new('paint', 'FLOAT_COLOR', 'POINT')
    a.data.foreach_set('color', np.c_[col, np.ones(len(col))].astype(np.float32).ravel())
    if uv is not None:
        me.uv_layers.new(name='uv').data.foreach_set('uv', np.asarray(uv)[f.ravel()].astype(np.float32).ravel())
    me.update()
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    return o


def pick(pal, k, w=None):
    c = pal[R.choice(len(pal), k, p=w)]
    return np.clip(c * R.normal(1, .10, (k, 1)) * R.normal(1, .04, (k, 3)), 0, 1)


GRASS = hexes('9db034 b7c144 7fa034 5f8a36 cfcb55 4a7a3e a9b742')
EARTH = hexes('dcb795 e6c9a4 c99f86 cfae9c b9a0c0 e9d6b4')
ROAD = hexes('b9b3c2 a6a2b8 c6bfc6 9896ae cfc4c1 aea8b3')
PATH = hexes('ecd2ac e2bf98 f1dfc0 d3b09c c7b2cc')
FAR = hexes('b7a5dc a9a0d8 d7a9b8')                              # the odd one out: lavender, pink

# --- the ground: a first coat, then the strokes over it
x0, x1 = u0 - 4, u0 + size + 4
zm = float(height(np.array([u0 + size / 2]), np.array([(v0 + size * SP / 2 - 133 * CP) / SP]))[0])
y0, y1 = (v0 - zm * CP) / SP - 6, (v0 + size * SP - zm * CP) / SP + 6
gx, gy = np.meshgrid(np.arange(x0 - 60, x1 + 60, 1.0), np.arange(y0 - 60, y1 + 60, 1.0))
gz = height(gx, gy)
r_, c_ = gx.shape
q = np.arange(r_ * c_).reshape(r_, c_)
quads = np.stack([q[:-1, :-1], q[:-1, 1:], q[1:, 1:], q[1:, :-1]], -1).reshape(-1, 4)
flat = paint('coat', False)
first = np.where((surface(gx, gy) > 0)[..., None], ROAD[1], GRASS[1] * .8).reshape(-1, 3)
mesh('coat', np.c_[gx.ravel(), gy.ravel(), gz.ravel() - .03], quads, first, flat)
turn, patch, patch2 = Noise(17), Noise(13), Noise(4)


def lay(k, longer, wider, lift0, paths=False):
    x, y = R.uniform(x0, x1, k), R.uniform(y0, y1, k)
    is_path = lambda x, y: (surface(x, y) == 0) & (colour_of(x, y, height(x, y)) @ (.34, .33, .33) > .50)
    if paths:
        on = is_path(x, y)
        x, y = x[on], y[on]
        k = len(x)
    z = height(x, y)
    c = colour_of(x, y, z)
    s = surface(x, y)
    road = s > 0
    pale = ~road & is_path(x, y)                                 # (the footpaths, round the houses)
    e = .5
    nrm = np.c_[-(height(x + e, y) - height(x - e, y)) / (2 * e), -(height(x, y + e) - height(x, y - e)) / (2 * e), np.ones(k)]
    nrm /= np.linalg.norm(nrm, axis=1)[:, None]
    ang = .30 + turn(x, y) * .75 + R.normal(0, .16, k)
    ang[road] = math.radians(84) + turn(x, y)[road] * .22 + R.normal(0, .13, road.sum())
    if paths:                                                    # (along it: of twelve ways, the one that stays on it longest)
        best = np.full(k, -1.0)
        for w in np.linspace(0, math.pi, 13)[:-1]:
            got = sum(is_path(x + math.cos(w) * d, y + math.sin(w) * d).astype(float) for d in (-1.5, -1, -.5, .5, 1, 1.5))
            ang = np.where(got > best, w, ang)
            best = np.maximum(best, got)
        ang = ang + R.normal(0, .12, k)
    a = np.c_[np.cos(ang), np.sin(ang), np.zeros(k)]
    a -= nrm * (a * nrm).sum(1)[:, None]
    a /= np.linalg.norm(a, axis=1)[:, None]
    dry = np.clip(.34 + .75 * patch(x, y) + .3 * patch2(x, y) + (c[:, 0] - c[:, 1]) * 5, .04, .85)
    col = np.where((R.random(k) < dry)[:, None], pick(EARTH, k), pick(GRASS, k))
    odd = R.random(k) < .035
    col[odd] = pick(FAR, odd.sum())
    col[pale] = pick(PATH, pale.sum())
    col[road] = pick(ROAD, road.sum())
    ln = R.lognormal(math.log(longer), .32, k)
    wd = R.lognormal(math.log(wider), .25, k)
    if not paths:
        ln[pale] *= .5
    for on, b_ in ((road, .03), (~road, .09)):
        strokes(np.c_[x, y, z][on], nrm[on], a[on], ln[on], wd[on], col[on], (lift0 + R.uniform(0, .035, k))[on], b_)


area = (x1 - x0) * (y1 - y0)
lay(int(area * 2.0), 2.5, .36, .0)
lay(int(area * 1.7), 1.9, .24, .025)
lay(int(area * 7), 1.1, .20, .05, True)
print('strokes on the ground', sum(len(p[0]) for p in parts) // (ALONG * 3), '%.0f s' % (time.time() - t0), flush=True)

# --- the houses: flat colours, strokes down the roofs and along the walls
ROOF = dict(red='ee7038', beaver='d8693c', old='c96544', dark='9a5f58', flat='a79cab', profiled='c0492f', tin='9aa0bd', shingle='8d5b4c', membrane='9a94a6')
ho = bpy.data.objects['houses']
me = ho.data
tint = np.empty(len(me.loops) * 4, np.float32)
me.attributes['tint'].data.foreach_get('color', tint)
tint = tint.reshape(-1, 4)[:, :3]
co = np.empty(len(me.vertices) * 3, np.float32)
me.vertices.foreach_get('co', co)
co = co.reshape(-1, 3)
kinds = [m.name if m else '' for m in me.materials]
done = 0
for f in me.polygons:
    c = np.array(f.center)
    if not (x0 - 6 < c[0] < x1 + 6 and y0 - 6 < c[1] < y1 + 25) or f.area < .5:
        continue
    name, nn = kinds[f.material_index], np.array(f.normal)
    if nn @ SEEN < .02:
        continue
    tn = tint[f.loop_start]
    if 'roof' in name:
        base = lin(np.array([int(ROOF.get(name.split('_')[-1], 'b9552f')[i:i + 2], 16) for i in (0, 2, 4)]) / 255)
        long_, wide, cover, tilt = 1.9, .24, 4.4, .24
    elif 'wall' in name or name == 'h_stone':
        base = np.clip(tn, 0, 1) if tn.min() < .99 else hexes('ecdcc0')[0]
        m_ = base.mean()
        base = np.clip(m_ + (base - m_) * 1.7, .05, .95) * .9
        long_, wide, cover, tilt = 1.1, .14, 4.2, .20
    else:
        continue
    P = co[list(f.vertices)]
    down = np.array((0, 0, -1.0)) - nn * -nn[2]                    # the way water runs
    if np.linalg.norm(down) < .05:
        down = np.array((1.0, 0, 0))
    down /= np.linalg.norm(down)
    if 'roof' not in name:
        down = np.cross(nn, down)                                # (a wall: along it)
    ax = np.cross(nn, down)
    A = np.c_[(P - c) @ down, (P - c) @ ax]
    k = int(np.ceil(f.area * cover / (long_ * wide)))
    k = min(k, 9000)
    lo, hi = A.min(0), A.max(0)
    m = int(k * max(1.0, (hi - lo).prod() / f.area)) + 1
    q = R.uniform(lo, hi, (m, 2))

    def inside(q):
        got = np.zeros(len(q), bool)
        for (ax_, ay_), (bx_, by_) in zip(A, np.roll(A, -1, 0)):
            cr = ((ay_ > q[:, 1]) != (by_ > q[:, 1]))
            with np.errstate(divide='ignore', invalid='ignore'):
                got ^= cr & (q[:, 0] < (bx_ - ax_) * (q[:, 1] - ay_) / (by_ - ay_) + ax_)
        return got
    q = q[inside(q)]
    k = len(q)
    if not k:
        continue
    ang = R.normal(0, tilt, k)
    d2 = np.c_[np.cos(ang), np.sin(ang)]
    ln = R.lognormal(math.log(long_), .3, k)
    for _ in range(4):                                            # (over the edge: shorter)
        over = ~(inside(q + d2 * ln[:, None] * .46) & inside(q - d2 * ln[:, None] * .46))
        ln[over] *= .55
    keep = inside(q + d2 * ln[:, None] * .46) & inside(q - d2 * ln[:, None] * .46)
    q, d2, ln = q[keep], d2[keep], ln[keep]
    k = len(q)
    col = base * R.normal(1, .13, (k, 1)) * R.normal(1, .05, (k, 3))
    odd = R.random(k)
    if 'roof' in name:
        col[odd < .10] = pick(hexes('8a3f5a 7c4a7c e98a3c'), (odd < .10).sum())
        col[odd > .90] = pick(hexes('ef8f45 e67a3a'), (odd > .90).sum()) * (base.mean() / .25) ** .5
    else:
        col[odd < .08] = col[odd < .08] * .5 + .5 * pick(FAR, (odd < .08).sum())
    al = d2[:, :1] * down + d2[:, 1:] * ax
    strokes(c + q[:, :1] * down + q[:, 1:] * ax, np.repeat(nn[None], k, 0), al, ln, R.lognormal(math.log(wide), .22, k),
            np.clip(col, 0, 1), .004 + R.uniform(0, .012, k), .04)
    done += k
print('on the houses', done, '%.0f s' % (time.time() - t0), flush=True)
co_, uv_, cl_ = (np.concatenate(a) for a in zip(*parts))
k = len(co_) // (ALONG * 3)
one = np.array([(i * 3 + s, i * 3 + s + 1, (i + 1) * 3 + s + 1, (i + 1) * 3 + s) for i in range(ALONG - 1) for s in (0, 1)])
one = one[:, ::-1]
ob = mesh('strokes', co_, (one[None] + (np.arange(k) * ALONG * 3)[:, None, None]).reshape(-1, 4), cl_, paint('paint'), uv_)
ob.data.shade_smooth()


def plain(m, rgb, attr=None):
    """a material as one colour (times what it had by itself)"""
    N, L = m.node_tree.nodes, m.node_tree.links
    N.clear()
    o_, b = N.new('ShaderNodeOutputMaterial'), N.new('ShaderNodeBsdfPrincipled')
    b.inputs['Base Color'].default_value = (*rgb, 1)
    b.inputs['Roughness'].default_value = .7
    if attr:
        a = N.new('ShaderNodeAttribute'); a.attribute_name = attr
        L.new(a.outputs['Color'], b.inputs['Base Color'])
    L.new(b.outputs[0], o_.inputs[0])


for m in bpy.data.materials:
    if m.name.startswith(('h_roof', 'h_vroof')):
        k_ = ROOF.get(m.name.split('_')[-1], 'b9552f')
        plain(m, lin(np.array([int(k_[i:i + 2], 16) for i in (0, 2, 4)]) / 255) * .8)
    elif m.name.startswith('h_wall') or m.name == 'h_stone':
        plain(m, (1, 1, 1), 'tint')
    elif m.name.startswith('fence') or m.name in ('d_wood', 'wire', 'd_wall_pwood', 'd_wall_cwood'):
        plain(m, hexes('8f6a58')[0])
    elif m.name == 'o_glass':
        plain(m, hexes('43304e')[0])
    elif m.name == 'o_frame':
        plain(m, hexes('e8e2e4')[0])

# --- the crowns: daubs where the leaves were, each looking outward; warm and light above, blue below
LEAF = hexes('b9bd3a 8fa838 5f8f3c 3f7a48 2f6257 2b5070 34477a')
daub = paint('daub', False)
for name in ('broadleaf', 'birch', 'poplar', 'shrub', 'pine', 'spruce', 'fir', 'larch', 'dwarf'):
    for i in range(4):
        o = bpy.data.objects.get('%s%d' % (name, i))
        if o is None:
            continue
        m = o.data
        nf = len(m.polygons)
        ce, mi = np.empty(nf * 3, np.float32), np.empty(nf, np.int32)
        m.polygons.foreach_get('center', ce); m.polygons.foreach_get('material_index', mi)
        ce = ce.reshape(-1, 3)[mi == 0]
        mid = np.array((0, 0, np.percentile(ce[:, 2], 45)))
        k = 900 if name == 'shrub' else 5200
        p = ce[R.choice(len(ce), min(k, len(ce)), replace=False)]
        deep = np.arange(len(p)) % 4 == 0                        # (some farther in, large and dark: no holes)
        p[deep] = mid + (p[deep] - mid) * .72
        d = (p - mid) * (1 / ce[:, 0].std(), 1 / ce[:, 0].std(), 1 / max(.05, ce[:, 2].std()))
        far = np.linalg.norm(d, axis=1)
        nr = d / far[:, None] + R.normal(0, .33, d.shape)
        nr /= np.linalg.norm(nr, axis=1)[:, None]
        a = np.cross(nr, R.normal(0, 1, nr.shape)); a /= np.linalg.norm(a, axis=1)[:, None]
        b = np.cross(nr, a)
        # (the instance is stretched: about half as wide as high; the daub is drawn round again)
        ln = R.lognormal(math.log(0.066 if name != 'shrub' else .15), .30, len(p))
        ln[deep] *= 2.0
        ring = np.linspace(0, 2 * np.pi, 7)[:-1]
        v = p[:, None] + (a[:, None] * (np.cos(ring)[None, :, None]) + b[:, None] * (np.sin(ring)[None, :, None] * .55)) * ln[:, None, None] * (1, 1, .5)
        t = np.clip(.47 - .30 * nr[:, 2] - .20 * d[:, 2] / 1.6 + R.normal(0, .17, len(p)), 0, .999) * (len(LEAF) - 1)
        t[deep] = np.maximum(t[deep], 3.2)
        c = LEAF[t.astype(int)] * (1 - t % 1)[:, None] + LEAF[t.astype(int) + 1] * (t % 1)[:, None]
        new = mesh(o.name + '_daubs', v.reshape(-1, 3), np.arange(len(p) * 6).reshape(-1, 6), np.repeat(c, 6, 0), daub)
        new.data.shade_flat()
        for g_ in bpy.data.node_groups:
            for nd in g_.nodes:
                if nd.bl_idname == 'GeometryNodeObjectInfo' and nd.inputs[0].default_value == o:
                    nd.inputs[0].default_value = new
        new.location = (0, 0, -9000)
for nm in ('ground', 'roadbed'):
    bpy.data.objects[nm].hide_render = True

# --- the light: a warm sun, a violet sky; the colours as they are
s = bpy.data.objects['sun'].data
s.color, s.energy = (1.0, .88, .70), 4.5
az = math.radians((15 - 13) * 15); la, de = math.radians(46.52), math.radians(-5)
import mathutils  # noqa: E402
to = mathutils.Vector((-math.cos(de) * math.sin(az), math.cos(la) * math.sin(de) - math.sin(la) * math.cos(de) * math.cos(az), math.sin(la) * math.sin(de) + math.cos(la) * math.cos(de) * math.cos(az)))
bpy.data.objects['sun'].rotation_mode = 'QUATERNION'
bpy.data.objects['sun'].rotation_quaternion = (-to).to_track_quat('-Z', 'Y')
N, L = sc.world.node_tree.nodes, sc.world.node_tree.links
N.clear()
bg, wo = N.new('ShaderNodeBackground'), N.new('ShaderNodeOutputWorld')
bg.inputs[0].default_value, bg.inputs[1].default_value = (.50, .55, 1.0, 1), .60
L.new(bg.outputs[0], wo.inputs[0])
sc.view_settings.view_transform, sc.view_settings.look, sc.view_settings.exposure = 'Standard', 'None', 0.0
sc.compositing_node_group = None
sc.render.use_compositing = False
import os  # noqa: E402
if os.environ.get('CLOSE'):                                      # (a look at a piece: x0,y0,x1,y1 of the picture)
    sc.render.use_border = sc.render.use_crop_to_border = True
    sc.render.border_min_x, sc.render.border_min_y, sc.render.border_max_x, sc.render.border_max_y = (float(a) for a in os.environ['CLOSE'].split(','))
sc.cycles.samples, sc.cycles.use_denoising = spp, True
cam = sc.camera
sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = px, round(px * SP), 100
sc.render.image_settings.file_format = 'PNG'
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print('done %.0f s' % (time.time() - t0), flush=True)
