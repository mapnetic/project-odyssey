#!/usr/bin/env python3
"""The tiles of a map made for the game, each by itself, as many as one wants, one after another (Adrian, 2 Jan 2027: the button "Render for the game"; then: "I want
to do it in tiles... then I run tiles without limit, each tile rendered separately"). The studio's tab Game map runs this:

    python tools/game_tiles.py <painted-map> <folder "harta"> <the map's short name> --tiles 405-391,405-392 [--px 0.2] [--houses today|ruins|wood]
                             [--sun 09:30] [--season summer] [--spp 6] [--again]

The tiles are those of the studio's fixed grid (painted-map: gamemap/geo.py), 1 km wide; all maps are in that grid's metres, so what is made fits what was made before.
For each tile:
1 painted-map's project game_<map>_t<tile>: its land, and 1 km round it, prepared; the colours fixed by the map's first tile (<map>/common)
2 its squares (those whose middle is in it), in windows, each a Blender scene (looks/road.py)
3 <harta>/game/<map>/tiles/<tile>: packed (squares.py, firm.py, faraway.py), then joined to the map (join.py); the project, no longer needed, goes
Stopped and begun again it goes on where it was. --houses: today, as they stand; ruins, each gone to ruin its own way; wood, forty years of wood over them.
The lines that begin with GAME are for the tab."""
import argparse
import json
import math
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
SIDE, SP, CP = 76.8, math.sin(math.radians(35)), math.cos(math.radians(35))
# (squares across, up; a window's width, m: sin 35 of it is seen up the picture.) Finer, smaller windows: 16 GB of memory.
WINDOW = {0.1: (2, 1, 172.8), 0.2: (3, 2, 268.8)}
HOUSES = dict(today=None, ruins=dict(decay=[0.7, 1.0], houses=[]), wood=dict(decay=[0.7, 1.0], wild=1, houses=[]))
COMMON = ('gain', 'scene_fix', 'sun_az', 'sun_alt')


def say(t):
    print('GAME ' + t, flush=True)


def run(cmd, env=None):
    r = subprocess.run([str(c) for c in cmd], env=env).returncode
    if r:
        raise SystemExit('stopped: %s ended with %d (the lines above)' % (Path(str(cmd[1])).name, r))


ap = argparse.ArgumentParser()
ap.add_argument('pm'); ap.add_argument('harta'); ap.add_argument('name')
ap.add_argument('--tiles', required=True, help='row-column,... of the studio\'s grid')
ap.add_argument('--tile', type=float, default=1000.0, help='m: their width (another than 1 km: for trials)')
ap.add_argument('--title', default='', help='its name as written')
ap.add_argument('--px', type=float, default=0.2, choices=list(WINDOW)); ap.add_argument('--houses', default='today', choices=list(HOUSES))
ap.add_argument('--sun', default='09:30'); ap.add_argument('--season', default='summer'); ap.add_argument('--spp', type=int, default=6)
ap.add_argument('--again', action='store_true', help='these tiles made anew, those ready too')
ap.add_argument('--keep', action='store_true', help='the projects stay')
ap.add_argument('--land', action='store_true', help='their land prepared, nothing rendered (for trials)')
a = ap.parse_args()
pm, harta = Path(a.pm).resolve(), Path(a.harta).resolve()
name = ''.join(c if c.isalnum() else '_' for c in a.name.lower()).strip('_') or 'map'
while '__' in name:
    name = name.replace('__', '_')
out = harta / 'game' / name
sys.path[:0] = [str(pm / 'engine'), str(pm / 'map3d' / 'diorama')]
sys.path.append(str(pm / 'gamemap'))
import numpy as np  # noqa: E402
import geo  # noqa: E402
import ortho  # noqa: E402

LOC = geo.Local(*geo.ORIGIN)
T, R, UO, VO = geo.grid(a.tile)


def read(f):
    try:
        return json.loads(Path(f).read_text())
    except (OSError, ValueError):
        return None


