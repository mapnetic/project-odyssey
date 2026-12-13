"""The radar layer's data, read over the internet only where a map needs it and kept in <data>/cache:

- ESA WorldCover 10 m (2021): the land cover the satellites see (Sentinel-1's radar and Sentinel-2), cloud-optimised
  GeoTIFFs of 3 x 3 degrees on a public bucket: only the internal tiles under the area are read, by HTTP byte
  ranges (the same way as painted-map's engine/worldcover.py). Licence CC BY 4.0 (WORLDCOVER_CREDIT).
- Overture Maps' transportation segments (roads, railways; OpenStreetMap's, ODbL): GeoParquet files on a public
  bucket, an index of every row group's box made once (its files' footers, ~130 small requests), then only the row
  groups over the area, only the columns needed (as painted-map's engine/footprints.py reads the buildings).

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
    path = cdir / 'segments.json'
    if path.exists():
        return json.loads(path.read_text())
    import pyarrow.parquet as pq
    rel = sorted(p for p in _list('release/', '/') if re.match(r'release/\d{4}-\d\d-\d\d', p))[-1].rstrip('/')
    keys = _list(f'{rel}/theme=transportation/type=segment/')
    log(f'  Overture {rel[8:]}: indexing its {len(keys)} road files (once)...')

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
