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
   data cover the tile's ground; then cut as above. Slow: about half an hour a 4 km tile at 1 m on 4 cores.

    python tools/harta/final.py <data> <painted-map> cut [--tile_m 4000] [--mpp 1]
    python tools/harta/final.py <data> <painted-map> render <id> [--source glider_craiului]
"""
import argparse
import json
import math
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


def tile_dir(data: Path, tile_m, mpp):
    return data / 'tiles' / LAYER / f'v{VERSION}' / f'{int(tile_m / 1000)}km_{mpp:g}m'


def tile_url(tile_m, mpp):
    return f'/tiles/{LAYER}/v{VERSION}/{int(tile_m / 1000)}km_{mpp:g}m/'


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
    name = f'grid_{r:03d}_{c:03d}_{int(tile_m / 1000)}km_{mpp:g}m'.replace('.', 'p')   # (panorama.py's names: no '-')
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


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('data')
    ap.add_argument('painted_map')
    ap.add_argument('what', choices=['cut', 'render', 'where'])
    ap.add_argument('ids', nargs='*')
    ap.add_argument('--tile_m', type=float, default=4000.0)
    ap.add_argument('--mpp', type=float, default=1.0)
    ap.add_argument('--source')
    ap.add_argument('--samples', default='16')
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
    for r, c in rc:
        render_tile(data, pm, r, c, a.tile_m, a.mpp, a.source, a.samples)


if __name__ == '__main__':
    main()
