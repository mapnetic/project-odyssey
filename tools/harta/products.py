"""The data of the products the Corporation's AI computes in the game from the Mother's radar (Adrian, 13 Dec 2026:
"from the menu we can compute, with the help of the corporation's AI, different outputs that then stay in the
game... roads, contours, railways"). The game draws them itself, as layers of their own over the radar; here only
what they are made of is prepared, for a map's area, into <data>/products/:

- roads_rails.json: the main roads (motorway, trunk, primary, secondary: what the radar resolves, DESIGN.md) and the
  railways, from Overture Maps' transportation (OpenStreetMap's): {made, rect, credit, lines: [{k, p}]}, k the
  class ('motorway' ... 'rail'), p the points as lon, lat, lon, lat ... (6 decimals: ~0.1 m).
"""
import json
import time
from pathlib import Path

import sources


def roads_rails(data: Path, rect, log=print) -> dict:
    s, w, n, e = rect
    ls = sources.lines(s, w, n, e, data / 'cache', log)
    out = []
    for kind, a in ls:
        k = kind.split(':')[-1]
        out.append(dict(k=k, p=[round(float(v), 6) for v in a[:, :2].ravel()]))
    d = data / 'products'
    d.mkdir(parents=True, exist_ok=True)
    doc = dict(made=time.strftime('%Y-%m-%d %H:%M'), rect=list(rect), credit=sources.OVERTURE_CREDIT, lines=out)
    tmp = d / 'roads_rails.tmp.json'
    tmp.write_text(json.dumps(doc, separators=(',', ':')), encoding='utf-8')
    tmp.replace(d / 'roads_rails.json')
    kinds = {}
    for x in out:
        kinds[x['k']] = kinds.get(x['k'], 0) + 1
    return dict(ok=True, lines=len(out), kinds=kinds, file=str(d / 'roads_rails.json'))


if __name__ == '__main__':              # python products.py <data> [s w n e]
    import sys
    data = Path(sys.argv[1])
    rect = [float(v) for v in sys.argv[2:6]] if len(sys.argv) >= 6 else [45.36, 25.10, 45.70, 25.72]
    print(roads_rails(data, rect))
