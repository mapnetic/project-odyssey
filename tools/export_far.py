#!/usr/bin/env python3
"""The land round a scene out to the horizon, for the cockpit view: its heights and its colours, real, from public
data, so the land seen from high up carries on past the scene's 30 km to where the eye can see (from 6000 m the
horizon is some 300 km off) instead of ending in a wall of haze.

  python tools/export_far.py <painted-map> <scene folder, e.g. godot/data/sector01> [--offline]

Two levels, each a square round the scene's middle (its local metres, x east, y north: painted-map's projection):
  near   60 km each way: heights every 100 m, the picture at 50 m a pixel
  far   250 km each way: heights every 500 m, the picture at 250 m a pixel
-> <scene>/far.json (where each lies), far_near.u16, far_far.u16 (the heights: little-endian uint16, rows from the
   north, HEIGHT_UNIT m a step) and far_near.jpg, far_far.jpg (the land seen from straight above, as the scene's own
   land picture is: lit by the scene's sun).

The heights: Terrain Tiles (AWS's elevation-tiles-prod, zoom 11 near, 8 far; painted-map's panorama.terrarium_grid).
The colours: what covers the ground, ESA WorldCover 10 m (2021; painted-map's worldcover.classes, read from its
overviews by byte ranges), each class painted as the scene's own render paints it: inside the scene the render's
picture is read, class by class and height by height (in bands of BAND m), with how much brighter its slopes are
towards its sun; the far land takes those colours, its own slopes lit by the same sun. Near the scene's edges the far
land's colour is brought to the render's own there (their ratio, smoothed, fading out over FADE m), so no seam.
Credits: CREDIT."""
import json
import math
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

LEVELS = (  # name, half-width (m), heights' cell (m), picture's pixel (m), Terrain Tiles zoom
    ('near', 60000.0, 100.0, 50.0, 11),
    ('far', 250000.0, 500.0, 250.0, 8),
)
HEIGHT_UNIT = 0.1         # m: a step of the heights (to 6553 m)
OVER = 2                  # the land cover read so many times finer than a pixel, the colours averaged down
BAND = 150.0              # m: the heights' bands the colours are learnt in
BAND_LO = 300.0           # m: the first band's foot
BANDS = 16
ALPINE = 1650.0           # m: higher, the colours of this height (the scene's crest is white limestone; the
                          # Fagaras and others are not), but for bare ground
FIELD = (300.0, 80.0)     # m: the unevenness within a class at these two sizes (woods, a farm's plots)
FIELDS = {40: (1.0, 99999.0), 30: (0.45, 1000.0)}   # classes laid out in fields: their size (as below), up to a height
FIELD_W = (180.0, 450.0)  # m: a field's width, and its length (FIELD_L); fields aligned in blocks of FIELD_BLOCK
FIELD_L = (300.0, 900.0)
FIELD_BLOCK = 3000.0
FADE = 6000.0             # m past the scene's edge: the render's own colour fading into the far land's
EDGE = 1500.0             # m inside the scene's edge: where that colour is read
CHUNK = 500               # rows of land cover read at a time
CREDIT = ('Land beyond the scene: relief from Terrain Tiles (Mapzen, AWS; SRTM, GMTED, ETOPO1 and others); land '
          'cover © ESA WorldCover project, contains modified Copernicus Sentinel data (2021) processed by ESA '
          'WorldCover consortium (CC BY 4.0)')
FALLBACK = {              # linear RGB for the classes the scene has too little of to learn
    10: (0.040, 0.062, 0.030),    # tree cover
    20: (0.090, 0.100, 0.055),    # shrubland
    30: (0.105, 0.135, 0.060),    # grassland
    40: (0.150, 0.150, 0.080),    # cropland
    50: (0.200, 0.180, 0.160),    # built-up
    60: (0.230, 0.220, 0.200),    # bare or sparse
    70: (0.700, 0.720, 0.750),    # snow and ice
    80: (0.030, 0.050, 0.065),    # water
    90: (0.070, 0.090, 0.050),    # wetland
    95: (0.040, 0.062, 0.030),
    100: (0.100, 0.120, 0.070),
}
GRASS = 30


