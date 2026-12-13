"""The game's map tool (Adrian, 13 Dec 2026: "a tool like studio.bat, here, separately... we are getting into details
only for the game and I don't want to mix them"): a small server on this computer and a page in the browser, where
the game's map is planned and made in tiles. The heavy work (the preparation, Blender's tiles) will be painted-map's
engine (map3d/diorama/ortho.py on its main branch), called as a library; the game's own layers (the Mother's radar)
are drawn here.

    python tools/harta/harta.py [--data <folder>] [--port 8741] [--no-browser]

Step 1 (13 Dec): the area on the relief, the fixed grid's tiles it needs in the game's view (geo.py), the plan
saved. Step 2: the radar layer (radar.py), rendered tile by tile in the background, stopped and resumed at will, into
<data>/tiles/radar/<size>/<id>.jpg; view.html shows the rendered tiles joined. Its data: a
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

WEB = HERE / 'web'
# the first area (Adrian, 12 Dec: "Piatra Craiului, Bucegi, Brasov as the city"): Rucar to Sacele, Busteni and
# Sinaia to Codlea (south, west, north, east)
DEFAULT = dict(name='Odyssey', rect=[45.36, 25.10, 45.70, 25.72], tile_m=4000.0, mpp=1.0, sun='09:30',
               season='summer')
MPP = (0.5, 1.0, 2.0)
TILE_M = geo.TILE_SIZES


def slug(name):
    return re.sub(r'[^a-z0-9]+', '-', name.lower()).strip('-') or 'map'


class Tool:
    def __init__(self, data: Path):
        self.data = data
        self.cache = data / 'cache' / 'dem'
        self.lock = threading.Lock()
        self.job = dict(running=False, layer='', done=0, total=0, current='', msg='', log=[], t0=0, per=0)
        self.stop = threading.Event()

    # ------------------------------------------------------------------ the layers' tiles
    def done(self, layer, tile_m, mpp):
        d = radar.tile_dir(self.data, tile_m, mpp, layer)
        return sorted(f.stem for f in d.glob('*.jpg') if not f.stem.endswith('_s') and '.tmp' not in f.name) \
            if d.exists() else []

    def render(self, q):
        if self.job['running']:
            return dict(error='a render is already running')
        layer = q.get('layer', 'radar')
        if layer != 'radar':
            return dict(error=f'the layer {layer} is not made yet')
        g = self.plan(q)
        if q.get('again'):                         # (asked: this map's tiles of this layer rendered anew)
            d = radar.tile_dir(self.data, g['tile_m'], g['mpp'], layer)
            for t in g['tiles']:
                for f in (d / f"{t['id']}.jpg", d / f"{t['id']}_s.jpg"):
                    f.unlink(missing_ok=True)
        have = set(self.done(layer, g['tile_m'], g['mpp']))
        todo = [(t['r'], t['c']) for t in g['tiles'] if t['id'] not in have]
        if not todo:
            return dict(ok=True, msg='every tile of this map is rendered already')
        self.stop.clear()
        self.job = dict(running=True, layer=layer, done=0, total=len(todo), current='', msg='reading the data...',
                        log=[], t0=time.time(), per=0, tile_m=g['tile_m'], mpp=g['mpp'])
        threading.Thread(target=self._run, args=(layer, todo, g['tile_m'], g['mpp']), daemon=True).start()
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
        return s

    def plan(self, q):
        s = self.settings(q)
        with self.lock:
            g = geo.plan(s['rect'], s['tile_m'], s['mpp'], self.cache)
        g.update(name=s['name'], sun=s['sun'], season=s['season'])
        W, H = g['tile_px']
        n = len(g['tiles'])
        g['pixels'] = n * W * H
        g['disk_mb'] = round(n * W * H * 0.35 / 1e6)          # (a JPEG of the realistic look: ~0.35 bytes a pixel)
        have = set(self.done('radar', g['tile_m'], g['mpp']))
        g['done'] = {'radar': [t['id'] for t in g['tiles'] if t['id'] in have]}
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
        if self.path.startswith('/api/status'):
            return self._json(self.tool.job)
        if self.path.startswith('/api/tiles'):
            from urllib.parse import parse_qs, urlparse
            a = {k: v[0] for k, v in parse_qs(urlparse(self.path).query).items()}
            tm, mpp = float(a.get('tile_m', 4000)), float(a.get('mpp', 1))
            ids = self.tool.done(a.get('layer', 'radar'), tm, mpp)
            T, R, _, _ = geo.grid(tm)
            return self._json(dict(ids=ids, tile_px=[int(round(T / mpp)), int(round(R / mpp))],
                                   dir=radar.tile_url(tm, mpp, a.get('layer', 'radar'))))
        if self.path.startswith('/tiles/'):                 # the rendered tiles, from the data folder
            rel = self.path.split('?')[0][len('/tiles/'):]
            f = (self.tool.data / 'tiles' / rel).resolve()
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
            if self.path == '/api/product':       # the AI's products' data, for this map's area (products.py)
                s = self.tool.settings(q)
                with self.tool.lock:
                    r = products.roads_rails(self.tool.data, s['rect'])
                    c = products.contours(self.tool.data, s['rect'])
                    wt = products.water(self.tool.data, s['rect'])
                    f = products.forest(self.tool.data, s['rect'], s['tile_m'])
                    b = products.buildings(self.tool.data, s['rect'])
                    st = products.settlements(self.tool.data, s['rect'], s['tile_m'])
                    return self._json(dict(ok=True, roads=r, contours=c, water=wt, forest=f, buildings=b,
                                           settlements=st))
            if self.path == '/api/stop':
                self.tool.stop.set()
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
    a = ap.parse_args()
    data = Path(a.data).resolve()
    data.mkdir(parents=True, exist_ok=True)
    Handler.tool = Tool(data)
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
    print(f'\n  The map tool: {url}\n  Its maps and cache: {data}\n  (close this window to stop it)\n', flush=True)
    if not a.no_browser:
        threading.Timer(0.8, lambda: webbrowser.open(url)).start()
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == '__main__':
    main()
