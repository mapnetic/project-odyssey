"""A stream that rises and falls: how high the water stands in a valley at each of four flows, reckoned once (the shallow water equations without their
advection, Bates et al. 2010, on the place's own ground), so that the game only reads it (Adrian, 1 Jan 2027: "if we put the physics of fluids into the map, the water to rise and fall").
    python tools/flood.py <place folder> <name> <x0,y0,x1,y1> <where it comes in: x,y> [m3/s: 2,20,70,160] [m a cell: 2] --scene <scene.npz> [--under <the renders' folder>] [--see <png>]
<place>/f/: <name>.json, <name>.bin (deflated, rows from the north: 4 half floats a cell, the water's height over `floor` at each flow, carried a little over the dry
ground beside it so that its edge can be drawn by the ground's own form, DRY where there is none; then 4 half floats: its speed in m/s at the third flow, how far along its bed the place is from where the water comes in (m), 0)"""
import heapq
import json
import sys
import time
import zlib
from pathlib import Path

import numpy as np
from scipy import ndimage as ndi
from scipy.interpolate import RectBivariateSpline

out, name = Path(sys.argv[1]), sys.argv[2]
x0, y0, x1, y1 = (float(v) for v in sys.argv[3].split(','))
src = [float(v) for v in sys.argv[4].split(',')]
flows = [float(v) for v in (sys.argv[5] if len(sys.argv) > 5 else '2,20,70,160').split(',')]
DX = float(sys.argv[6]) if len(sys.argv) > 6 else 2.0
DRY, G, MANNING = -100.0, 9.81, .055
w, h = round((x1 - x0) / DX), round((y1 - y0) / DX)
xs, ys = x0 + (np.arange(w) + .5) * DX, y1 - (np.arange(h) + .5) * DX
# the ground: the render's own (its scene.npz), for the game's blocks know it near the roads only
c = np.load(sys.argv[sys.argv.index('--scene') + 1])
mx, my, mz = c['mesh_x'][0] + float(c['cx']), c['mesh_y'][:, 0] + float(c['cy']), c['mesh_z'].astype(np.float64)
if my[0] > my[-1]:
    my, mz = my[::-1], mz[::-1]
a, b = (slice(np.searchsorted(m, p) - 3, np.searchsorted(m, q) + 3) for m, p, q in ((my, y0, y1), (mx, x0, x1)))
Z = RectBivariateSpline(my[a], mx[b], mz[a, b], s=0)(ys[::-1], xs)[::-1]
# ... and where its pictures are there, what they show: the rocks and the earth laid on it move it by metres
if '--under' in sys.argv:
    SP, CP, SIDE = .573576436, .819152044, 76.8
    add, much = np.zeros((h, w)), np.zeros((h, w))
    for f in Path(sys.argv[sys.argv.index('--under') + 1]).glob('*_under.npy'):
        a, b = (int(v) for v in f.stem.split('_')[:2])
        if not x0 - SIDE < a * SIDE < x1:
            continue
        g = np.load(f).astype(np.float64)
        if g.max() < y0 or g.min() > y1:
            continue
        k = SIDE / len(g)
        v = np.broadcast_to(((b + 1) * SIDE - (np.arange(len(g)) + .5) * k)[:, None], g.shape)
        u = np.broadcast_to(a * SIDE + (np.arange(len(g)) + .5) * k, g.shape)
        r_, c_ = np.floor((y1 - g) / DX).astype(int), np.floor((u - x0) / DX).astype(int)
        m = np.isfinite(g) & (r_ >= 0) & (r_ < h) & (c_ >= 0) & (c_ < w)
        np.add.at(add, (r_[m], c_[m]), ((v - g * SP) / CP)[m])
        np.add.at(much, (r_[m], c_[m]), 1)
    has = much > 3
    e = np.where(has, add / np.maximum(much, 1) - Z, 0)
    o, at = ndi.distance_transform_edt(~has, return_indices=True)
    Z = Z + ndi.gaussian_filter(e[tuple(at)] * np.clip(1 - o * DX / 16, 0, 1), .6)
    print('%.0f%% of the ground as the pictures have it' % (has.mean() * 100))
i, j = int((y1 - src[1]) / DX), int((src[0] - x0) / DX)
r = 8
k = np.unravel_index(Z[i - r:i + r + 1, j - r:j + r + 1].argmin(), (2 * r + 1,) * 2)
i, j = i - r + k[0], j - r + k[1]                          # (its bed, near there)
# the bed: the ground is known every few metres only, and lies across it here and there like a dam; cut through along the way water would find
to, done, heap = {}, np.zeros((h, w), bool), []
edge = [(Z[a, b], a, b) for a in range(h) for b in range(w) if (a in (2, h - 3) or b in (2, w - 3)) and 2 <= a < h - 2 and 2 <= b < w - 2]
heapq.heappush(heap, min(edge))                            # (out by the lowest place of the edge)
done[heap[0][1:]] = True
while heap:
    z, a, b = heapq.heappop(heap)
    if (a, b) == (i, j):
        break
    for e, f in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
        q = a + e, b + f
        if 2 <= q[0] < h - 2 and 2 <= q[1] < w - 2 and not done[q]:
            done[q] = True
            to[q] = (a, b)
            heapq.heappush(heap, (max(z, Z[q]), *q))
way = [(i, j)]
while way[-1] in to:
    way.append(to[way[-1]])
