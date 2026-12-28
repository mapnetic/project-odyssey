"""A whole project of the map tool deleted from the computer (Adrian, 28 Dec 2026: "make also the option to delete
projects from harta.bat... and the tiles and the project to be deleted from the computer").

A project is a map: its plan (<data>/<slug>/plan.json), its tiles, and its painted-map projects (projects/grid_<slug>...,
one a quality and a fine pixel: final.project_name). A painted-map project with no plan (a test rendered and never saved)
counts too. The tiles are shared by every map (the fixed grid), so what is deleted:
  - the tiles its painted-map projects made (the .json beside each says which), wherever they lie;
  - its plan's tiles at its plan's metres a pixel (the radar's, and final ones cut from other renders);
  - the same ground at the finer sizes, and the coarser tiles joined wholly from these (nest.py would bring them back).
Kept: the tiles another map needs, those another map's painted-map project made, the downloads (cache), and a coarser
tile that holds more than this map.
"""
import json
import os
import re
import shutil
import stat
from pathlib import Path

import final
import geo

TAIL = re.compile(r'(_light)?(_0p\d+m)?(_\d+m)?$')


def _read(f: Path):
    try:
        return json.loads(f.read_text(encoding='utf-8'))
    except (OSError, ValueError):
        return None


def _size(p: Path):
    n = 0
    for f in p.rglob('*'):
        try:
            n += f.lstat().st_size if not f.is_dir() else 0
        except OSError:
            pass
    return n


def _plans(tool):
    out = {}
    for f in sorted(tool.data.glob('*/plan.json')):
        p = _read(f)
        if isinstance(p, dict):
            out[f.parent.name] = p
    return out


def _folders(tool):
    """painted-map's projects made by the tool: {folder name: path}"""
    d = tool.pm / 'projects' if tool.pm else None
    if not d or not d.is_dir():
        return {}
    return {p.name: p for p in sorted(d.glob('grid_*')) if p.is_dir() and not p.is_symlink()
            and any((p / s / 'state.json').exists() for s in ('maptiles', 'ortho'))}


def _names(tool, slug):
    """every painted-map project name a map can have"""
    return {final.project_name(slug, q, m, t) for q in tool.FINALS.values() for m in (None, *tool.MPP)
            for t in (None, *geo.TILE_SIZES)}


def all_(tool):
    """the projects: {key: dict(name, plan, folders)}; a map saved under its slug, the rest under 'grid_...'"""
    plans, left = _plans(tool), _folders(tool)
    out = {s: dict(name=p.get('name', s), plan=p, folders=[]) for s, p in plans.items()}
    for s in sorted(plans, key=lambda s: -len(s)):      # (the longest name first: "x-light" is not "x"'s light one)
        for n in _names(tool, s) & set(left):
            out[s]['folders'].append(left.pop(n))
    for n, p in left.items():
        base = TAIL.sub('', n)
        o = out.setdefault(base, dict(name=base[5:].replace('_', ' ') + ' (not saved)', plan=None, folders=[]))
        o['folders'].append(p)
    return out


def listing(tool):
    return [dict(key=k, name=v['name']) for k, v in sorted(all_(tool).items(), key=lambda x: x[1]['name'].lower())]


def _makers(meta):
    return {str(b.get('block', '')).split(':')[0] for b in (meta or {}).get('from_blocks', []) if isinstance(b, dict)}


