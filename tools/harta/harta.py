"""The game's map tool (Adrian, 13 Dec 2026: "a tool like studio.bat, here, separately... we are getting into details
only for the game and I don't want to mix them"): a small server on this computer and a page in the browser, where
the game's map is planned and made in tiles. The heavy work (the preparation, Blender's tiles) will be painted-map's
engine (map3d/diorama/ortho.py on its main branch), called as a library; the game's own layers (the Mother's radar)
are drawn here.

    python tools/harta/harta.py [--data <folder>] [--port 8741] [--no-browser]

Step 1 (13 Dec): the area on the relief, the fixed grid's tiles it needs in the game's view (geo.py), the plan
saved. Step 2: the radar layer (radar.py), rendered tile by tile in the background, stopped and resumed at will, into
<data>/tiles/radar/<size>/<id>.jpg; view.html shows the rendered tiles joined. Step 3 (16 Dec): the final layer
(final.py): painted-map's realistic look on the same tiles, cut out of the final renders made already, the rest
rendered by its Blender (--painted-map <folder>; by default beside project-odyssey). Its data: a
folder outside the game's code (by default "harta" beside the project-odyssey folder): <data>/<map>/plan.json, and
<data>/cache (the relief's tiles).
"""
import argparse
import json
import re
import socket
import sys
import threading
import time
import urllib.request
import webbrowser
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import geo  # noqa: E402
import radar  # noqa: E402
import products  # noqa: E402
import projects  # noqa: E402
import final  # noqa: E402
import nest  # noqa: E402
import sources  # noqa: E402
import threading as _th  # noqa: E402
PLACES_LOCK = _th.Lock()

WEB = HERE / 'web'
# the first area (Adrian, 12 Dec: "Piatra Craiului, Bucegi, Brasov as the city"): Rucar to Sacele, Busteni and
# Sinaia to Codlea (south, west, north, east)
DEFAULT = dict(name='Odyssey', rect=[45.36, 25.10, 45.70, 25.72], tile_m=4000.0, mpp=1.0, sun='09:30',
               season='summer')
MPP = (0.05, 0.1, 0.5, 1.0, 2.0)
FINEST_TILE = {0.05: 100.0, 0.1: 1000.0}      # (0.1 m a pixel, a test: 1 km tiles only, 10000 x 5735 px each; 2 km would be 20000,
#                                  4 and 8 km past what a JPEG holds; or 100 m ones, 1000 x 574 px;
#                                  0.05 m, the car game's own: 100 m ones alone, 2000 x 1147 px, Adrian, 28 Dec 2026)
MOST_SMALL = 900                 # 100 m tiles in a map at most (3 x 3 km)
TILE_M = geo.TILE_SIZES


def is_painted_map(p):
    return p is not None and (Path(p) / 'engine' / 'panorama.py').is_file()


def find_painted_map(data: Path, asked=None):
    """painted-map's folder: the one asked for, the one found before (<data>/settings.json), else looked for where
    it usually is: beside project-odyssey, or beside a studio.bat in the home folder, the desktop, the documents or
    the downloads (one folder down at most)"""
    if asked and is_painted_map(asked):
        return Path(asked).resolve()
    try:
        saved = json.loads((data / 'settings.json').read_text(encoding='utf-8')).get('painted_map')
        if is_painted_map(saved):
            return Path(saved)
    except (OSError, ValueError):
        pass
    home = Path.home()
    roots = [HERE.parents[2], HERE.parents[3], data.parent, home]
    for d in ('Desktop', 'Documents', 'Downloads', 'OneDrive/Desktop', 'OneDrive/Documents'):
        roots.append(home / d)
    for r in roots:
        if is_painted_map(r / 'painted-map'):
            return (r / 'painted-map').resolve()
    for r in roots[3:]:
        try:
            for c in sorted(r.iterdir()):
                if c.is_dir() and is_painted_map(c / 'painted-map'):
                    return (c / 'painted-map').resolve()
        except OSError:
            pass
    return None


def _git(pm, *a, timeout=60):
    import subprocess
    try:
        p = subprocess.run(['git', '-C', str(pm), *a], capture_output=True, text=True, encoding='utf-8',
                           errors='replace', timeout=timeout)
        return p.returncode, p.stdout.strip(), p.stderr.strip()
    except (OSError, subprocess.SubprocessError) as ex:
        return 1, '', str(ex)


