"""The RTS map: the land seen obliquely by a parallel camera, rendered by painted-map in squares and joined.

  python tools/map_render.py <painted-map> <source project> <map project> <x,y> <side m> <pitch>
                             [--mpp 1] [--square 4000] [--samples 16] [--out <game's scene folder>]
                             [--window u0,v0] [--gain <Sentinel-2 gain>] [--heading 180]

The map is the window u0..u0+side, v0..v0+side sin(pitch) of the picture plane u = x, v = y sin(pitch) + z cos(pitch)
(x east, y north, z up, in the source project's local metres; the camera looks north, <pitch> degrees down), centred
on x,y at its ground's height: every pixel the same width on the ground (mpp), the same detail all over. It is
painted-map's game map camera (DIORAMA_TILE, on its branch claude/magical-davinci-5b946l), with the studio's look
(Realistic, the fields as parcels from the satellite; no clouds: seen from above they lie over the land; the sun of
MAP_SUN=HH:MM, 09:30 unless given).

1. the map project: the source's data copied (its local metres kept), a telephoto camera looking along the map's
   camera from 40 km (what the engine culls by; nearly parallel, all the window in it), the view's depth
   (panorama.py render --depth-only)
2. one preparation for the whole map (prep.py, DIORAMA_TILE the whole window: one Sentinel-2 gain, every tree
   kept as large as it is on the map)
3. the squares: each by a Blender of its own (scene.py, DIORAMA_TILE the square's window) from a copy of the scene
   holding only the trees in and near it, finished by post.py (in DIORAMA_TILE nothing in the finish depends on
   the picture as a whole: the squares join); a square already rendered is kept
4. joined (each fading into the next where they lie over each other): projects/<map>/map_<W>px.png and .json
5. with --out: the game's map in that folder: map_<row>_<col>.jpg (pieces of 4096 px at most), map_small.jpg (for
   the minimap) and map.json; the game reads each block from its own folder, godot/data/<scene>/maps/<col>_<row>/
   (0_0 the first, its window the frame; -1_0 the block west of it, and so on)

A block beside another map: --window u0,v0 puts the window there exactly (its picture plane the same: the same
pitch and mpp; e.g. the first map's u0 - side + 128 and its v0, for the block west of it, 128 px over it: the game
fades one into the other there), and --gain the satellite's gain the first map's preparation printed ("Sentinel-2
tint: gain 8.23"), so their colours are one. (A window starting with a minus: --window=-6472,-243.67, and the
positional arguments after --.)

--heading 180: the camera looks south instead (seen from the north: the north faces the map's own camera does not
see, for the game's 3D view); its picture plane u = -x, v = -y sin(pitch) + z cos(pitch) (the picture's right is
the west), the rest the same. map.json says so ("heading": 180).
"""
import argparse
import json
import math
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

import numpy as np

MARGIN_M, CAM_M = 400.0, 40000.0   # (the telephoto 40 km off: nearly parallel, its rays as the map's)
OVERLAP = 64           # px: the squares lie this much over each other
PAD = 100.0            # m: the trees this far round a square stay in its scene (shadows, crowns over the edge)
TILE_OVER = 16         # px: scene.py's overscan round a square, cut off after
PIECE, PIECE_OVER = 4096, 32
SMALL = 512            # px: the minimap's picture, its width
RENDERED = ('cycles_', 'eevee_', 'mist_', 'catch_', 'scale_', 'air_', 'airprobe', 'passes_', 'ortho_')   # scene.py's


def say(m):
    print(m, flush=True)


def run(pm, cmd, env):
    say('  > ' + ' '.join(str(c) for c in cmd))
    p = subprocess.run([str(c) for c in cmd], env=env, cwd=pm)
    if p.returncode:
        raise SystemExit(f'stopped: the step above failed (exit {p.returncode})')


def turned(heading):
    """The camera's plane for its heading (0 or 180): a place (x, y) across its view and along it (u, f), and back."""
    s_ = -1.0 if heading == 180.0 else 1.0
    return (lambda x, y: (x * s_, y * s_)), (lambda u, f: (u * s_, f * s_))