bed = np.minimum.accumulate([Z[q] for q in way])
bed = np.minimum(bed, np.interp(np.arange(len(bed)), [0, len(bed) - 1], [bed[0], bed[-1]]) + 6) - .6
cut, line = np.full((h, w), 1e9), np.ones((h, w), bool)
mark = np.zeros((h, w), int)
for k, (q, z) in enumerate(zip(way, bed)):
    mark[q] = k
    line[q] = False
    cut[q] = min(cut[q], z)
off, at = ndi.distance_transform_edt(line, return_indices=True)
high = np.maximum(Z, 0)
Z = np.where(off * DX < 15, np.minimum(Z, cut[tuple(at)] + np.maximum(off * DX - 3.0, 0) * 1.1), Z)
dug = ndi.gaussian_filter(high - Z, 1.0)                   # (the picture's ground is not cut: the water shown goes over what was)
print('the bed: %d m long, from %.0f to %.0f m, %.1f m cut at most' % (len(way) * DX, bed[0], bed[-1], (high - Z).max()))
H, qx, qy = np.zeros((h, w)), np.zeros((h, w + 1)), np.zeros((h + 1, w))
Ws, floor, t0 = [], float(np.floor(Z.min())), time.time()
for n, Q_ in enumerate(flows):
    t = 0.0
    if n == 0:
        H[off * DX < 3.5] = .35                             # (its bed is wet from the first: it need not fill every hollow)
    while t < (900 if n == 0 else 480):
        Q = Q_
        dt = min(.6 * DX / np.sqrt(G * max(H.max(), .05)), 1.0)
        S = Z + H
        for q, ax in ((qx, 1), (qy, 0)):
            a, b = (np.s_[:, :-1], np.s_[:, 1:]) if ax else (np.s_[:-1], np.s_[1:])
            hf = np.maximum(S[a], S[b]) - np.maximum(Z[a], Z[b])
            inn = np.s_[:, 1:-1] if ax else np.s_[1:-1]
            f = q[inn]
            wet = hf > 1e-3
            hs = np.where(wet, hf, 1.0)
            f[:] = np.where(wet, (f - G * hs * dt * (S[b] - S[a]) / DX) / (1 + G * dt * MANNING ** 2 * np.abs(f) / hs ** (7 / 3)), 0)
            lim = hs * 7.0                                  # (no faster than 7 m/s)
            np.clip(f, -lim, lim, out=f)
        # no more leaves a cell than it holds
        go = (np.maximum(-qx[:, :-1], 0) + np.maximum(qx[:, 1:], 0) + np.maximum(-qy[:-1], 0) + np.maximum(qy[1:], 0)) * dt / DX
        k = np.where(go > H, H / np.maximum(go, 1e-9), 1)
        qx[:, 1:-1] = np.where(qx[:, 1:-1] > 0, qx[:, 1:-1] * k[:, :-1], qx[:, 1:-1] * k[:, 1:])
        qy[1:-1] = np.where(qy[1:-1] > 0, qy[1:-1] * k[:-1], qy[1:-1] * k[1:])
        H += (qx[:, :-1] - qx[:, 1:] + qy[:-1] - qy[1:]) * dt / DX
        H[i - 1:i + 2, j - 1:j + 2] += Q * dt / (9 * DX * DX)
        H[:2], H[-2:], H[:, :2], H[:, -2:] = 0, 0, 0, 0    # (out of the map)
        H = np.maximum(H, 0)
        t += dt
    wet = H > .025
    lab, _ = ndi.label(wet, np.ones((3, 3)))
    wet = lab == lab[i, j]
    near = ndi.distance_transform_edt(~wet, return_indices=True)
    W = (Z + H)[tuple(near[1])]
    W = ndi.gaussian_filter(W, 1.0)
    Ws.append(np.where(near[0] * DX < 14, W + dug - floor, DRY))
    if n == 2:
        hm = np.maximum(H, .15)
        V = [ndi.gaussian_filter(v, 1.2) for v in ((qx[:, :-1] + qx[:, 1:]) / 2 / hm, -(qy[:-1] + qy[1:]) / 2 / hm)]
        V = [v[tuple(ndi.distance_transform_edt(~wet, return_distances=False, return_indices=True))] for v in V]
    print('%5.0f m3/s: %.1f ha, %.1f m deep at most, %.2f m in the middle, %.0f s' % (Q_, wet.sum() * DX * DX / 1e4, H.max(), np.median(H[wet]), time.time() - t0), flush=True)
away = ndi.gaussian_filter(np.array([k for k in range(len(way))])[mark[tuple(at)]] * DX, 2.0)          # m from where it comes in, along its bed
for n in (1, 2, 3):
    Ws[n] = np.maximum(Ws[n], Ws[n - 1])
(out / 'f').mkdir(exist_ok=True)
b = np.stack(Ws, -1).astype('<f2').tobytes() + np.stack(V + [away, away * 0], -1).astype('<f2').tobytes()
(out / 'f' / f'{name}.bin').write_bytes(zlib.compress(b, 9))
(out / 'f' / f'{name}.json').write_text(json.dumps(dict(at=[x0, y1], cell=DX, size=[w, h], floor=floor, flows=flows)))
if '--see' in sys.argv:
    from PIL import Image
    e = np.gradient(Z)
    s = np.clip(140 + 60 * (e[0] - e[1]), 0, 255)[..., None].repeat(3, 2)
    Z = high
    for W, c in zip(Ws[::-1], ((200, 120, 90), (210, 180, 90), (90, 170, 200), (40, 80, 220))):
        s[(W + floor - Z) > .03] = c
    Image.fromarray(s.astype(np.uint8)).resize((w * 2, h * 2)).save(sys.argv[sys.argv.index('--see') + 1])
