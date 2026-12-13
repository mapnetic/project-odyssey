"""The radar layer's data, read over the internet only where a map needs it and kept in <data>/cache:

- ESA WorldCover 10 m (2021): the land cover the satellites see (Sentinel-1's radar and Sentinel-2), cloud-optimised
  GeoTIFFs of 3 x 3 degrees on a public bucket: only the internal tiles under the area are read, by HTTP byte
  ranges (the same way as painted-map's engine/worldcover.py). Licence CC BY 4.0 (WORLDCOVER_CREDIT).
- Overture Maps' transportation segments (roads, railways; OpenStreetMap's, ODbL): GeoParquet files on a public
  bucket, an index of every row group's box made once (its files' footers, ~130 small requests), then only the row
  groups over the area, only the columns needed (as painted-map's engine/footprints.py reads the buildings).
- Overture Maps' water (OpenStreetMap's) and buildings (OpenStreetMap's, Microsoft's and others' found by machine
  learning; ODbL), read the same way (the buildings: only their outer rings, cached as .npz a row group).

Needs numpy, tifffile (the GeoTIFF's headers) and pyarrow (the Parquet files); start.bat installs them.
"""
import io
import json
import math
import re
import time
import urllib.error
import urllib.request
import zlib
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

UA = 'odyssey-map-tool/1.0'


def http(url, rng=None, timeout=90, tries=3):
    last = None
    for i in range(tries):
        try:
            h = {'User-Agent': UA}
            if rng:
                h['Range'] = rng
            with urllib.request.urlopen(urllib.request.Request(url, headers=h), timeout=timeout) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            last = e
            if e.code in (429, 500, 502, 503, 504) and i < tries - 1:
                time.sleep(5 * (i + 1))
                continue
            raise
        except (urllib.error.URLError, TimeoutError, ConnectionError, OSError) as e:
            last = e
            if i < tries - 1:
                time.sleep(3)
                continue
            raise
    raise last


# ===================================================================== WorldCover
WC_URL = ('https://esa-worldcover.s3.eu-central-1.amazonaws.com/v200/2021/map/'
          'ESA_WorldCover_10m_2021_v200_{ns}{lat:02d}{ew}{lon:03d}_Map.tif')
WORLDCOVER_CREDIT = ('ESA WorldCover 2021 (CC BY 4.0), contains modified Copernicus Sentinel data (2021) processed by '
                     'the ESA WorldCover consortium')
WC_SPAN, WC_FULL = 3, 36000                 # degrees a map, pixels a side (1/12000 degree)
TREE, SHRUB, GRASS, CROP, BUILT, BARE, SNOW, WATER, WETLAND, MOSS = 10, 20, 30, 40, 50, 60, 70, 80, 90, 100


def _wc_url(i, j):
    return WC_URL.format(ns='N' if i >= 0 else 'S', lat=abs(i), ew='E' if j >= 0 else 'W', lon=abs(j))


def _wc_index(i, j, cdir):
    """the full-resolution level's tile size, offsets and byte counts of the map whose south-west corner is (i, j)"""
    name = Path(_wc_url(i, j)).name[:-4]
    path = cdir / (name + '.json')
    if path.exists():
        return json.loads(path.read_text())
    import tifffile
    size = 1 << 21
    while True:
        head = http(_wc_url(i, j), f'bytes=0-{size - 1}')
        try:
            with tifffile.TiffFile(io.BytesIO(head)) as tf:
                p = tf.pages[0]
                ix = dict(t=int(p.tilelength), c=int(p.compression), pred=int(getattr(p, 'predictor', 1) or 1),
                          off=[int(v) for v in p.dataoffsets], cnt=[int(v) for v in p.databytecounts])
            break
        except Exception:                   # noqa: BLE001 (the headers run further)
            if size >= 1 << 26:
                raise
            size *= 4
    cdir.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(ix))
    return ix


def _wc_tile(i, j, ix, k, cdir):
    t = ix['t']
    if ix['cnt'][k] == 0:
        return np.zeros((t, t), np.uint8)
    path = cdir / Path(_wc_url(i, j)).name[:-4] / f'{k}.bin'
    if path.exists():
        raw = path.read_bytes()
    else:
        raw = http(_wc_url(i, j), f'bytes={ix["off"][k]}-{ix["off"][k] + ix["cnt"][k] - 1}')
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(raw)
    data = zlib.decompress(raw) if ix['c'] in (8, 32946) else raw
    a = np.frombuffer(data, np.uint8)[:t * t].reshape(t, t)
    if ix.get('pred') == 2:
        a = np.cumsum(a, axis=1, dtype=np.uint8)
    return a


