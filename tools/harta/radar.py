"""The radar layer: the Mother's SAR map (DESIGN.md, "the Mother maps the schematic"), drawn here tile by tile in the
game's view (the fixed grid, geo.py), with no Blender: seconds a tile.

What a wide-swath radar at 10-30 m sees, and nothing finer:
- the relief, 30 m (Terrain Tiles at zoom 12), as the radar sees it: slopes facing the Mother (she looks from the
  west, LOOK) bright, those turned away dark, the far side of a ridge in radar shadow;
- the land cover (ESA WorldCover 10 m, itself made from Sentinel-1's radar): forest grainy and bright (the canopy
  scatters), open ground darker and smoother, water black (a mirror sends the pulse away), built-up land a bright,
  noisy patch ([UNRESOLVED STRUCTURE]: no houses, no streets);
- the speckle every radar picture has (multiplicative, a few looks), fixed to the ground so tiles join;
- the main roads and the railways (Overture's, OpenStreetMap's), as thin lines; contours every 50 m, every 250 m
  stronger.
Not seen: tracks and paths, single houses or trees, anything under the canopy.

Everything is a function of the ground's own coordinates (the grid's metres), never of the tile: the tiles join
without seams, and a tile is the same whichever map rendered it.
"""
import math
import time
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import geo
import sources

G = 5.0                                    # m: the ground raster's cell (the radar's own detail is 10-30 m)
DEM_Z = 12                                 # Terrain Tiles zoom: ~27 m a cell here
LOOK_AZ, LOOK_EL = 270.0, 40.0             # the Mother looks from the west, 40 degrees up (side-looking radar)
MARGIN = 150.0                             # m of ground raster round a tile (the smoothing's reach)
# backscatter of the land cover (linear; with the slope's term): forest volume scattering, built-up double bounce
SIGMA = {sources.TREE: 0.32, sources.SHRUB: 0.20, sources.GRASS: 0.11, sources.CROP: 0.13, sources.BUILT: 1.6,
         sources.BARE: 0.07, sources.SNOW: 0.09, sources.WATER: 0.004, sources.WETLAND: 0.07, sources.MOSS: 0.09}
VOLUME = {sources.TREE: 0.3, sources.SHRUB: 0.2}          # how much of it ignores the slope
# Sentinel-1's dB into the display (VV: water about -22, forest -7, towns +2; VH: water -28, forest -13)
VV_LO, VV_HI, VH_LO, VH_HI, VH_SHARE, REAL_GAMMA = -22.0, 5.0, -27.0, -5.0, 0.45, 1.3
RELIEF = 0.35
LOOKS = 4.0                                # the speckle's looks (built-up: 1, its point targets)
DB_LO, DB_HI = -24.0, 7.0                  # the display's range
DARK, LIGHT = np.array([0.020, 0.032, 0.045]), np.array([0.78, 0.90, 0.94])
CONTOUR = np.array([0.35, 0.86, 0.92])
ROAD = np.array([1.00, 0.86, 0.52])
RAIL = np.array([0.98, 0.52, 0.62])
ROAD_W = {'road:motorway': 26.0, 'road:trunk': 20.0, 'road:primary': 16.0, 'road:secondary': 12.0}
RAIL_W = 10.0
# the roads and railways are not drawn into the radar's picture (Adrian, 13 Dec 2026: "the yellow and red stripes of
# the roads shouldn't be there"): a radar draws no coloured lines; the game shows them, if at all, as its own vector
# layer over the map (sources.lines reads them)
DRAW_LINES = False
# nor the contours (Adrian, 13 Dec 2026): the radar's scan is the picture alone; the contours, the roads, the railways
# are what the corporation's AI computes from it afterwards, at the player's asking, and the game draws them over the
# map as its own layers
DRAW_CONTOURS = False


def _hash(ix, iy, seed):
    """a fixed noise in [0, 1) for integer cells (any arrays): the same cell, the same value, in any tile"""
    h = (ix.astype(np.int64) * 73856093) ^ (iy.astype(np.int64) * 19349663) ^ (seed * 83492791)
    h = (h ^ (h >> 13)) * 1274126177
    h = h ^ (h >> 16)
    return (h & 0xFFFFFF).astype(np.float32) / float(1 << 24)