def make_project(pa, src, pdir, cx0, cy0, S, pitch, window=None, heading=0.0):
    """The map project: the data, the window (centred on cx0, cy0 at its ground, or at u0, v0 = window), the
    telephoto camera (looking north; heading 180: south). Returns u0, v0."""
    pdir.mkdir(exist_ok=True)
    for f in sorted(src.iterdir()):
        if f.is_file() and f.suffix in ('.npz', '.json', '.none') and not f.name.startswith(
                ('camera', 'diorama', 'footprint', 'map_')):
            shutil.copy2(f, pdir / f.name)
    if (src / 'osm').is_dir():
        shutil.copytree(src / 'osm', pdir / 'osm', dirs_exist_ok=True)
    for n in ('canopy.npz', 'real_trees.npz'):
        if (src / 'map3d' / n).exists():
            (pdir / 'map3d').mkdir(exist_ok=True)
            shutil.copy2(src / 'map3d' / n, pdir / 'map3d' / n)
    area, loc, relief = pa.load_relief(pdir)
    sp, cp = math.sin(math.radians(pitch)), math.cos(math.radians(pitch))
    cot = cp / sp
    to_uf, to_xy = turned(heading)
    zc = float(relief.h(np.array([cx0]), np.array([cy0]))[0])
    uc0, fc0 = to_uf(cx0, cy0)
    u0, v0 = uc0 - S / 2, (fc0 * sp + zc * cp) - S * sp / 2
    if window is not None:
        u0, v0 = window
    ya = v0 / sp
    U, F = np.meshgrid(np.linspace(u0 - 1000, u0 + S + 1000, 120),
                       np.linspace(ya - 2500 - 3000 * cot, ya + S + 2500, 160))
    X, Y = to_xy(U, F)
    H = relief.h(X.ravel(), Y.ravel())
    zlo, zhi = float(np.nanmin(H)), float(np.nanmax(H))
    gu0, gu1 = u0 - MARGIN_M, u0 + S + MARGIN_M
    gf0, gf1 = ya - zhi * cot - MARGIN_M, ya + S - zlo * cot + MARGIN_M
    bx, by = to_xy(np.array([gu0, gu1]), np.array([gf0, gf1]))
    gx0, gx1, gy0, gy1 = float(bx.min()), float(bx.max()), float(by.min()), float(by.max())
    cx, cy = (gx0 + gx1) / 2, (gy0 + gy1) / 2
    say(f'{pdir.name}: window u {u0:.0f}..{u0 + S:.0f}, v {v0:.0f}..{v0 + S * sp:.0f} ({pitch:g} degrees down); ground '
        f'{zlo:.0f}-{zhi:.0f} m; prepared {(gx1 - gx0) / 1000:.1f} x {(gy1 - gy0) / 1000:.1f} km')
    tu = (gu0 + gu1) / 2
    zt = float(relief.h(*(np.array([v]) for v in to_xy(tu, ya + S / 2)))[0])
    tf = ya + S / 2 - zt * cot
    tx, ty = to_xy(tu, tf)
    zt = float(relief.h(np.array([tx]), np.array([ty]))[0])
    camx, camy = to_xy(tu, tf - CAM_M)
    camz = zt + CAM_M * math.tan(math.radians(pitch))
    c = dict(position=dict(zip(('lat', 'lon'), (float(v) for v in loc.ll(camx, camy))), alt=camz),
             target=dict(zip(('lat', 'lon'), (float(v) for v in loc.ll(tx, ty))), alt=zt),
             fov_horizontal_deg=2 * math.degrees(math.atan((gx1 - gx0) / 2 / CAM_M)), aspect=1.0,
             vertical_shift=0.0, vertical_exaggeration=1.0, from_deg=(180.0 + heading) % 360.0, tilt_deg=pitch,
             distance_km=round(CAM_M / 1000, 2), project=area['name'], version=1, format='tile', locked='tile',
             note='position and target in WGS84 (lat, lon) and metres above sea level; the RTS map\'s telephoto')
    cam = pa.Camera(c, loc)
    Wc = 1000
    xs = np.array([gx0, gx1, gx0, gx1, cx])
    ys = np.array([gy0, gy0, gy1, gy1, cy])
    # the near side is nearer the camera than its target, so wider in its picture: the view widened till all the
    # ground prepared is in it (else the engine leaves the map's near corners out)
    uu = np.concatenate([cam.project_xy(xs, ys, np.full(xs.size, zz), Wc)[0] for zz in (zlo, zhi)])
    r = float(np.max(np.abs(uu - Wc / 2))) / (Wc / 2)
    c['fov_horizontal_deg'] = 2 * math.degrees(math.atan(math.tan(math.radians(c['fov_horizontal_deg'] / 2)) * r * 1.03))
    cam = pa.Camera(c, loc)
    vv = []
    for zz in (zlo, zhi):
        _, v_, _ = cam.project_xy(xs, ys, np.full(xs.size, zz), Wc)
        vv.append(v_)
    vv = np.concatenate(vv)
    c['aspect'] = Wc / (2 * float(np.max(np.abs(vv - Wc / 2))) * 1.05)
    (pdir / 'camera.json').write_text(json.dumps(c, indent=2), encoding='utf-8')
    return u0, v0


