#!/usr/bin/env python3
"""The squares of road_plan.py, rendered, window by window; stopped and begun again, it goes on where it was:

    <a python with bpy> road.py <painted-map> <project> <plan.json> <out folder> [samples: 6]

<i>_<j>.png: the picture, <i>_<j>_under.png: half as fine, the ground alone in the shade of what stands on it (shown round the car where something hides it).
<i>_<j>.npy, <i>_<j>_under.npy: the y (north, the project's metres, float32) of what is seen at each dot, every 0.1 m: what hides the car; the ground's shape.
Painted-map's own light, unfinished (ortho.finish comes when they are packed). ROAD_WINDOWS=0,1: these windows only. ROAD_MAX=1300: only the windows with
a road within so many metres of the plan's middle. ROAD_ONLY=<json: [[i, j], ...]>: these squares only. ROAD_UNDER=0: without the ground alone (the houses'
stages, tools/stages.py).
"""
import json
import math
import os
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
if '--' in sys.argv:                                      # (run inside Blender: blender -b -P road.py -- ...)
    sys.argv = [__file__] + sys.argv[sys.argv.index('--') + 1:]


def python(pm):
    """how a script is run that needs Blender: this Python where it has bpy, else painted-map's own portable Blender (on Windows, the first time got by it)"""
    import importlib.util
    if importlib.util.find_spec('bpy') and not os.environ.get('DIORAMA_BLENDER'):
        return lambda f: [sys.executable, '-u', f]
    sys.path[:0] = [os.path.join(pm, 'engine'), os.path.join(pm, 'map3d', 'diorama')]
    import diorama
    exe = diorama.find_blender() or diorama.get_blender()
    if not exe:
        raise SystemExit('stopped: there is no Blender to render with')
    diorama.blender_libs(exe)
    return lambda f: [exe, '-b', '--factory-startup', '--python-exit-code', '3', '-P', f, '--']


UNDER = ('',) if os.environ.get('ROAD_UNDER') == '0' else ('', '_under')


def window(w, side, out, blend, spp):
    import bpy
    import numpy as np
    from PIL import Image
    bpy.ops.wm.open_mainfile(filepath=blend)
    sc = bpy.context.scene
    r = sc.render
    tall = r.resolution_y / r.resolution_x
    sc.cycles.samples = spp
    r.use_persistent_data = True
    r.use_border = r.use_crop_to_border = True
    for o in bpy.data.objects:                            # (finer folds do not fit in 16 GB; the roads' beds no finer either: that drew stripes across them)
        for m in o.modifiers:
            if m.type == 'SUBSURF' and m.use_adaptive_subdivision:
                m.adaptive_pixel_size *= 3
    sc.view_layers[0].use_pass_position = True            # (one sample's, not blended: as render.py's `position`)
    ng = sc.compositing_node_group
    rl, fo = ng.nodes.new('CompositorNodeRLayers'), ng.nodes.new('CompositorNodeOutputFile')
    fo.format.media_type, fo.format.file_format, fo.format.color_mode, fo.format.color_depth = 'IMAGE', 'OPEN_EXR', 'RGB', '32'
    fo.file_output_items.new('RGBA', 'pos')
    ng.links.new(rl.outputs['Position'], fo.inputs['pos'])
    fo.directory, fo.file_name = out + os.sep, 'pos_'
    top = w['v0'] + w['size'] * math.sin(math.radians(35))
    over = 24                                             # dots more on each side, for the denoiser
    for under in (False, True)[:len(UNDER)]:
        if under:
            for o in sc.collection.all_objects:
                if o.type in ('MESH', 'CURVE', 'CURVES', 'POINTCLOUD') and o.name.split('.')[0] not in ('ground', 'rock', 'roadbed') and 'water' not in o.name:
                    o.visible_camera = False
        name = lambda i, j: os.path.join(out, '%d_%d%s.png' % (i, j, '_under' if under else ''))
        lack = {(q[0], q[1]): q[2] for q in w['squares'] if not os.path.exists(name(q[0], q[1]))}
        # in one piece where they fill a rectangle at one fineness (each render has its own start to pay for), else one by one
        I, J = sorted({k[0] for k in lack}), sorted({k[1] for k in lack})
        box = [(i, j) for i in range(I[0], I[-1] + 1) for j in range(J[0], J[-1] + 1)] if lack else []
        if len(set(lack.values())) == 1 and len(lack) > len(box) / 2:       # (the one or two that lack to a rectangle come along)
            lack = {k: px for k in box for px in [next(iter(lack.values()))]}
        whole = len(lack) > 1 and len(set(lack.values())) == 1 and len(lack) == (I[-1] - I[0] + 1) * (J[-1] - J[0] + 1)
        for some in [sorted(lack)] if whole else [[k] for k in lack]:
            t = time.time()
            px = lack[some[0]]
            i0, i1, j0, j1 = min(k[0] for k in some), max(k[0] for k in some), min(k[1] for k in some), max(k[1] for k in some)
            n = round(side / px / 4) * (2 if under else 4)              # (a whole number of dots a square, and a window)
            dot = side / n
            W = round(w['size'] / dot)
            H = round(W * tall)
            r.resolution_x, r.resolution_y, r.resolution_percentage = W, H, 100
            a = round((i0 * side - w['u0']) / dot)
            c = round((top - (j1 + 1) * side) / dot)
            nx, ny = n * (i1 - i0 + 1), n * (j1 - j0 + 1)
            assert a >= 0 and c >= 0 and a + nx <= W and c + ny <= H, ('outside the window', some, a, c, W, H)
            X0, X1, Y0, Y1 = max(0, a - over), min(W, a + nx + over), max(0, c - over), min(H, c + ny + over)
            r.border_min_x, r.border_max_x = (X0 + .3) / W, min(1.0, (X1 + .3) / W)
            r.border_min_y, r.border_max_y = (H - Y1 + .3) / H, min(1.0, (H - Y0 + .3) / H)
            r.filepath = os.path.join(out, 'tmp.png')
            bpy.ops.render.render(write_still=True)
            im = Image.open(r.filepath).convert('RGB')
            assert im.size == (X1 - X0, Y1 - Y0), (im.size, X1 - X0, Y1 - Y0)
            ex = [q for q in os.listdir(out) if q.startswith('pos_') and q.endswith('.exr')]
            assert len(ex) == 1, ex
            e = bpy.data.images.load(os.path.join(out, ex[0]))
            assert tuple(e.size) == im.size, (tuple(e.size), im.size)
            y = np.empty(e.size[0] * e.size[1] * e.channels, np.float32)
            e.pixels.foreach_get(y)
            y = y.reshape(e.size[1], e.size[0], e.channels)[::-1, :, 1] + w['cy']
            bpy.data.images.remove(e)
            os.remove(os.path.join(out, ex[0]))
            for i, j in some:
                f, x_, y_ = name(i, j), a - X0 + (i - i0) * n, c - Y0 + (j1 - j) * n
                q = y[y_:y_ + n, x_:x_ + n]
                np.save(f[:-4] + '.npy', (q if under else q[::2, ::2]).astype(np.float32))
                im.crop((x_, y_, x_ + n, y_ + n)).save(f + '.t.png')
                os.replace(f + '.t.png', f)
            print('ROAD %s, %d of them, %d dots %.0f s' % (os.path.basename(name(*some[0])), len(some), n, time.time() - t), flush=True)