def worldcover(s, w, n, e, cache: Path, log=print):
    """WorldCover's classes over a box of degrees, at its own 1/12000 degree: (array uint8, rows from the north;
    the box it covers exactly (s, w, n, e))"""
    cdir = cache / 'worldcover'
    P = 1.0 / 12000
    r0, r1 = math.floor((90 - n) / P), math.ceil((90 - s) / P)          # global pixel rows from 90 N
    c0, c1 = math.floor((w + 180) / P), math.ceil((e + 180) / P)
    out = np.zeros((r1 - r0, c1 - c0), np.uint8)
    jobs = []
    for i in range(math.floor(s / WC_SPAN) * WC_SPAN, math.floor(n / WC_SPAN) * WC_SPAN + 1, WC_SPAN):
        for j in range(math.floor(w / WC_SPAN) * WC_SPAN, math.floor(e / WC_SPAN) * WC_SPAN + 1, WC_SPAN):
            ix = _wc_index(i, j, cdir)
            t = ix['t']
            per = math.ceil(WC_FULL / t)
            mr0 = round((90 - (i + WC_SPAN)) / P)            # this map's first global row and column
            mc0 = round((j + 180) / P)
            a0, a1 = max(r0, mr0), min(r1, mr0 + WC_FULL)
            b0, b1 = max(c0, mc0), min(c1, mc0 + WC_FULL)
            if a0 >= a1 or b0 >= b1:
                continue
            for tr in range((a0 - mr0) // t, (a1 - 1 - mr0) // t + 1):
                for tc in range((b0 - mc0) // t, (b1 - 1 - mc0) // t + 1):
                    jobs.append((i, j, ix, tr * per + tc, mr0 + tr * t, mc0 + tc * t))
    cached = sum(1 for (i, j, ix, k, _, _) in jobs if (cdir / Path(_wc_url(i, j)).name[:-4] / f'{k}.bin').exists())
    if cached < len(jobs):
        log(f'  WorldCover: reading {len(jobs) - cached} pieces (about {(len(jobs) - cached) * 0.03:.0f} MB, once)')
    with ThreadPoolExecutor(8) as ex:
        tiles = list(ex.map(lambda q: _wc_tile(q[0], q[1], q[2], q[3], cdir), jobs))
    for (i, j, ix, k, gr, gc), a in zip(jobs, tiles):
        t = ix['t']
        y0, y1 = max(gr, r0), min(gr + t, r1)
        x0, x1 = max(gc, c0), min(gc + t, c1)
        if y0 < y1 and x0 < x1:
            out[y0 - r0:y1 - r0, x0 - c0:x1 - c0] = a[y0 - gr:y1 - gr, x0 - gc:x1 - gc]
    return out, (90 - r1 * P, c0 * P - 180, 90 - r0 * P, c1 * P - 180)


# ===================================================================== any cloud-optimised GeoTIFF, by its tiles
class Cog:
    """a cloud-optimised GeoTIFF of a regular latitude/longitude grid on a public bucket, read by HTTP byte ranges,
    only the internal tiles a box needs (kept in cache/<name>/): the first page (full resolution) only"""

    def __init__(self, url, cdir: Path):
        self.url, self.cdir = url, cdir
        self.name = Path(url).name[:-4]
        path = cdir / (self.name + '.json')
        if path.exists():
            ix = json.loads(path.read_text())
        else:
            import tifffile
            size = 1 << 16
            while True:
                head = http(url, f'bytes=0-{size - 1}')
                try:
                    with tifffile.TiffFile(io.BytesIO(head)) as tf:
                        p = tf.pages[0]
                        tags = {t.name: t.value for t in p.tags.values()}
                        tp, sc = tags['ModelTiepointTag'], tags['ModelPixelScaleTag']
                        gk = tags.get('GeoKeyDirectoryTag', ())
                        point = any(gk[i] == 1025 and gk[i + 3] == 2 for i in range(4, len(gk), 4))
                        ix = dict(h=int(p.shape[0]), w=int(p.shape[1]), t=int(p.tilelength), tw=int(p.tilewidth),
                                  c=int(p.compression), pred=int(p.predictor or 1), spp=int(p.samplesperpixel),
                                  dtype=str(p.dtype), off=[int(v) for v in p.dataoffsets],
                                  cnt=[int(v) for v in p.databytecounts],
                                  # the first pixel's centre (lon, lat) and the pixel's size (degrees)
                                  lon0=float(tp[3]) + (0 if point else sc[0] / 2),
                                  lat0=float(tp[4]) - (0 if point else sc[1] / 2), dx=float(sc[0]), dy=float(sc[1]))
                    break
                except Exception:                   # noqa: BLE001 (the headers run further)
                    if size >= 1 << 26:
                        raise
                    size *= 4
            cdir.mkdir(parents=True, exist_ok=True)
            path.write_text(json.dumps(ix))
        self.ix = ix

    def _tile(self, k):
        ix = self.ix
        t, tw, spp = ix['t'], ix['tw'], ix['spp']
        dt = np.dtype(ix['dtype']).newbyteorder('<')
        if ix['cnt'][k] == 0:
            return np.zeros((t, tw, spp), dt)
        path = self.cdir / self.name / f'{k}.bin'
        if path.exists():
            raw = path.read_bytes()
        else:
            raw = http(self.url, f'bytes={ix["off"][k]}-{ix["off"][k] + ix["cnt"][k] - 1}')
            path.parent.mkdir(parents=True, exist_ok=True)
            tmp = path.with_suffix('.tmp')
            tmp.write_bytes(raw)
            tmp.replace(path)
        data = zlib.decompress(raw) if ix['c'] in (8, 32946) else raw
        if ix['pred'] == 3:                         # floating-point predictor: bytes differenced, then split by byte
            n = dt.itemsize
            b = np.frombuffer(data, np.uint8)[:t * tw * spp * n].reshape(t, tw * spp * n)
            b = np.cumsum(b, axis=1, dtype=np.uint8).reshape(t, n, tw * spp)
            a = b.transpose(0, 2, 1).copy().view('>' + dt.str[1:]).reshape(t, tw, spp).astype(dt)
            return a
        a = np.frombuffer(data, dt)[:t * tw * spp].reshape(t, tw, spp)
        if ix['pred'] == 2:
            a = np.cumsum(a, axis=1, dtype=dt)
        return a

    def read(self, s, w, n, e, log=print, what=''):
        """the pixels whose centres fall in the box: (array rows from the north x cols x samples; the centre of its
        first pixel (lon, lat); the pixel's size)"""
        ix = self.ix
        r0 = max(0, math.floor((ix['lat0'] - n) / ix['dy']))
        r1 = min(ix['h'], math.ceil((ix['lat0'] - s) / ix['dy']) + 1)
        c0 = max(0, math.floor((w - ix['lon0']) / ix['dx']))
        c1 = min(ix['w'], math.ceil((e - ix['lon0']) / ix['dx']) + 1)
        if r0 >= r1 or c0 >= c1:
            return None
        t, tw = ix['t'], ix['tw']
        per = math.ceil(ix['w'] / tw)
        ks = [(tr, tc) for tr in range(r0 // t, (r1 - 1) // t + 1) for tc in range(c0 // tw, (c1 - 1) // tw + 1)]
        new = [1 for tr, tc in ks if not (self.cdir / self.name / f'{tr * per + tc}.bin').exists()]
        if new:
            mb = sum(ix['cnt'][tr * per + tc] for tr, tc in ks) / 1e6
            log(f'  {what or self.name}: reading {len(new)} pieces (about {mb:.0f} MB, once)')
        with ThreadPoolExecutor(6) as ex:
            got = list(ex.map(lambda q: self._tile(q[0] * per + q[1]), ks))
        out = np.zeros((r1 - r0, c1 - c0, ix['spp']), got[0].dtype)
        for (tr, tc), a in zip(ks, got):
            y0, x0 = tr * t, tc * tw
            ya, yb = max(y0, r0), min(y0 + t, r1)
            xa, xb = max(x0, c0), min(x0 + tw, c1)
            out[ya - r0:yb - r0, xa - c0:xb - c0] = a[ya - y0:yb - y0, xa - x0:xb - x0]
        return out, (ix['lon0'] + c0 * ix['dx'], ix['lat0'] - r0 * ix['dy']), (ix['dx'], ix['dy'])


def mosaic(urls_of, s, w, n, e, cdir, samples, dtype, nodata, log=print, what=''):
    """a box of degrees from 1 x 1 degree COGs (urls_of(lat, lon) for the cell with that south-west corner; None
    where there is none): (array rows from the north, the first pixel's centre (lon, lat), the pixel's size)"""
    cells = [(i, j) for i in range(math.floor(s), math.floor(n) + 1) for j in range(math.floor(w), math.floor(e) + 1)]
    cogs = []
    for i, j in cells:
        u = urls_of(i, j)
        if u:
            try:
                cogs.append(Cog(u, cdir))
            except urllib.error.HTTPError as ex:
                if ex.code != 404:
                    raise
    if not cogs:
        return None
    dx, dy = cogs[0].ix['dx'], cogs[0].ix['dy']
    lon0 = math.floor(w / dx) * dx
    lat0 = math.ceil(n / dy) * dy
    H, W = int(round((lat0 - s) / dy)) + 2, int(round((e - lon0) / dx)) + 2
    out = np.full((H, W, samples), nodata, dtype)
    for cg in cogs:
        r = cg.read(s, w, n, e, log, what)
        if r is None:
            continue
        a, (lo, la), _ = r
        i0, j0 = int(round((lat0 - la) / dy)), int(round((lo - lon0) / dx))
        ia, ja = max(0, i0), max(0, j0)
        ib, jb = min(H, i0 + a.shape[0]), min(W, j0 + a.shape[1])
        if ia < ib and ja < jb:
            out[ia:ib, ja:jb] = a[ia - i0:ib - i0, ja - j0:jb - j0]
    return out, (lon0, lat0), (dx, dy)


# Sentinel-1's radar itself: ESA WorldCover's median backscatter of 2021 (gamma0, VV and VH, dB), 10 m, CC BY 4.0
S1_URL = ('https://esa-worldcover-s1.s3.eu-central-1.amazonaws.com/vvvhratio/2021/{ns}{lat:02d}/'
          'ESA_WorldCover_10m_2021_v200_{ns}{lat:02d}{ew}{lon:03d}_S1VVVHratio.tif')
S1_CREDIT = ('ESA WorldCover Sentinel-1 backscatter composite 2021 (CC BY 4.0), contains modified Copernicus '
             'Sentinel data (2021)')
# the relief: Copernicus DEM GLO-30 (30 m, (c) DLR e.V. 2010-2014 and (c) Airbus Defence and Space GmbH 2014-2018,
# provided under COPERNICUS by the European Union and ESA)
DEM_URL = ('https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_{ns}{lat:02d}_00_{ew}{lon:03d}_00_DEM/'
           'Copernicus_DSM_COG_10_{ns}{lat:02d}_00_{ew}{lon:03d}_00_DEM.tif')
DEM_CREDIT = 'Copernicus DEM GLO-30 (DLR, Airbus Defence and Space; provided under COPERNICUS by the EU and ESA)'


def _fmt(url, i, j):
    return url.format(ns='N' if i >= 0 else 'S', lat=abs(i), ew='E' if j >= 0 else 'W', lon=abs(j))


def s1(s, w, n, e, cache: Path, log=print):
    """Sentinel-1's VV and VH backscatter (dB, float32; NaN where none) over a box: (array (H, W, 2), the first
    pixel's centre, the pixel's size)"""
    r = mosaic(lambda i, j: _fmt(S1_URL, i, j), s, w, n, e, cache / 's1', 3, np.uint16, 0, log, 'Sentinel-1')
    if r is None:
        return None
    a, o, d = r
    db = a[..., :2].astype(np.float32) * 0.001 - 45.0
    db[a[..., :2] == 0] = np.nan
    return db, o, d


def dem(s, w, n, e, cache: Path, log=print):
    """Copernicus GLO-30 heights (m, float32) over a box: (array (H, W), the first pixel's centre, its size)"""
    r = mosaic(lambda i, j: _fmt(DEM_URL, i, j), s, w, n, e, cache / 'glo30', 1, np.float32, np.nan, log,
               'Copernicus DEM')
    if r is None:
        return None
    a, o, d = r
    return a[..., 0], o, d


# ===================================================================== Overture's roads and railways
BUCKET = 'https://overturemaps-us-west-2.s3.us-west-2.amazonaws.com'
OVERTURE_CREDIT = 'OpenStreetMap contributors, via Overture Maps (ODbL)'
ROADS = ('motorway', 'trunk', 'primary', 'secondary')          # what the Mother's radar resolves (DESIGN.md)
RAILS = ('standard_gauge', 'narrow_gauge', 'rail')


def _list(prefix, delimiter=None):
    out, token = [], None
    while True:
        q = f'{BUCKET}/?list-type=2&prefix={prefix}' + (f'&delimiter={delimiter}' if delimiter else '') \
            + (f'&continuation-token={urllib.request.quote(token, safe="")}' if token else '')
        x = http(q, timeout=60).decode()
        if delimiter:
            out += re.findall(r'<Prefix>([^<]+)</Prefix>', x)[1:]
        else:
            out += [(k, int(s)) for k, s in re.findall(r'<Key>([^<]+)</Key>.*?<Size>(\d+)</Size>', x)]
        m = re.search(r'<NextContinuationToken>([^<]+)</NextContinuationToken>', x)
        if not m:
            return out
        token = m.group(1)


class _Range(io.RawIOBase):
    """a file on the bucket read by byte ranges (what pyarrow asks for, nothing more)"""

    def __init__(self, url, size):
        self.url, self.size, self.pos, self.got = url, size, 0, 0

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, o, whence=0):
        self.pos = o if whence == 0 else self.pos + o if whence == 1 else self.size + o
        return self.pos

    def readinto(self, b):
        n = min(len(b), self.size - self.pos)
        if n <= 0:
            return 0
        d = http(self.url, f'bytes={self.pos}-{self.pos + n - 1}', timeout=180)
        b[:len(d)] = d
        self.pos += len(d)
        self.got += len(d)
        return len(d)


def _seg_index(cdir, log):
    return _index(cdir, 'theme=transportation/type=segment', 'segments.json', 'road', log)


def _index(cdir, what, name, label, log):
    """an Overture theme's files' row groups and their boxes (cached in cdir/name: read once)"""
    path = cdir / name
    if path.exists():
        return json.loads(path.read_text())
    import pyarrow.parquet as pq
    rel = sorted(p for p in _list('release/', '/') if re.match(r'release/\d{4}-\d\d-\d\d', p))[-1].rstrip('/')
    keys = _list(f'{rel}/{what}/')
    log(f'  Overture {rel[8:]}: indexing its {len(keys)} {label} files (once)...')

    def footer(ks):
        k, size = ks
        url = f'{BUCKET}/{k}'
        flen = int.from_bytes(http(url, f'bytes={size - 8}-{size - 5}'), 'little')
        md = pq.ParquetFile(io.BytesIO(b'PAR1' + http(url, f'bytes={size - 8 - flen}-{size - 1}'))).metadata
        names = [md.schema.column(i).path for i in range(md.num_columns)]
        ci = [names.index(f'bbox.{c}') for c in ('xmin', 'ymin', 'xmax', 'ymax')]
        rows = []
        for g in range(md.num_row_groups):
            st = [md.row_group(g).column(i).statistics for i in ci]
            rows.append([k, size, g, st[0].min, st[1].min, st[2].max, st[3].max])
        return rows
    with ThreadPoolExecutor(16) as ex:
        groups = [r for rows in ex.map(footer, keys) for r in rows]
    out = dict(release=rel, groups=groups)
    cdir.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(out))
    return out


def _wkb_lines(wkb):
    """the lines ((n, 2) lon, lat) of a WKB LineString or MultiLineString"""
    import struct
    bo = '<' if wkb[0] == 1 else '>'
    t = struct.unpack(bo + 'I', wkb[1:5])[0] % 1000
    if t == 2:
        n = struct.unpack(bo + 'I', wkb[5:9])[0]
        return [np.frombuffer(wkb, dtype=bo + 'f8', count=2 * n, offset=9).reshape(n, 2)]
    if t == 5:
        out, off = [], 9
        for _ in range(struct.unpack(bo + 'I', wkb[5:9])[0]):
            b2 = '<' if wkb[off] == 1 else '>'
            n = struct.unpack(b2 + 'I', wkb[off + 5:off + 9])[0]
            out.append(np.frombuffer(wkb, dtype=b2 + 'f8', count=2 * n, offset=off + 9).reshape(n, 2))
            off += 9 + 16 * n
        return out
    return []


def _group_lines(k, size, g, cdir):
    """the main roads and railways of one row group of Overture's files (cached: any area reuses it)"""
    import pyarrow.parquet as pq
    path = cdir / 'groups' / (re.sub(r'[^A-Za-z0-9]+', '_', k.split('/')[-1])[:60] + f'_{g}.json')
    if path.exists():
        return json.loads(path.read_text()), 0
    f = _Range(f'{BUCKET}/{k}', size)
    pf = pq.ParquetFile(io.BufferedReader(f, buffer_size=1 << 20))
    t = pf.read_row_group(g, columns=['geometry', 'subtype', 'class'])
    sub, cls, geo = t.column('subtype').to_pylist(), t.column('class').to_pylist(), t.column('geometry').to_pylist()
    out = []
    for i in range(len(sub)):
        kind = None
        if sub[i] == 'road' and cls[i] in ROADS:
            kind = 'road:' + cls[i]
        elif sub[i] == 'rail' and (cls[i] in RAILS or cls[i] is None):
            kind = 'rail'
        if kind:
            for ln in _wkb_lines(geo[i]):
                out.append([kind, np.round(ln, 6).tolist()])
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix('.tmp')
    tmp.write_text(json.dumps(out))
    tmp.replace(path)
    return out, f.got


def lines(s, w, n, e, cache: Path, log=print):
    """the main roads and the railways over a box of degrees: a list of (kind, (n, 2) lon/lat array), kind
    'road:<class>' or 'rail'"""
    cdir = cache / 'overture'
    ix = _seg_index(cdir, log)
    hits = [g for g in ix['groups'] if g[3] <= e and g[5] >= w and g[4] <= n and g[6] >= s]
    new = [g for g in hits if not (cdir / 'groups' / (re.sub(r'[^A-Za-z0-9]+', '_', g[0].split('/')[-1])[:60]
                                                       + f'_{g[2]}.json')).exists()]
    if new:
        log(f'  Overture: reading {len(new)} pieces of its road files (about {len(new) * 9} MB, once)')
    out, got = [], 0
    for k, size, g, *_ in hits:
        ls, n_got = _group_lines(k, size, g, cdir)
        got += n_got
        for kind, c in ls:
            a = np.asarray(c)
            if a[:, 0].max() >= w and a[:, 0].min() <= e and a[:, 1].max() >= s and a[:, 1].min() <= n:
                out.append((kind, a))
    return out


# ===================================================================== Overture's water (OpenStreetMap's)
WATER_LINES = {'river': 'river', 'canal': 'river', 'stream': 'stream'}   # (class: what the game draws it as)
WATER_NOT = ('swimming_pool', 'fountain', 'reflecting_pool', 'fish_pass', 'wastewater', 'drain', 'ditch')
WATER_AREA_MIN = 2000.0                 # m2: a water smaller than this the radar does not resolve (10 m pixels)


def _wkb_parts(wkb):
    """the parts of a WKB geometry: (kind, rings), kind 'line' (one ring: its points) or 'area' (the outer ring,
    then the holes), each ring a (n, 2) lon, lat array"""
    import struct
    out = []

    def geom(off):
        bo = '<' if wkb[off] == 1 else '>'
        t = struct.unpack(bo + 'I', wkb[off + 1:off + 5])[0] % 1000
        off += 5
        if t == 2:
            n = struct.unpack(bo + 'I', wkb[off:off + 4])[0]
            out.append(('line', [np.frombuffer(wkb, dtype=bo + 'f8', count=2 * n, offset=off + 4).reshape(n, 2)]))
            return off + 4 + 16 * n
        if t == 3:
            rings = []
            nr = struct.unpack(bo + 'I', wkb[off:off + 4])[0]
            off += 4
            for _ in range(nr):
                n = struct.unpack(bo + 'I', wkb[off:off + 4])[0]
                rings.append(np.frombuffer(wkb, dtype=bo + 'f8', count=2 * n, offset=off + 4).reshape(n, 2))
                off += 4 + 16 * n
            out.append(('area', rings))
            return off
        if t in (4, 5, 6, 7):
            n = struct.unpack(bo + 'I', wkb[off:off + 4])[0]
            off += 4
            for _ in range(n):
                off = geom(off)
            return off
        raise ValueError(f'WKB type {t}')
    try:
        geom(0)
    except (ValueError, struct.error):
        pass
    return out


def _area_m2(ring):
    lat = math.radians(float(ring[:, 1].mean()))
    x = ring[:, 0] * 111320.0 * math.cos(lat)
    y = ring[:, 1] * 110574.0
    return abs(float(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1)))) / 2.0