def log(*a):
    print(*a, flush=True)


def srgb_to_linear(c):
    c = np.asarray(c, np.float32) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def linear_to_srgb(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055) * 255.0


def shade_of(h, cell, az, alt):
    """How much of the sun a ground takes (its normal against the sun's way, 0 ... 1); h rows from the north."""
    gy, gx = np.gradient(h, cell)                       # (gy: southwards, the rows going south)
    n = np.stack([-gx, gy, np.ones_like(h)], -1)        # (east, north, up)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    a, e = math.radians(az), math.radians(alt)
    sun = np.array([math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)])
    return np.clip(n @ sun, 0.0, 1.0).astype(np.float32)


def sample(grid, x0, y1, cell, x, y):
    """A grid's value (rows from the north, first row's west corner at x0, y1) at the places (x, y), bilinear."""
    return ndi.map_coordinates(grid, [(y1 - y) / cell, (x - x0) / cell], order=1, mode='nearest')


def scene_picture(sdir, scene, k=6):
    """The scene's land picture (seen from straight above) in linear light, its pixels averaged k x k (some 25 m), and
    where it lies: x0, y1, its pixel (m)."""
    land = scene['land']
    pic = np.zeros((int(land['ny']), int(land['nx']), 3), np.uint8)
    for row in land['pieces']:
        for p in row:
            a = np.asarray(Image.open(sdir / p['file']).convert('RGB'))
            pic[p['j']:p['j'] + a.shape[0], p['i']:p['i'] + a.shape[1]] = a[:pic.shape[0] - p['j'], :pic.shape[1] - p['i']]
    ny, nx = pic.shape[0] // k, pic.shape[1] // k
    small = np.zeros((ny, nx, 3), np.float32)
    for r in range(0, ny, 100):        # (in rows, the whole in linear light would be large)
        a = srgb_to_linear(pic[r * k:min(r + 100, ny) * k, :nx * k])
        small[r:r + a.shape[0] // k] = a.reshape(a.shape[0] // k, k, nx, k, 3).mean((1, 3))
    return small, float(land['x0']), float(land['y1']), float(land['px']) * k


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    offline = '--offline' in sys.argv
    if len(args) < 2:
        raise SystemExit(__doc__)
    pm, sdir = Path(args[0]).resolve(), Path(args[1]).resolve()
    sys.path.insert(0, str(pm / 'engine'))
    import painted_map  # noqa: F401  (the engine's own: its cache, its fetch)
    import panorama as pa
    import worldcover as wc
    scene = json.loads((sdir / 'scene.json').read_text(encoding='utf-8'))
    import hide                         # (the origin kept out of the game: tools/scenes)
    loc = pa.Local(*hide.origin(sdir))
    az, alt = float(scene['sun']['az']), float(scene['sun']['alt'])
    g = scene['ground']
    sx0, sy1, scell = float(g['x0']), float(g['y1']), float(g['cell'])
    sx1, sy0 = sx0 + (int(g['nx']) - 1) * scell, sy1 - (int(g['ny']) - 1) * scell
    tdir = pm / 'cache' / 'relief'
    tdir.mkdir(parents=True, exist_ok=True)
    pic, px0, py1, ppx = scene_picture(sdir, scene)
    out = {'levels': [], 'credit': CREDIT, 'sun': {'az': az, 'alt': alt},
           'scene': [sx0, sy0, sx1, sy1]}
    model = None
    for name, half, cell, px, zoom in LEVELS:
        t0 = time.time()
        log(f'{name}: {2 * half / 1000:.0f} km across, heights every {cell:g} m, the picture at {px:g} m')
        h = pa.terrarium_grid(loc, -half, -half, half, half, cell, zoom, tdir, offline)[::-1]   # rows from the north
        h = np.maximum(h, 0.0)
        n = h.shape[0]
        # the picture's pixels (centres) and the land cover under them, OVER x OVER each, read in chunks of rows
        npx = int(round(2 * half / px))
        sub = px / OVER
        xs = -half + (np.arange(npx * OVER) + 0.5) * sub
        cls = np.zeros((npx * OVER, npx * OVER), np.uint8)
        for r0 in range(0, npx * OVER, CHUNK):
            ys = half - (np.arange(r0, min(r0 + CHUNK, npx * OVER)) + 0.5) * sub
            gx, gy = np.meshgrid(xs, ys)
            lat, lon = loc.ll(gx, gy)
            got = wc.classes(lat, lon, sub, pm / 'cache', offline)
            cls[r0:r0 + len(ys)] = got if got is not None else GRASS
        gx, gy = np.meshgrid(xs, half - (np.arange(npx * OVER) + 0.5) * sub)
        hh = sample(h, -half, half, cell, gx, gy)
        sh = sample(shade_of(h, cell, az, alt), -half, half, cell, gx, gy)
        if model is None:               # learnt once, on the near level (its pixels inside the scene)
            model = learn(cls, hh, sh, gx, gy, pic, px0, py1, ppx, (sx0, sy0, sx1, sy1))
        col = paint(model, cls, hh, sh, gx, gy, sub)
        col = col.reshape(npx, OVER, npx, OVER, 3).mean((1, 3))
        cx, cy = gx[::OVER, ::OVER] + sub * (OVER - 1) / 2, gy[::OVER, ::OVER] - sub * (OVER - 1) / 2
        col = match_edges(col, cx, cy, pic, px0, py1, ppx, (sx0, sy0, sx1, sy1), px)
        Image.fromarray(linear_to_srgb(col).round().astype(np.uint8)).save(sdir / f'far_{name}.jpg', quality=90)
        q = np.clip(np.round(h / HEIGHT_UNIT), 0, 65535).astype('<u2')
        (sdir / f'far_{name}.u16').write_bytes(q.tobytes())
        out['levels'].append({'name': name, 'x0': -half, 'y1': half, 'cell': cell, 'nx': n, 'ny': n,
                              'unit': HEIGHT_UNIT, 'heights': f'far_{name}.u16',
                              'picture': f'far_{name}.jpg', 'px': px, 'pnx': npx, 'pny': npx})
        log(f'  done in {time.time() - t0:.0f} s')
    (sdir / 'far.json').write_text(json.dumps(out, indent=1), encoding='utf-8')
    log(f'written: {sdir}/far.json and its files')


def learn(cls, hh, sh, gx, gy, pic, px0, py1, ppx, box):
    """Each class's colour by height band (linear RGB), its slopes' shade there, and how much brighter it is in the
    sun: from the scene's render, where the land cover's pixels lie inside the scene."""
    x_lo, y_lo, x_hi, y_hi = box
    m = (gx > x_lo + 100) & (gx < x_hi - 100) & (gy > y_lo + 100) & (gy < y_hi - 100)
    # the render's colour over each pixel's square (its picture averaged over some 25 m)
    rgb = np.stack([ndi.map_coordinates(pic[..., c], [(py1 - gy[m]) / ppx - 0.5, (gx[m] - px0) / ppx - 0.5],
                                        order=1, mode='nearest') for c in range(3)], -1)
    c, b, s = cls[m], band_of(hh[m]), sh[m]
    model = {}
    for kc in np.unique(c):
        sel = c == kc
        if sel.sum() < 400:
            continue
        mean = np.full((BANDS, 3), np.nan, np.float32)
        smean = np.full(BANDS, np.nan, np.float32)
        for kb in range(BANDS):
            sb = sel & (b == kb)
            if sb.sum() >= 60:
                mean[kb] = rgb[sb].mean(0)
                smean[kb] = s[sb].mean()
        have = np.where(~np.isnan(smean))[0]
        if len(have) == 0:
            continue
        for kb in range(BANDS):        # (bands it has none in: its nearest)
            if np.isnan(smean[kb]):
                near = have[np.argmin(np.abs(have - kb))]
                mean[kb], smean[kb] = mean[near], smean[near]
        y = rgb[sel] @ np.array([0.2126, 0.7152, 0.0722], np.float32)
        ym = mean[b[sel]] @ np.array([0.2126, 0.7152, 0.0722], np.float32)
        ds = s[sel] - smean[b[sel]]
        dy = y / np.maximum(ym, 1e-4) - 1.0
        gain = float(np.clip((ds * dy).sum() / max((ds * ds).sum(), 1e-6), 0.0, 2.5))
        spread = float(np.clip(np.std(dy - gain * ds), 0.0, 0.4))
        # its own variety: each of some of its pixels' colour over what its height and its light give
        pick = np.random.default_rng(7).choice(int(sel.sum()), min(4000, int(sel.sum())), replace=False)
        lit = mean[b[sel]][pick] * np.clip(1.0 + gain * ds[pick], 0.4, 1.8)[:, None]
        variety = np.clip(rgb[sel][pick] / np.maximum(lit, 1e-4), 0.4, 2.2).astype(np.float32)
        model[int(kc)] = (mean, smean, gain, spread, variety)
        log(f'  class {int(kc):3d} ({wc_name(int(kc))}): {int(sel.sum())} pixels, {len(have)} bands, '
            f'{gain:.2f} brighter per unit of sun, spread {spread:.2f}')
    return model


def wc_name(k):
    return {10: 'tree cover', 20: 'shrubland', 30: 'grassland', 40: 'cropland', 50: 'built-up', 60: 'bare',
            70: 'snow', 80: 'water', 90: 'wetland', 95: 'mangroves', 100: 'moss', 0: 'no data'}.get(k, '?')


def band_of(h):
    return np.clip(((h - BAND_LO) / BAND).astype(np.int32), 0, BANDS - 1)


def paint(model, cls, hh, sh, gx, gy, sub):
    """The land's colour (linear RGB) at each place: its class's colour at its height, lit by the scene's sun, with
    a little of the class's own unevenness (patches the size of fields, and smaller)."""
    out = np.zeros(cls.shape + (3,), np.float32)
    b = band_of(hh)
    top = band_of(np.float32(ALPINE))
    rng = np.random.default_rng(45)
    grain = np.zeros(cls.shape, np.float32)
    for size, part in zip(FIELD, (0.75, 0.25)):
        g = ndi.gaussian_filter(rng.standard_normal(cls.shape).astype(np.float32), max(0.7, size / sub / 2.0))
        grain += part * g / max(float(g.std()), 1e-6)
    grain /= max(float(grain.std()), 1e-6)
    for kc in np.unique(cls):
        sel = cls == kc
        key = int(kc) if int(kc) in model else None
        if key is None and int(kc) not in FALLBACK:
            key = GRASS if GRASS in model else None
        if key is not None:
            mean, smean, gain, spread, variety = model[key]
            bb = b[sel] if key == 60 else np.minimum(b[sel], top)
            lit = mean[bb] * np.clip(1.0 + gain * (sh[sel] - smean[bb]), 0.4, 1.8)[:, None]
            if key in FIELDS:           # fields: each its own colour, one of the scene's own fields'
                scale, below = FIELDS[key]
                fid = field_of(gx[sel], gy[sel], scale)
                v = variety[fid % len(variety)]
                v = np.where((hh[sel] < below)[:, None], v, 1.0 + 0.45 * spread * grain[sel][:, None])
                out[sel] = lit * v * (1.0 + 0.12 * spread * grain[sel])[:, None]
            else:
                out[sel] = lit * (1.0 + 0.45 * spread * grain[sel])[:, None]
        else:
            base = np.array(FALLBACK.get(int(kc), FALLBACK[GRASS]), np.float32)
            out[sel] = base * np.clip(0.7 + 0.6 * sh[sel], 0.4, 1.4)[:, None]
    return out


def _hash(*keys):
    """A number (int64, >= 0) for each set of integers, as random as it needs to be."""
    h = np.full(np.shape(keys[0]), 1469598103, np.int64)
    for k in keys:
        h = (h ^ (np.asarray(k, np.int64) & 0xFFFFFFFF)) * 1099511 & 0x7FFFFFFFFFFF
        h ^= h >> 17
    return h


def field_of(x, y, scale):
    """Which field a place lies in (a number): fields as rectangles, aligned in blocks (some FIELD_BLOCK m across, of
    no set shape) each turned its own way, in rows of their own length, each row shifted its own way."""
    gx, gy = np.floor(x / FIELD_BLOCK).astype(np.int64), np.floor(y / FIELD_BLOCK).astype(np.int64)
    bx, by = gx.copy(), gy.copy()       # the block: the nearest of the blocks' middles, each moved its own way
    best = np.full(np.shape(x), np.inf)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            cx, cy = gx + dx, gy + dy
            hc = _hash(cx, cy, 7)
            mx = (cx + 0.15 + 0.7 * (hc % 1000) / 1000.0) * FIELD_BLOCK
            my = (cy + 0.15 + 0.7 * (hc // 1000 % 1000) / 1000.0) * FIELD_BLOCK
            d = (x - mx) ** 2 + (y - my) ** 2
            near = d < best
            best = np.where(near, d, best)
            bx, by = np.where(near, cx, bx), np.where(near, cy, by)
    r = _hash(bx, by)
    turn = (r % 900) / 900.0 * (math.pi / 2)
    w = scale * (FIELD_W[0] + (r // 900 % 97) / 97.0 * (FIELD_W[1] - FIELD_W[0]))
    ln = scale * (FIELD_L[0] + (r // 87300 % 89) / 89.0 * (FIELD_L[1] - FIELD_L[0]))
    u = x * np.cos(turn) + y * np.sin(turn)
    v = -x * np.sin(turn) + y * np.cos(turn)
    row = np.floor(v / w).astype(np.int64)
    shift = (_hash(bx, by, row) % 1000) / 1000.0 * ln
    col = np.floor((u + shift) / ln).astype(np.int64)
    return _hash(bx, by, row, col)


def match_edges(col, cx, cy, pic, px0, py1, ppx, box, px):
    """The far land's colour brought to the render's own along the scene's edges: their ratio (each smoothed over
    some 2 km), read EDGE inside the edge, carried out from the nearest point of it and fading over FADE."""
    x_lo, y_lo, x_hi, y_hi = box
    inside = (cx > x_lo) & (cx < x_hi) & (cy > y_lo) & (cy < y_hi)
    if not inside.any():
        return col
    k = max(1, int(round(px / ppx)))
    small = ndi.uniform_filter(pic, size=(k, k, 1))
    ren = np.zeros_like(col)
    ren[inside] = np.stack([ndi.map_coordinates(small[..., c], [(py1 - cy[inside]) / ppx - 0.5,
                                                                 (cx[inside] - px0) / ppx - 0.5], order=1,
                                                mode='nearest') for c in range(3)], -1)
    sig = 2000.0 / px
    band = inside & ~((cx > x_lo + EDGE) & (cx < x_hi - EDGE) & (cy > y_lo + EDGE) & (cy < y_hi - EDGE))
    w = ndi.gaussian_filter(band.astype(np.float32), sig)
    ratio = np.ones_like(col)
    for c in range(3):
        a = ndi.gaussian_filter(np.where(band, ren[..., c], 0.0), sig)
        f = ndi.gaussian_filter(np.where(band, col[..., c], 0.0), sig)
        ratio[..., c] = np.where(w > 1e-3, (a + 1e-4) / (f + 1e-4), 1.0)
    ratio = np.clip(ratio, 0.4, 2.5)
    # carried out from the nearest point of the band, fading with the distance from the scene's edge
    dist, (ii, jj) = ndi.distance_transform_edt(~band, return_indices=True)
    ratio = ratio[ii, jj]
    out_d = np.maximum.reduce([x_lo - cx, cx - x_hi, y_lo - cy, cy - y_hi, np.zeros_like(cx)])
    fade = 1.0 - np.clip(out_d / FADE, 0.0, 1.0) ** 0.7
    ratio = 1.0 + (ratio - 1.0) * fade[..., None]
    return np.where(inside[..., None], ren, col * ratio)


if __name__ == '__main__':
    main()