def ground(r, c):
    """a tile's ground (x0, y0, x1, y1): all that its box of the picture shows"""
    u0, v0 = c * T - UO, r * R - VO
    xs = np.linspace(u0, u0 + T, 21)
    reach = (v0 - geo.Z_HI * CP) / SP, (v0 + R - geo.Z_LO * CP) / SP
    (la0, lo0), (la1, lo1) = LOC.ll(u0 - 200, reach[0] - 200), LOC.ll(u0 + T + 200, reach[1] + 200)
    rel = geo.Relief(harta / 'cache' / 'dem', float(la0), float(lo0), float(la1), float(lo1))
    ys = np.arange(reach[0], reach[1], 20.0)
    X, Y = np.meshgrid(xs, ys)
    v = Y * SP + rel.at(*LOC.ll(X.ravel(), Y.ravel())).reshape(X.shape) * CP
    on = Y[(v > v0) & (v < v0 + R)]
    return u0, float(on.min()), u0 + T, float(on.max())


# --- the map the tiles are of
want = dict(px=a.px, tile=T, sun=a.sun, season=a.season)
made = read(out / 'made.json')
if made and 'tiles' not in made:
    raise SystemExit('stopped: "%s" was made in one piece, before the tiles: delete it in the list, or give this map another name' % a.name)
ids = [q.strip() for q in a.tiles.split(',') if q.strip()]
if made and {k: made.get(k) for k in want} != want:
    if any((out / 'tiles').glob('*/place.json')):
        raise SystemExit('stopped: the tiles of "%s" are made at %g m a dot, with the sun of %s in %s: the same for all its tiles, or give this map another name'
                         % (a.name, made['px'], made['sun'], made['season']))
    made = None
if not made:
    x0, y0, x1, y1 = ground(*map(int, ids[0].split('-')))
    made = dict(want, name=a.title or a.name, tiles=[], born=int(time.time()), mid=[round((x0 + x1) / 2, 1), round((y0 + y1) / 2, 1)])
    w, s = (x0 + x1) / 2 - 15000, (y0 + y1) / 2 - 15000                    # (one day's fields over all of it: painted-map's sentinel2.area_days)
    (la0, lo0), (la1, lo1) = LOC.ll(w, s), LOC.ll(w + 30000, s + 30000)
    made['s2_area'] = '%.5f,%.5f,%.5f,%.5f' % (la0, lo0, la1, lo1)
out.mkdir(parents=True, exist_ok=True)


def keep_made():
    made['tiles'] = sorted(d.name for d in (out / 'tiles').glob('*') if (d / 'place.json').exists() and (d / 'made.json').exists())
    (out / 'made.json').write_text(json.dumps(made))


keep_made()
ortho.s2_area = lambda st: made['s2_area']
os.environ['DIORAMA_FIT_FILE'] = str(out / 'common' / 'land.json')
os.environ['DIORAMA_FIT'] = '1'                              # (painted-map: what it places, by its place on the map, so that tiles made apart meet)
common = out / 'common'
common.mkdir(exist_ok=True)