def _group_water(k, size, g, cdir):
    """the waters of one row group of Overture's water files: [kind, rings] (cached: any area reuses it)"""
    import pyarrow.parquet as pq
    path = cdir / 'water' / (re.sub(r'[^A-Za-z0-9]+', '_', k.split('/')[-1])[:60] + f'_{g}.json')
    if path.exists():
        return json.loads(path.read_text()), 0
    f = _Range(f'{BUCKET}/{k}', size)
    pf = pq.ParquetFile(io.BufferedReader(f, buffer_size=1 << 20))
    t = pf.read_row_group(g, columns=['geometry', 'subtype', 'class'])
    sub, cls, geo = t.column('subtype').to_pylist(), t.column('class').to_pylist(), t.column('geometry').to_pylist()
    out = []
    for i in range(len(sub)):
        if cls[i] in WATER_NOT or sub[i] in ('ocean', 'physical'):
            continue
        for kind, rings in _wkb_parts(geo[i]):
            if kind == 'line':
                if cls[i] in WATER_LINES:
                    out.append([WATER_LINES[cls[i]], [np.round(rings[0], 6).tolist()]])
            elif _area_m2(rings[0]) >= WATER_AREA_MIN:
                out.append(['area', [np.round(r, 6).tolist() for r in rings]])
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix('.tmp')
    tmp.write_text(json.dumps(out))
    tmp.replace(path)
    return out, f.got


