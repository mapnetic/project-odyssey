"""The tiles of every size as one (Adrian, 19 Dec 2026: "if I pick 4 km squares they show as made, if I pick 2 km
they vanish... can't the data, once made, stay made in the project whatever the squares' size? can we make 1 km
squares too?").

The fixed grid's sizes nest (geo.py): a tile of size T is exactly four of T/2 (rows 2r, 2r+1; columns 2c, 2c+1),
the same picture plane at the same metres a pixel. So a tile made at one size is made at every other: a finer tile
is cut out of a coarser one made, a coarser one is joined from its finer ones when all of them are made. Each size
keeps its own folder (<layer>/v<n>/<size>km_<mpp>m, as before); what another size has is listed as made here, and
its file is written the first time it is wanted (shown on the page, or a render's turn comes to it), so nothing is
rendered twice.

Where a size's rows are not a whole number of pixels (a 1 km row is 573.5 m: at 1 m a pixel 574 px, the next tile's
picture starting half a pixel lower), a cut or a join is off by that half pixel at most, at the tiles' seams.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

import geo


def _rc(tid):
    r, c = tid.split('-')
    return int(r), int(c)


def _made(d: Path):
    """the tiles in a folder: {id: draft}"""
    out = {}
    if not d.exists():
        return out
    for f in d.glob('*.jpg'):
        if f.stem.endswith('_s') or '.tmp' in f.name:
            continue
        draft = False
        j = f.with_suffix('.json')
        if j.exists():
            try:
                draft = bool(json.loads(j.read_text(encoding='utf-8')).get('draft'))
            except (OSError, ValueError):
                pass
        out[f.stem] = draft
    return out


def made(dirs: dict, tile_m):
    """the tiles of size tile_m made at any size: {id: (draft, how)}, how 'own', ('cut', T, id) or ('join', T)
    dirs: {size: its folder} for every size of the same layer and metres a pixel"""
    sizes = sorted(dirs)
    have = {T: _made(dirs[T]) for T in sizes}
    out = {tid: (dr, 'own') for tid, dr in have[tile_m].items()}
    for T in sizes:                                  # (cut out of a coarser one)
        if T <= tile_m:
            continue
        f = int(round(T / tile_m))
        for tid, dr in have[T].items():
            r, c = _rc(tid)
            for i in range(f):
                for j in range(f):
                    k = geo.tile_id(r * f + i, c * f + j)
                    if k not in out:
                        out[k] = (dr, ('cut', T, tid))
    for T in reversed(sizes):                        # (joined from finer ones, the nearest size first, all made)
        if T >= tile_m:
            continue
        f = int(round(tile_m / T))
        fine = made(dirs, T) if T != sizes[0] else {k: (v, 'own') for k, v in have[T].items()}
        parents = {}
        for tid, (dr, _) in fine.items():
            r, c = _rc(tid)
            parents.setdefault(geo.tile_id(r // f, c // f), []).append(dr)
        for tid, drs in parents.items():
            if tid not in out and len(drs) == f * f:
                out[tid] = (any(drs), ('join', T))
    return out


def _px(tile_m, mpp):
    T, R, _, _ = geo.grid(tile_m)
    return int(round(T / mpp)), int(round(R / mpp))


def _at(r, c, tile_m, rp, cp, parent_m, mpp):
    """where a tile's picture lies in a coarser one's (pixels from its top left)"""
    T, R, _, _ = geo.grid(tile_m)
    Tp, Rp, _, _ = geo.grid(parent_m)
    return int(round(((rp + 1) * Rp - (r + 1) * R) / mpp)), int(round((c * T - cp * Tp) / mpp))


def _save(arr, f: Path, meta=None):
    f.parent.mkdir(parents=True, exist_ok=True)
    im = Image.fromarray(arr)
    tmp = f.with_suffix('.tmp.jpg')
    im.save(tmp, quality=90)
    tmp.replace(f)
    im.resize((max(1, im.width // 8), max(1, im.height // 8)), Image.LANCZOS).save(
        f.with_name(f.stem + '_s.jpg'), quality=85)
    if meta is not None:
        f.with_suffix('.json').write_text(json.dumps(meta, indent=1), encoding='utf-8')


def _load(f: Path):
    return np.asarray(Image.open(f).convert('RGB'))


def write(dirs: dict, tile_m, mpp, tid, how, draft, meta=False):
    """a tile another size has, written into its own size's folder; True when written. meta: a .json beside it
    (the final layer's: what it came from, whether a draft)"""
    if how == 'own':
        return True
    r, c = _rc(tid)
    W, H = _px(tile_m, mpp)
    out = dirs[tile_m] / f'{tid}.jpg'
    if how[0] == 'cut':
        _, T, pid = how
        src = dirs[T] / f'{pid}.jpg'
        if not src.exists():
            return False
        big = _load(src)
        rp, cp = _rc(pid)
        y, x = _at(r, c, tile_m, rp, cp, T, mpp)
        y = min(max(y, 0), max(big.shape[0] - H, 0))
        x = min(max(x, 0), max(big.shape[1] - W, 0))
        arr = big[y:y + H, x:x + W]
        if arr.shape[0] < H or arr.shape[1] < W:          # (edge rows repeated where a rounding left one short)
            arr = np.pad(arr, ((0, H - arr.shape[0]), (0, W - arr.shape[1]), (0, 0)), mode='edge')
        _save(np.ascontiguousarray(arr), out, dict(id=tid, tile_m=tile_m, mpp=mpp, cut_from=[T, pid], draft=draft)
              if meta else None)
        return True
    _, T = how                                         # joined from its finer tiles (made first, if need be)
    f = int(round(tile_m / T))
    fine = made(dirs, T)
    arr = np.zeros((H, W, 3), np.uint8)
    filled = np.zeros(H, bool)
    for i in range(f):
        for j in range(f):
            k = geo.tile_id(r * f + i, c * f + j)
            if k not in fine or not write(dirs, T, mpp, k, fine[k][1], fine[k][0], meta):
                return False
            a = _load(dirs[T] / f'{k}.jpg')
            y, x = _at(r * f + i, c * f + j, T, r, c, tile_m, mpp)
            y0, x0 = max(y, 0), max(x, 0)
            y1, x1 = min(y + a.shape[0], H), min(x + a.shape[1], W)
            if y1 > y0 and x1 > x0:
                arr[y0:y1, x0:x1] = a[y0 - y:y1 - y, x0 - x:x1 - x]
                filled[y0:y1] = True
    for y in range(H):                                  # (a row a rounding left empty: the one above it)
        if not filled[y]:
            arr[y] = arr[y - 1] if y > 0 else arr[min(y + 1, H - 1)]
    _save(arr, out, dict(id=tid, tile_m=tile_m, mpp=mpp, joined_from=T, draft=draft) if meta else None)
    return True