def _tiles(tool, key, projects):
    """the files of the tiles to delete, and how many tiles are kept for others"""
    me = projects[key]
    mine = {p.name for p in me['folders']}
    others = {p.name for k, v in projects.items() if k != key for p in v['folders']}
    rc = lambda t: tuple(int(v) for v in t.split('-'))
    files, kept = {}, set()
    for layer in ('radar', *tool.FINALS):
        for mpp in tool.MPP:
            dirs = {T: d for T, d in tool.dirs(layer, mpp).items() if d.is_dir()}
            if not dirs:
                continue
            made = {}                                    # (who made each tile)
            if layer in tool.FINALS:
                for T, d in dirs.items():
                    for f in d.glob('*.json'):
                        made[T, f.stem] = _makers(_read(f))
            seeds = {}                                   # {size: ids}
            for (T, tid), who in made.items():
                if who & mine:
                    seeds.setdefault(T, set()).add(tid)
            p = me['plan']
            if p and p.get('mpp') == mpp:
                seeds.setdefault(float(p['tile_m']), set()).update(p.get('tiles', []))
            if not seeds:
                continue
            keep = {}                                    # what the other maps need at these metres a pixel
            for k, v in projects.items():
                if k != key and v['plan'] and v['plan'].get('mpp') == mpp:
                    keep.setdefault(float(v['plan']['tile_m']), set()).update(v['plan'].get('tiles', []))

            def over(sets, T):
                """the ids of size T on the ground of these: the finer ones within, the coarser ones wholly theirs"""
                got = set()
                for S, ids in sets.items():
                    if T <= S:
                        f = int(round(S / T))
                        got |= {geo.tile_id(r * f + i, c * f + j) for r, c in map(rc, ids)
                                for i in range(f) for j in range(f)}
                    else:
                        f, n = int(round(T / S)), {}
                        for r, c in map(rc, ids):
                            n[r // f, c // f] = n.get((r // f, c // f), 0) + 1
                        got |= {geo.tile_id(*k) for k, m in n.items() if m == f * f}
                return got

            def touch(sets, T):
                """the ids of size T that share any ground with these"""
                got = over({S: i for S, i in sets.items() if S >= T}, T)
                for S, ids in sets.items():
                    if S < T:
                        f = int(round(T / S))
                        got |= {geo.tile_id(r // f, c // f) for r, c in map(rc, ids)}
                return got
            for T, d in dirs.items():
                want, no = over(seeds, T), touch(keep, T)
                for f in d.glob('*.jpg'):
                    tid = f.stem
                    if tid.endswith('_s') or '.tmp' in f.name or tid not in want:
                        continue
                    who = made.get((T, tid), set())
                    if tid in no or (who & others and not who & mine):
                        kept.add((layer, mpp, T, tid))
                        continue
                    for g in (f, d / f'{tid}_s.jpg', d / f'{tid}.json'):
                        if g.exists():
                            files[g] = g.stat().st_size
    return files, len(kept)


def _rmtree(p: Path):
    """a folder deleted, the read-only files too (Windows)"""
    def again(fn, path, _):
        try:
            os.chmod(path, stat.S_IWRITE)
            fn(path)
        except OSError:
            pass
    shutil.rmtree(p, onerror=again)
    return not p.exists()


def delete(tool, key, dry=False):
    projects = all_(tool)
    if key not in projects:
        return dict(error='no such project')
    me = projects[key]
    with tool.nest_lock:
        files, kept = _tiles(tool, key, projects)
        n = sum(1 for f in files if f.suffix == '.jpg' and not f.stem.endswith('_s'))
        mb = (sum(files.values()) + sum(_size(p) for p in me['folders'])) / 1e6
        said = dict(name=me['name'], tiles=n, kept=kept, mb=round(mb, 1), plan=me['plan'] is not None,
                    folders=[str(p) for p in me['folders']])
        if dry:
            return dict(ok=True, **said)
        left = []
        for f in files:
            try:
                f.unlink()
            except OSError:
                left.append(str(f))
        left += [str(p) for p in me['folders'] if not _rmtree(p)]
        if me['plan'] is not None and not left:          # (the plan last: what could not be deleted can be tried again)
            d = tool.data / key
            (d / 'plan.json').unlink(missing_ok=True)
            try:
                d.rmdir()
            except OSError:                              # (something else in it: not ours to delete)
                pass
    if left:
        return dict(error=f'not all of it could be deleted ({len(left)} left, in use by another program? e.g. {left[0]}): '
                          'close painted-map and try again')
    return dict(ok=True, msg=f'"{me["name"]}" deleted: {n} tiles and {len(me["folders"])} painted-map projects, {mb:.0f} MB'
                + (f'; {kept} tiles kept, another map uses them' if kept else ''), **said)
