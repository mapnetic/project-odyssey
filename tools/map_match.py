"""A coarser level of the map matched to the finer blocks it lies under, and written for the game.

  python tools/map_match.py <painted-map> <coarse map project> <fine map project> [<fine map project> ...]
                            --out <game's block folder>

Each map project holds map_<W>px.png and its .json (tools/map_render.py). The coarse map (e.g. 4 m a pixel over
24 km) and the fine blocks (1 m over 7 km) are rendered apart, and their colours differ a little (the coarse one
a little paler and bluer: the render's air and its trees, a pixel holding many). Over the ground they share, the fine
blocks shrunk to the coarse pixels and both blurred (the colour, not the details), each channel of the coarse map is
fitted to the fine one (fine = a coarse + b); the whole coarse map takes that grade, and is written as the game's
map (pieces, the small picture, map.json with the grade in it). The render itself is left as it is.
"""
import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

Image.MAX_IMAGE_PIXELS = None
BLUR = 4               # coarse px: the colour, not the details (16 m at 4 m a pixel)


def load(pa, name):
    d = pa.PROJECTS / name
    meta = sorted(d.glob('map_*px.json'))
    if not meta:
        raise SystemExit(f'{name}: no map_<W>px.json (render it with tools/map_render.py first)')
    info = json.loads(meta[-1].read_text())
    im = np.asarray(Image.open(d / f'map_{info["width"]}px.png').convert('RGB'))
    return info, im


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('painted_map')
    ap.add_argument('coarse')
    ap.add_argument('fine', nargs='+')
    ap.add_argument('--out', required=True)
    a = ap.parse_args()
    pm = Path(a.painted_map).resolve()
    sys.path.insert(0, str(pm / 'engine'))
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import panorama as pa
    import map_render
    ci, cim = load(pa, a.coarse)
    sp = math.sin(math.radians(ci['pitch']))
    k = ci['mpp']
    ctop = ci['v0'] + ci['size'] * sp
    blur = lambda x: np.asarray(Image.fromarray(x).filter(ImageFilter.GaussianBlur(BLUR))).astype(np.float64)
    xs, ys = [], []
    for name in a.fine:
        fi, fim = load(pa, name)
        r = k / fi['mpp']                 # fine px in a coarse one
        if abs(r - round(r)) > 1e-6 or abs(fi['pitch'] - ci['pitch']) > 1e-6:
            raise SystemExit(f'{name}: not on the coarse map\'s picture plane, or not a whole number of its pixels')
        r = int(round(r))
        # the fine map's top left corner in the coarse map's pixels; the fine rows and columns cut to whole coarse ones
        cx = (fi['u0'] - ci['u0']) / k
        cy = (ctop - (fi['v0'] + fi['size'] * sp)) / k
        dx, dy = math.ceil(cx - 1e-6) - cx, math.ceil(cy - 1e-6) - cy
        fx0, fy0 = int(round(dx * r)), int(round(dy * r))
        nx, ny = (fim.shape[1] - fx0) // r, (fim.shape[0] - fy0) // r
        small = Image.fromarray(fim[fy0:fy0 + ny * r, fx0:fx0 + nx * r]).resize((nx, ny), Image.BOX)
        c0, r0 = int(round(cx + dx)), int(round(cy + dy))
        part = cim[r0:r0 + ny, c0:c0 + nx]
        if part.shape[:2] != (ny, nx):
            raise SystemExit(f'{name}: not inside the coarse map')
        m = 2 * BLUR
        xs.append(blur(part)[m:-m, m:-m].reshape(-1, 3))
        ys.append(blur(np.asarray(small))[m:-m, m:-m].reshape(-1, 3))
        print(f'{name}: {nx} x {ny} of the coarse map\'s pixels at {c0}, {r0}', flush=True)
    x, y = np.concatenate(xs), np.concatenate(ys)
    grade = [tuple(float(v) for v in np.polyfit(x[:, ch], y[:, ch], 1)) for ch in range(3)]
    z = np.stack([x[:, ch] * grade[ch][0] + grade[ch][1] for ch in range(3)], 1)
    print('the grade (fine = a coarse + b): ' + ', '.join('%.3f, %+.2f' % g for g in grade))
    print('the colour (blurred) differs by %.2f of 255 on average; graded, %.2f; the means %s, %s graded, %s fine'
          % (np.abs(x - y).mean(), np.abs(z - y).mean(), x.mean(0).round(1), z.mean(0).round(1), y.mean(0).round(1)))
    out = np.stack([cim[..., ch].astype(np.float32) * grade[ch][0] + grade[ch][1] for ch in range(3)], -1)
    out = np.clip(out + 0.5, 0, 255).astype(np.uint8)
    game = dict(ci, graded=dict(to=a.fine, grade=[list(g) for g in grade]))
    map_render.export(game, out, Path(a.out).resolve())


if __name__ == '__main__':
    main()