def _gamma(ix, iy, looks, seed):
    """speckle: a unit-mean gamma variate of the given looks, per cell (sum of exponentials, looks whole)"""
    out = np.zeros(ix.shape, np.float32)
    for k in range(int(looks)):
        out -= np.log(np.maximum(_hash(ix, iy, seed + k), 1e-6))
    return out / int(looks)


def _blur(a, n=2):
    """a 3 x 3 box blur, n times (edges kept)"""
    for _ in range(n):
        p = np.pad(a, 1, mode='edge')
        a = (p[:-2, :-2] + p[:-2, 1:-1] + p[:-2, 2:] + p[1:-1, :-2] + p[1:-1, 1:-1] + p[1:-1, 2:] + p[2:, :-2]
             + p[2:, 1:-1] + p[2:, 2:]) / 9.0
    return a


def _bilinear(src, lat, lon):
    """bilinear values of a raster (array rows from the north [x samples], its first pixel's centre (lon, lat), its
    pixel's size) at the points; NaN outside"""
    a, (lon0, lat0), (dx, dy) = src
    if a.ndim == 2:
        a = a[..., None]
    fy = (lat0 - lat) / dy
    fx = (lon - lon0) / dx
    H, W = a.shape[:2]
    i = np.clip(np.floor(fy).astype(int), 0, H - 2)
    j = np.clip(np.floor(fx).astype(int), 0, W - 2)
    u = np.clip(fy - i, 0, 1)[..., None].astype(np.float32)
    v = np.clip(fx - j, 0, 1)[..., None].astype(np.float32)
    out = (a[i, j] * (1 - v) + a[i, j + 1] * v) * (1 - u) + (a[i + 1, j] * (1 - v) + a[i + 1, j + 1] * v) * u
    out[(fy < 0) | (fy > H - 1) | (fx < 0) | (fx > W - 1)] = np.nan
    return out.astype(np.float32)


class Ground:
    """what the radar layer needs over a map's tiles: the relief, the land cover, the lines (read once a job)"""

    def __init__(self, tiles, tile_m, cache: Path, log=print):
        T, R, U_OFF, V_OFF = geo.grid(tile_m)
        sp, cp = math.sin(math.radians(geo.PITCH)), math.cos(math.radians(geo.PITCH))
        self.loc = geo.Local(*geo.ORIGIN)
        xs = [c * T - U_OFF for _, c in tiles]
        ys_lo = [(r * R - V_OFF - geo.Z_HI * cp) / sp for r, _ in tiles]
        ys_hi = [((r + 1) * R - V_OFF - geo.Z_LO * cp) / sp for r, _ in tiles]
        x0, x1 = min(xs) - 1000, max(xs) + T + 1000
        y0, y1 = min(ys_lo) - 1000, max(ys_hi) + 1000
        (la0, lo0), (la1, lo1) = self.loc.ll(x0, y0), self.loc.ll(x1, y1)
        self.box = s, w, n, e = float(la0), float(lo0), float(la1), float(lo1)
        log('  the relief (Copernicus DEM, 30 m)...')
        self.rel = geo.Relief(cache / 'dem', s, w, n, e, z=DEM_Z)        # (where GLO-30 has nothing: the sea)
        self.dem = sources.dem(s, w, n, e, cache, log)
        log('  the radar itself (Sentinel-1, 2021)...')
        self.s1 = sources.s1(s, w, n, e, cache, log)
        log('  the land cover (ESA WorldCover)...')
        self.wc, self.wc_box = sources.worldcover(s, w, n, e, cache, log)
        self.lines = []
        if DRAW_LINES:
            log('  the main roads and the railways (Overture)...')
        for kind, ll in [] if not DRAW_LINES else sources.lines(round(s, 3), round(w, 3), round(n, 3), round(e, 3), cache, log):
            x, y = self.loc.xy(ll[:, 1], ll[:, 0])
            xy = np.stack([x, y], 1)
            self.lines.append((kind, xy, xy.min(0), xy.max(0)))

    def heights(self, lat, lon):
        h = self.rel.at(lat, lon).astype(np.float32)
        if self.dem is not None:
            g = _bilinear(self.dem, lat, lon)[..., 0]
            ok = np.isfinite(g)
            h[ok] = g[ok]
        return h

    def backscatter(self, lat, lon):
        """Sentinel-1's VV and VH (dB) at the points, NaN where it has none"""
        if self.s1 is None:
            return np.full(lat.shape + (2,), np.nan, np.float32)
        return _bilinear(self.s1, lat, lon)

    def classes(self, lat, lon):
        s, w, n, e = self.wc_box
        H, W = self.wc.shape
        i = np.clip(((n - lat) / (n - s) * H).astype(int), 0, H - 1)
        j = np.clip(((lon - w) / (e - w) * W).astype(int), 0, W - 1)
        return self.wc[i, j]


