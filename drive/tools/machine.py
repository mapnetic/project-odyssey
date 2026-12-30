"""The walking machine's hull and legs, modelled and baked in Blender (Adrian, 30 Dec 2026: "can we render it with blender, to give it a look that
belongs in the landscape?"): python tools/machine.py <out folder> [samples] [what]   (Python with bpy, numpy, scipy, pillow; a few minutes on 4 cores)
The shapes keep scripts/spider_mesh.gd's sizes and its axes (x forward, y left, z up; the hull and the legs a third of their size, the load and the round drones
in metres). Third argument: only these (hull,leg,ball,goods,build). Out, for each: .json (what is where), .bin (triangles in Godot's axes: every x y z, then every u v, little floats), .webp (the paint, its
wear, the dark of its corners), _n.webp (which way the surface looks, in the piece's own axes; alpha: how much it shines, 1 is glass)."""
import json
import math
import sys
from pathlib import Path

import bpy                               # (first: it brings the two after it)
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from PIL import Image
from scipy import ndimage

out = Path(sys.argv[1])
samples = int(sys.argv[2]) if len(sys.argv) > 2 else 24
only = sys.argv[3].split(',') if len(sys.argv) > 3 else ['hull', 'leg', 'ball', 'goods', 'build']
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = 'CYCLES'
sc.cycles.samples = samples
sc.cycles.use_denoising = False

# colour (linear), how it shines, how worn (bare metal and rust at its edges), dust from above, mud (legs: towards the toe)
MATS = {
    'paint': ((.40, .092, .024), .30, .85, .5), 'paint2': ((.29, .066, .020), .30, .85, .45), 'iron': ((.085, .085, .080), .35, .8, .5),
    'dark': ((.028, .028, .030), .25, .5, .45), 'steel': ((.20, .20, .195), .55, .5, .35), 'chrome': ((.52, .53, .54), .85, .1, .1),
    'cream': ((.44, .385, .275), .30, .9, .5), 'wood': ((.235, .140, .070), .05, .25, .5), 'amber': ((.75, .27, .02), .5, .3, .2),
    'glass': ((.020, .030, .036), 1.0, 0, .25), 'red': ((.35, .02, .012), .5, .1, .2), 'rubber': ((.022, .021, .020), .08, .1, .7),
    'stripe': ((.50, .30, .03), .3, 1.0, .5), 'lamp': ((.80, .76, .62), .9, 0, .1),
    'crate': ((.30, .185, .092), .06, 0, .3), 'crate2': ((.20, .118, .056), .06, 0, .3), 'plank': ((.42, .270, .130), .06, 0, .2), 'card': ((.33, .215, .115), .06, 0, .2),
    'tape': ((.42, .32, .19), .3, 0, .1), 'sack': ((.47, .405, .285), .05, 0, .2), 'sack2': ((.30, .235, .145), .05, 0, .2), 'cement': ((.31, .315, .305), .08, 0, .3),
    'blue': ((.028, .105, .215), .5, 0, .25), 'plastic': ((.52, .535, .50), .4, 0, .25), 'tarp': ((.062, .082, .042), .2, 0, .4), 'rope': ((.33, .27, .16), .05, 0, .1),
    'brick': ((.30, .092, .045), .06, 0, .25), 'brick2': ((.36, .135, .066), .06, 0, .25), 'clay': ((.34, .125, .058), .15, 0, .25), 'sheet': ((.20, .045, .030), .45, .3, .2),
    'rust': ((.13, .055, .026), .2, 0, .1), 'gravel': ((.25, .235, .21), .05, 0, .1)}
LOADED = set(list(MATS)[list(MATS).index('crate'):])
EACH = {'crate', 'crate2', 'plank', 'card', 'sack', 'sack2', 'cement', 'brick', 'brick2', 'clay', 'blue'}      # (no two pieces quite alike)
NAMES = list(MATS)


