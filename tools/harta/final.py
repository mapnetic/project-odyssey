"""The final layer: the realistic map (painted-map's Blender look), on the fixed grid's tiles (Adrian, 16 Dec 2026:
"can you add the final render to the tool with the grid? to see what the final map looks like").

The final look is painted-map's (tools/map_render.py: a parallel camera, 35 degrees down, looking north; Blender, the
land tree by tree). A render of it is a block: a window u0..u0+size, v0..v0+size sin(pitch) of its source project's
picture plane, saved as projects/<block>/map_<W>px.png with map_<W>px.json beside it. As the camera is parallel and
the grid's view is the same one, a grid tile is a piece of any block that covers it: it is cut out, never rendered
again. Two ways to a tile:

1. cut(): from the blocks already rendered (any painted-map project with a map_<W>px.json, 35 degrees, looking
   north): each tile pixel is mapped into the blocks (the grid's local metres to the source project's: both are
   panorama.Local, linear in latitude and longitude, so it is an affine map: a scale of 0.9993 across, a shift),
   the finest block drawn last. A tile is kept only if the blocks cover all of it; <id>.json beside it says which
   blocks and at what metres a pixel (a tile from a 4 m block is a draft: blurred at 1 m).
2. render_tile(): a new block exactly over the tile (map_render.py with --window), from a painted-map project whose
   data cover the tile's ground; then cut as above. Slow: 21 min a 4 km tile at 1 m on 4 cores (101-097).

    python tools/harta/final.py <data> <painted-map> cut [--tile_m 4000] [--mpp 1]
    python tools/harta/final.py <data> <painted-map> render <id> [--source glider_craiului]
"""
import argparse
import json
import math
import os
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import geo  # noqa: E402

Image.MAX_IMAGE_PIXELS = None
VERSION = 1
LAYER = 'final'


# the final layer's qualities (Adrian, 17 Dec 2026: "the final render as light as can be, so it takes less... two
# options: the first light, Cycles still but strictly OSM's data and the 30 m DEM, no other data worked over, only the
# rocks' colours differing; the other the one of now"): full, painted-map's realistic diorama (Meta's trees,
# Sentinel-2's colours, the relief's sharpening, the villages, fences, meadows' bushes, parcels...); light, its
# land cover (OSM's) and its relief (GEDTM30: Copernicus' 30 m with the ground under the forests) as they are, the
# trees by the land cover's rules, the houses OSM's boxes, the rocks by their kind's colour, Cycles with fewer
# bounces and samples. Each its own painted-map project and its own tiles.
QUALITIES = ('full', 'light')
LIGHT_LOOK = dict(DIORAMA_ROCK='1', DIORAMA_MESO='0', DIORAMA_CREST='soft', DIORAMA_ROADS='1', DIORAMA_WATER='1',
                  DIORAMA_MEADOW='off', DIORAMA_HAYFIELDS='', DIORAMA_FIELDS='', DIORAMA_REALISM='0',
                  DIORAMA_NOISE='0.05', DIORAMA_BOUNCES='least', DIORAMA_META='0')
LIGHT_ENV = dict(DIORAMA_S2='0', DIORAMA_RELIEF='0', DIORAMA_DETAILS='0', DIORAMA_FENCES='0', DIORAMA_VILLAGE='0',
                 DIORAMA_HOUSES='simple', DIORAMA_GRASS='0',
                 # the greener palette (Adrian, 17 Dec: the poster's ochre meadows read pale cream without the
                 # satellite's colour): look.py's fresh colours, the ground at its full colour
                 DIORAMA_LOOK='fresh', DIORAMA_GROUND_SAT='1.0')
LIGHT_SPP = 8
# the full one's houses: painted-map's look "homes" (its looks.py: each tile, sheet and board made by rule at its real
# size, plain plaster, windows and doors as built), as the car game's village, in place of the drawn pictures (Adrian,
# 28 Dec 2026: "put the clean houses"); all else painted-map's own realistic settings
HOMES = 'homes'


def full_look(ortho):
    """the full quality's settings for painted-map; None (its own defaults) where it is too old to know the look"""
    f = Path(ortho.__file__).with_name('looks.py')
    if 'DIORAMA_LOOK' not in ortho.LOOK_KEYS or not f.exists() or f"'{HOMES}'" not in f.read_text(encoding='utf-8'):
        return None
    return dict({k: v for k, v in ortho.ENV.items() if k in ortho.LOOK_KEYS}, DIORAMA_LOOK=HOMES)