def ground_image(gd: Ground, gx0, gy0, nx, ny):
    """the radar's picture of the ground on a raster of G m (rows from the south), RGB float32, and its heights"""
    ix = np.arange(nx) + int(round(gx0 / G))            # the global cells (the same in every tile)
    iy = np.arange(ny) + int(round(gy0 / G))
    X, Y = np.meshgrid(ix * G, iy * G)
    la, lo = gd.loc.ll(X, Y)
    h = _blur(gd.heights(la, lo), 1)
    cls = gd.classes(la, lo)
    # the slope against the Mother's look
    dzx = np.gradient(h, G, axis=1)
    dzy = np.gradient(h, G, axis=0)
    nrm = np.sqrt(dzx ** 2 + dzy ** 2 + 1)
    az, el = math.radians(LOOK_AZ), math.radians(LOOK_EL)
    lx, ly, lz = math.sin(az) * math.cos(el), math.cos(az) * math.cos(el), math.sin(el)   # (towards the Mother)
    cosi = (-dzx * lx - dzy * ly + lz) / nrm
    slope = 3.0 * np.clip(cosi, 0.0, 1.0) ** 2.5          # (1 on flat ground: 0.64 ** 2.5 * 3)
    # radar shadow: the ground the ridges hide from her (along her look, west to east)
    tan_el = math.tan(el)
    horizon = h.copy()
    for r in range(ny):
        row = h[r]
        hz = np.maximum.accumulate(row + np.arange(nx) * G * tan_el) - np.arange(nx) * G * tan_el
        horizon[r] = hz
    shadow = h < horizon - 1.0
    sig = np.zeros_like(h)
    vol = np.zeros_like(h)
    for k, v in SIGMA.items():
        m = cls == k
        sig[m] = v
        vol[m] = VOLUME.get(k, 0.0)
    sig[cls == 0] = SIGMA[sources.GRASS]
    sig = sig * (vol + (1 - vol) * slope)
    sig[shadow] *= 0.12
    # speckle, per 5 m cell (half the radar's resolution: grainy, not blocky), fixed to the ground; built-up land as point targets
    cx, cy = np.meshgrid(ix, iy)
    built = cls == sources.BUILT
    sp = _gamma(cx, cy, LOOKS, 1)
    sp[built] = _gamma(cx[built], cy[built], 1, 7) ** 1.6
    sig = sig * sp
    db = 10 * np.log10(np.maximum(sig, 1e-5))
    g = np.clip((db - DB_LO) / (DB_HI - DB_LO), 0, 1) ** 1.15
    # where Sentinel-1 has it (everywhere on land): the radar's own picture, the year's median (VV and VH)
    bs = gd.backscatter(la, lo)
    vv, vh = bs[..., 0], bs[..., 1]
    ok = np.isfinite(vv) & np.isfinite(vh)
    # one pass's speckle (Adrian, 13 Dec 2026: the grain of the first look): the year's median has none, but the
    # Mother sees the land once, and a single pass is grainy; multiplicative, LOOKS looks, on 5 m cells fixed to the
    # ground (the same in every tile)
    spk = 10 * np.log10(np.maximum(_gamma(cx, cy, LOOKS, 1), 1e-4)).astype(np.float32)
    vv, vh = vv + spk, vh + spk
    real = (np.clip((vv - VV_LO) / (VV_HI - VV_LO), 0, 1) * (1 - VH_SHARE)
            + np.clip((vh - VH_LO) / (VH_HI - VH_LO), 0, 1) * VH_SHARE) ** REAL_GAMMA
    # the relief made readable from the map's slanting view: the radar's own brightness, gently shaded by the slope
    # against the Mother's look (RELIEF of it; the year's median mixes both orbits' looks and flattens it)
    shade = np.clip(slope, 0.0, 2.0) / 2.0
    real = real * ((1 - RELIEF) + RELIEF * 2.0 * shade)
    g = np.where(ok, real, g).astype(np.float32)
    rgb = DARK[None, None, :] * (1 - g[..., None]) + LIGHT[None, None, :] * g[..., None]
    # contours: 50 m thin, 250 m stronger, on the relief smoothed to ~40 m (GLO-30 is a surface model: the canopy
    # and the roofs would make them shiver)
    hc = _blur(h, 4)
    for step, a in ((50.0, 0.22), (250.0, 0.55)) if DRAW_CONTOURS else ():
        q = np.floor(hc / step)
        edge = np.zeros_like(h, bool)
        edge[:, :-1] |= q[:, :-1] != q[:, 1:]
        edge[:-1, :] |= q[:-1, :] != q[1:, :]
        rgb[edge] = rgb[edge] * (1 - a) + CONTOUR * a
    # the main roads and the railways
    for kinds, col, alpha in ((('rail',), RAIL, 0.9), (tuple(ROAD_W), ROAD, 0.9)) if DRAW_LINES else ():
        img = Image.new('L', (nx, ny), 0)
        d = ImageDraw.Draw(img)
        lo_x, lo_y, hi_x, hi_y = gx0, gy0, gx0 + nx * G, gy0 + ny * G
        for kind, xy, mn, mx in gd.lines:
            if kind not in kinds or mx[0] < lo_x or mn[0] > hi_x or mx[1] < lo_y or mn[1] > hi_y:
                continue
            w = RAIL_W if kind == 'rail' else ROAD_W[kind]
            pts = [((x - gx0) / G, (y - gy0) / G) for x, y in xy]
            d.line(pts, fill=255, width=max(1, int(round(w / G))), joint='curve')
        m = np.asarray(img, np.float32)[..., None] / 255.0 * alpha
        rgb = rgb * (1 - m) + col * m
    return rgb.astype(np.float32), h