def water(s, w, n, e, cache: Path, log=print):
    """the waters over a box of degrees: a list of (kind, rings), kind 'river', 'stream' (lines: one ring) or
    'area' (lakes, reservoirs, the wide rivers' water: the outer ring, then the holes); rings (n, 2) lon, lat"""
    cdir = cache / 'overture'
    ix = _index(cdir, 'theme=base/type=water', 'water.json', 'water', log)
    hits = [g for g in ix['groups'] if g[3] <= e and g[5] >= w and g[4] <= n and g[6] >= s]
    log(f'  Overture: {len(hits)} pieces of its water files over the area')
    out = []
    for k, size, g, *_ in hits:
        for kind, rings in _group_water(k, size, g, cdir)[0]:
            a = np.asarray(rings[0])
            if a[:, 0].max() >= w and a[:, 0].min() <= e and a[:, 1].max() >= s and a[:, 1].min() <= n:
                out.append((kind, [np.asarray(r) for r in rings]))
    return out


# ===================================================================== Overture's buildings
BUILDINGS_CREDIT = 'OpenStreetMap contributors, Microsoft and others (building footprints via Overture Maps, ODbL)'


def _outer(wkb):
    """the outer ring ((n, 2) lon, lat, the closing point dropped) of a WKB polygon, or of a multipolygon's first
    polygon; None otherwise"""
    import struct
    bo = '<' if wkb[0] == 1 else '>'
    t = struct.unpack(bo + 'I', wkb[1:5])[0] % 1000
    off = 5
    if t == 6:
        off += 4
        bo = '<' if wkb[off] == 1 else '>'
        t = struct.unpack(bo + 'I', wkb[off + 1:off + 5])[0] % 1000
        off += 5
    if t != 3:
        return None
    n = struct.unpack(bo + 'I', wkb[off + 4:off + 8])[0]
    r = np.frombuffer(wkb, dtype=bo + 'f8', count=2 * n, offset=off + 8).reshape(n, 2)
    return r[:-1] if n > 3 and (r[0] == r[-1]).all() else r


