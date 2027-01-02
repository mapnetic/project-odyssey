"""Where the game happens kept a mystery (Adrian, 20 Dec 2026: "we will have to take all the names off the map... I
don't want us to have names of anything... let where the action happens be a mystery", then "hide everything that
can be hidden and delete everything that can be deleted").

The game's folder (godot/) is what ships: its scene folders carry no names, no source projects and no latitude or
longitude. What the tools need to make them again (the scene's origin, its real name, the painted-map projects it
was made from) is kept here, beside the tools, in tools/scenes/<scene>.json, never in godot/.

    python tools/hide.py godot/data/<scene>          # (each export tool does it itself when it is done)

In scene.json the origin becomes "grid": the scene's place on the map tool's fixed grid (painted-map's gamemap/geo.py) in
metres, [sx, ox, oy]: x_grid = sx x + ox, y_grid = y + oy (radar_layer.gd), all the game needs to lay the map tool's
tiles and products (written in the grid's metres too) on its land.
"""
import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PRIVATE = HERE / 'scenes'
GRID_ORIGIN = (45.5, 25.4)              # painted-map's gamemap/geo.py's ORIGIN (kept in the tools only)
CODE = 'SECTOR 01'                      # the name the game shows (DESIGN.md: cold codes)
DROP = ('source', 'project', 'title', 'geo', 'origin')   # (keys naming the place or where it was made)


def _kx(lat):
    p = math.radians(lat)
    return 111412.84 * math.cos(p) - 93.5 * math.cos(3 * p)


def _ky(lat):
    p = math.radians(lat)
    return 111132.954 - 559.822 * math.cos(2 * p) + 1.175 * math.cos(4 * p)


def private_file(scene_dir) -> Path:
    return PRIVATE / f'{Path(scene_dir).resolve().name}.json'


def private(scene_dir) -> dict:
    f = private_file(scene_dir)
    return json.loads(f.read_text(encoding='utf-8')) if f.exists() else {}


def origin(scene_dir):
    """the scene's origin (lat, lon): the tools' (kept out of the game)"""
    p = private(scene_dir)
    if 'origin' in p:
        return p['origin']
    s = json.loads((Path(scene_dir) / 'scene.json').read_text(encoding='utf-8'))
    if 'origin' in s:
        return s['origin']
    raise SystemExit(f'no origin for {scene_dir}: not in {private_file(scene_dir)} nor in its scene.json')


def grid_of(lat0, lon0):
    """[sx, ox, oy]: the scene's metres to the grid's (radar_layer.gd's)"""
    la, lo = GRID_ORIGIN
    return [_kx(la) / _kx(lat0), (lon0 - lo) * _kx(la), (lat0 - la) * _ky(la)]


def _strip(o, kept: dict, path=''):
    if isinstance(o, dict):
        for k in list(o):
            if k in DROP:
                kept[(path + '.' + k).lstrip('.')] = o.pop(k)
            else:
                _strip(o[k], kept, path + '.' + k)
    elif isinstance(o, list):
        for i, v in enumerate(o):
            _strip(v, kept, f'{path}[{i}]')


def scrub(scene_dir, log=print):
    """the scene folder's JSON files without names, sources and coordinates; what they held kept in tools/scenes"""
    d = Path(scene_dir).resolve()
    p = private(d)
    p.setdefault('note', 'What the game must not carry (tools/hide.py): its real name, origin and sources.')
    s = json.loads((d / 'scene.json').read_text(encoding='utf-8'))
    if s.get('origin'):
        p['origin'] = [float(v) for v in s['origin']]
    if s.get('title') and s['title'] != CODE:
        p['title'] = s['title']
    if 'origin' in p:
        s['grid'] = [round(v, 9) if i == 0 else round(v, 3) for i, v in enumerate(grid_of(*p['origin']))]
    s['name'] = d.name
    s['code'] = s.get('code', CODE)
    kept = p.setdefault('kept', {})
    changed = 0
    for f in sorted(d.rglob('*.json')):
        doc = json.loads(f.read_text(encoding='utf-8')) if f.name != 'scene.json' else s
        got = {}
        _strip(doc, got)
        if got or f.name == 'scene.json':
            for k, v in got.items():
                if k != 'origin':
                    kept[f'{f.relative_to(d).as_posix()}:{k}'] = v
            f.write_text(json.dumps(doc, indent=1, ensure_ascii=False), encoding='utf-8')
            changed += 1
    PRIVATE.mkdir(exist_ok=True)
    private_file(d).write_text(json.dumps(p, indent=1, ensure_ascii=False), encoding='utf-8')
    log(f'  {d.name}: no names, sources or coordinates left in its {changed} JSON files changed (kept in '
        f'{private_file(d).relative_to(HERE.parent).as_posix()})')


if __name__ == '__main__':
    for a in sys.argv[1:]:
        scrub(a)