def houses(ortho, proj, st):
    """a painted-map project made before the clean houses: given them if none of its tiles is made, else left as it is
    (one map, one look)"""
    lk, had = full_look(ortho), st['settings'].get('look')
    if lk is None or (had or {}).get('DIORAMA_LOOK') == HOMES:
        return st
    if any(t[k].get('state') == 'done' for t in st['tiles'].values() for k in st['settings']['layers'] if k in t):
        print(f'  {proj}: begun with the drawn houses, kept so (the clean ones: delete this project, then render)', flush=True)
        return st

    def fn(s_):
        s_['settings']['look'] = dict(had or lk, DIORAMA_LOOK=HOMES)
        s_['chunks'] = {}
    print(f'  {proj}: the clean houses from now on', flush=True)
    return ortho.update(proj, fn)


def layer_of(quality='full'):
    return LAYER if quality == 'full' else f'{LAYER}_{quality}'


def tile_dir(data: Path, tile_m, mpp, quality='full'):
    return data / 'tiles' / layer_of(quality) / f'v{VERSION}' / f'{geo.size_name(tile_m)}_{mpp:g}m'


def tile_url(tile_m, mpp, quality='full'):
    return f'/tiles/{layer_of(quality)}/v{VERSION}/{geo.size_name(tile_m)}_{mpp:g}m/'


def is_draft(d: Path, tid):
    try:
        return bool(json.loads((d / f'{tid}.json').read_text(encoding='utf-8')).get('draft'))
    except (OSError, ValueError):
        return False


def local_of(pm: Path, project):
    a = json.loads((pm / 'projects' / project / 'area.json').read_text(encoding='utf-8'))
    return geo.Local(*a['origin']), a


class Frame:
    """the grid's picture plane to a source project's: u_p = a u_g + b, v_p = v_g + dv"""

    def __init__(self, loc: geo.Local):
        g = geo.Local(*geo.ORIGIN)
        sp = math.sin(math.radians(geo.PITCH))
        self.a = loc.kx / g.kx
        self.b = (g.lon0 - loc.lon0) * loc.kx
        self.dv = (g.lat0 - loc.lat0) * loc.ky * sp     # (y_p = y_g + dy: the two ky differ by 7e-6, 3 cm in 4 km)

    def window(self, r, c, tile_m):
        """the tile's window in the project's plane: u0, u1, v0 (bottom), v1"""
        T, R, UO, VO = geo.grid(tile_m)
        return (self.a * (c * T - UO) + self.b, self.a * ((c + 1) * T - UO) + self.b,
                r * R - VO + self.dv, (r + 1) * R - VO + self.dv)


def blocks(pm: Path, log=print):
    """the final renders there are: painted-map's projects with a map_<W>px.json, 35 degrees down, looking north"""
    out, frames = [], {}
    for j in sorted((pm / 'projects').glob('*/map_*px.json')):
        try:
            m = json.loads(j.read_text(encoding='utf-8'))
        except (OSError, ValueError):
            continue
        if m.get('heading') or abs(float(m.get('pitch', 0)) - geo.PITCH) > 1e-6 or 'u0' not in m:
            continue
        png = j.with_suffix('.png')
        src = m.get('source')
        if not png.exists() or not src or not (pm / 'projects' / src / 'area.json').exists():
            continue
        if src not in frames:
            frames[src] = Frame(local_of(pm, src)[0])
        sp = math.sin(math.radians(m['pitch']))
        out.append(dict(name=j.parent.name, png=png, frame=frames[src], u0=m['u0'], mpp=m['mpp'], W=m['width'],
                        H=m['height'], vtop=m['v0'] + m['size'] * sp, sun=m.get('sun'), gain=m.get('gain')))
    out.sort(key=lambda b: -b['mpp'])                    # the coarsest first: the finest drawn over it
    log(f'  final renders found: {len(out)} ({", ".join(b["name"] + " " + format(b["mpp"], "g") + " m" for b in out)})')
    return out


