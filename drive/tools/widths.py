"""The roads of a project as wide as painted-map draws them (map3d/diorama/roads.py: OSM's surfaces, lanes), not by their kind alone as lines.npz has
them: Magura's gravel road is 9 m there and 5.6 m drawn. Last in each: has it white lines (a main road's asphalt).
(pack.py, lidar.py: lines(pm, project) for landcover.load_lines)"""
import json
import os
from pathlib import Path

import numpy as np


def lines(pm, project):
    os.environ.setdefault('DIORAMA_REALISM', '1')
    import landcover as lc
    import panorama as pa
    import roads
    from scipy.spatial import cKDTree
    pr = Path(pm) / 'projects' / project
    got = [(k, float(w), np.asarray(m, float), *r) for k, w, m, *r in lc.load_lines(pr / 'lines.npz')]
    p = np.vstack([m for _, _, m, *_ in got])
    loc = pa.Local(*json.loads((pr / 'area.json').read_text(encoding='utf-8'))['origin'])
    net, why = roads.network(pr, loc, (*p.min(0), *p.max(0)), pr / 'lines.npz')
    if net is None:
        print('widths: by their kind,', why)
        return [(*g, True) for g in got]
    car = net['link_cls'] <= max(roads.VEHICLE)
    on = car[net['seg_link']]
    main = (net['link_cls'] == roads.MAIN)[net['seg_link'][on]]
    at, wide = (net['A'][on] + net['B'][on]) / 2, (net['link_cw'] + 0.6)[net['seg_link'][on]]
    tree = cKDTree(at)
    out = []
    for k, w, m, *r in got:
        t = np.r_[0, np.cumsum(np.hypot(*np.diff(m, axis=0).T))]
        v = np.arange(0, t[-1] + 1, 2.0)
        d, i = tree.query(np.c_[np.interp(v, t, m[:, 0]), np.interp(v, t, m[:, 1])])
        ok = d < 2.5
        out.append((k, float(np.median(wide[i[ok]])) if ok.mean() > 0.5 else w, m, *r, bool(main[i[ok]].mean() > 0.5) if ok.mean() > 0.5 else True))
    return out
