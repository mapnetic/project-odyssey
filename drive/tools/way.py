"""The way of the car that drives itself, and where the machine begins: the main road, as far as it goes on from the middle to both sides (squares.py, join.py)"""
import numpy as np
from scipy import ndimage as ndi
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree

CAR = ('primary', 'secondary', 'tertiary', 'unclassified', 'residential', 'living_street')


def along(m, step):
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(m, axis=0).T))]
    q = np.linspace(0, t[-1], max(2, int(t[-1] / step) + 1))
    return np.c_[np.interp(q, t, m[:, 0]), np.interp(q, t, m[:, 1])]


def way(roads, mid, inside):
    """roads: [(kind, width, points)]; inside(points): which are on the place's ground. (the points of the way, which of them it begins at)"""
    main = ('primary', 'secondary', 'tertiary')
    for more in (CAR, None):                                 # (a valley with a forest road alone; nor that: its tracks)
        if not any(k in main and inside(m).any() for k, _, m in roads):
            main = more or tuple({k for k, _, _ in roads})
    if not any(k in main and inside(m).any() for k, _, m in roads):          # (nothing at all: a line over the land, for the machine walks anywhere)
        roads, main = [('none', 4.0, mid + np.array([[-60.0, 0], [60.0, 0]]))], ('none',)
    pts, link = [], []
    for k, _, m in roads:
        if k in main:
            p = along(m, 2.0)
            n = len(pts)
            pts += list(p)
            link += [(n + i, n + i + 1) for i in range(len(p) - 1)]
    pts = np.array(pts)
    link += list(cKDTree(pts).query_pairs(2.0))
    a, b = np.array(link).T
    wt = np.hypot(*(pts[a] - pts[b]).T) + .01
    gr = csr_matrix((np.r_[wt, wt], (np.r_[a, b], np.r_[b, a])), shape=(len(pts),) * 2)
    on = inside(pts)
    s = int(np.argmin(np.hypot(*(pts - mid).T) + np.where(on, 0, 1e7)))
    dist, pre = dijkstra(gr, indices=s, return_predecessors=True)
    dist = np.where(np.isfinite(dist) & on, dist, -1)

    def back(e):
        w = [e]
        while w[-1] != s:
            w.append(int(pre[w[-1]]))
        return w
    one = back(int(np.argmax(dist)))                         # from the farthest to the middle
    two = back(max((q for q in np.argsort(-dist) if dist[q] > 0 and (len(one) < 60 or not set(back(int(q))[-60:-20]) & set(one[-60:]))),
                   key=lambda q: dist[q], default=s))
    w = np.array([pts[q] for q in one + two[::-1][1:]])
    start = len(one) - 1
    w = ndi.uniform_filter1d(w, 5, axis=0, mode='nearest')
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(w, axis=0).T))]
    q = np.arange(0, t[-1], 2.0) if t[-1] > 4 else t
    w = np.c_[np.interp(q, t, w[:, 0]), np.interp(q, t, w[:, 1])]
    return w, min(int(t[start] / 2), len(w) - 1)
