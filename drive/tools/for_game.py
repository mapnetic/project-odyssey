#!/usr/bin/env python3
"""A place of the map made for the game, from nothing to where the game opens it (Adrian, 2 Jan 2027: the button "Render for the game" in the studio's tab
Game map, which runs this):

    python tools/for_game.py <painted-map> <folder "harta"> <the place's short name> <south,west,north,east> [--px 0.2] [--houses today|ruins|wood]
                             [--sun 09:30] [--season summer] [--spp 6] [--again]

1 painted-map's project game_<name>: the relief, the land cover, the trees, the houses, then its ground prepared (once, whatever the houses)
2 the squares of the picture in which that ground lies, in windows, from the middle outwards, each a Blender scene (looks/road.py)
3 <harta>/game/<name>: all the game reads (squares.py, firm.py, mid.py), made after the first window too, so that it can be looked at early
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
PX = (0.1, 0.2)
# (squares across, up; a window's width, m: sin 35 of it is seen up the picture.) Finer, smaller windows: 16 GB of memory.
WINDOW = {0.1: (2, 1, 172.8), 0.2: (3, 2, 268.8)}
MOST = 10000.0                                            # m: a side at most (one piece of painted-map's ground)
HOUSES = dict(today=None, ruins=dict(decay=[0.7, 1.0], houses=[]), wood=dict(decay=[0.7, 1.0], wild=1, houses=[]))


def say(t):
    print('GAME ' + t, flush=True)


def run(cmd, env=None):
    r = subprocess.run([str(c) for c in cmd], env=env).returncode
    if r:
        raise SystemExit('stopped: %s ended with %d (the lines above)' % (Path(str(cmd[1])).name, r))


ap = argparse.ArgumentParser()
ap.add_argument('pm'); ap.add_argument('harta'); ap.add_argument('name'); ap.add_argument('rect')
ap.add_argument('--px', type=float, default=0.2, choices=PX); ap.add_argument('--houses', default='today', choices=list(HOUSES))
ap.add_argument('--title', default='', help='its name as written')
ap.add_argument('--sun', default='09:30'); ap.add_argument('--season', default='summer'); ap.add_argument('--spp', type=int, default=6)
ap.add_argument('--again', action='store_true', help='the squares rendered anew (the prepared ground is kept)')
a = ap.parse_args()
pm, harta = Path(a.pm).resolve(), Path(a.harta).resolve()
name = ''.join(c if c.isalnum() else '_' for c in a.name.lower()).strip('_') or 'map'
project = 'game_' + name
south, west, north, east = (float(v) for v in a.rect.split(','))
sys.path[:0] = [str(pm / 'engine'), str(pm / 'map3d' / 'diorama')]
import numpy as np  # noqa: E402
import ortho  # noqa: E402
import panorama as pa  # noqa: E402

pr = pm / 'projects' / project
loc = pa.Local(.5 * (south + north), .5 * (west + east))
(x0, y0), (x1, y1) = ([float(v) for v in loc.xy(*q)] for q in ((south, west), (north, east)))
if max(x1 - x0, y1 - y0) > MOST:
    raise SystemExit('stopped: %.1f x %.1f km is too large for one place of the game: %.0f km a side at most' % ((x1 - x0) / 1e3, (y1 - y0) / 1e3, MOST / 1e3))

# --- 1 the land
mark, want = pr / 'for_game.json', dict(rect=[south, west, north, east], sun=a.sun, season=a.season)
st = ortho.load(project) if (pr / 'maptiles' / 'state.json').exists() else None
if st and mark.exists() and {k: v for k, v in json.loads(mark.read_text()).items() if k in want} != want:                 # (the corners or the sun changed: another land under the same name)
    say('the corners, the sun or the season changed: this place is made anew')
    shutil.rmtree(pr)
    shutil.rmtree(harta / 'game' / name, ignore_errors=True)
    st = None
if not st or not mark.exists():
    say('1 of 3: the land: relief, land cover, trees, houses (from a minute to many, by its size)')
    look = dict({k: v for k, v in ortho.ENV.items() if k in ortho.LOOK_KEYS}, DIORAMA_LOOK='homes')
    run([sys.executable, '-u', pm / 'map3d' / 'diorama' / 'ortho.py', 'new', project, '--name', a.name, '--rect=%.6f,%.6f,%.6f,%.6f' % (south, west, north, east),
         '--mpp', a.px, '--tile', 100, '--sun', a.sun, '--season', a.season, '--no-schematic', '--look', json.dumps(look)])
    mark.write_text(json.dumps(dict(want, name=a.title or a.name)))
    st = ortho.load(project)
work = pr / 'maptiles' / 'chunks' / '0_0'
if st['chunks'].get('0_0', {}).get('state') != 'done' or not (work / 'scene.npz').exists():
    say('1 of 3: the ground prepared (from minutes to a quarter of an hour and more, by its size)')
    st = ortho.prepare_chunk(project, st, 0, 0)

# --- 2 the squares
z = np.load(work / 'scene.npz')
from scipy.ndimage import map_coordinates  # noqa: E402

gx, gy, Z = z['mesh_x'][0] + float(z['cx']), z['mesh_y'][:, 0] + float(z['cy']), z['mesh_z']
o = np.argsort(gy)
gy, Z = gy[o], Z[o].astype(np.float64)
high = lambda x, y: map_coordinates(Z, [np.interp(y, gy, np.arange(len(gy))), np.interp(x, gx, np.arange(len(gx)))], order=1, mode='nearest')
x, y = np.meshgrid(np.arange(x0 + 2, x1, 4.0), np.arange(y0 + 2, y1, 4.0))
u, v = x.ravel(), (y * SP + high(x, y) * CP).ravel()
n = {}
cells, count = np.unique(np.c_[np.floor(u / SIDE), np.floor(v / SIDE)].astype(int), axis=0, return_counts=True)
full = SIDE / 4 * SIDE / 4 / SP                           # (samples in a square of level ground)
cells = [tuple(map(int, c)) for c, k in zip(cells, count) if k > .25 * full] or [tuple(map(int, cells[count.argmax()]))]
mid = np.array([.5 * (x0 + x1), .5 * (y0 + y1)])
mu, mv = mid[0], mid[1] * SP + float(high(mid[:1], mid[1:])[0]) * CP
NU, NV, WIDE = WINDOW[a.px]
far = lambda c: math.hypot((c[0] + .5) * SIDE - mu, (c[1] + .5) * SIDE - mv)
wins = {}
for c in cells:
    wins.setdefault((c[0] // NU, c[1] // NV), []).append([*c, a.px, 0, round(far(c))])
order = sorted(wins, key=lambda k: min(q[4] for q in wins[k]))
wins = [dict(u0=round(k[0] * NU * SIDE - (WIDE - NU * SIDE) / 2, 2), v0=round(k[1] * NV * SIDE, 2), size=WIDE, squares=sorted(wins[k], key=lambda q: q[4])) for k in order]
shots = pr / 'game' / ('%gm_%s' % (a.px, a.houses)).replace('.', 'p')
if a.again:
    shutil.rmtree(shots, ignore_errors=True)
shots.mkdir(parents=True, exist_ok=True)
plan = shots / 'plan.json'
plan.write_text(json.dumps(dict(side=SIDE, ground=True, windows=wins), indent=1))
env = dict(os.environ)
for k in ('DIORAMA_DECAY', 'DIORAMA_DECAY_FILE'):
    env.pop(k, None)
if HOUSES[a.houses]:
    env['DIORAMA_DECAY_FILE'] = str(shots / 'houses.json')
    (shots / 'houses.json').write_text(json.dumps(HOUSES[a.houses]))
ready = lambda w: all((shots / ('%d_%d%s' % (q[0], q[1], s))).exists() for q in w['squares'] for s in ('.png', '.npy', '_under.png', '_under.npy'))
out = harta / 'game' / name


try:
    born = json.loads((out / 'made.json').read_text())['born']
except (OSError, ValueError, KeyError):
    born = int(time.time())


def pack():
    """<harta>/game/<name> as the squares rendered so far have it"""
    out.mkdir(parents=True, exist_ok=True)
    made = dict(px=a.px, houses=a.houses)
    was = json.loads((out / 'made.json').read_text()) if (out / 'made.json').exists() else made
    if {k: was.get(k) for k in made} != made or a.again and not pack.cleared:         # (the same place with other houses or dots: its old squares go)
        for d in ('s', 'g'):
            shutil.rmtree(out / d, ignore_errors=True)
    pack.cleared = True
    if not (shots / 'map.json').exists():
        run([sys.executable, HERE / 'faraway.py', work / 'scene.npz', shots, shots])
    run([sys.executable, HERE / 'squares.py', pm, project, plan, shots, out, '%.1f,%.1f' % tuple(mid), shots])
    run([sys.executable, HERE / 'firm.py', pm, project, out])
    run([sys.executable, HERE / 'mid.py', out])
    # (born: the same as long as this place is; made anew from nothing, its game begins anew too: plan.gd)
    (out / 'made.json').write_text(json.dumps(dict(made, name=a.title or a.name, rect=want['rect'], squares=len(cells), born=born)))


pack.cleared = False
say('squares %d windows %d at %g m, houses: %s' % (len(cells), len(wins), a.px, a.houses))
packed = 0
for i, w in enumerate(wins):
    if not ready(w):
        say('window %d of %d' % (i + 1, len(wins)))
        subprocess.run([sys.executable, '-u', str(HERE.parent / 'looks' / 'road.py'), str(pm), project, str(plan), str(shots), str(a.spp)], env=dict(env, ROAD_WINDOWS=str(i)))
        if not ready(w):
            tail = (shots / ('log_%d.txt' % i)).read_text(errors='replace').splitlines()[-12:] if (shots / ('log_%d.txt' % i)).exists() else []
            print('\n'.join(tail), flush=True)
            say('stopped: window %d could not be rendered (the lines above)' % (i + 1))
            raise SystemExit(1)
    say('made %d of %d' % (i + 1, len(wins)))
    if i == 0 and len(wins) > 1 and not (out / 'place.json').exists():
        say('3 of 3: packed for the game so far')
        pack()
        packed = 1
say('3 of 3: packed for the game')
pack()
say('ready: %s (in the game: F9)' % out)