def square_project(pdir, sq, keep_fn):
    """A project folder for one square: the map project's files (links) and its diorama with only the trees kept."""
    if sq.exists():
        shutil.rmtree(sq)
    sq.mkdir()
    for f in pdir.iterdir():
        if f.name != 'diorama' and not f.name.startswith(('map_', 'diorama_')):
            os.symlink(f, sq / f.name)
    work, sw = pdir / 'diorama', sq / 'diorama'
    sw.mkdir()
    for f in work.iterdir():
        if f.is_file() and f.name != 'scene.npz' and not f.name.startswith(RENDERED):
            os.symlink(f, sw / f.name)
    z = np.load(work / 'scene.npz')
    nt = len(z['tree_x'])
    keep = keep_fn(z)
    d = {}
    for k in z.files:
        a = z[k]
        per_tree = a.ndim > 0 and a.shape[0] == nt
        if per_tree and not k.startswith('tree_'):
            raise SystemExit(f'scene.npz: {k} is as long as the trees ({nt}) but is not one of theirs: not cut')
        d[k] = a[keep] if per_tree else a
    np.savez(sw / 'scene.npz', **d)
    return int(keep.sum()), nt


def join(squares, W, H):
    """The squares (pictures and their top left pixels) joined, each fading into the next over their overlap."""
    acc = np.zeros((H, W, 3), np.float32)
    wsum = np.zeros((H, W), np.float32)
    for im, (r0, c0) in squares:
        h, w = im.shape[:2]
        ramp = lambda n: np.clip(np.minimum(np.arange(n) + 0.5, n - np.arange(n) - 0.5) / OVERLAP, 1e-3, 1.0)
        wt = np.outer(ramp(h), ramp(w)).astype(np.float32)
        ra, rb, ca, cb = max(r0, 0), min(r0 + h, H), max(c0, 0), min(c0 + w, W)
        if ra >= rb or ca >= cb:
            continue
        part = (slice(ra - r0, rb - r0), slice(ca - c0, cb - c0))
        acc[ra:rb, ca:cb] += im[part].astype(np.float32) * wt[part][..., None]
        wsum[ra:rb, ca:cb] += wt[part]
    return np.clip(acc / np.maximum(wsum, 1e-6)[..., None] + 0.5, 0, 255).astype(np.uint8)


