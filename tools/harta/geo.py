"""The map tool's geometry: the game's fixed grid of tiles, the relief (Terrain Tiles), and which tiles an area needs.

The fixed grid (Adrian, 13 Dec 2026: "the tiles fixed for good... each with an id that will always be on the map at
exactly the same coordinates"): one origin for ever (ORIGIN, the local metres of painted-map's panorama.Local round
it: x east, y north), one view for ever (a parallel camera looking north, PITCH degrees down: the picture plane
u = x, v = y sin + z cos, z the real height). A tile is a fixed box of the picture plane: column c is
u in [c T - OFF, (c+1) T - OFF), row r is v in [r R - OFF_V, (r+1) R - OFF_V), T its width and R = ROW_4KM T / 4000
its height (2294 m of v at 4 km, a whole number of pixels). As the camera is parallel, a tile's picture is the same
whatever area it was rendered for: adding to an area or taking from it never renders a tile again. Rows count up to
the north, columns to the east; the ids "rrr-ccc". The sizes nest: a 4 km tile is exactly four 2 km tiles (rows
2r, 2r+1; columns 2c, 2c+1), an 8 km one four 4 km ones, a 2 km one four 1 km ones, pixel for pixel at the same
metres a pixel (where a row is a whole number of pixels: a 1 km row, 573.5 m, is at 0.5 m a pixel; at 1 m its
picture rounds to 574 px, half a pixel off at the seams). nest.py: a tile made at one size is made at all.

On the ground a row's edge is where the slanting view meets the relief, so it bends where the mountains rise; the
tiles an area needs are those whose ground meets it.

The relief here is a preview's (Terrain Tiles at zoom 11, about 55 m a cell): the engine's own preparation fixes the
final heights, which may move a row's edge by a few metres.
"""
import io
import math
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image

DEM_URL = 'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png'
DEM_Z = 11
Z_BELOW, Z_ABOVE = 20.0, 60.0           # m: ortho.py's margins round the area's lowest and highest ground


class Local:
    """painted-map's panorama.Local: metres (x east, y north) round an origin, linear in latitude and longitude"""

    def __init__(self, lat0, lon0):
        self.lat0, self.lon0 = lat0, lon0
        phi = math.radians(lat0)
        self.ky = 111132.954 - 559.822 * math.cos(2 * phi) + 1.175 * math.cos(4 * phi)
        self.kx = 111412.84 * math.cos(phi) - 93.5 * math.cos(3 * phi)

    def xy(self, lat, lon):
        return (np.asarray(lon) - self.lon0) * self.kx, (np.asarray(lat) - self.lat0) * self.ky

    def ll(self, x, y):
        return self.lat0 + np.asarray(y) / self.ky, self.lon0 + np.asarray(x) / self.kx


