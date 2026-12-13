"""The map tool's geometry: the area's local metres, its relief (Terrain Tiles), and the grid of tiles in the game's
strategy-map view, the same as painted-map's map tiles (map3d/diorama/ortho.py, cmd_new and tile_window) so that a
tile planned here is the tile the engine renders.

The view: a parallel camera looking north, PITCH degrees down; the picture plane u = x, v = y sin + z cos (x east,
y north, z the real height, in the area's local metres, painted-map's panorama.Local round the area's middle). The
area is made a whole number of tiles round its middle (cols, rows of tile_m); the picture reaches from the lowest
ground's v (its south edge) to the highest's (its north edge), so it has more rows than the area where the relief
rises. Each tile is tile_m of u by tile_m sin of v, W x round(W sin) px (W = tile_m / mpp); rows from the picture's
top (the largest v), columns from its left.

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


def plan(rect, tile_m, mpp, pitch, cache: Path):
    """the area (s, w, n, e degrees) made a grid of tiles: a dict for the page (sizes, the picture's rows and cols)
    and the tiles' outlines on the ground (a ring of [lon, lat] each), each row's edges the ground the view shows"""
    s, w, n, e = rect
    loc = Local(0.5 * (s + n), 0.5 * (w + e))
    (xa, ya), (xb, yb) = loc.xy(s, w), loc.xy(n, e)
    T = float(tile_m)
    cols = max(1, math.ceil((float(xb) - float(xa)) / T - 1e-3))
    rows = max(1, math.ceil((float(yb) - float(ya)) / T - 1e-3))
    Wm, Hm = cols * T, rows * T
    p = math.radians(pitch)
    sp, cp = math.sin(p), math.cos(p)
    # the relief over the area and round it (a row's edge reaches south of the area where the relief rises)
    reach = (3000.0 * cp / sp) + 2000.0
    la0, lo0 = loc.ll(-Wm / 2 - 500, -Hm / 2 - reach)
    la1, lo1 = loc.ll(Wm / 2 + 500, Hm / 2 + 500)
    rel = Relief(cache, float(la0), float(lo0), float(la1), float(lo1))

    def hxy(x, y):
        la, lo = loc.ll(x, y)
        return rel.at(la, lo)
    gx, gy = np.meshgrid(np.linspace(-Wm / 2, Wm / 2, 241), np.linspace(-Hm / 2, Hm / 2, 241))
    hz = hxy(gx.ravel(), gy.ravel())
    zmin, zmax = float(hz.min()) - Z_BELOW, float(hz.max()) + Z_ABOVE
    U0, V0, V1 = -Wm / 2, -Hm / 2 * sp + zmin * cp, Hm / 2 * sp + zmax * cp
    prows = max(1, math.ceil((V1 - V0) / (T * sp) - 1e-3))
    W = int(round(T / mpp))
    Hp = int(round(W * sp))

    xs = np.linspace(U0, U0 + Wm, cols * 40 + 1)           # (every 100 m at 4 km tiles)

    def edge(v):
        """the ground the view shows along a row's edge v: for each x, the first ground the ray meets coming from
        the south (the camera's side), its y"""
        ylo, yhi = (v - (zmax + 50) * cp) / sp, (v - (zmin - 50) * cp) / sp
        ys = np.arange(ylo, yhi + 30.0, 30.0)
        X, Y = np.meshgrid(xs, ys)
        f = (v - Y * sp) / cp - hxy(X.ravel(), Y.ravel()).reshape(X.shape)   # (the ray's height over the ground)
        hit = f <= 0
        first = np.where(hit.any(axis=0), hit.argmax(axis=0), len(ys) - 1)
        k = np.clip(first, 1, len(ys) - 1)
        f0, f1 = f[k - 1, np.arange(len(xs))], f[k, np.arange(len(xs))]
        t = np.where(f0 != f1, f0 / (f0 - f1), 0.0)
        return ys[k - 1] + np.clip(t, 0, 1) * 30.0
    edges = [edge(V1 - r * T * sp) for r in range(prows + 1)]

    tiles = []
    for r in range(prows):
        top, bot = edges[r], edges[r + 1]
        for c in range(cols):
            a, b = c * 40, (c + 1) * 40
            ring_x = np.concatenate([xs[a:b + 1], xs[a:b + 1][::-1], xs[a:a + 1]])
            ring_y = np.concatenate([bot[a:b + 1], top[a:b + 1][::-1], bot[a:a + 1]])
            la, lo = loc.ll(ring_x, ring_y)
            cla, clo = loc.ll(0.5 * (xs[a] + xs[b]), 0.25 * (top[a] + top[b] + bot[a] + bot[b]))
            tiles.append(dict(r=r, c=c, ring=np.round(np.stack([lo, la], 1), 6).tolist(),
                              centre=[round(float(clo), 6), round(float(cla), 6)]))
    la_s, lo_w = loc.ll(-Wm / 2, -Hm / 2)
    la_n, lo_e = loc.ll(Wm / 2, Hm / 2)
    return dict(rect=[s, w, n, e], area_km=[Wm / 1e3, Hm / 1e3],
                area_ll=[float(la_s), float(lo_w), float(la_n), float(lo_e)],
                cols=cols, rows=prows, area_rows=rows, tile_m=T, mpp=mpp, pitch=pitch, tile_px=[W, Hp],
                zmin=round(zmin), zmax=round(zmax), tiles=tiles)