def _box(b, r, c, tile_m, mpp):
    """the tile's pixels in the block's: the affine map (PIL's: output pixel -> input pixel) and the box it spans"""
    T, R, UO, VO = geo.grid(tile_m)
    f = b['frame']
    # tile px i: u_g = c T - UO + i mpp; block px = (a u_g + b - u0) / mppb
    ax = f.a * mpp / b['mpp']
    cx = (f.a * (c * T - UO) + f.b - b['u0']) / b['mpp']
    # tile px j (from the top): v_g = (r+1) R - VO - j mpp; block py = (vtop - v_g - dv) / mppb
    ey = mpp / b['mpp']
    fy = (b['vtop'] - ((r + 1) * R - VO) - f.dv) / b['mpp']
    W, H = int(round(T / mpp)), int(round(R / mpp))
    return (ax, 0.0, cx, 0.0, ey, fy), (cx, fy, cx + ax * W, fy + ey * H), (W, H)


def covers(b, r, c, tile_m, mpp):
    _, (x0, y0, x1, y1), _ = _box(b, r, c, tile_m, mpp)
    return x0 > -0.01 and y0 > -0.01 and x1 < b['W'] + 0.01 and y1 < b['H'] + 0.01


def touches(b, r, c, tile_m, mpp):
    _, (x0, y0, x1, y1), _ = _box(b, r, c, tile_m, mpp)
    return x1 > 0 and y1 > 0 and x0 < b['W'] and y0 < b['H']


_open = {}


def _image(b):
    if b['name'] not in _open:
        if len(_open) >= 3:
            _open.pop(next(iter(_open)))
        _open[b['name']] = Image.open(b['png']).convert('RGB')
    return _open[b['name']]


def compose(bl, r, c, tile_m, mpp):
    """the tile from the blocks (the coarsest first, the finest over it): (image, the blocks used, the coarsest
    metres a pixel in it), or None when the blocks leave a part of it uncovered"""
    W, H = int(round(geo.grid(tile_m)[0] / mpp)), int(round(geo.grid(tile_m)[1] / mpp))
    out = np.zeros((H, W, 3), np.uint8)
    have = np.zeros((H, W), bool)
    used = []
    for b in bl:
        if not touches(b, r, c, tile_m, mpp):
            continue
        aff, (x0, y0, x1, y1), _ = _box(b, r, c, tile_m, mpp)
        im = _image(b)
        # the block's part only (a crop first: an affine transform of a 7000 px picture is slow)
        bx0, by0 = max(0, int(math.floor(x0)) - 2), max(0, int(math.floor(y0)) - 2)
        bx1, by1 = min(b['W'], int(math.ceil(x1)) + 2), min(b['H'], int(math.ceil(y1)) + 2)
        part = im.crop((bx0, by0, bx1, by1))
        a_ = (aff[0], 0.0, aff[2] - bx0, 0.0, aff[4], aff[5] - by0)
        rs = Image.BICUBIC if b['mpp'] > mpp else Image.BILINEAR
        pic = np.asarray(part.transform((W, H), Image.AFFINE, a_, resample=rs))
        # which tile pixels fall inside the block (a pixel's middle within it)
        ii = np.arange(W) + 0.5
        jj = np.arange(H) + 0.5
        inx = (aff[0] * ii + aff[2] >= 0) & (aff[0] * ii + aff[2] <= b['W'])
        iny = (aff[4] * jj + aff[5] >= 0) & (aff[4] * jj + aff[5] <= b['H'])
        m = iny[:, None] & inx[None, :]
        if not m.any():
            continue
        out[m] = pic[m]
        have |= m
        used.append(dict(block=b['name'], mpp=b['mpp'], share=round(float(m.mean()), 3)))
    if not have.all():
        return None
    fine = [u for u in used if u['mpp'] <= mpp]
    # the coarsest metres a pixel still showing (a block wholly painted over by finer ones shows nowhere)
    shown = np.zeros((H, W), np.float32)
    for b in bl:
        if any(u['block'] == b['name'] for u in used):
            aff, _, _ = _box(b, r, c, tile_m, mpp)
            ii, jj = np.arange(W) + 0.5, np.arange(H) + 0.5
            inx = (aff[0] * ii + aff[2] >= 0) & (aff[0] * ii + aff[2] <= b['W'])
            iny = (aff[4] * jj + aff[5] >= 0) & (aff[4] * jj + aff[5] <= b['H'])
            shown[iny[:, None] & inx[None, :]] = b['mpp']
    return out, used, float(shown.max()), len(fine) == len(used)