def pm_version(pm):
    """painted-map's version: 'main, 1a2b3c4 of 16 Dec 2026 10:30' ('' when it is no git clone)"""
    if not pm or not (Path(pm) / '.git').exists():
        return ''
    rc, br, _ = _git(pm, 'rev-parse', '--abbrev-ref', 'HEAD', timeout=10)
    rc2, v, _ = _git(pm, 'log', '-1', '--format=%h of %cd', '--date=format:%d %b %Y %H:%M', timeout=10)
    return f'{br}, {v}' if not rc and not rc2 else ''


def pm_update(pm, log):
    """painted-map brought to the latest main before a render (Adrian, 16 Dec 2026: "make it update itself"), as
    studio.bat does; a version of another branch (studio.bat <its name>, a test) is left as it is, and so is the
    code when GitHub does not answer"""
    if not (Path(pm) / '.git').exists():
        log(f'  painted-map: not a git clone, used as it is ({pm})')
        return
    rc, br, err = _git(pm, 'rev-parse', '--abbrev-ref', 'HEAD', timeout=10)
    if rc:
        log(f'  painted-map: its version could not be read ({err[:120]}), used as it is')
        return
    if br != 'main':
        log(f'  painted-map: on the version "{br}" (not main), left as it is: {pm_version(pm)}')
        return
    old = pm_version(pm)
    rc, _, err = _git(pm, 'fetch', '--quiet', 'origin', 'main', timeout=120)
    if rc:
        log(f'  painted-map: no answer from GitHub, the version it has: {old}')
        return
    rc, n, _ = _git(pm, 'rev-list', '--count', 'HEAD..origin/main', timeout=10)
    if not rc and n == '0':
        log(f'  painted-map: the latest main already ({old})')
        return
    rc, _, err = _git(pm, 'checkout', '--quiet', '-B', 'main', 'origin/main')
    if rc:
        log(f'  painted-map: could not be updated ({err[:160]}), the version it has: {old}')
        return
    log(f'  painted-map updated to the latest main: {pm_version(pm)} (was {old})')


FINALS = {'final': 'full', 'final_light': 'light'}      # the final layer's qualities (final.QUALITIES)


def slug(name):
    return re.sub(r'[^a-z0-9]+', '-', name.lower()).strip('-') or 'map'