def render(gd: Ground, r, c, tile_m, mpp, image=None, grain=True):
    """one tile of the radar layer: an RGB uint8 array, H x W (rows from the top). image: another picture of the
    ground to lay the same way (image(gd, gx0, gy0, nx, ny) -> (RGB float 0..1, heights), as ground_image), and
    grain: the radar's fine grain on it or not (the AI's products: products.py)"""
    T, R, U_OFF, V_OFF = geo.grid(tile_m)
    p = math.radians(geo.PITCH)
    sp, cp = math.sin(p), math.cos(p)
    W, H = int(round(T / mpp)), int(round(R / mpp))
    x0 = c * T - U_OFF
    vbot = r * R - V_OFF
    vtop = vbot + R
    gx0 = math.floor((x0 - MARGIN) / G) * G
    gy0 = math.floor(((vbot - geo.Z_HI * cp) / sp - MARGIN) / G) * G
    nx = int(math.ceil((T + 2 * MARGIN) / G)) + 2
    ny = int(math.ceil(((vtop - geo.Z_LO * cp) / sp + MARGIN - gy0) / G)) + 2
    img, h = (image or ground_image)(gd, gx0, gy0, nx, ny)
    gys = gy0 + np.arange(ny) * G
    vs = vtop - (np.arange(H) + 0.5) * mpp                      # the picture's rows, top first
    out = np.zeros((H, W, 3), np.uint8)
    xs_all = x0 + (np.arange(W) + 0.5) * mpp
    # a fine grain on the picture's own pixels (fixed to the grid's pixel lattice)
    pu0 = int(round(x0 / mpp))
    pv0 = int(round(vtop / mpp))
    for a in range(0, W, 400):
        xs = xs_all[a:a + 400]
        nc = len(xs)
        fx = (xs - gx0) / G
        j = np.clip(np.floor(fx).astype(int), 0, nx - 2)
        t = (fx - j).astype(np.float32)
        hc = h[:, j] * (1 - t) + h[:, j + 1] * t               # (ny, nc): the heights under each column
        gv = gys[:, None] * sp + hc * cp                         # where each ground point is in the picture
        M = np.maximum.accumulate(gv, axis=0)                    # (the first ground a ray meets, from the south)
        off = np.arange(nc) * 1e7
        flat = (M + off[None, :]).T.ravel()
        q = (vs[None, :] + off[:, None]).ravel()
        k = np.searchsorted(flat, q).reshape(nc, H) - (np.arange(nc) * ny)[:, None]
        k = np.clip(k, 1, ny - 1)
        cols = np.arange(nc)[:, None]
        m0, m1 = M[k - 1, cols], M[k, cols]
        f = np.where(m1 > m0, (vs[None, :] - m0) / np.maximum(m1 - m0, 1e-9), 0.0)
        yh = gys[k - 1] + np.clip(f, 0, 1) * G                  # (nc, H): the ground each pixel shows
        fy = (yh - gy0) / G
        i0 = np.clip(np.floor(fy).astype(int), 0, ny - 2)
        u = (fy - i0).astype(np.float32)[..., None]
        jj = np.broadcast_to(j[:, None], i0.shape)
        tt = t[:, None, None]
        px = ((img[i0, jj] * (1 - tt) + img[i0, jj + 1] * tt) * (1 - u)
              + (img[i0 + 1, jj] * (1 - tt) + img[i0 + 1, jj + 1] * tt) * u)
        gu, gvv = np.meshgrid(np.arange(nc) + pu0 + a, pv0 - np.arange(H), indexing='ij')
        grain = 0.94 + 0.12 * _hash(gu, gvv, 31)[..., None] if grain else 1.0
        out[:, a:a + nc] = np.clip(px * grain * 255, 0, 255).astype(np.uint8).transpose(1, 0, 2)
    return out