def _group_buildings(k, size, g, cdir):
    """the outer rings of one row group of Overture's building files (cached as .npz: any area reuses it): counts
    (int32, points a building) and points (float64 lon, lat)"""
    import pyarrow.parquet as pq
    path = cdir / 'buildings' / (re.sub(r'[^A-Za-z0-9]+', '_', k.split('/')[-1])[:60] + f'_{g}.npz')
    if path.exists():
        z = np.load(path)
        return z['counts'], z['points'], 0
    f = _Range(f'{BUCKET}/{k}', size)
    pf = pq.ParquetFile(io.BufferedReader(f, buffer_size=1 << 20))
    t = pf.read_row_group(g, columns=['geometry'])
    counts, pts = [], []
    for wkb in t.column('geometry').to_pylist():
        r = _outer(wkb) if wkb else None
        if r is not None and len(r) >= 3:
            counts.append(len(r))
            pts.append(r)
    counts = np.asarray(counts, np.int32)
    points = np.concatenate(pts, 0) if pts else np.zeros((0, 2))
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix('.tmp.npz')
    np.savez_compressed(tmp, counts=counts, points=points)
    tmp.replace(path)
    return counts, points, f.got


def buildings(s, w, n, e, cache: Path, log=print):
    """the buildings whose centre lies in a box of degrees: (counts, points), counts the points of each one's outer
    ring, points (m, 2) lon, lat"""
    cdir = cache / 'overture'
    ix = _index(cdir, 'theme=buildings/type=building', 'buildings.json', 'building', log)
    hits = [g for g in ix['groups'] if g[3] <= e and g[5] >= w and g[4] <= n and g[6] >= s]
    new = [g for g in hits if not (cdir / 'buildings' / (re.sub(r'[^A-Za-z0-9]+', '_', g[0].split('/')[-1])[:60]
                                                          + f'_{g[2]}.npz')).exists()]
    if new:
        log(f'  Overture: reading {len(new)} pieces of its building files (some 20 MB each, once)')
    cs, ps = [], []
    with ThreadPoolExecutor(8) as ex:
        for counts, points, _ in ex.map(lambda h: _group_buildings(h[0], h[1], h[2], cdir), hits):
            if not len(counts):
                continue
            first = np.concatenate([[0], np.cumsum(counts)[:-1]])
            c = np.add.reduceat(points, first, axis=0) / counts[:, None]
            keep = (c[:, 0] >= w) & (c[:, 0] <= e) & (c[:, 1] >= s) & (c[:, 1] <= n)
            if keep.any():
                m = np.repeat(keep, counts)
                cs.append(counts[keep])
                ps.append(points[m])
    if not cs:
        return np.zeros(0, np.int32), np.zeros((0, 2))
    return np.concatenate(cs), np.concatenate(ps, 0)