def save(arr, path: Path, meta):
    path.parent.mkdir(parents=True, exist_ok=True)
    im = Image.fromarray(arr)
    tmp = path.with_suffix('.tmp.jpg')
    im.save(tmp, quality=90)
    tmp.replace(path)
    im.resize((max(1, im.width // 8), max(1, im.height // 8)), Image.LANCZOS).save(
        path.with_name(path.stem + '_s.jpg'), quality=85)
    path.with_suffix('.json').write_text(json.dumps(meta, indent=1), encoding='utf-8')


def cut(data: Path, pm: Path, tiles, tile_m, mpp, bl=None, log=print, stop=None, redo=False):
    """the tiles (r, c) the blocks rendered cover, cut out; returns the ids made whole (drafts, from a coarser
    block, are saved too, but not returned: they are to be rendered still)"""
    bl = blocks(pm, log) if bl is None else bl
    out = tile_dir(data, tile_m, mpp)
    made = []
    for r, c in tiles:
        if stop is not None and stop.is_set():
            break
        tid = geo.tile_id(r, c)
        f = out / f'{tid}.jpg'
        if f.exists() and not redo and not is_draft(out, tid):
            continue
        got = compose(bl, r, c, tile_m, mpp)
        if got is None:
            continue
        arr, used, coarse, _ = got
        if f.exists() and not redo and coarse > mpp:     # (a draft already: no better now)
            continue
        used = [u for u in used if u['share'] > 0]
        save(arr, f, dict(id=tid, tile_m=tile_m, mpp=mpp, from_blocks=used, coarsest_mpp=coarse,
                          draft=coarse > mpp))
        if coarse <= mpp:
            made.append(tid)
        log(f'  {tid}: cut from {", ".join(u["block"] for u in used)}' + (f' (a draft: {coarse:g} m)' if coarse > mpp
                                                                            else ''))
    return made


def source_for(pm: Path, r, c, tile_m, prefer=None):
    """a painted-map project whose data cover the tile's ground (its area's box round the tile's window, the ground
    under a 35-degree view reaching some 4 km north of the window's bottom edge at most)"""
    names = [prefer] if prefer else []
    names += sorted(p.parent.name for p in (pm / 'projects').glob('*/area.json') if p.parent.name != prefer)
    for n in names:
        try:
            loc, a = local_of(pm, n)
        except (OSError, ValueError, KeyError):
            continue
        if not (pm / 'projects' / n / 'relief_detail.npz').exists() or 'bbox' not in a:
            continue
        s, w, nn, e = a['bbox']
        f = Frame(loc)
        u0, u1, v0, v1 = f.window(r, c, tile_m)
        sp, cp = math.sin(math.radians(geo.PITCH)), math.cos(math.radians(geo.PITCH))
        zlo, zhi = a.get('elevation_min', 0.0), a.get('elevation_max', 2500.0)
        ylo, yhi = (v0 - zhi * cp) / sp, (v1 - zlo * cp) / sp
        la0, lo0 = loc.ll(u0, ylo)
        la1, lo1 = loc.ll(u1, yhi)
        if s <= la0 and la1 <= nn and w <= lo0 and lo1 <= e:
            return n
    return None


def render_tile(data: Path, pm: Path, r, c, tile_m, mpp, source=None, samples='16', gain=8.23, log=print, popen=None):
    """a new block over the tile (map_render.py: its window the tile's, a little wider across for the scale), then
    the tile cut out of it. Returns the id, or None when no project's data cover it."""
    src = source_for(pm, r, c, tile_m, source)
    tid = geo.tile_id(r, c)
    if src is None:
        log(f'  {tid}: no painted-map project covers its ground (make one: panorama.py area / lock / prepare)')
        return None
    f = Frame(local_of(pm, src)[0])
    u0, u1, v0, v1 = f.window(r, c, tile_m)
    T, R, _, _ = geo.grid(tile_m)
    side = math.ceil((u1 - u0) / mpp + 2) * mpp          # a pixel more each side: the scale across is not 1
    side = max(side, T)
    sp = math.sin(math.radians(geo.PITCH))
    vb = v1 - side * sp                                  # the window's top on the tile's top; the bottom below it
    name = f'grid_{r:03d}_{c:03d}_{geo.size_name(tile_m)}_{mpp:g}m'.replace('.', 'p')   # (panorama.py's names: no '-')
    cmd = [sys.executable, str(HERE.parent / 'map_render.py'), str(pm), src, name, '0,0', repr(side),
           repr(geo.PITCH), '--mpp', repr(mpp), '--square', str(int(round(side / mpp))), '--samples', str(samples),
           f'--window={u0 - mpp:.4f},{vb:.4f}']
    if gain:
        cmd += ['--gain', repr(gain)]
    log(f'  {tid}: rendering from {src} ({" ".join(cmd[2:])})')
    p = (popen or subprocess.Popen)(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
    tail = []
    for line in p.stdout:
        line = line.rstrip()
        tail = (tail + [line])[-12:]
        if line.startswith(('MAP', 'grid_')) or 'squares' in line:
            log('    ' + line[:160])
    if p.wait() != 0:
        for line in tail:
            log('    | ' + line[:200])
        raise RuntimeError(f'the render of {tid} failed (map_render.py, code {p.returncode})')
    bl = [b for b in blocks(pm, lambda m: None) if b['name'] == name]
    made = cut(data, pm, [(r, c)], tile_m, mpp, bl=bl, log=log, redo=True)
    return made[0] if made else None


# --- painted-map's main branch: its "Map tiles" (map3d/diorama/ortho.py), the game's view among its own (35 degrees
# down, looking north: the same parallel camera). A painted-map project of its own for a map of the tool (the map's
# tiles' ground: its relief, land cover, trees, houses; ortho.py new), prepared chunk by chunk as its tiles need
# (one Sentinel-2 gain, one sun, one levels for all), each tile a Blender of its own. Its tiles are laid on the
# project's own grid; ours are fixed for good: so each of ours is rendered as a window of its own (ortho.tile_window
# replaced), a few metres larger than the tile (the project's metres across are 0.9993 of the grid's), and cut out.
LAYER_FULL = dict(full=dict(kind='blender', el=['buildings', 'trees', 'details']))
RO = 999                                         # ortho's rows count down from the top: its row RO - ours


def engine_of(pm: Path):
    """how this painted-map renders the game's tiles: 'ortho' (its main branch's Map tiles), 'map_render' (the older
    branch tools/map_render.py was made for) or None"""
    o = pm / 'map3d' / 'diorama' / 'ortho.py'
    if o.is_file() and 'DIORAMA_TILE' in o.read_text(encoding='utf-8', errors='replace'):
        return 'ortho'
    pr = pm / 'map3d' / 'diorama' / 'prep.py'
    if pr.is_file() and 'DIORAMA_TILE' in pr.read_text(encoding='utf-8', errors='replace'):
        return 'map_render'
    return None


def project_name(map_slug, quality='full', mpp=None, tile_m=None):
    """the map's painted-map project (finer than FINE_OWN m a pixel: one of its own, prepared at that pixel: a test
    beside the map's own, Adrian 25 Dec 2026: "I want to test 0.1 m a pixel too")"""
    return 'grid_' + ''.join(ch if ch.isalnum() else '_' for ch in map_slug.lower()).strip('_') + (
        '' if quality == 'full' else '_' + quality) + (
        '_%sm' % ('%g' % mpp).replace('.', 'p') if mpp is not None and mpp < FINE_OWN else '') + (
        '_' + geo.size_name(tile_m) if tile_m is not None and tile_m < 1000 else '')


FINE_OWN = 0.5             # m a pixel: under this, a painted-map project of its own (see project_name)


def window_size(tile_m, mpp, frame):
    """the side (m of the project's u) of a tile's render: all the tile in it, a pixel to spare each side"""
    T, R, _, _ = geo.grid(tile_m)
    sp = math.sin(math.radians(geo.PITCH))
    return math.ceil(max(T * frame.a, R / sp) / mpp + 4) * mpp


PIECE_M = 2000.0           # m: what one Blender renders (a 4 km tile in four: 16 GB of memory crashed on one whole,
#                            Adrian, 16 Dec 2026; a 4 km tile is exactly four 2 km ones of the grid, pixel for pixel)

FINE_PIECE_M = 200.0       # m: the same under FINE_OWN m a pixel (2000 x 1147 px at 0.1 m, as a 2 km piece at 1 m)


def ortho_run(data: Path, pm: Path, map_slug, map_name, rect, tiles, tile_m, mpp, sun='09:30', season='summer',
              spp=16, piece_m=PIECE_M, quality='full'):
    """the tiles (r, c) rendered through painted-map's ortho.py, each in pieces of piece_m (the grid's own smaller
    tiles: a window of its own each, a Blender each), cut out and joined; prints one line a tile made:
    "  <id>: cut from ..." (harta.py counts them)"""
    proj = project_name(map_slug, quality, mpp, tile_m)
    if quality == 'light':                           # (its settings outside ortho's look: every step reads them from
        os.environ.update(LIGHT_ENV)                 #  the environment, ours, each run the same)
        spp = min(spp, LIGHT_SPP)
    od = pm / 'map3d' / 'diorama'
    sys.path.insert(0, str(pm / 'engine'))
    sys.path.insert(0, str(od))
    import ortho
    need = ('tile_window', 'render_tile', 'CHILD_PID', 'key', 'tile_file', 'tile_px', 'tile_rows_px', 'overview_paste',
            'odir', 'load', 'update')
    if any(not hasattr(ortho, n) for n in need):     # (painted-map's main changed under us: said, not guessed)
        raise SystemExit('stopped: painted-map\'s ortho.py is not as the tool knows it (missing: ' +
                         ', '.join(n for n in need if not hasattr(ortho, n)) + '): the tool needs updating for it')
    piece_m = min(piece_m if mpp >= FINE_OWN else FINE_PIECE_M, tile_m)
    pdir = pm / 'projects' / proj
    if not any((pdir / d / 'state.json').exists() for d in ('maptiles', 'ortho')):
        s, w, n, e = rect
        print(f'  a painted-map project for the map, {proj}: its data (the relief, the land cover, the trees, the '
              f'houses of {s:.3f}-{n:.3f} N, {w:.3f}-{e:.3f} E; the first time: many minutes)', flush=True)
        f = Frame(geo.Local(0.5 * (s + n), 0.5 * (w + e)))
        cmd = [sys.executable, str(od / 'ortho.py'), 'new', proj, '--name', f'{map_name} (the game\'s grid)',
               '--rect', f'{s:.5f},{w:.5f},{n:.5f},{e:.5f}', '--mpp', repr(mpp),
               '--tile', repr(window_size(piece_m, mpp, f)), '--sun', sun, '--season', season, '--spp', str(spp),
               '--pitch', repr(geo.PITCH), '--heading', '0', '--no-schematic', '--layers', json.dumps(LAYER_FULL)]
        if quality == 'light':
            cmd += ['--look', json.dumps(LIGHT_LOOK)]
        elif full_look(ortho):
            cmd += ['--look', json.dumps(full_look(ortho))]
        print('  > ' + ' '.join(cmd[1:]), flush=True)
        if subprocess.run(cmd).returncode:
            raise SystemExit('stopped: painted-map could not make the project (above)')
    st = ortho.load(proj)
    if quality == 'full':
        st = houses(ortho, proj, st)
    frame = Frame(local_of(pm, proj)[0])
    sp = math.sin(math.radians(geo.PITCH))
    cp = math.cos(math.radians(geo.PITCH))
    a = st['area']
    S = float(st['settings']['tile_m'])
    if S > window_size(piece_m, mpp, frame) + 1:     # (a project made for whole tiles: to pieces, if none is done)
        done_ = any(t[l_].get('state') == 'done' for t in st['tiles'].values() for l_ in st['settings']['layers'])
        if done_:
            piece_m = tile_m
            print(f'  {proj}: rendered in whole tiles before, kept so', flush=True)
        else:
            S = float(window_size(piece_m, mpp, frame))
            kc = max(1, int((ortho.CHUNK_MAX - 2 * ortho.CHUNK_PAD) // S))
            kr = max(1, int((ortho.CHUNK_MAX - 2 * ortho.CHUNK_PAD - (a['zmax'] - a['zmin']) * cp / sp) // S))

            def fn0(s_):
                s_['settings']['tile_m'] = S
                s_['chunk_rows'], s_['chunk_cols'] = kr, kc
                s_['tiles'] = {}
                s_['queue'] = []
                s_['chunks'] = {}                   # (their numbers mean other ground now)
            st = ortho.update(proj, fn0)
            print(f'  {proj}: rendered in pieces of {piece_m / 1000:g} km from now on', flush=True)
    n = int(round(tile_m / piece_m))
    ro = RO if n == 1 and tile_m >= 1000 else 9999                       # (ortho's rows count down from the top: its row ro - ours)
    kr, kc = st.get('chunk_rows', 1), st.get('chunk_cols', 1)
    if n > 1 and (kr % n or kc % n) and not any(v.get('state') == 'done' for v in st.get('chunks', {}).values()):
        # (a tile's pieces in one chunk: chunks a whole number of tiles, so ro - rp of a tile's rows share one)
        def fn1(s_):
            s_['chunk_rows'], s_['chunk_cols'] = max(n, kr // n * n), max(n, kc // n * n)
            s_['chunks'] = {}
        st = ortho.update(proj, fn1)

    def tile_window(st_, r_, c_):                    # (a piece of ours, from ortho's row)
        u0, u1, v0, v1 = frame.window(ro - r_, c_, piece_m)
        ua = 0.5 * (u0 + u1) - 0.5 * S
        vt = v1 + mpp
        return ua, vt - S * sp, ua + S, vt
    ortho.tile_window = tile_window
    ortho.overview_paste = lambda *a_, **k_: None          # (the tool has its own view)
    ortho.CHILD_PID[0] = str(ortho.odir(proj) / 'child.pid')

    def pieces(r, c):                                  # (top row first, west first)
        return [(r * n + n - 1 - i, c * n + j) for i in range(n) for j in range(n)]

    def fn(s_):
        s_['picture'] = dict(U0=s_['picture']['U0'], V1=s_['picture']['V1'], rows=ro + 1, cols=ro + 1)
        for r, c in tiles:
            for rp, cp_ in pieces(r, c):
                s_['tiles'].setdefault(ortho.key(ro - rp, cp_), {l_: dict(state='todo')
                                                               for l_ in s_['settings']['layers']})
        for k, t in s_['tiles'].items():                    # (a tile cut off half done: done again)
            for l_ in s_['settings']['layers']:
                if t[l_]['state'] == 'rendering':
                    t[l_]['state'] = 'todo'
    st = ortho.update(proj, fn)
    out = tile_dir(data, tile_m, mpp, quality)
    if hasattr(ortho, 'area_s2'):                    # (painted-map's one Sentinel-2 day for the whole area: a chunk
        st = ortho.area_s2(proj, st)                 # read on another is prepared again, its tiles redone here)
        tiles = list(tiles)
        for k_, t_ in st['tiles'].items():
            if t_.get('full', {}).get('redo') != 's2_day':
                continue
            R_, C_ = (int(v) for v in k_.split('_'))
            rc_ = ((ro - R_) // n, C_ // n)
            f_ = out / f'{geo.tile_id(*rc_)}.jpg'
            if f_.exists():
                f_.unlink()
                for x_ in (f_.with_name(f_.stem + '_s.jpg'), f_.with_suffix('.json')):
                    x_.unlink(missing_ok=True)
                print(f'  {geo.tile_id(*rc_)}: made again (its chunk read the fields on another day than '
                      'the rest of the map)', flush=True)
            if rc_ not in tiles:
                tiles.append(rc_)
    T, R, _, _ = geo.grid(tile_m)
    W, H = int(round(T / mpp)), int(round(R / mpp))
    Tp, Rp, _, _ = geo.grid(piece_m)
    Wp, Hp = int(round(Tp / mpp)), int(round(Rp / mpp))
    for r, c in tiles:
        tid = geo.tile_id(r, c)
        u0, u1, v0, v1 = frame.window(r, c, tile_m)        # (the tile's ground in the project's area?)
        zlo, zhi = a.get('zmin', 0.0), a.get('zmax', 2500.0)
        ylo, yhi = (v0 - zhi * cp) / sp, (v1 - zlo * cp) / sp
        if u0 < a['x0'] - 1000 or u1 > a['x1'] + 1000 or ylo < a['y0'] - 1000 or yhi > a['y1'] + 1000:
            print(f'  {tid}: its ground is outside the painted-map project {proj} (the map grown since: delete '
                  f'projects\\{proj} to make it again for the whole map)', flush=True)
            continue
        big = np.zeros((H, W, 3), np.uint8)
        names = []
        for i, (rp, cq) in enumerate(pieces(r, c)):
            k = ortho.key(ro - rp, cq)
            f = ortho.tile_file(proj, st, 'full', k)
            if not (st['tiles'][k]['full'].get('state') == 'done' and f.exists()):
                print(f'  {tid}: rendering' + (f' (piece {i + 1} of {n * n}, painted-map {proj} tile {k})' if n > 1
                                               else f' (painted-map {proj} tile {k})'), flush=True)
                st = ortho.render_tile(proj, st, ro - rp, cq, ['full'])
                st = ortho.load(proj)
            ua, va, ub, vb = tile_window(st, ro - rp, cq)
            P, Ph = ortho.tile_px(st), ortho.tile_rows_px(st)
            b = dict(name=f'{proj}:{k}', png=f, frame=frame, u0=ua, mpp=(ub - ua) / P, W=P, H=Ph, vtop=vb)
            got = compose([b], rp, cq, piece_m, mpp)
            if got is None:
                raise RuntimeError(f'{tid}: the render of {k} does not cover its piece')
            y0, x0 = (r * n + n - 1 - rp) * Hp, (cq - c * n) * Wp
            big[y0:y0 + Hp, x0:x0 + Wp] = got[0]
            names.append(b['name'])
        save(big, out / f'{tid}.jpg', dict(id=tid, tile_m=tile_m, mpp=mpp, from_blocks=[
            dict(block=nm, mpp=mpp) for nm in names], coarsest_mpp=mpp, draft=False, pieces_m=piece_m))
        print(f'  {tid}: cut from {", ".join(names)}', flush=True)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('data')
    ap.add_argument('painted_map')
    ap.add_argument('what', choices=['cut', 'render', 'where', 'ortho'])
    ap.add_argument('ids', nargs='*')
    ap.add_argument('--tile_m', type=float, default=4000.0)
    ap.add_argument('--mpp', type=float, default=1.0)
    ap.add_argument('--source')
    ap.add_argument('--samples', default='16')
    ap.add_argument('--map', default='odyssey', help='ortho: the tool\'s map (its slug), its painted-map project')
    ap.add_argument('--name', default='Odyssey')
    ap.add_argument('--quality', default='full', choices=QUALITIES)
    ap.add_argument('--rect', help='ortho: s,w,n,e, the ground of all the map\'s tiles (the project\'s area)')
    a = ap.parse_args()
    data, pm = Path(a.data).resolve(), Path(a.painted_map).resolve()
    rc = [tuple(int(v) for v in i.split('-')) for i in a.ids]
    if a.what == 'where':                       # the tiles the blocks rendered cover (and touch)
        bl = blocks(pm)
        for b in bl:
            T, R, UO, VO = geo.grid(a.tile_m)
            full = [geo.tile_id(r, c) for r in range(60, 140) for c in range(60, 140) if covers(b, r, c, a.tile_m, a.mpp)]
            print(f'  {b["name"]} ({b["mpp"]:g} m): covers {len(full)}: {" ".join(full)}')
        return
    if a.what == 'cut':
        bl = None
        if not rc:
            rc = [(r, c) for r in range(60, 140) for c in range(60, 140)]
            bl = blocks(pm)
            rc = [t for t in rc if any(touches(b, *t, a.tile_m, a.mpp) for b in bl)]
        cut(data, pm, rc, a.tile_m, a.mpp, bl=bl if not a.ids else None)
        return
    if a.what == 'ortho':
        ortho_run(data, pm, a.map, a.name, [float(v) for v in a.rect.split(',')], rc, a.tile_m, a.mpp,
                  spp=int(a.samples), quality=a.quality)
        return
    for r, c in rc:
        render_tile(data, pm, r, c, a.tile_m, a.mpp, a.source, a.samples)


if __name__ == '__main__':
    main()