class Tool:
    MPP, FINALS = MPP, FINALS                      # (for projects.py)

    def __init__(self, data: Path, pm: Path = None):
        self.data = data
        self.pm = pm                               # painted-map's folder (the final layer's renders), or None
        self.proc = None
        self.cache = data / 'cache' / 'dem'
        self.lock = threading.Lock()
        self.job = dict(running=False, layer='', done=0, total=0, current='', msg='', log=[], t0=0, per=0)
        self.stop = threading.Event()
        self.nest_lock = threading.Lock()

    # ------------------------------------------------------------------ the layers' tiles
    def tile_dir(self, layer, tile_m, mpp):
        if layer in FINALS:
            return final.tile_dir(self.data, tile_m, mpp, FINALS[layer])
        return radar.tile_dir(self.data, tile_m, mpp, layer)

    def tile_url(self, layer, tile_m, mpp):
        return final.tile_url(tile_m, mpp, FINALS[layer]) if layer in FINALS else radar.tile_url(tile_m, mpp, layer)

    def dirs(self, layer, mpp):
        """a layer's folders, every size's, at a number of metres a pixel"""
        return {T: self.tile_dir(layer, T, mpp) for T in TILE_M}

    def done(self, layer, tile_m, mpp, drafts=False):
        """the tiles made, at this size or at another (nest.py: cut out of a coarser one, joined from finer ones);
        of the final layer, without its drafts (cut from a coarser render: shown, but to be rendered still) unless
        asked"""
        got = nest.made(self.dirs(layer, mpp), tile_m)
        return sorted(k for k, (draft, _) in got.items() if drafts or layer != 'final' or not draft)

    def names(self, layer, tile_m, mpp):
        """the towns', villages' and hamlets' names over a layer's rendered tiles (Adrian, 24 Dec 2026: "at harta.bat,
        put the places' names too, so I can find my way better"), each where it is in the oblique picture: u (east)
        and v (the picture's up, geo's), and whether a ridge south of it hides it from the view. Only the map tool's
        page shows them; the game's maps stay unnamed (Adrian, 20 Dec 2026)"""
        ids = self.done(layer, tile_m, mpp, drafts=True)
        if not ids:
            return []
        key = (layer, tile_m, mpp, tuple(ids))
        if getattr(self, '_names_key', None) == key:
            return self._names
        import numpy as np
        T, R, U_OFF, V_OFF = geo.grid(tile_m)
        rc = [tuple(map(int, i.split('-'))) for i in ids]
        r0, r1 = min(a for a, _ in rc), max(a for a, _ in rc)
        c0, c1 = min(b for _, b in rc), max(b for _, b in rc)
        p = np.radians(geo.PITCH)
        sp, cp = float(np.sin(p)), float(np.cos(p))
        x0, x1 = c0 * T - U_OFF, (c1 + 1) * T - U_OFF
        v0, v1 = r0 * R - V_OFF, (r1 + 1) * R - V_OFF
        y0, y1 = (v0 - geo.Z_HI * cp) / sp, (v1 - geo.Z_LO * cp) / sp
        loc = geo.Local(*geo.ORIGIN)
        s, w = (float(a) for a in loc.ll(x0, y0))
        n, e = (float(a) for a in loc.ll(x1, y1))
        ps = sources.places(s, w, n, e, self.data / 'cache', print)
        out = []
        if ps:
            rel = geo.Relief(self.cache, s - 0.05, w, n, e)
            lon = np.asarray([q[3] for q in ps], float)
            lat = np.asarray([q[4] for q in ps], float)
            x, y = loc.xy(lat, lon)
            x, y = np.asarray(x, float), np.asarray(y, float)
            z = rel.at(lat, lon).astype(np.float64)
            hid = products._hidden(loc, rel.at, x, y, z)
            v = y * sp + z * cp
            have = set(ids)
            for q, u, vv, hh in zip(ps, x, v, hid):
                r, c = int(np.floor((vv + V_OFF) / R)), int(np.floor((u + U_OFF) / T))
                if geo.tile_id(r, c) in have:
                    out.append(dict(n=q[1], c=q[0], pop=q[2], u=round(float(u), 1), v=round(float(vv), 1),
                                    hidden=bool(hh > 15.0)))
        self._names_key, self._names = key, out
        return out

    def write_tile(self, layer, tile_m, mpp, tid):
        """a tile another size has, written into this size's folder (the first time it is wanted)"""
        dirs = self.dirs(layer, mpp)
        got = nest.made(dirs, tile_m)
        if tid not in got:
            return False
        with self.nest_lock:
            return nest.write(dirs, tile_m, mpp, tid, got[tid][1], got[tid][0], meta=layer in FINALS)

    def layer_of_dir(self, name):
        for layer in ('radar', *FINALS):
            if self.tile_url(layer, 4000, 1).split('/')[2] == name:
                return layer
        return None

    def _map_ids(self, g, T):
        """the ids of size T over this map's tiles: a finer size's in them, a coarser size's that holds them"""
        tm, out = g['tile_m'], set()
        for t in g['tiles']:
            r, c = t['r'], t['c']
            if T <= tm:
                f = int(round(tm / T))
                out.update(geo.tile_id(r * f + i, c * f + j) for i in range(f) for j in range(f))
            else:
                f = int(round(T / tm))
                out.add(geo.tile_id(r // f, c // f))
        return out

    def wipe(self, layer, g, mpps=None):
        """this map's tiles of a layer deleted, at every size (nest.py would cut or join them back from another
        size's otherwise) and at the metres a pixel given (all by default): (files, bytes)"""
        n = b = 0
        with self.nest_lock:
            for mpp in mpps or MPP:
                for T, d in self.dirs(layer, mpp).items():
                    if not d.exists():
                        continue
                    for tid in self._map_ids(g, T):
                        for f in (d / f'{tid}.jpg', d / f'{tid}_s.jpg', d / f'{tid}.json'):
                            if f.exists():
                                b += f.stat().st_size
                                f.unlink()
                                n += 1
        return n, b

    def _current(self):
        """the tile folders the code renders into now: {layer folder: its version folder}"""
        cur = {}
        for layer in ('radar', *FINALS):
            _, _, name, v = self.tile_url(layer, 4000, 1).split('/')[:4]
            cur[name] = v
        for d in (products.forest_dir(self.data), products.settlements_dir(self.data)):
            cur[d.parent.parent.name] = d.parent.name
        return cur

    def usage(self):
        """what the data folder holds, in MB: each layer's tiles now and its old versions', the AI's products, the
        downloads (cache)"""
        def mb(p):
            return round(sum(f.stat().st_size for f in p.rglob('*') if f.is_file()) / 1e6, 1) if p.exists() else 0
        cur, out = self._current(), {}
        t = self.data / 'tiles'
        for d in sorted(t.iterdir()) if t.exists() else []:
            if d.is_dir():
                out[d.name] = dict(now=sum(mb(v) for v in d.iterdir() if v.name == cur.get(d.name)),
                                   old=sum(mb(v) for v in d.iterdir() if v.name != cur.get(d.name)))
        return dict(tiles=out, products=mb(self.data / 'products'), cache=mb(self.data / 'cache'))

    def delete(self, q):
        """the page's "Delete" buttons: what = map (this map's tiles of the layers given, every size and metres a
        pixel), old (the tiles of versions the code no longer makes), all (every map's tiles and the AI's products;
        the plans, the downloads and the settings kept), cache (the downloads: fetched again when needed)"""
        import shutil
        if self.job['running']:
            return dict(error='a render is running: stop it first')
        what = q.get('what')
        if what == 'project':                      # (a whole map: projects.py; dry: only what it would be)
            return projects.delete(self, q.get('key'), dry=bool(q.get('dry')))
        before = self.usage()
        if what == 'map':
            layers = [x for x in q.get('layers', []) if x in ('radar', *FINALS)]
            if not layers:
                return dict(error='no layer chosen')
            g = self.plan(q)
            n, b = 0, 0
            for layer in layers:
                dn, db = self.wipe(layer, g)
                n, b = n + dn, b + db
            return dict(ok=True, msg=f'deleted {n} files ({b / 1e6:.0f} MB): {", ".join(layers)} of "{g["name"]}"')
        with self.nest_lock:
            if what == 'old':
                cur = self._current()
                t = self.data / 'tiles'
                for d in t.iterdir() if t.exists() else []:
                    for v in d.iterdir() if d.is_dir() else []:
                        if v.is_dir() and v.name != cur.get(d.name):
                            shutil.rmtree(v, ignore_errors=True)
                mb_ = sum(x['old'] for x in before['tiles'].values())
                return dict(ok=True, msg=f'deleted the old versions\' tiles ({mb_:.0f} MB)')
            if what == 'all':
                for d in (self.data / 'tiles', self.data / 'products'):
                    shutil.rmtree(d, ignore_errors=True)
                mb_ = sum(x['now'] + x['old'] for x in before['tiles'].values()) + before['products']
                return dict(ok=True, msg=f'deleted every tile and the AI\'s data ({mb_:.0f} MB); the plans kept')
            if what == 'cache':
                shutil.rmtree(self.data / 'cache', ignore_errors=True)
                return dict(ok=True, msg=f'deleted the downloads ({before["cache"]:.0f} MB): fetched again when needed')
        return dict(error=f'unknown: {what}')

    def render(self, q):
        if self.job['running']:
            return dict(error='a render is already running')
        layer = q.get('layer', 'radar')
        if layer not in ('radar', *FINALS):
            return dict(error=f'the layer {layer} is not made yet')
        if layer in FINALS and not is_painted_map(self.pm):
            return dict(error='painted-map\'s folder is not found (the final look is its Blender\'s): write where it '
                              'is above (the folder studio.bat made, "painted-map") and press "Use"')
        g = self.plan(q)
        if q.get('again'):                         # (asked: this map's tiles of this layer rendered anew, at
            self.wipe(layer, g, (g['mpp'],))       # every size: no other size's old tile brings them back)
        have = set() if q.get('again') else set(self.done(layer, g['tile_m'], g['mpp']))
        todo = [(t['r'], t['c']) for t in g['tiles'] if t['id'] not in have]
        if not todo:
            return dict(ok=True, msg='every tile of this map is rendered already')
        self.stop.clear()
        self.job = dict(running=True, layer=layer, done=0, total=len(todo), current='', msg='reading the data...',
                        log=[], t0=time.time(), per=0, tile_m=g['tile_m'], mpp=g['mpp'])
        run = self._run_final if layer in FINALS else self._run
        self.plan_now = g
        if not (self.data / slug(g['name']) / 'plan.json').exists():
            self.save(q)                           # (a map rendered is a map kept: in the lists, to open or delete)
        threading.Thread(target=run, args=(layer, todo, g['tile_m'], g['mpp']), daemon=True).start()
        return dict(ok=True, total=len(todo))

    def _log(self, m):
        print(m, flush=True)
        self.job['log'] = (self.job['log'] + [m.strip()])[-8:]
        self.job['msg'] = m.strip()

    def _run(self, layer, todo, tile_m, mpp):
        j = self.job
        try:
            gd = radar.Ground(todo, tile_m, self.data / 'cache', log=self._log)
            out = radar.tile_dir(self.data, tile_m, mpp, layer)
            t0 = time.time()
            for i, (r, c) in enumerate(todo):
                if self.stop.is_set():
                    self._log(f'  stopped: {i} of {len(todo)} tiles rendered, the rest waits')
                    break
                tid = geo.tile_id(r, c)
                j['current'] = tid
                self._log(f'  tile {tid} ({i + 1} of {len(todo)})')
                radar.save(radar.render(gd, r, c, tile_m, mpp), out / f'{tid}.jpg')
                j['done'] = i + 1
                j['per'] = (time.time() - t0) / (i + 1)
            else:
                self._log(f'  done: {len(todo)} tiles in {(time.time() - j["t0"]) / 60:.1f} min')
        except Exception as ex:                    # noqa: BLE001 (the page says it)
            import traceback
            traceback.print_exc()
            self._log(f'  stopped by an error: {type(ex).__name__}: {ex}')
        j['running'] = False
        j['current'] = ''

    def _popen(self, *a, **k):
        import subprocess
        self.proc = subprocess.Popen(*a, **k)
        return self.proc

    def halt(self):
        self.stop.set()
        p = self.proc
        if p is not None and p.poll() is None:     # (a Blender render: stopped now, its finished squares kept)
            p.terminate()
        f = getattr(self, 'child_pid', None)       # (painted-map's ortho.py: its Blender, a process of its own)
        try:
            if f and Path(f).exists():
                import os
                import signal
                os.kill(int(Path(f).read_text().strip()), signal.SIGTERM)
        except (OSError, ValueError):
            pass

    def _run_final(self, layer, todo, tile_m, mpp):
        """the final layer: first every tile the renders made already cover (cut out: seconds), then the others one by
        one, each a render of its own (painted-map's Blender: some 20 min a 4 km tile at 1 m)"""
        j = self.job
        quality = FINALS[layer]
        try:
            made = set()
            if quality == 'full':                  # (the final renders made before: the full look's)
                bl = final.blocks(self.pm, self._log)
                made = set(final.cut(self.data, self.pm, todo, tile_m, mpp, bl=bl, log=self._log, stop=self.stop))
            j['done'] = len(made)
            left = [t for t in todo if geo.tile_id(*t) not in made]
            if left:
                pm_update(self.pm, self._log)
            eng = final.engine_of(self.pm) if left else None
            if left and eng is None:
                self._log(f'  {len(left)} tiles to render, but this painted-map renders none of the game\'s tiles: '
                          f'update it (studio.bat) and try again')
            if left and eng == 'ortho':
                self._ortho(left, tile_m, mpp, len(todo), quality)
                left = []
            t0 = time.time()
            for i, (r, c) in enumerate(left if eng == 'map_render' and quality == 'full' else []):
                if self.stop.is_set():
                    break
                tid = geo.tile_id(r, c)
                j['current'] = tid
                self._log(f'  tile {tid} ({j["done"] + 1} of {len(todo)}): a render of its own')
                if final.render_tile(self.data, self.pm, r, c, tile_m, mpp, log=self._log, popen=self._popen):
                    j['done'] += 1
                j['per'] = (time.time() - t0) / (i + 1)
            if self.stop.is_set():
                self._log(f'  stopped: {j["done"]} of {len(todo)} tiles made, the rest waits')
            else:
                self._log(f'  done: {j["done"]} of {len(todo)} tiles made, in {(time.time() - j["t0"]) / 60:.1f} min'
                          + ('' if j['done'] == len(todo) else ' (the others: the lines above)'))
        except Exception as ex:                    # noqa: BLE001 (the page says it)
            import traceback
            traceback.print_exc()
            self._log(f'  stopped by an error: {type(ex).__name__}: {ex}' if not self.stop.is_set() else
                      f'  stopped: {j["done"]} of {len(todo)} tiles made, the rest waits')
        self.proc = None
        self.child_pid = None
        j['running'] = False
        j['current'] = ''

    def _ortho(self, left, tile_m, mpp, total, quality='full'):
        """the tiles through painted-map's Map tiles (final.py ortho, a process of its own: Stop ends it and its
        Blender); a project of its own for this map, its area the ground of all the map's tiles"""
        import subprocess
        j, g = self.job, self.plan_now
        lo = [q[0] for t in g['tiles'] for q in t['ring']]
        la = [q[1] for t in g['tiles'] for q in t['ring']]
        rect = (min(la) - 0.015, min(lo) - 0.02, max(la) + 0.015, max(lo) + 0.02)
        ms = slug(g['name'])
        self.child_pid = self.pm / 'projects' / final.project_name(ms, quality, mpp, tile_m) / 'maptiles' / 'child.pid'
        cmd = [sys.executable, '-u', str(HERE / 'final.py'), str(self.data), str(self.pm), 'ortho',
               *[geo.tile_id(r, c) for r, c in left], '--map', ms, '--name', g['name'],
               '--rect', ','.join(f'{v:.5f}' for v in rect), '--tile_m', repr(tile_m), '--mpp', repr(mpp),
               '--quality', quality]
        self._log(f'  {len(left)} tiles to render through painted-map\'s Map tiles (its project '
                  f'{final.project_name(ms, quality, mpp, tile_m)})')
        p = self._popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding='utf-8',
                        errors='replace', bufsize=1)
        tail, t0, n0 = [], time.time(), j['done']
        keep = ('rendering', 'cut from', 'outside', 'chunk ', 'project', 'stopped', 'Error', 'error', 'Traceback',
                'downloading', 'the whole area', 'tile ')
        for line in p.stdout:
            line = line.rstrip()
            tail = (tail + [line])[-15:]
            if ': rendering' in line:
                j['current'] = line.strip().split(':')[0]
            if ': cut from' in line:
                j['done'] += 1
                j['per'] = (time.time() - t0) / max(1, j['done'] - n0)
            if any(w in line for w in keep) and 'EGL' not in line and 'EW initialization' not in line:
                self._log(line[:200])
            elif line.strip():                     # (every other line: in this window, and the page's last line, so
                print(line, flush=True)            #  a long step, the data's download, shows it is going on)
                j['msg'] = line.strip()[:200]
        if p.wait() != 0 and not self.stop.is_set():
            for line in tail:
                self._log('    | ' + line[:200])
            raise RuntimeError(f'painted-map\'s render stopped (code {p.returncode}): the lines above, and this '
                               f'window\'s')
        self.child_pid = None

    def maps(self):
        out = []
        for f in sorted(self.data.glob('*/plan.json')):
            try:
                p = json.loads(f.read_text(encoding='utf-8'))
                out.append(dict(slug=f.parent.name, name=p.get('name', f.parent.name)))
            except (OSError, ValueError):
                pass
        return out

    def load(self, s):
        f = self.data / s / 'plan.json'
        return json.loads(f.read_text(encoding='utf-8')) if f.exists() else None

    def settings(self, q):
        s = dict(DEFAULT)
        s.update({k: q[k] for k in DEFAULT if k in q})
        s['rect'] = [float(v) for v in s['rect']]
        if s['rect'][0] > s['rect'][2]:
            s['rect'][0], s['rect'][2] = s['rect'][2], s['rect'][0]
        if s['rect'][1] > s['rect'][3]:
            s['rect'][1], s['rect'][3] = s['rect'][3], s['rect'][1]
        s['tile_m'] = min(TILE_M, key=lambda t: abs(t - float(s['tile_m'])))
        s['mpp'] = min(MPP, key=lambda m: abs(m - float(s['mpp'])))
        if s['mpp'] in FINEST_TILE:
            s['tile_m'] = min(s['tile_m'], FINEST_TILE[s['mpp']])
        else:
            s['tile_m'] = max(s['tile_m'], 1000.0)       # (100 m: at 0.1 and 0.05 m a pixel alone)
        return s

    def plan(self, q):
        s = self.settings(q)
        if s['tile_m'] < 1000:                               # (100 m tiles: a small area's; a county's are millions)
            a, b, c, d = s['rect']
            xy = geo.Local(0.5 * (a + c), 0.5 * (b + d)).xy
            (x0, y0), (x1, y1) = xy(a, b), xy(c, d)
            n = float((x1 - x0) * (y1 - y0)) / s['tile_m'] ** 2
            if n > MOST_SMALL:
                raise ValueError(f'about {n:,.0f} tiles of {s["tile_m"]:g} m here, too many (at most {MOST_SMALL:,}): '
                                 'draw the corners closer, or press "Test here"')
        with self.lock:
            g = geo.plan(s['rect'], s['tile_m'], s['mpp'], self.cache)
        g.update(name=s['name'], sun=s['sun'], season=s['season'])
        W, H = g['tile_px']
        n = len(g['tiles'])
        g['pixels'] = n * W * H
        g['disk_mb'] = round(n * W * H * 0.35 / 1e6)          # (a JPEG of the realistic look: ~0.35 bytes a pixel)
        g['done'] = {}
        for layer in ('radar', *FINALS):
            have = set(self.done(layer, g['tile_m'], g['mpp']))
            g['done'][layer] = [t['id'] for t in g['tiles'] if t['id'] in have]
        have = set(self.done('final', g['tile_m'], g['mpp'], drafts=True))
        g['done']['final_draft'] = [t['id'] for t in g['tiles'] if t['id'] in have and t['id'] not in g['done']['final']]
        g['painted_map'] = str(self.pm) if is_painted_map(self.pm) else ''
        g['painted_map_version'] = pm_version(self.pm) if g['painted_map'] else ''
        return g

    def save(self, q):
        g = self.plan(q)
        d = self.data / slug(g['name'])
        d.mkdir(parents=True, exist_ok=True)
        keep = {k: g[k] for k in ('name', 'rect', 'tile_m', 'mpp', 'pitch', 'origin', 'sun', 'season', 'tile_px',
                                  'area_km', 'zmin', 'zmax')}
        keep['tiles'] = [t['id'] for t in g['tiles']]        # (the fixed grid's ids: the tiles this map needs)
        (d / 'plan.json').write_text(json.dumps(keep, indent=1), encoding='utf-8')
        g['slug'] = d.name
        return g


class Handler(SimpleHTTPRequestHandler):
    tool: Tool = None

    def __init__(self, *a, **k):
        super().__init__(*a, directory=str(WEB), **k)

    def log_message(self, fmt, *args):            # (quiet: only the errors)
        if args and str(args[1])[:1] in '45':
            sys.stderr.write('  ' + fmt % args + '\n')

    def end_headers(self):                        # (the page always from the code as it is now: no stale copy)
        self.send_header('Cache-Control', 'no-store')
        super().end_headers()

    def _json(self, obj, code=200):
        b = json.dumps(obj).encode('utf-8')
        self.send_response(code)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def do_GET(self):
        if self.path.startswith('/api/maps'):
            return self._json(dict(maps=self.tool.maps(), default=DEFAULT, mpp=MPP, tile_m=TILE_M))
        if self.path.startswith('/api/map/'):
            p = self.tool.load(self.path.split('/')[3].split('?')[0])
            return self._json(p or {}, 200 if p else 404)
        if self.path.startswith('/api/projects'):     # (what can be deleted whole)
            return self._json(projects.listing(self.tool))
        if self.path.startswith('/api/usage'):
            return self._json(self.tool.usage())
        if self.path.startswith('/api/status'):
            return self._json(self.tool.job)
        if self.path.startswith('/api/tiles'):
            from urllib.parse import parse_qs, urlparse
            a = {k: v[0] for k, v in parse_qs(urlparse(self.path).query).items()}
            tm, mpp = float(a.get('tile_m', 4000)), float(a.get('mpp', 1))
            ids = self.tool.done(a.get('layer', 'radar'), tm, mpp, drafts=True)
            T, R, _, _ = geo.grid(tm)
            return self._json(dict(ids=ids, tile_px=[int(round(T / mpp)), int(round(R / mpp))],
                                   dir=self.tool.tile_url(a.get('layer', 'radar'), tm, mpp)))
        if self.path.startswith('/api/places'):             # the places' names on the planning map (index.html)
            from urllib.parse import parse_qs, urlparse
            a = {k: float(v[0]) for k, v in parse_qs(urlparse(self.path).query).items() if k in 'swne'}
            try:
                with PLACES_LOCK:                           # (one reader: Overture's index made once, not per request)
                    ps = sources.places(a['s'], a['w'], a['n'], a['e'], self.tool.cache)
            except Exception as ex:                         # (no network, no Overture: the map without names)
                return self._json(dict(places=[], error=str(ex)))
            return self._json(dict(places=[[c, nm, pop, round(lon, 5), round(lat, 5)] for c, nm, pop, lon, lat in ps]))
        if self.path.startswith('/api/names'):              # the places' names over the rendered tiles (view.html)
            from urllib.parse import parse_qs, urlparse
            a = {k: v[0] for k, v in parse_qs(urlparse(self.path).query).items()}
            tm, mpp = float(a.get('tile_m', 4000)), float(a.get('mpp', 1))
            try:
                names = self.tool.names(a.get('layer', 'radar'), tm, mpp)
            except Exception as ex:                         # (no network, no Overture: the map without names)
                return self._json(dict(names=[], error=str(ex)))
            T, R, U_OFF, V_OFF = geo.grid(tm)
            return self._json(dict(names=names, grid=dict(T=T, R=R, u_off=U_OFF, v_off=V_OFF)))
        if self.path.startswith('/tiles/'):                 # the rendered tiles, from the data folder
            rel = self.path.split('?')[0][len('/tiles/'):]
            f = (self.tool.data / 'tiles' / rel).resolve()
            if (self.tool.data / 'tiles').resolve() in f.parents and not f.is_file():   # (another size has it?)
                m = re.fullmatch(r'([^/]+)/v\d+/(\d+)(k?m)_([\d.]+)m/(\d{3,5}-\d{3,5})(_s)?\.jpg', rel)
                layer = self.tool.layer_of_dir(m.group(1)) if m else None
                if layer:
                    self.tool.write_tile(layer, float(m.group(2)) * (1000 if m.group(3) == 'km' else 1), float(m.group(4)),
                                         m.group(5))
            if (self.tool.data / 'tiles').resolve() not in f.parents or not f.is_file():
                return self._json(dict(error='no such tile'), 404)
            b = f.read_bytes()
            self.send_response(200)
            self.send_header('Content-Type', 'image/jpeg')
            self.send_header('Content-Length', str(len(b)))
            self.end_headers()
            self.wfile.write(b)
            return
        return super().do_GET()

    def do_POST(self):
        n = int(self.headers.get('Content-Length', 0))
        q = json.loads(self.rfile.read(n) or b'{}')
        if self.path == '/api/quit':              # (a newer start of the tool takes over the port)
            self._json(dict(ok=True))
            threading.Thread(target=self.server.shutdown, daemon=True).start()
            return
        try:
            if self.path == '/api/plan':
                return self._json(self.tool.plan(q))
            if self.path == '/api/save':
                return self._json(self.tool.save(q))
            if self.path == '/api/render':
                return self._json(self.tool.render(q))
            if self.path == '/api/delete':
                return self._json(self.tool.delete(q))
            if self.path == '/api/product':       # the AI's products' data, for this map's area (products.py)
                s = self.tool.settings(q)
                with self.tool.lock:
                    r = products.roads_rails(self.tool.data, s['rect'])
                    c = products.contours(self.tool.data, s['rect'])
                    wt = products.water(self.tool.data, s['rect'])
                    f = products.forest(self.tool.data, s['rect'], max(s['tile_m'], 1000.0))
                    b = products.buildings(self.tool.data, s['rect'])
                    st = products.settlements(self.tool.data, s['rect'], max(s['tile_m'], 1000.0))
                    return self._json(dict(ok=True, roads=r, contours=c, water=wt, forest=f, buildings=b,
                                           settlements=st))
            if self.path == '/api/painted_map':   # (the page: painted-map's folder, written by hand)
                p = Path(str(q.get('path', '')).strip().strip('"')).expanduser()
                if not is_painted_map(p):
                    return self._json(dict(error=f'no painted-map in {p} (its engine\\panorama.py is not there)'))
                self.tool.pm = p.resolve()
                f = self.tool.data / 'settings.json'
                try:
                    st = json.loads(f.read_text(encoding='utf-8'))
                except (OSError, ValueError):
                    st = {}
                st['painted_map'] = str(self.tool.pm)
                f.write_text(json.dumps(st, indent=1), encoding='utf-8')
                return self._json(dict(ok=True, path=str(self.tool.pm)))
            if self.path == '/api/stop':
                self.tool.halt()
                return self._json(dict(ok=True))
        except Exception as ex:                    # (the page says it; the server goes on)
            return self._json(dict(error=f'{type(ex).__name__}: {ex}'), 500)
        return self._json(dict(error='unknown'), 404)


class Server(ThreadingHTTPServer):
    allow_reuse_address = False                   # (on Windows it would let two tools share the port, the old one answering)
    daemon_threads = True

    def server_bind(self):
        if hasattr(socket, 'SO_EXCLUSIVEADDRUSE'):
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--data', default=str(HERE.parents[2] / 'harta'))
    ap.add_argument('--port', type=int, default=8741)
    ap.add_argument('--no-browser', action='store_true')
    ap.add_argument('--painted-map', help='painted-map\'s folder (the final layer is rendered by its Blender); by '
                    'default the one used before, or looked for beside project-odyssey, the desktop, the documents')
    a = ap.parse_args()
    data = Path(a.data).resolve()
    data.mkdir(parents=True, exist_ok=True)
    pm = find_painted_map(data, a.painted_map)
    Handler.tool = Tool(data, pm)
    # a tool already running (an older version, a window left open) is asked to stop, so the page is this one's
    try:
        urllib.request.urlopen(urllib.request.Request(f'http://127.0.0.1:{a.port}/api/quit', data=b'{}'), timeout=2)
        time.sleep(1.0)
    except OSError:
        pass
    try:
        srv = Server(('127.0.0.1', a.port), Handler)
    except OSError:
        print(f'\n  Port {a.port} is taken: another map tool is still running (an older window?). Close it and start'
              f' harta.bat again.\n', flush=True)
        sys.exit(1)
    url = f'http://127.0.0.1:{a.port}/'
    print(f'\n  The map tool: {url}\n  Its maps and cache: {data}\n  painted-map (the final layer): '
          f'{pm or "not found (the page asks for its folder)"}\n  (close this window to stop it)\n', flush=True)
    if not a.no_browser:
        threading.Timer(0.8, lambda: webbrowser.open(url)).start()
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == '__main__':
    main()