# the radar's look: raised whenever radar.py draws differently, so every tile is due again (the old ones stay in
# their own folder, harta/tiles/radar/v<n>, and can be deleted). 1: simulated (13 Dec); 2: Sentinel-1 and GLO-30
VERSION = 5                                # 3: no roads or railways drawn in; 4: one pass's speckle; 5: no contours
#                                            (Adrian, 13 Dec)


def tile_dir(data: Path, tile_m, mpp, layer='radar'):
    return data / 'tiles' / layer / f'v{VERSION}' / f'{int(tile_m / 1000)}km_{mpp:g}m'


def tile_url(tile_m, mpp, layer='radar'):
    return f'/tiles/{layer}/v{VERSION}/{int(tile_m / 1000)}km_{mpp:g}m/'


def save(arr, path: Path):
    path.parent.mkdir(parents=True, exist_ok=True)
    im = Image.fromarray(arr)
    tmp = path.with_suffix('.tmp.jpg')
    im.save(tmp, quality=88)
    tmp.replace(path)
    s = im.resize((max(1, im.width // 8), max(1, im.height // 8)), Image.LANCZOS)
    s.save(path.with_name(path.stem + '_s.jpg'), quality=85)


if __name__ == '__main__':                 # a trial: python radar.py <data> <row> <col> [tile_m] [mpp]
    import sys
    data = Path(sys.argv[1])
    r, c = int(sys.argv[2]), int(sys.argv[3])
    tm = float(sys.argv[4]) if len(sys.argv) > 4 else 4000.0
    mpp = float(sys.argv[5]) if len(sys.argv) > 5 else 1.0
    t0 = time.time()
    gd = Ground([(r, c)], tm, data / 'cache')
    t1 = time.time()
    a = render(gd, r, c, tm, mpp)
    t2 = time.time()
    save(a, tile_dir(data, tm, mpp) / f'{geo.tile_id(r, c)}.jpg')
    print(f'data {t1 - t0:.1f} s, render {t2 - t1:.1f} s')