if __name__ == '__main__':
    if sys.argv[1] == '--window':
        if os.path.exists('/proc/self/oom_score_adj'):
            open('/proc/self/oom_score_adj', 'w').write('900')    # (short of memory, this one goes, and is begun again: not what looks after it)
        w = json.loads(sys.argv[2])
        window(w, float(sys.argv[3]), sys.argv[4], sys.argv[5], int(sys.argv[6]))
        sys.stdout.flush()
        os._exit(0)
    pm, project, plan, out = sys.argv[1:5]
    spp = sys.argv[5] if len(sys.argv) > 5 else "6"
    p = json.load(open(plan))
    run = python(pm)
    import numpy as np
    cy = float(np.load(os.path.join(pm, 'projects', project, 'maptiles', 'chunks', '0_0', 'scene.npz'))['cy'])
    os.makedirs(out, exist_ok=True)
    only = os.environ.get('ROAD_WINDOWS')
    some = {tuple(q) for q in json.load(open(os.environ['ROAD_ONLY']))} if os.environ.get('ROAD_ONLY') else None
    for k, w in enumerate(p['windows']):
        if only and str(k) not in only.split(','):
            continue
        if min(q[4] for q in w['squares']) > float(os.environ.get('ROAD_MAX', 'inf')):
            continue
        lack = [q for q in w['squares'] if (not some or (q[0], q[1]) in some) and not all(os.path.exists(os.path.join(out, '%d_%d%s.png' % (q[0], q[1], s))) for s in UNDER)]
        if not lack:
            continue
        t = time.time()
        tmp = os.path.join(out, 'scene_%d_%d' % (round(w['u0']), round(w['v0'])))      # (by its place: another plan counts the windows otherwise)
        blend = os.path.join(tmp, 'scene.blend')
        log = open(os.path.join(out, 'log_%d.txt' % k), 'a')
        if not os.path.exists(blend + '.ok'):
            env = dict(os.environ, DRIVE_PARTS='scene')
            if env.get('DIORAMA_DECAY_FILE'):             # (only the houses that can be seen there, or shade it: a ruin takes long to build, and the map has thousands)
                d = json.load(open(env['DIORAMA_DECAY_FILE']))
                d['houses'] = [q for q in d['houses'] if -70 < q['see'][0] - w['u0'] < w['size'] + 70 and -70 < q['see'][1] - w['v0'] < w['size'] * math.sin(math.radians(35)) + 70]
                env['DIORAMA_DECAY_FILE'] = os.path.abspath(tmp) + '.json'
                json.dump(d, open(env['DIORAMA_DECAY_FILE'], 'w'))
            subprocess.run(run(os.path.abspath(os.path.join(HERE, '..', 'tools', 'render.py'))) + [pm, os.path.join(pm, 'projects', project, 'maptiles', 'chunks', '0_0'),
                            tmp, str(w['u0']), str(w['v0']), str(w['size']), str(round(w['size'] / (min(q[2] for q in w['squares']) / 2))), spp], env=env, stdout=log, stderr=log)
            if not os.path.exists(blend):
                print('WINDOW %d: no scene, see log_%d.txt' % (k, k), flush=True)
                continue
            open(blend + '.ok', 'w').close()
        print('WINDOW %d of %d: scene %.0f s, %d squares' % (k, len(p['windows']), time.time() - t, len(lack)), flush=True)
        for go in range(4):                               # (killed for want of memory: once more, from where it was)
            c = subprocess.run(run(os.path.abspath(__file__)) + ['--window', json.dumps(dict(w, squares=lack, cy=cy)), str(p['side']), out, blend, spp], stdout=log, stderr=log).returncode
            if c == 0:
                break
            print('WINDOW %d: ended with %d, again' % (k, c), flush=True)
        else:
            continue
        shutil.rmtree(tmp)
        print('WINDOW %d done %.0f s' % (k, time.time() - t), flush=True)
    print('ROAD END', flush=True)