# ===================================================================== Overture's places' names
PLACES = ('city', 'town', 'village', 'hamlet')     # (localities' classes kept, biggest first)


def _group_places(k, size, g, cdir):
    """the localities of one row group of Overture's division files: [class, name, population, lon, lat] (cached)"""
    import pyarrow.parquet as pq
    path = cdir / 'places' / (re.sub(r'[^A-Za-z0-9]+', '_', k.split('/')[-1])[:60] + f'_{g}.json')
    if path.exists():
        return json.loads(path.read_text(encoding='utf-8'))
    f = _Range(f'{BUCKET}/{k}', size)
    pf = pq.ParquetFile(io.BufferedReader(f, buffer_size=1 << 20))
    t = pf.read_row_group(g, columns=['subtype', 'class', 'names.primary', 'population', 'bbox'])
    sub, cls = t.column('subtype').to_pylist(), t.column('class').to_pylist()
    names, pop = t.column('names').to_pylist(), t.column('population').to_pylist()
    bb = t.column('bbox').combine_chunks()
    x = (bb.field('xmin').to_numpy() + bb.field('xmax').to_numpy()) / 2
    y = (bb.field('ymin').to_numpy() + bb.field('ymax').to_numpy()) / 2
    out = []
    for i in range(len(sub)):
        if sub[i] == 'locality' and cls[i] in PLACES and names[i] and names[i].get('primary'):
            out.append([cls[i], names[i]['primary'], pop[i], round(float(x[i]), 6), round(float(y[i]), 6)])
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix('.tmp')
    tmp.write_text(json.dumps(out, ensure_ascii=False), encoding='utf-8')
    tmp.replace(path)
    return out


def places(s, w, n, e, cache: Path, log=print):
    """the towns, villages and hamlets over a box of degrees (OpenStreetMap's, via Overture's divisions): a list of
    [class, name, population or None, lon, lat]"""
    cdir = cache / 'overture'
    ix = _index(cdir, 'theme=divisions/type=division', 'divisions.json', 'division', log)
    hits = [g for g in ix['groups'] if g[3] <= e and g[5] >= w and g[4] <= n and g[6] >= s]
    out = []
    for k, size, g, *_ in hits:
        for p in _group_places(k, size, g, cdir):
            if w <= p[3] <= e and s <= p[4] <= n:
                out.append(p)
    return out