class Made:
    """one tile"""

    def __init__(self, tid):
        self.id = tid
        self.r, self.c = (int(v) for v in tid.split('-'))
        self.project = 'game_%s_t%s' % (name, tid.replace('-', '_'))
        self.pr, self.dir = pm / 'projects' / self.project, out / 'tiles' / tid
        self.u0, self.v0 = self.c * T - UO, self.r * R - VO
        cells = [(i, j) for i in range(math.floor(self.u0 / SIDE) - 1, math.ceil((self.u0 + T) / SIDE) + 1)
                 for j in range(math.floor(self.v0 / SIDE) - 1, math.ceil((self.v0 + R) / SIDE) + 1)
                 if self.u0 <= (i + .5) * SIDE < self.u0 + T and self.v0 <= (j + .5) * SIDE < self.v0 + R]
        NU, NV, WIDE = WINDOW[a.px]
        i0, j0 = min(q[0] for q in cells), min(q[1] for q in cells)
        mid = self.u0 + T / 2, self.v0 + R / 2
        wins = {}
        for i, j in cells:
            wins.setdefault(((i - i0) // NU, (j - j0) // NV), []).append([i, j, a.px, 0, round(math.hypot((i + .5) * SIDE - mid[0], (j + .5) * SIDE - mid[1]))])
        self.wins = [dict(u0=round((i0 + k[0] * NU) * SIDE - (WIDE - NU * SIDE) / 2, 2), v0=round((j0 + k[1] * NV) * SIDE, 2), size=WIDE, squares=sorted(q, key=lambda s: s[4]))
                     for k, q in sorted(wins.items(), key=lambda w: min(s[4] for s in w[1]))]
        self.cells = cells
        self.box = [round(q * SIDE, 1) for q in (i0, j0, max(q[0] for q in cells) + 1 - i0, max(q[1] for q in cells) + 1 - j0)]       # (as its squares have it: where the next tile's begin)
        self.shots = self.pr / 'game' / ('%gm_%s' % (a.px, a.houses)).replace('.', 'p')

    def done(self):
        m = read(self.dir / 'made.json')
        return bool(m and m.get('done') and m.get('houses') == a.houses and (self.dir / 'place.json').exists())

    def ready(self, w):
        return all((self.shots / ('%d_%d%s' % (q[0], q[1], s))).exists() for q in w['squares'] for s in ('.png', '.npy', '_under.png', '_under.npy'))

    def land(self):
        mark = self.pr / 'for_game.json'
        st = ortho.load(self.project) if (self.pr / 'maptiles' / 'state.json').exists() and mark.exists() else None
        self.ground = ground(self.r, self.c)
        if st is None:
            shutil.rmtree(self.pr, ignore_errors=True)
            say('tile %s: 1 of 3: its land: relief, land cover, trees, houses' % self.id)
            x0, y0, x1, y1 = self.ground
            (s, w), (n, e) = LOC.ll(x0 - 90, y0 - 150), LOC.ll(x1 + 90, y1 + 150)
            look = dict({k: v for k, v in ortho.ENV.items() if k in ortho.LOOK_KEYS}, DIORAMA_LOOK='homes')
            run([sys.executable, '-u', pm / 'map3d' / 'diorama' / 'ortho.py', 'new', self.project, '--name', '%s %s' % (made['name'], self.id),
                 '--rect=%.6f,%.6f,%.6f,%.6f' % (s, w, n, e), '--origin=%r,%r' % geo.ORIGIN, '--mpp', a.px, '--tile', 100,
                 '--sun', a.sun, '--season', a.season, '--no-schematic', '--look', json.dumps(look)])
            mark.write_text(json.dumps(dict(name=made['name'], tile=self.id)))
            st = ortho.load(self.project)
        self.work = self.pr / 'maptiles' / 'chunks' / '0_0'
        if st['chunks'].get('0_0', {}).get('state') != 'done' or not (self.work / 'scene.npz').exists():
            say('tile %s: 1 of 3: its ground prepared' % self.id)
            kept = read(common / 'common.json')
            if kept:                                          # (the first tile's colours and measures for all: no seam)
                shutil.copy(common / 'stats.json', ortho.odir(self.project) / 'stats.json')
                st = ortho.update(self.project, lambda s_: s_.update(kept))
            st = ortho.prepare_chunk(self.project, st, 0, 0)
            if not kept:
                common.mkdir(exist_ok=True)
                stats = ortho.odir(self.project) / 'stats.json'
                (common / 'stats.json').write_bytes(stats.read_bytes() if stats.exists() else b'{}')
                (common / 'common.json').write_text(json.dumps({k: st[k] for k in COMMON if st.get(k)}))

    def pack(self, whole):
        plan = self.shots / 'plan.json'
        g = self.ground
        self.dir.mkdir(parents=True, exist_ok=True)
        if not (self.dir / 'map.json').exists():
            run([sys.executable, HERE / 'faraway.py', self.work / 'scene.npz', self.shots, self.dir])
        run([sys.executable, HERE / 'squares.py', pm, self.project, plan, self.shots, self.dir, '%.1f,%.1f' % ((g[0] + g[2]) / 2, (g[1] + g[3]) / 2), self.dir],
            env=dict(os.environ, SQUARES_ROADS='1'))
        run([sys.executable, HERE / 'firm.py', pm, self.project, self.dir])
        run([sys.executable, HERE / 'streams.py', pm, self.project, self.dir])
        (s, w), (n, e) = LOC.ll(g[0], g[1]), LOC.ll(g[2], g[3])
        ring = next((q['ring'] for q in geo.plan((s, w, n, e), a.tile, 0.5, harta / 'cache' / 'dem')['tiles'] if (q['r'], q['c']) == (self.r, self.c)), None)
        (self.dir / 'made.json').write_text(json.dumps(dict(ring=ring, box=self.box, houses=a.houses, done=whole, squares=len(self.cells),
                                                            rect=[round(float(q), 6) for q in (s, w, n, e)])))
        run([sys.executable, HERE / 'join.py', out])
        keep_made()


todo = [Made(q) for q in dict.fromkeys(ids)]
was = [t for t in todo if t.done() and not a.again]
todo = [t for t in todo if t not in was]
if a.again:                                                  # (marked so, once: stopped and begun again, it goes on)
    for t in todo:
        if t.done():
            shutil.rmtree(t.pr, ignore_errors=True)
            (t.dir / 'made.json').write_text(json.dumps(dict(read(t.dir / 'made.json'), done=False)))
total = sum(len(t.wins) for t in todo)
say('squares %d windows %d at %g m, houses: %s; tiles %d%s' % (sum(len(t.cells) for t in todo), total, a.px, a.houses, len(todo), ', %d ready before' % len(was) if was else ''))
n = 0
for k, t in enumerate(todo):
    say('tile %s (%d of %d)' % (t.id, k + 1, len(todo)))
    t.land()
    if a.land:
        continue
    t.shots.mkdir(parents=True, exist_ok=True)
    (t.shots / 'plan.json').write_text(json.dumps(dict(side=SIDE, ground=True, windows=t.wins), indent=1))
    env = {k_: v for k_, v in os.environ.items() if k_ not in ('DIORAMA_DECAY', 'DIORAMA_DECAY_FILE')}
    if HOUSES[a.houses]:
        env['DIORAMA_DECAY_FILE'] = str(t.shots / 'houses.json')
        (t.shots / 'houses.json').write_text(json.dumps(HOUSES[a.houses]))
    fresh = not (t.dir / 'place.json').exists()                # (one made before stays in the game until the new one is whole)
    for i, w in enumerate(t.wins):
        if not t.ready(w):
            say('window %d of %d (tile %s)' % (n + 1, total, t.id))
            subprocess.run([sys.executable, '-u', str(HERE.parent / 'looks' / 'road.py'), str(pm), t.project, str(t.shots / 'plan.json'), str(t.shots), str(a.spp)],
                           env=dict(env, ROAD_WINDOWS=str(i)))
            if not t.ready(w):
                log = t.shots / ('log_%d.txt' % i)
                print('\n'.join(log.read_text(errors='replace').splitlines()[-12:] if log.exists() else []), flush=True)
                say('stopped: a window of tile %s could not be rendered (the lines above)' % t.id)
                raise SystemExit(1)
        n += 1
        say('made %d of %d' % (n, total))
        if i == 0 and fresh and len(t.wins) > 1 and not any((out / 'tiles').glob('*/place.json')):
            say('3 of 3: the first window, to be seen in the game already')
            t.pack(False)
    say('tile %s: 3 of 3: packed and joined to the map' % t.id)
    if not fresh:
        shutil.rmtree(t.dir)
    t.pack(True)
    if not a.keep:
        shutil.rmtree(t.pr, ignore_errors=True)
    say('tile %s is in the game' % t.id)
say('ready: %d tiles in %s' % (len(made['tiles']), out))