class Relief:
    """heights (m) anywhere in a box of latitudes and longitudes, from Terrain Tiles (cached on disk)"""

    def __init__(self, cache: Path, s, w, n, e, z=DEM_Z):
        self.z, self.cache = z, cache
        nT = 2 ** z
        tx0, ty0 = self._txy(n, w)
        tx1, ty1 = self._txy(s, e)
        self.x0, self.y0 = int(tx0), int(ty0)
        cols, rows = int(tx1) - self.x0 + 1, int(ty1) - self.y0 + 1
        self.h = np.zeros((rows * 256, cols * 256), np.float32)
        for j in range(rows):
            for i in range(cols):
                self.h[j * 256:(j + 1) * 256, i * 256:(i + 1) * 256] = self._tile(self.x0 + i, self.y0 + j)
        self.nT = nT

    def _txy(self, lat, lon):
        nT = 2 ** self.z
        return (lon + 180) / 360 * nT, (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * nT

    def _tile(self, x, y):
        f = self.cache / f'{self.z}' / f'{x}_{y}.png'
        if not f.exists():
            f.parent.mkdir(parents=True, exist_ok=True)
            req = urllib.request.Request(DEM_URL.format(z=self.z, x=x, y=y), headers={'User-Agent': 'odyssey-map-tool'})
            with urllib.request.urlopen(req, timeout=60) as r:
                f.write_bytes(r.read())
        a = np.asarray(Image.open(io.BytesIO(f.read_bytes())).convert('RGB'), np.float32)
        return a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768

    def at(self, lat, lon):
        """bilinear heights at arrays of latitudes and longitudes"""
        lat, lon = np.asarray(lat, np.float64), np.asarray(lon, np.float64)
        px = ((lon + 180) / 360 * self.nT - self.x0) * 256 - 0.5
        py = ((1 - np.arcsinh(np.tan(np.radians(lat))) / np.pi) / 2 * self.nT - self.y0) * 256 - 0.5
        H, W = self.h.shape
        px, py = np.clip(px, 0, W - 1.001), np.clip(py, 0, H - 1.001)
        i, j = py.astype(int), px.astype(int)
        fy, fx = py - i, px - j
        h = self.h
        return ((h[i, j] * (1 - fx) + h[i, j + 1] * fx) * (1 - fy) + (h[i + 1, j] * (1 - fx) + h[i + 1, j + 1] * fx) * fy)


# the grid, for ever (changing any of these moves every tile: never)
ORIGIN = (45.5, 25.4)                   # the grid's local metres' origin (lat, lon): the game's first sector's middle
PITCH = 35.0                            # degrees down
OFF = 400000.0                          # m: the ids start 400 km west and south of the origin (all positive in Romania)
ROW_4KM = 2294.0                        # m of v: a 4 km row's height (round(4000 sin 35)), whole pixels at 0.5-2 m
TILE_SIZES = (100.0, 1000.0, 2000.0, 4000.0, 8000.0)   # the sizes that nest (1 km: Adrian, 19 Dec 2026; 100 m, at
#                                         0.1 m a pixel (and 0.05) alone: Adrian, 25 Dec 2026, a hundred of them a 1 km tile)
Z_LO, Z_HI = -50.0, 2700.0             # m: the ground's heights a ray is followed through (Romania: 0 to 2544)


def grid(tile_m):
    """a tile size's column width T and row height R (m of u and of v), and its offsets"""
    T = float(tile_m)
    R = ROW_4KM * T / 4000.0
    return T, R, OFF, OFF * math.sin(math.radians(PITCH))


def size_name(tile_m):
    """a tile size in its folder's name: 4km, 100m"""
    return f'{int(tile_m / 1000)}km' if tile_m >= 1000 else f'{int(round(tile_m))}m'


def tile_id(r, c):
    return f'{r:03d}-{c:03d}'


def plan(rect, tile_m, mpp, cache: Path, step=100.0):
    """the fixed tiles an area (s, w, n, e degrees) needs: a dict for the page (sizes, counts) and the tiles, each
    with its id, its row and column, its outline on the ground (a ring of [lon, lat]: its edges the ground the view
    shows) and its middle"""
    s, w, n, e = rect
    loc = Local(*ORIGIN)
    T, R, U_OFF, V_OFF = grid(tile_m)
    p = math.radians(PITCH)
    sp, cp = math.sin(p), math.cos(p)
    (xa, ya), (xb, yb) = [tuple(map(float, loc.xy(*q))) for q in ((s, w), (n, e))]
    c0, c1 = math.floor((xa + U_OFF) / T), math.floor((xb + U_OFF) / T - 1e-6)
    x0, x1 = c0 * T - U_OFF, (c1 + 1) * T - U_OFF
    reach = (Z_HI * cp + R) / sp + 500.0     # (the rays followed for a row's edge reach this far either side)
    la0, lo0 = loc.ll(x0 - 500, ya - reach)
    la1, lo1 = loc.ll(x1 + 500, yb + reach)
    rel = Relief(cache, float(la0), float(lo0), float(la1), float(lo1))

    def hxy(x, y):
        la, lo = loc.ll(x, y)
        return rel.at(la, lo)
    gx, gy = np.meshgrid(np.linspace(x0, x1, 241), np.linspace(ya, yb, 241))
    hz = hxy(gx.ravel(), gy.ravel())
    zmin, zmax = float(hz.min()) - 20.0, float(hz.max()) + 60.0
    # the rows whose band of v the area's ground can reach
    r0 = math.floor((ya * sp + zmin * cp + V_OFF) / R)
    r1 = math.floor((yb * sp + zmax * cp + V_OFF) / R)
    step = min(step, T / 4)
    xs = np.arange(x0, x1 + step / 2, step)
    per = int(round(T / step))

    def edge(v):
        """the ground the view shows along a row's edge v: for each x, the first ground the ray meets coming from
        the south (the camera's side), its y"""
        ylo = math.floor((v - Z_HI * cp) / sp / 30.0) * 30.0    # (the same steps whatever the area: one outline)
        ys = np.arange(ylo, (v - Z_LO * cp) / sp + 30.0, 30.0)
        X, Y = np.meshgrid(xs, ys)
        f = (v - Y * sp) / cp - hxy(X.ravel(), Y.ravel()).reshape(X.shape)   # (the ray's height over the ground)
        hit = f <= 0
        first = np.where(hit.any(axis=0), hit.argmax(axis=0), len(ys) - 1)
        k = np.clip(first, 1, len(ys) - 1)
        f0, f1 = f[k - 1, np.arange(len(xs))], f[k, np.arange(len(xs))]
        t = np.where(f0 != f1, f0 / (f0 - f1), 0.0)
        return ys[k - 1] + np.clip(t, 0, 1) * 30.0
    edges = {r: edge(r * R - V_OFF) for r in range(r0, r1 + 2)}

    tiles = []
    for r in range(r1, r0 - 1, -1):
        bot, top = edges[r], edges[r + 1]
        for i, c in enumerate(range(c0, c1 + 1)):
            a, b = i * per, (i + 1) * per
            if not (bot[a:b + 1].min() < yb and top[a:b + 1].max() > ya):
                continue                    # (its ground misses the area)
            ring_x = np.concatenate([xs[a:b + 1], xs[a:b + 1][::-1], xs[a:a + 1]])
            ring_y = np.concatenate([bot[a:b + 1], top[a:b + 1][::-1], bot[a:a + 1]])
            la, lo = loc.ll(ring_x, ring_y)
            cla, clo = loc.ll(0.5 * (xs[a] + xs[b]), 0.25 * (top[a] + top[b] + bot[a] + bot[b]))
            tiles.append(dict(id=tile_id(r, c), r=r, c=c, ring=np.round(np.stack([lo, la], 1), 6).tolist(),
                              centre=[round(float(clo), 6), round(float(cla), 6)]))
    W = int(round(T / mpp))
    H = int(round(R / mpp))
    return dict(rect=[s, w, n, e], tile_m=T, mpp=mpp, pitch=PITCH, origin=list(ORIGIN), tile_px=[W, H],
                cols=c1 - c0 + 1, rows=r1 - r0 + 1, col_range=[c0, c1], row_range=[r0, r1],
                area_km=[(xb - xa) / 1e3, (yb - ya) / 1e3], zmin=round(zmin), zmax=round(zmax), tiles=tiles)