def material(name):
    col, shine, worn, dusty = MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    N = lambda t, **k: _set(nt.nodes.new('ShaderNode' + t), k)

    def _set(n, k):
        for a, v in k.items():
            setattr(n, a, v)
        return n
    link = lambda a, b: nt.links.new(a, b)

    def math_(op, a, b=0.0, clamp=False):
        n = N('Math', operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                link(v, n.inputs[i])
        return n.outputs[0]

    def step(v, a, b):
        n = N('MapRange', interpolation_type='SMOOTHSTEP')
        link(v, n.inputs[0])
        n.inputs[1].default_value, n.inputs[2].default_value = a, b
        return n.outputs[0]

    def noise(scale, detail=4.0, stretch=None):
        n = N('TexNoise')
        n.inputs['Scale'].default_value, n.inputs['Detail'].default_value = scale, detail
        v = co
        if stretch:
            mp = N('Mapping')
            link(co, mp.inputs[0])
            mp.inputs['Scale'].default_value = stretch
            v = mp.outputs[0]
        link(v, n.inputs['Vector'])
        return n.outputs[0]

    def mix(f, a, b):
        n = N('Mix', data_type='RGBA')
        if isinstance(f, float):
            n.inputs[0].default_value = f
        else:
            link(f, n.inputs[0])
        for i, v in ((6, a), (7, b)):
            if isinstance(v, tuple):
                n.inputs[i].default_value = (*v, 1)
            else:
                link(v, n.inputs[i])
        return n.outputs[2]
    geo = N('NewGeometry')
    co = N('TexCoord').outputs['Object']
    xyz = N('SeparateXYZ')
    link(co, xyz.inputs[0])
    up = N('SeparateXYZ')
    link(geo.outputs['Normal'], up.inputs[0])
    bev = N('Bevel', samples=8)
    bev.inputs['Radius'].default_value = .035
    dot = N('VectorMath', operation='DOT_PRODUCT')
    link(bev.outputs[0], dot.inputs[0])
    link(geo.outputs['Normal'], dot.inputs[1])
    edge = step(math_('SUBTRACT', 1.0, dot.outputs['Value']), .004, .10)
    ao = N('AmbientOcclusion', samples=16)
    ao.inputs['Distance'].default_value = .55
    open_ = ao.outputs['AO']
    big, fine, streak = noise(1.7), noise(14.0, 6.0), noise(5.0, 5.0, (2.2, 2.2, .35))
    # the paint, uneven, faded where the sun falls on it
    c = mix(step(big, .35, .70), tuple(v * .80 for v in col), tuple(min(1, v * 1.16) for v in col))
    if name in ('paint', 'paint2', 'cream', 'stripe'):
        c = mix(math_('MULTIPLY', step(up.outputs[2], .2, 1.0), .24), c, tuple(.6 * v + .4 * w for v, w in zip(col, (.36, .24, .15))))
    if name in EACH:
        one = geo.outputs['Random Per Island']
        c = mix(one, mix(.22, c, (.05, .035, .025)), mix(.12, c, (.75, .62, .44)))
    if name in ('crate', 'crate2', 'plank'):
        c = mix(step(noise(5.0, 6.0, (.5, 7, 7)), .30, .70), mix(.38, c, (.05, .032, .02)), c)
    if name == 'wood':
        c = mix(step(noise(4.0, 6.0, (.25, 9, 9)), .32, .68), tuple(v * .45 for v in col), tuple(min(1, v * 1.25) for v in col))
    if name == 'stripe':
        w = N('TexWave', wave_type='BANDS', bands_direction='DIAGONAL')
        w.inputs['Scale'].default_value = 1.1
        link(co, w.inputs['Vector'])
        c = mix(step(w.outputs[1], .46, .54), (.030, .028, .026), c)
    # rust runs from the edges and the corners, bare metal on the edges themselves
    if worn:
        rust = math_('MULTIPLY', step(math_('ADD', math_('ADD', streak, math_('MULTIPLY', edge, .16)), math_('MULTIPLY', math_('SUBTRACT', 1.0, open_), .22)), .655, .80), .85 * worn, True)
        c = mix(rust, c, mix(step(fine, .3, .7), (.075, .030, .013), (.20, .080, .028)))
        bare = math_('MULTIPLY', step(math_('ADD', math_('MULTIPLY', edge, .55), math_('MULTIPLY', fine, .55)), .52, .66), .75 * worn, True)
        c = mix(bare, c, (.24, .225, .20))
    # dust on what looks up, dirt in the corners, mud up from the toe
    dust = math_('MULTIPLY', math_('MULTIPLY', step(up.outputs[2], .3, 1.0), step(math_('ADD', big, math_('MULTIPLY', fine, .5)), .55, 1.0)), dusty, True)
    c = mix(dust, c, (.30, .255, .165))
    c = mix(math_('MULTIPLY', step(math_('SUBTRACT', 1.0, open_), .25, .85), .55 if name != 'glass' and name not in LOADED else 0.0), c, (.055, .045, .030))
    toe = N('Attribute', attribute_name='toe').outputs['Fac']
    mud = step(math_('ADD', toe, math_('MULTIPLY', math_('SUBTRACT', fine, .5), .9)), .35, .75)
    c = mix(math_('MULTIPLY', mud, .85), c, mix(step(big, .4, .6), (.105, .078, .045), (.165, .130, .078)))
    dark = math_('ADD', math_('MULTIPLY', math_('POWER', open_, 1.35), .86), .14) if name not in LOADED else math_('ADD', math_('MULTIPLY', open_, .68), .32)
    fin = N('VectorMath', operation='SCALE')
    link(c, fin.inputs[0])
    link(dark, fin.inputs['Scale'])
    e1, e2 = N('Emission'), N('Emission')
    link(fin.outputs[0], e1.inputs[0])
    link(math_('MULTIPLY', math_('SUBTRACT', 1.0, math_('MAXIMUM', dust, mud)), shine), e2.inputs[0])
    # dents, the grain, round edges: as the light will see them
    bump = N('Bump')
    bump.inputs['Strength'].default_value = .35 if name not in ('glass', 'chrome') else .03
    bump.inputs['Distance'].default_value = .02
    link(math_('ADD', noise(3.2, 3.0), math_('MULTIPLY', fine, .35)), bump.inputs['Height'])
    link(bev.outputs[0], bump.inputs['Normal'])
    d = N('BsdfDiffuse')
    link(bump.outputs[0], d.inputs['Normal'])
    o = N('OutputMaterial')
    return m, dict(color=e1.outputs[0], shine=e2.outputs[0], normal=d.outputs[0]), o, nt


made = {n: material(n) for n in NAMES}


class Shape:
    """Pieces put together: each with its material, its edges a little cut"""
    def __init__(self):
        self.bm = bmesh.new()
        self.toe = None

    def add(self, b, mat, cut=0.0, seg=1):
        if cut:
            bmesh.ops.recalc_face_normals(b, faces=b.faces)
            bmesh.ops.bevel(b, geom=[e for e in b.edges if e.calc_face_angle(0) > .6], offset=cut, segments=seg, affect='EDGES', clamp_overlap=True)
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        for f in b.faces:
            f.material_index = NAMES.index(mat)
        me = bpy.data.meshes.new('p')
        b.to_mesh(me)
        b.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)

    def hexa(self, p, mat, cut):
        b = bmesh.new()
        v = [b.verts.new(q) for q in p]
        for f in ((0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            b.faces.new([v[i] for i in f])
        self.add(b, mat, cut)

    def block(self, lo, hi, mat, y=0.0, cut=.02):
        """as car_mesh.gd's: [back x, front x, half width, z] below and above"""
        self.hexa([(x, y + s * r[2], r[3]) for r in (lo, hi) for x, s in ((r[1], 1), (r[1], -1), (r[0], -1), (r[0], 1))], mat, cut)

    def beam(self, x0, x1, w0, h0, w1, h1, mat, z=0.0, cut=.014, y=0.0):
        self.hexa([(x, y + a * w, z + c * h) for x, w, h in ((x0, w0, h0), (x1, w1, h1)) for a, c in ((1, 1), (-1, 1), (-1, -1), (1, -1))], mat, cut)

    def rod(self, a, b, r, mat, n=10, r2=None, cut=0.0):
        a, b = Vector(a), Vector(b)
        m = bmesh.new()
        q = (b - a).to_track_quat('Z', 'Y').to_matrix().to_4x4()
        bmesh.ops.create_cone(m, cap_ends=True, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=(b - a).length, matrix=Matrix.Translation((a + b) / 2) @ q)
        self.add(m, mat, cut)

    def hose(self, pts, r, mat='rubber', n=6):
        p = [Vector(q) for q in pts]
        c = []
        for i in range(9):                       # (a smooth way through four points)
            t = i / 8
            c.append((1 - t) ** 3 * p[0] + 3 * t * (1 - t) ** 2 * p[1] + 3 * t * t * (1 - t) * p[2] + t ** 3 * p[3])
        for u, v in zip(c, c[1:]):
            self.rod(u, v + (v - u) * .08, r, mat, n)

    def done(self, name):
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        for n in NAMES:
            me.materials.append(made[n][0])
        a = me.attributes.new('toe', 'FLOAT', 'POINT')
        if self.toe:
            for i, v in enumerate(me.vertices):
                a.data[i].value = self.toe(v.co)
        ob = bpy.data.objects.new(name, me)
        sc.collection.objects.link(ob)
        return ob


HIPS = ((1.55, 1.15), (.55, 1.30), (-.55, 1.30), (-1.55, 1.15))


def hull():
    s = Shape()
    B = s.block
    B([-2.0, 2.0, .80, -.75], [-2.7, 2.5, 1.15, -.25], 'dark', cut=.04)
    for x in (-1.6, -.8, 0, .8, 1.6):                                   # ribs under it
        B([x - .05, x + .05, .84, -.79], [x - .05, x + .05, 1.18, -.27], 'iron')
    B([-2.8, 2.5, 1.20, -.25], [-2.9, 2.3, 1.12, .22], 'paint', cut=.035)
    B([-2.84, 2.44, 1.215, -.06], [-2.86, 2.40, 1.20, .0], 'iron', cut=.008)          # a strake along it
    for y in (1, -1):
        for x in (-2.35, -1.05, .02, 1.07):                             # lockers and tanks between its hips
            if x == .02:
                s.rod((x - .13, y * 1.27, -.02), (x + .13, y * 1.27, -.02), .14, 'steel', 12, cut=.02)
            else:
                B([x - .13, x + .13, .10, -.20], [x - .13, x + .13, .09, .14], 'iron' if x > 0 else 'paint2', 1.25 * y)
        for i in range(8):                                              # the grilles behind
            B([-2.78 + i * .07, -2.745 + i * .07, .01, -.18], [-2.78 + i * .07, -2.745 + i * .07, .01, .10], 'dark', 1.205 * y, 0)
    for hx, hy in HIPS:                                                 # the hips: a cast housing, the pin it turns on, its hoses
        for y in (1, -1):
            B([hx - .40, hx + .40, .34, -.42], [hx - .34, hx + .34, .30, .36], 'iron', hy * y, .05)
            for a in (-.27, .27):
                B([hx + a - .045, hx + a + .045, .35, -.36], [hx + a - .04, hx + a + .04, .312, .30], 'iron', hy * y)
            s.rod((hx, hy * y, .30), (hx, hy * y, .47), .21, 'dark', 14, cut=.02)
            s.rod((hx, hy * y, .45), (hx, hy * y, .52), .11, 'steel', 10, cut=.015)
            for i in range(6):
                t = math.tau * i / 6
                s.rod((hx + math.cos(t) * .165, hy * y + math.sin(t) * .165, .46), (hx + math.cos(t) * .165, hy * y + math.sin(t) * .165, .49), .022, 'steel', 6)
            for a in (-.10, .10):
                s.hose([(hx + a, hy * y - .16 * y, .34), (hx + a, hy * y - .22 * y, .58), (hx + a - .1, hy * y - .42 * y, .50), (hx + a - .1, hy * y - .44 * y, .20)], .026)
    # the head
    B([2.2, 3.55, .82, -.45], [2.2, 3.25, .76, .55], 'paint', cut=.05)
    B([3.30, 3.62, .86, -.50], [3.36, 3.60, .86, -.30], 'stripe', cut=.02)                            # a bumper
    f = lambda y, z: (3.55 - .30 * (z + .45) + .012, y, z)
    for i in range(3):                                                  # the windscreen, three panes in their frames
        y0, y1 = -.70 + i * .475, -.70 + i * .475 + .45
        s.hexa([f(y0, .04), f(y1, .04), f(y1, .44), f(y0, .44)] + [tuple(Vector(q) - Vector((.03, 0, 0))) for q in (f(y0, .04), f(y1, .04), f(y1, .44), f(y0, .44))], 'glass', 0)
    for y in (-.725, -.2375, .2375, .725):
        s.rod(f(y, .01), f(y, .47), .022, 'dark', 6)
    for z in (.01, .47):
        s.rod(f(-.73, z), f(.73, z), .022, 'dark', 6)
    s.hexa([(3.24, -.80, .50), (3.24, .80, .50), (3.24, .80, .56), (3.24, -.80, .56), (3.50, -.78, .47), (3.50, .78, .47), (3.50, .78, .50), (3.50, -.78, .50)], 'cream', .01)   # its visor
    for i in range(4):
        y = -.54 + i * .36
        s.rod((3.44, y, -.18), (3.53, y, -.18), .115, 'dark', 12)
        s.rod((3.52, y, -.18), (3.545, y, -.18), .085, 'lamp', 12)
    for y in (1, -1):
        for i in range(4):                                              # its small windows, a door, a step
            B([2.62 + i * .16, 2.73 + i * .16, .02, .10], [2.62 + i * .16, 2.73 + i * .16, .02, .32], 'glass', .785 * y, 0)
        B([2.60, 3.24, .012, .33], [2.60, 3.22, .012, .36], 'dark', .79 * y, 0)
        B([2.26, 2.54, .02, -.34], [2.26, 2.54, .02, .40], 'paint2', .795 * y, .01)
        B([2.24, 2.56, .07, -.42], [2.24, 2.56, .07, -.39], 'steel', .88 * y, 0)
        s.rod((2.50, .83 * y, -.06), (2.50, .83 * y, .10), .012, 'steel', 6)
    B([1.55, 3.27, .80, .55], [1.60, 3.15, .72, .74], 'cream', cut=.035)
    for x in (1.95, 2.25):
        B([x - .015, x + .015, .70, .735], [x - .015, x + .015, .70, .755], 'cream', cut=0)          # ridges on its roof
    B([2.88, 3.08, .16, .73], [2.90, 3.06, .14, .79], 'iron', -.38)                                  # a hatch, a vent
    B([2.86, 3.08, .13, .73], [2.86, 3.08, .13, .82], 'dark', .40)
    for i in range(4):
        B([2.87 + i * .055, 2.895 + i * .055, .125, .82], [2.87 + i * .055, 2.895 + i * .055, .125, .835], 'steel', .40, 0)
    for y in (1, -1):                                                   # its beacons
        s.rod((1.82, .56 * y, .73), (1.82, .56 * y, .79), .10, 'dark', 10)
        s.rod((1.82, .56 * y, .79), (1.82, .56 * y, .93), .085, 'amber', 10, .065, cut=.015)
        s.rod((1.70, .66 * y, .72), (1.62, .68 * y, 1.55), .010, 'dark', 5, .005)
    s.rod((2.55, 0, .73), (2.55, 0, .80), .26, 'iron', 18, cut=.015)    # what it sees with
    s.rod((2.55, 0, .80), (2.55, 0, .96), .22, 'glass', 18)
    s.rod((2.55, 0, .96), (2.55, 0, 1.03), .245, 'steel', 18, cut=.02)
    # the engine between the head and the bed
    B([1.02, 1.56, .86, .20], [1.04, 1.56, .80, .56], 'paint2', cut=.03)
    for i in range(7):
        B([1.09 + i * .062, 1.12 + i * .062, .52, .55], [1.09 + i * .062, 1.12 + i * .062, .52, .578], 'dark', cut=0)
    for y in (1, -1):
        s.rod((1.18, .70 * y, .50), (1.18, .70 * y, .92), .055, 'steel', 10)
        s.rod((1.18, .70 * y, .62), (1.18, .70 * y, .84), .075, 'iron', 10, cut=.01)
        s.hose([(1.18, .70 * y, .91), (1.18, .70 * y, .99), (1.12, .70 * y, 1.02), (1.05, .72 * y, 1.02)], .05, 'steel', 8)
        s.hose([(1.40, .72 * y, .45), (1.42, .98 * y, .52), (1.50, 1.05 * y, .42), (1.55, 1.05 * y, .20)], .035)
    # its back: the bed
    z = FLOOR - .92
    B([-3.45, .95, 1.12, z - .16], [-3.45, .95, 1.12, z - .03], 'dark')
    for i in range(8):
        B([-3.40, .90, .125, z - .03], [-3.40, .90, .125, z], 'wood', -.98 + i * .28, .008)
    for y in (1, -1):
        B([-3.45, .95, .025, z - .06], [-3.45, .95, .025, z + .34], 'paint', 1.10 * y, .008)
        B([-3.47, .97, .045, z + .33], [-3.47, .97, .045, z + .39], 'paint2', 1.10 * y, .012)
        B([-3.45, .95, .04, z - .08], [-3.45, .95, .04, z - .02], 'iron', 1.12 * y, .01)
        for i in range(9):
            x = -3.40 + i * .5375
            B([x - .035, x + .035, .035, z - .08], [x - .035, x + .035, .03, z + .35], 'paint2' if i % 2 else 'dark', 1.135 * y, .008)
        B([-3.53, -3.46, .20, z - .34], [-3.53, -3.46, .20, z - .16], 'dark', .85 * y)
        for k, c in ((-.10, 'red'), (.03, 'red'), (.13, 'amber')):
            B([-3.55, -3.52, .045, z - .30], [-3.55, -3.52, .045, z - .20], c, .85 * y + k, .006)
    B([-3.48, -3.43, 1.10, z - .06], [-3.48, -3.43, 1.10, z + .34], 'paint', cut=.01)
    B([-3.50, -3.41, 1.12, z + .33], [-3.50, -3.41, 1.12, z + .39], 'paint2', cut=.012)
    for y in (-.8, -.4, 0, .4, .8):
        B([-3.52, -3.47, .03, z - .06], [-3.52, -3.47, .03, z + .34], 'dark', y, .008)
    B([-3.54, -3.44, 1.10, z - .15], [-3.54, -3.44, 1.10, z - .07], 'stripe', cut=.012)
    B([.92, .98, 1.10, z - .06], [.92, .98, 1.10, z + .55], 'paint', cut=.01)
    for y in (-.75, -.25, .25, .75):
        B([.89, 1.01, .03, z - .06], [.89, 1.01, .03, z + .55], 'paint2', y, .008)
    B([.90, 1.0, 1.12, z + .54], [.90, 1.0, 1.12, z + .59], 'iron', cut=.012)
    # a walk along its sides with a rail
    for y in (1, -1):
        for i in range(9):
            s.rod((-2.70 + i * .6, 1.17 * y, .20), (-2.70 + i * .6, 1.17 * y, .585), .012, 'stripe' if 0 else 'amber', 5)
        for h in (.40, .585):
            s.rod((-2.70, 1.17 * y, h), (2.10, 1.17 * y, h), .011, 'amber', 5)
    return s.done('hull')


FLOOR = float(next(l for l in (Path(__file__).parent.parent / 'scripts/truck_mesh.gd').read_text().splitlines() if l.startswith('const FLOOR')).split('=')[1].split('#')[0])
A, LOW = 4.6, 6.4


def legs():
    got = []
    # 0 the upper one, from the hip
    s = Shape()
    s.rod((0, -.17, 0), (0, .17, 0), .19, 'dark', 16, cut=.02)
    s.rod((0, -.20, 0), (0, .20, 0), .085, 'steel', 10, cut=.012)
    s.beam(.10, .50, .125, .165, .105, .16, 'paint2')
    s.beam(.14, 2.45, .095, .15, .085, .13, 'paint', cut=.022)
    for y in (1, -1):                                                   # plates and lightening holes on its sides
        for i in range(3):
            s.rod((.85 + i * .5, .080 * y, .0), (.85 + i * .5, (.098 - i * .002) * y, .0), .062 - i * .004, 'dark', 10)
        s.hose([(.05, .10 * y, .17), (.7, .13 * y, .22), (1.5, .11 * y, .19), (2.40, .09 * y, .165)], .020)
    s.beam(2.37, 2.60, .105, .155, .105, .155, 'iron', cut=.02)
    s.rod((.30, 0, -.22), (1.45, 0, -.215), .052, 'dark', 10, cut=.01)  # the ram under it
    s.rod((1.45, 0, -.215), (2.40, 0, -.20), .030, 'chrome', 8)
    for x in (.30, 2.40):
        s.beam(x - .06, x + .06, .05, .08, .05, .08, 'iron', -.18)
    got.append(s.done('leg0'))
    # 1 its inner part, the knee
    s = Shape()
    s.beam(2.10, A - .18, .068, .105, .065, .10, 'paint2', cut=.015)
    s.beam(A - .50, A - .30, .082, .122, .082, .122, 'steel', cut=.015)
    s.beam(A - .32, A + .02, .085, .12, .085, .14, 'iron')
    s.rod((A, -.135, 0), (A, .135, 0), .175, 'dark', 16, cut=.02)
    s.rod((A, -.165, 0), (A, .165, 0), .075, 'steel', 10, cut=.012)
    for y in (1, -1):
        for i in range(6):
            t = math.tau * i / 6
            s.rod((A + math.cos(t) * .125, .13 * y, math.sin(t) * .125), (A + math.cos(t) * .125, .148 * y, math.sin(t) * .125), .018, 'steel', 6)
    got.append(s.done('leg1'))
    # 2, 3, 4 the lower one, down to its point
    s = Shape()
    s.beam(.0, .5, .08, .11, .09, .135, 'iron')
    s.beam(.42, 1.8, .09, .135, .085, .125, 'paint', cut=.022)
    s.beam(1.72, 1.95, .098, .138, .098, .138, 'iron', cut=.02)
    for y in (1, -1):
        s.beam(.62, 1.62, .008, .055, .008, .050, 'paint2', y=.092 * y, cut=.004)
        s.hose([(.05, .09 * y, .12), (.5, .12 * y, .18), (1.2, .11 * y, .165), (1.85, .08 * y, .145)], .018)
    got.append(s.done('leg2'))
    s = Shape()
    s.beam(1.75, 3.6, .068, .105, .065, .10, 'steel', cut=.015)
    s.beam(3.42, 3.66, .080, .115, .080, .115, 'stripe', cut=.015)
    got.append(s.done('leg3'))
    s = Shape()
    s.toe = lambda c: max(0.0, min(1.0, (c.x - 4.6) / 1.6))
    s.beam(3.5, 5.3, .052, .08, .048, .072, 'steel', cut=.012)
    s.beam(5.22, 5.80, .070, .090, .112, .122, 'iron', cut=.018)
    s.beam(5.78, LOW + .05, .112, .122, .022, .026, 'dark', cut=.014)
    for y in (1, -1):
        s.beam(5.40, 6.05, .010, .05, .008, .03, 'steel', y=.098 * y, cut=.004)
    got.append(s.done('leg4'))
    return got


def wheel():
    """its axle along y, as truck_mesh.gd's: 0.56 m, 0.38 m wide"""
    s = Shape()
    R, W = .56, .19
    ring = lambda r0, y0, r1, y1, mat, n=32: s.add(_ring(r0, y0, r1, y1, n), mat)

    def _ring(r0, y0, r1, y1, n):
        b = bmesh.new()
        v = [[b.verts.new((math.cos(math.tau * i / n) * r, y, math.sin(math.tau * i / n) * r)) for i in range(n)] for r, y in ((r0, y0), (r1, y1))]
        for i in range(n):
            b.faces.new((v[0][i], v[0][(i + 1) % n], v[1][(i + 1) % n], v[1][i]))
        return b
    s.rod((0, -W + .02, 0), (0, W - .02, 0), R - .045, 'rubber', 32, cut=.03)
    for k in range(18):                                                 # its lugs, slanted, left and right in turn
        for y in (1, -1):
            t = math.tau * (k + (.5 if y < 0 else 0)) / 18
            p = []
            for r in (R - .06, R):
                for a, yy in ((-.075, .0), (.045, .0), (.10, W * y), (-.01, W * y)):
                    p.append((math.cos(t + a) * r, yy, math.sin(t + a) * r))
            s.hexa(p, 'rubber', .006)
    for y in (1, -1):
        s.rod((0, (W - .03) * y, 0), (0, (W + .004) * y, 0), .325, 'cream', 28, cut=.012)      # the rim, its dish, the hub, its nuts
        s.rod((0, (W - .02) * y, 0), (0, (W + .008) * y, 0), .255, 'iron', 24)
        s.rod((0, (W - .02) * y, 0), (0, (W + .022) * y, 0), .235, 'cream', 24, .20, cut=.008)
        s.rod((0, W * y, 0), (0, (W + .060) * y, 0), .095, 'iron', 14, .075, cut=.012)
        for i in range(8):
            t = math.tau * i / 8
            s.rod((math.cos(t) * .145, W * y, math.sin(t) * .145), (math.cos(t) * .145, (W + .036) * y, math.sin(t) * .145), .016, 'steel', 6)
    return s.done('wheel')


def arm():
    """what a wheel hangs on: 0 to 1 along x"""
    s = Shape()
    s.beam(0, 1, .05, .10, .04, .07, 'iron', cut=.01)
    return s.done('arm')


def ball():
    """a round drone, in metres (balls.gd): its shell, with its eyes and a bow over the belt; the belt with its teeth, that rolls"""
    R = 1.2

    def turned(s, prof, mat, n=40):
        """a profile (radius, along y) turned round y"""
        b = bmesh.new()
        v = [[b.verts.new((math.cos(math.tau * i / n) * r, y, math.sin(math.tau * i / n) * r)) for i in range(n)] for r, y in prof]
        for a, c in zip(v, v[1:]):
            for i in range(n):
                b.faces.new((a[i], a[(i + 1) % n], c[(i + 1) % n], c[i]))
        b.faces.new(v[0])
        b.faces.new(v[-1])
        s.add(b, mat)
    s = Shape()
    at = lambda a, y, k=1.0: (R * k * math.cos(a), y * R * k * math.sin(a))
    for y in (1, -1):
        turned(s, [at(.40, y, .93), at(.40, y), at(.50, y)], 'iron')
        turned(s, [at(.50, y, .975), at(.50, y, .985), at(.53, y, .985), at(.56, y, .985)], 'dark')
        turned(s, [at(.56, y, .95), at(.56, y), at(.64, y), at(.72, y), at(.80, y)], 'paint')
        turned(s, [at(.80, y, .95), at(.80, y, 1.004), at(.90, y, 1.004)], 'stripe')
        turned(s, [at(.90, y, .95), at(.90, y), at(1.0, y), at(1.12, y), at(1.22, y)], 'paint')
        turned(s, [at(1.22, y, .96), at(1.22, y, 1.015), at(1.36, y, 1.015), at(1.50, y, 1.015)], 'iron', 28)
        s.rod((0, 1.20 * y, 0), (0, 1.27 * y, 0), .10, 'steel', 12, cut=.015)
        for i in range(8):                                              # bolts round its cap, seams down its shell
            t = math.tau * i / 8
            r, h = at(1.29, y, 1.0)
            s.rod((math.cos(t) * r, h, math.sin(t) * r), (math.cos(t) * r * 1.04, h + .045 * y, math.sin(t) * r * 1.04), .028, 'steel', 6)
            p = [Vector((math.cos(t + .4) * at(a, y, 1.002)[0], at(a, y, 1.002)[1], math.sin(t + .4) * at(a, y, 1.002)[0])) for a in (.57, .68, .79, .91, 1.05, 1.21)]
            for a, b in ((0, 1), (1, 2), (3, 4), (4, 5)):
                s.rod(p[a], p[b], .012, 'dark', 4)
        # its eyes, ahead and behind: a hood, a lens
        for k in (1, -1):
            e = Vector((.80 * k, .66 * y, .52)).normalized()
            s.rod(e * 1.10, e * 1.27, .20, 'dark', 16, cut=.02)
            s.rod(e * 1.26, e * 1.285, .145, 'glass' if k > 0 else 'red', 16)
        s.hexa([(.98, .52 * y, .16), (.98, .74 * y, .16), (.86, .74 * y, .30), (.90, .52 * y, .30), (1.10, .53 * y, .14), (1.02, .72 * y, .14), (.94, .72 * y, .32), (1.02, .53 * y, .32)], 'lamp', .01)
    arc = [.42 + i * .2297 for i in range(11)]                          # the bow over the belt, its two stays, its lamp's foot
    P = lambda a, r, y: (math.cos(a) * r, y, math.sin(a) * r)
    for a, b in zip(arc, arc[1:]):
        s.hexa([P(a, 1.31, -.13), P(a, 1.31, .13), P(a, 1.35, .13), P(a, 1.35, -.13), P(b, 1.31, -.13), P(b, 1.31, .13), P(b, 1.35, .13), P(b, 1.35, -.13)], 'iron', 0)
        for y in (-.13, .13):
            s.rod(P(a, 1.345, y), P(b, 1.345, y), .022, 'steel', 6)
    for a in (.62, 1.18, 1.96, 2.52):
        for y in (1, -1):
            s.hose([P(a, 1.33, .12 * y), P(a, 1.35, .34 * y), P(a, 1.28, .50 * y), P(a, 1.08, .56 * y)], .035, 'steel', 6)
    s.rod((0, 0, 1.34), (0, 0, 1.40), .15, 'dark', 14, cut=.015)
    s.rod((-.3, 0, 1.33), (-.42, 0, 1.95), .010, 'dark', 5, .005)
    shell = s.done('ball')
    s = Shape()
    turned(s, [(1.02, -.50), (1.10, -.47), (1.12, -.40), (1.12, .40), (1.10, .47), (1.02, .50)], 'rubber', 42)
    for i in range(14):                                                 # its lugs, and between them the teeth that cut
        t = math.tau * i / 14
        y = -.23 if i % 2 else .23
        p = [(math.cos(t + a) * r, y + h, math.sin(t + a) * r) for r, w in ((1.09, .10), (1.25, .07)) for a, h in ((-w, -.2), (w, -.2), (w, .2), (-w, .2))]
        s.hexa(p, 'steel', .012)
        for h in (-.12, 0, .12):
            s.rod((math.cos(t) * 1.22, y + h, math.sin(t) * 1.22), (math.cos(t + .03) * 1.31, y + h, math.sin(t + .03) * 1.31), .034, 'chrome', 6, .012)
        p = [(math.cos(t + a) * r, -y + h, math.sin(t + a) * r) for r, w in ((1.10, .13), (1.17, .11)) for a, h in ((-w, -.18), (w, -.18), (w, .18), (-w, .18))]
        s.hexa(p, 'rubber', .01)
    return [shell, s.done('belt')]


# --- what it carries: the whole bed's load, in metres (the bed is 12.9 x 6.5, its floor at 1.14)

Z = (FLOOR - .92) * 3


class Load(Shape):
    def done(self, name):
        """without what nobody sees: the faces against one another, under it all"""
        self.bm.faces.ensure_lookup_table()
        self.bm.normal_update()
        t = BVHTree.FromBMesh(self.bm)
        gone = []
        for f in self.bm.faces:
            m = f.calc_center_median()
            at = [m] + [m.lerp(v.co, .85) for v in f.verts]
            if all(t.ray_cast(p + f.normal * .0005, f.normal, .04)[0] is not None for p in at) or f.normal.z < -.9 and m.z < Z + .3:
                gone.append(f)
        bmesh.ops.delete(self.bm, geom=gone, context='FACES')
        return super().done(name)

    def box(self, x, y, z, w, d, h, mat, cut=.0, turn=0.0, seg=1):
        """a box by its middle, its foot"""
        c, n = math.cos(turn), math.sin(turn)
        p = [(x + a * w / 2 * c - b * d / 2 * n, y + a * w / 2 * n + b * d / 2 * c, z + k * h) for k in (0, 1) for a, b in ((1, 1), (1, -1), (-1, -1), (-1, 1))]
        b = bmesh.new()
        v = [b.verts.new(q) for q in p]
        for f in ((0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            b.faces.new([v[i] for i in f])
        self.add(b, mat, cut, seg)

    def pallet(self, x, y, w=1.25, d=1.7):
        for i in (-1, 0, 1):
            self.box(x, y + i * (d / 2 - .07), Z, w, .12, .10, 'crate')
        for i in range(5):
            self.box(x + (i - 2) * (w - .16) / 4, y, Z + .10, .16, d, .03, 'crate')
        return Z + .13

    def crate(self, x, y, z, w, d, h, turn=0.0):
        self.box(x, y, z + .02, w - .06, d - .06, h - .04, 'crate2', 0, turn)
        c, n = math.cos(turn), math.sin(turn)
        k = max(2, round(h / .26))
        for i in range(k):                                              # its boards, its posts, its lid
            self.box(x, y, z + .02 + i * h / k, w, d, h / k - .035, 'crate', 0, turn)
        for a in (-1, 1):
            for b in (-1, 1):
                u, v = a * (w / 2 - .05), b * (d / 2 - .05)
                self.box(x + u * c - v * n, y + u * n + v * c, z, .13, .13, h + .01, 'crate2', 0, turn)
        for i in (-1, 1):
            u = i * w * .28
            self.box(x + u * c, y + u * n, z + h - .02, .10, d + .02, .045, 'crate2', 0, turn)

    def drum(self, x, y, z, mat, r=.29, h=.88):
        self.rod((x, y, z), (x, y, z + h), r, mat, 14, cut=.02)
        for k in (.33, .66):
            self.rod((x, y, z + h * k - .02), (x, y, z + h * k + .02), r + .018, mat, 14)
        self.rod((x + r * .5, y, z + h - .005), (x + r * .5, y, z + h + .025), .05, 'dark', 8)

    def sacks(self, x, y, z, mat, layers, w=1.15, d=1.55):
        for k in range(layers):
            for i in range(2):
                for j in range(3):
                    self.box(x + (i - .5) * w / 2 + R_.uniform(-.03, .03), y + (j - 1) * d / 3 + R_.uniform(-.03, .03), z + k * .165, w / 2 - .01, d / 3 - .01, .18, mat, .06, R_.uniform(-.07, .07), 2)

    def strap(self, x, y, z, w, d, h):
        """a strap round a pallet's load"""
        for i in (-1, 1):
            self.box(x + i * w * .25, y, z, .05, d + .03, h + .015, 'dark')


import random                                    # noqa: E402  (the same load each time)
R_ = random.Random(7)


def goods():
    """provisions: crates, sacks of flour and seed, drums, water, parcels, bundles under a sheet"""
    s = Load()
    kinds = ['crates', 'sacks', 'drums', 'small', 'tank', 'crates', 'parcels', 'sheet', 'sacks', 'small', 'crates', 'parcels']
    cells = [(i, j) for i in range(8) for j in range(3)]
    order = (kinds * 2)[:24]
    R_.shuffle(order)
    for (i, j), k in zip(cells, order):
        x, y = -9.35 + i * 1.60, (j - 1) * 2.08
        z = s.pallet(x, y)
        if k == 'crates':
            s.crate(x, y - .43, z, 1.2, .82, .85)
            s.crate(x, y + .43, z, 1.2, .82, .85)
            if R_.random() < .6:
                s.crate(x + .05, y + R_.uniform(-.35, .35), z + .87, 1.0, .8, .55, R_.uniform(-.12, .12))
        elif k == 'small':
            for a in (-1, 1):
                for b in (-1, 0, 1):
                    h = R_.choice((.45, .60, .60, .80))
                    s.crate(x + a * .31, y + b * .56, z, .58, .52, h, R_.uniform(-.05, .05))
        elif k == 'sacks':
            s.sacks(x, y, z, R_.choice(('sack', 'sack', 'sack2')), R_.choice((4, 5, 6)))
        elif k == 'drums':
            for a in (-1, 1):
                for b in (-1, 0, 1):
                    s.drum(x + a * .31, y + b * .57, z, 'blue' if R_.random() < .75 else 'cream', .27)
        elif k == 'tank':                                               # drinking water in its cage
            s.box(x, y, z, 1.10, 1.45, 1.10, 'plastic', .08, 0, 2)
            s.rod((x, y, z + 1.09), (x, y, z + 1.17), .13, 'blue', 12)
            for h in (.05, .40, .75, 1.08):
                for a in (-1, 1):
                    s.rod((x - .59, y + a * .76, z + h), (x + .59, y + a * .76, z + h), .018, 'steel', 5)
                    s.rod((x + a * .59, y - .76, z + h), (x + a * .59, y + .76, z + h), .018, 'steel', 5)
            for a in (-1, 1):
                for b in range(5):
                    s.rod((x + a * .59, y + (b - 2) * .38, z), (x + a * .59, y + (b - 2) * .38, z + 1.09), .016, 'steel', 5)
                for b in range(4):
                    s.rod((x + (b - 1.5) * .39, y + a * .76, z), (x + (b - 1.5) * .39, y + a * .76, z + 1.09), .016, 'steel', 5)
        elif k == 'parcels':
            for a in (-1, 1):
                for b in (-1, 0, 1):
                    top = z
                    for c in range(R_.choice((1, 2, 2, 3))):
                        w, d, h = R_.uniform(.42, .56), R_.uniform(.40, .52), R_.uniform(.28, .42)
                        t = R_.uniform(-.10, .10)
                        s.box(x + a * .30, y + b * .55, top, w, d, h, 'card', .012, t)
                        s.box(x + a * .30, y + b * .55, top + .004, w + .006, .06, h, 'tape', 0, t)
                        top += h
        else:                                                           # something under a sheet, tied down
            s.hexa([(x + a * w, y + b * d, h) for h, w, d in ((z, .64, .86), (z + .95, .46, .64)) for a, b in ((1, 1), (1, -1), (-1, -1), (-1, 1))], 'tarp', .14)
            for a in (-.25, .25):
                s.hexa([(x + a + c * .02, y + b * d, h) for h, d in ((z, .88), (z + .965, .60)) for c, b in ((1, 1), (1, -1), (-1, -1), (-1, 1))], 'rope', 0)
    return s.done('goods')


def build():
    """what houses and roads are made of: planks, beams, bricks, tiles, cement, pipes, sheets, bars, a mixer"""
    s = Load()

    def planks(x, y, long, n, m, w, h):
        for u in (-.32, .32):
            s.box(x + u * long, y, Z, .10, n * w, .10, 'crate2')
        for k in range(m):
            for i in range(n):
                s.box(x + R_.uniform(-.05, .05), y + (i - (n - 1) / 2) * w, Z + .10 + k * h, long + R_.uniform(-.10, .05), w - .012, h - .010, 'plank')
        for u in (-.30, .30):
            s.box(x + u * long, y, Z + .09, .05, n * w + .02, m * h + .02, 'dark')

    def bricks(x, y, mat, rows=10):
        z = s.pallet(x, y)
        for k in range(rows):
            for i in range(4):
                for j in range(4):
                    s.box(x + (i - 1.5) * .29, y + (j - 1.5) * .38, z + k * .13, .283, .373, .125, mat)
        s.strap(x, y, z, 1.16, 1.52, rows * .13)
    planks(-8.0, -2.10, 4.1, 9, 14, .20, .09)
    planks(-8.0, .05, 4.1, 6, 7, .30, .17)
    planks(-3.6, -2.10, 4.1, 9, 11, .20, .09)
    for i, (y, mat) in enumerate(((2.12, 'brick'), (2.12, 'brick'), (2.12, 'brick2'), (2.12, 'brick'), (2.12, 'brick2'))):
        bricks(-9.45 + i * 1.55, y, mat, 11 - i % 3)
    for i in range(3):
        z = s.pallet(-4.95 + i * 1.45, .02)
        s.sacks(-4.95 + i * 1.45, .02, z, 'cement', (7, 6, 8)[i])
    for k, n in enumerate((6, 5, 4)):                                   # pipes
        for i in range(n):
            y, z = -2.10 + (i - (n - 1) / 2) * .30, Z + .15 + k * .26
            s.rod((-1.25, y, z), (2.45, y, z), .145, 'clay', 12)
            for x in (-1.26, 2.46):
                s.rod((x - .006, y, z), (x + .006, y, z), .105, 'dark', 12)
    for i in range(7):                                                  # sheets for a roof, corrugated
        for j in range(12):
            y = 1.32 + j * .135
            s.rod((-1.45, y, Z + .13 + i * .045), (1.0 - .04 * i, y, Z + .13 + i * .045), .05, 'sheet', 4)
    for x in (-1.2, .7):
        s.box(x, 2.08, Z, .10, 1.7, .10, 'crate2')
    for i in range(16):                                                 # bars
        s.rod((-.75, -.55 + (i % 8) * .055, Z + .06 + (i // 8) * .055), (2.5, -.55 + (i % 8) * .055, Z + .06 + (i // 8) * .055), .024, 'rust', 5)
    z = Z                                                               # gravel in a big bag, a mixer
    s.box(1.75, 2.1, z, 1.15, 1.25, 1.05, 'plastic', .10, 0, 2)
    s.box(1.75, 2.1, z + 1.0, .95, 1.05, .09, 'gravel', .04)
    for a in (-1, 1):
        for b in (-1, 1):
            s.hose([(1.75 + a * .5, 2.1 + b * .55, z + .95), (1.75 + a * .5, 2.1 + b * .55, z + 1.25), (1.75 + a * .3, 2.1 + b * .4, z + 1.30), (1.75 + a * .3, 2.1 + b * .4, z + 1.02)], .025, 'blue', 5)
    s.rod((1.55, .55, z + .62), (1.95, .85, z + 1.15), .42, 'paint', 18, .24, cut=.02)
    s.rod((1.40, .44, z + .42), (1.56, .56, z + .63), .26, 'paint2', 18, .43)
    s.rod((1.94, .84, z + 1.14), (1.955, .855, z + 1.16), .21, 'dark', 18)
    for a, b in ((1.25, .2), (1.25, 1.0), (2.15, .3), (2.15, 1.1)):
        s.rod((a, b, z), (1.65, .62, z + .60), .035, 'steel', 6)
    for y in (.15, 1.05):
        s.rod((1.25, y - .04, z + .16), (1.25, y + .04, z + .16), .16, 'rubber', 12)
    return s.done('build')


def bake(obs, size, name):
    """All these objects on one picture, twice as large as it will be"""
    big = size * 2
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:
        o.select_set(True)
        o.data.uv_layers.new(name='uv')
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=3 / size, area_weight=0, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    pics = {}
    for what in ('color', 'shine', 'normal'):
        im = bpy.data.images.new(what, big, big, float_buffer=True, alpha=True)
        im.generated_color = (0, 0, 0, 0)
        im.colorspace_settings.name = 'Non-Color'
        for m, outs, o, nt in made.values():
            nt.links.new(outs[what], o.inputs[0])
            t = nt.nodes.get('to') or nt.nodes.new('ShaderNodeTexImage')
            t.name = 'to'
            t.image = im
            nt.nodes.active = t
        for n, ob in enumerate(obs):                                    # each alone: the others would darken it
            for p in sc.objects:
                p.hide_render = p is not ob
            bpy.ops.object.select_all(action='DESELECT')
            ob.select_set(True)
            bpy.context.view_layer.objects.active = ob
            k = dict(normal_space='OBJECT') if what == 'normal' else {}
            bpy.ops.object.bake(type='NORMAL' if what == 'normal' else 'EMIT', margin=12, use_clear=n == 0, **k)
        a = np.empty(big * big * 4, np.float32)
        im.pixels.foreach_get(a)
        a = a.reshape(big, big, 4)[::-1]
        near = ndimage.distance_transform_edt(a[..., 3] < .5, return_distances=False, return_indices=True)      # (no black between the pieces: from afar it would mix in)
        a = a[near[0], near[1], :3]
        pics[what] = a.reshape(size, 2, size, 2, 3).mean((1, 3))
        print(name, what, flush=True)
    c = np.clip(pics['color'], 0, 1)
    c = np.where(c < .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
    Image.fromarray((c * 255 + .5).astype('u1')).save(out / (name + '.webp'), quality=90, method=6)
    n = pics['normal'] * 2 - 1
    n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-3)
    n = np.dstack([n * .5 + .5, np.clip(pics['shine'][..., :1], 0, 1)])
    Image.fromarray((n * 255 + .5).astype('u1'), 'RGBA').save(out / (name + '_n.webp'), quality=92, method=6)


def put(ob, at, buf):
    me = ob.data
    me.calc_loop_triangles()
    uv = me.uv_layers['uv'].data
    a = np.array([[*me.vertices[me.loops[l].vertex_index].co, uv[l].uv[0], 1 - uv[l].uv[1]] for t in me.loop_triangles for l in t.loops], '<f4')
    buf.append(a)
    return {'name': ob.name, 'from': at, 'n': len(a)}


GROUPS = {'hull': (lambda: [hull()], 1024), 'leg': (lambda: legs() + [wheel(), arm()], 512), 'ball': (ball, 512), 'goods': (lambda: [goods()], 1024), 'build': (lambda: [build()], 1024)}
for g in only:
    obs = GROUPS[g][0]()
    for ob in obs:
        print(g, ob.name, sum(len(p.vertices) - 2 for p in ob.data.polygons), 'triangles', flush=True)
    bake(obs, GROUPS[g][1], g)
    buf, parts, at = [], [], 0
    for ob in obs:
        parts.append(put(ob, at, buf))
        at += parts[-1]['n']
    a = np.concatenate(buf)
    (out / (g + '.bin')).write_bytes(np.c_[a[:, 0], a[:, 2], -a[:, 1]].astype('<f4').tobytes() + a[:, 3:].astype('<f4').tobytes())
    (out / (g + '.json')).write_text(json.dumps(parts))