def export(meta, im, out):
    """The game's map: pieces of PIECE px at most (PIECE_OVER over each other), the minimap's picture, map.json."""
    from PIL import Image
    out.mkdir(parents=True, exist_ok=True)
    for f in out.glob('map_*.jpg'):
        f.unlink()
    H, W = im.shape[:2]

    def cuts(n):
        k = max(1, math.ceil(n / (PIECE - 2 * PIECE_OVER)))
        return [round(n * i / k) for i in range(k + 1)]
    cols, rows = cuts(W), cuts(H)
    pieces = []
    for r in range(len(rows) - 1):
        row = []
        for c in range(len(cols) - 1):
            i0, i1 = max(0, cols[c] - PIECE_OVER), min(W, cols[c + 1] + PIECE_OVER)
            j0, j1 = max(0, rows[r] - PIECE_OVER), min(H, rows[r + 1] + PIECE_OVER)
            name = f'map_{r}_{c}.jpg'
            Image.fromarray(im[j0:j1, i0:i1]).save(out / name, quality=88)
            row.append(dict(file=name, i=i0, j=j0, nx=i1 - i0, ny=j1 - j0))
        pieces.append(row)
    sm = Image.fromarray(im).resize((SMALL, round(SMALL * H / W)), Image.LANCZOS)
    sm.save(out / 'map_small.jpg', quality=90)
    game = dict(meta, cols_at=cols, rows_at=rows, pieces=pieces, small='map_small.jpg')
    (out / 'map.json').write_text(json.dumps(game, indent=1))
    if (out.parent.parent / 'scene.json').exists():         # (a scene's map: no source named in the game)
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import hide
        hide.scrub(out.parent.parent)
    mb = sum(f.stat().st_size for f in out.glob('map_*.jpg')) / 1e6
    say(f'the game\'s map: {out} ({len(rows) - 1} x {len(cols) - 1} pieces, {mb:.1f} MB)')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('painted_map')
    ap.add_argument('source')
    ap.add_argument('name')
    ap.add_argument('at')
    ap.add_argument('side', type=float)
    ap.add_argument('pitch', type=float)
    ap.add_argument('--mpp', type=float, default=1.0)
    ap.add_argument('--square', type=int, default=4000)
    ap.add_argument('--samples', default='16')
    ap.add_argument('--out')
    ap.add_argument('--window', help='u0,v0: the window\'s corner in the picture plane (a block beside a map)')
    ap.add_argument('--gain', type=float, help='the satellite\'s gain (a block beside a map: the first one\'s)')
    ap.add_argument('--heading', type=float, default=0.0, choices=[0.0, 180.0],
                    help='the camera\'s heading: 0 looks north (the map), 180 south (the north faces)')
    a = ap.parse_args()
    heading = a.heading
    window = tuple(float(v) for v in a.window.split(',')) if a.window else None
    pm = Path(a.painted_map).resolve()
    cx0, cy0 = (float(v) for v in a.at.split(','))
    S, pitch, mpp, Wq = a.side, a.pitch, a.mpp, a.square
    sp, cp = math.sin(math.radians(pitch)), math.cos(math.radians(pitch))
    sys.path.insert(0, str(pm / 'engine'))
    import panorama as pa
    env = dict(os.environ, DIORAMA_NO_OPEN='1', PYTHONUNBUFFERED='1', DIORAMA_ROCK='1', DIORAMA_CREST='soft',
               DIORAMA_BIG='auto', DIORAMA_CLOUDS='0', DIORAMA_ROADS='1', DIORAMA_WATER='1',
               DIORAMA_MEADOW='natural', DIORAMA_FIELDS='parcels', DIORAMA_REALISM='1',
               DIORAMA_SUN=os.environ.get('MAP_SUN', '09:30'))
    if a.gain is not None:
        env['DIORAMA_S2_GAIN'] = repr(a.gain)
    src, pdir = pa.PROJECTS / a.source, pa.PROJECTS / a.name
    W, H = round(S / mpp), round(S * sp / mpp)
    t0 = time.time()
    work = pdir / 'diorama'
    meta_f = work / 'map' / 'map.json'
    old = json.loads(meta_f.read_text()) if meta_f.exists() else {}
    wanted = dict(source=a.source, at=[cx0, cy0], side=S, pitch=pitch, mpp=mpp, square=Wq,
                  sun=env['DIORAMA_SUN'], window=list(window) if window else None, gain=a.gain)
    if heading:
        wanted['heading'] = heading
    tile = lambda u_, v_, s_: f'{u_},{v_},{s_},{pitch}' + (f',{heading:g}' if heading else '')
    to_uf, _ = turned(heading)
    same = all(old.get(k) == v for k, v in wanted.items())
    if same and (work / 'scene.npz').exists():
        u0, v0 = old['u0'], old['v0']
        say(f'{a.name}: prepared before (kept)')
    else:
        u0, v0 = make_project(pa, src, pdir, cx0, cy0, S, pitch, window, heading)
        run(pm, [sys.executable, pm / 'engine' / 'panorama.py', 'render', a.name, '--style', 'painted', '--width',
                 '3840', '--depth-only', '--season', 'summer'], env)
        run(pm, [sys.executable, pm / 'map3d' / 'diorama' / 'prep.py', a.name, str(W)],
            dict(env, DIORAMA_TILE=tile(u0, v0, S)))
        say(f'MAP prepared ({time.time() - t0:.0f} s so far)')
    (work / 'map').mkdir(exist_ok=True)
    meta = dict(wanted, u0=u0, v0=v0, width=W, height=H, squares=[])
    # the squares: Wq px wide, round(Wq sin) high, OVERLAP over each other; rows from the top (the far side)
    hq = int(round(Wq * sp))
    nx = max(1, math.ceil((W - OVERLAP) / (Wq - OVERLAP)))
    ny = max(1, math.ceil((H - OVERLAP) / (hq - OVERLAP)))
    say(f'the map {W} x {H} px ({mpp:g} m a pixel): {ny} x {nx} squares of {Wq} x {hq} px')
    z0 = np.load(work / 'scene.npz')
    cxs, cys = float(z0['cx']), float(z0['cy'])
    del z0
    HERE = pm / 'map3d' / 'diorama'
    sys.path.insert(0, str(HERE))
    import diorama as dio
    from PIL import Image
    v_top = v0 + S * sp
    got = []
    for j in range(ny):
        for i in range(nx):
            c0, r0 = i * (Wq - OVERLAP), j * (hq - OVERLAP)
            su0, sv0 = u0 + c0 * mpp, v_top - r0 * mpp - Wq * mpp * sp
            Sq = Wq * mpp
            name = f'sq_{j}_{i}.png'
            meta['squares'].append(dict(file=name, row=j, col=i, r0=r0, c0=c0, u0=su0, v0=sv0, size=Sq))
            f = work / 'map' / name
            if same and f.exists():
                say(f'MAP {name}: kept (rendered before)')
                got.append((np.asarray(Image.open(f).convert('RGB')), (r0, c0)))
                continue
            t1 = time.time()

            def keep_fn(z):
                tu, tf = to_uf(z['tree_x'].astype(np.float64) + cxs, z['tree_y'].astype(np.float64) + cys)
                tv = tf * sp + z['tree_z'].astype(np.float64) * cp
                return ((tu > su0 - PAD) & (tu < su0 + Sq + PAD) & (tv > sv0 - PAD * sp)
                        & (tv < sv0 + Sq * sp + PAD * sp))
            sq = pa.PROJECTS / (a.name + '_square')
            n, nt = square_project(pdir, sq, keep_fn)
            say(f'MAP {name}: {n} of the map\'s {nt} trees')
            senv = dict(env, DIORAMA_TILE=tile(su0, sv0, Sq))
            exe = dio.get_blender()               # (as diorama.py: a Blender of its own, on Windows a portable one
            if exe:                               # downloaded once into painted-map; else bpy in this Python)
                run(pm, [exe, '-b', '--factory-startup', '-P', HERE / 'scene.py', '--', sq / 'diorama', str(Wq),
                         a.samples], senv)
            else:
                run(pm, [sys.executable, HERE / 'scene.py', sq / 'diorama', str(Wq), a.samples], senv)
            dio.full_size(sq / 'diorama', str(Wq), False)
            run(pm, [sys.executable, HERE / 'post.py', sq.name, str(Wq)], senv)
            im = Image.open(sq / f'diorama_{Wq}px.png').convert('RGB')
            o = (im.width - Wq) // 2
            im = im.crop((o, o, o + Wq, o + hq))
            im.save(f)
            shutil.rmtree(sq)
            got.append((np.asarray(im), (r0, c0)))
            meta_f.write_text(json.dumps(meta, indent=1))
            say(f'MAP {name}: {time.time() - t1:.0f} s ({time.time() - t0:.0f} s so far)')
    meta_f.write_text(json.dumps(meta, indent=1))
    big = join(got, W, H)
    Image.fromarray(big).save(pdir / f'map_{W}px.png')
    game = dict(source=a.source, u0=u0, v0=v0, size=S, pitch=pitch, mpp=mpp, width=W, height=H, sun=env['DIORAMA_SUN'],
                gain=a.gain,
                note='picture px = (x - u0) / mpp, (v0 + size sin(pitch) - (y sin(pitch) + z cos(pitch))) / mpp; '
                     'x, y the source project\'s local metres (east, north), z metres above sea level')
    if heading:                         # (seen from the north: x and y turned)
        game.update(heading=heading, note=game['note'].replace('(x - u0)', '(-x - u0)').replace('(y sin', '(-y sin')
                    + '; the camera looking south')
    (pdir / f'map_{W}px.json').write_text(json.dumps(game, indent=1))
    say(f'MAPDONE {W} x {H} px in {time.time() - t0:.0f} s -> {pdir / f"map_{W}px.png"}')
    if a.out:
        export(game, big, Path(a.out).resolve())


if __name__ == '__main__':
    main()
