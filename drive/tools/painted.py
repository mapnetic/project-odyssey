#!/usr/bin/env python3
"""What the painted view from the seat needs (scripts/painted.gd), from the scene painted-map drew the picture from; after
lidar.py, no Blender:

    python painted.py <painted-map> <chunk folder> <render.py's folder> <data folder>          -> <data folder>/painted/

houses.bin   the houses and the fences: corners (x y z), normals, u v, colour (tint, linear), what (picture's layer; -1 the
             tint alone, -2 boards, -3 wire, -4 a wall | 0 wall 1 roof 2 window 3 door 4 a detail 5 a fence | a number 0..1 of
             its house | 0), each array whole, one after the other, in the scene's axes; zlib
pics.jpg     engine/houses' pictures, one under the other
trees.bin    x y z, radius, height, colour (linear), a tree; zlib
shade.bin    0.25 m: up to what height (over zmin) the evening sun does not reach there; half floats, zlib. One look at it
             tells whether any point is in the shade: no shadows are drawn while playing
leaf.png     four clusters of leaves, as dabs of a brush, and blades of grass          noise.png    what the brush does
"""
import sys
import zlib
from pathlib import Path

args = sys.argv[:]
here = Path(__file__).resolve().parent
exec((here / 'lidar.py').read_text().split("rows = []")[0].split('"""', 2)[2])     # (its reading of the scene)
res = out / 'painted'
res.mkdir(parents=True, exist_ok=True)
PX = 512
SUN = (242.0, 15.0)                                      # the evening sun: from where (compass), how high (degrees)
zmin = float(H.min())
scene = lambda p: np.c_[p[:, 0] - mx, p[:, 2] - zmin, my - p[:, 1]]
lin = lambda c: houses3d._lin(c)
UV = np.frombuffer(m.uv, np.float32).reshape(-1, 2)
TI = np.frombuffer(m.tint, np.float32).reshape(-1, 3)
MI = np.frombuffer(m.mat, np.int32)
pics = sorted({q[1] for q in houses3d.MATS if q[1]})
sheet = Image.new('RGB', (PX, PX * len(pics)))
for i, p in enumerate(pics):
    im = Image.open(pm / 'engine' / 'houses' / (p + '.png')).convert('RGBA')
    bg = Image.new('RGBA', im.size, (120, 90, 70, 255))
    sheet.paste(Image.alpha_composite(bg, im).convert('RGB').resize((PX, PX), Image.LANCZOS), (0, PX * i))
sheet.save(res / 'pics.jpg', quality=90)
from scipy.spatial import cKDTree  # noqa: E402
near_house = cKDTree(np.c_[z['house_x'] + cx, z['house_y'] + cy])
out_ = []


def tri(p, uv, tint, pic, kind, who):
    nrm = np.cross(p[1] - p[0], p[2] - p[0])
    if np.linalg.norm(nrm) < 1e-6:
        return
    nrm = nrm / np.linalg.norm(nrm)
    for i in range(1, len(p) - 1):
        t = [0, i, i + 1]
        out_.append(np.c_[p[t], np.tile(nrm, (3, 1)), uv[t], np.tile(tint, (3, 1)), np.full(3, pic), np.full(3, kind), np.full(3, who)])


s = 0
for n, mi in zip(N, MI):
    p, uv, ti = V[s:s + n], UV[s:s + n], TI[s]
    s += n
    name, pic, tm, col, _ = houses3d.MATS[mi]
    c = p.mean(0)
    far = max(abs(c[0] - mx), abs(c[1] - my))
    k = kind_of(name)
    if far < size / 2 + 25 or (far < 900 and k in (0, 1)):
        who = near_house.query(c[:2])[1]
        tri(p.astype(float), uv, ti if pic else ti * lin(col), pics.index(pic) if pic else -1, k, (who * 0.61803) % 1.0)
fp, fl, fk, fh, fc = z['fence_pts'], z['fence_line'], z['fence_kind'], z['fence_h'], z['fence_col']
run = 0.0
for i in range(len(fp) - 1):
    if fl[i] != fl[i + 1]:
        run = 0.0
        continue
    a, b = fp[i] + (cx, cy, 0), fp[i + 1] + (cx, cy, 0)
    if max(abs(a[0] - mx), abs(a[1] - my)) > size / 2 + 25:
        continue
    h = float(fh[fl[i]])
    up = np.array((0, 0, h))
    ln = float(np.hypot(*(b - a)[:2]))
    kd = int(fk[fl[i]])
    tri(np.array([a, b, b + up, a + up], float), np.array([(run, 0), (run + ln, 0), (run + ln, h), (run, h)], float),
        lin(fc[fl[i]]), -3 if kd in WIRE else -4 if kd == 3 else -2, 5, 0.5)
    run += ln

T = np.vstack(out_).astype(np.float64)
part = [scene(T[:, :3]), np.c_[T[:, 3], T[:, 5], -T[:, 4]], T[:, 6:8], np.c_[T[:, 8:11], np.ones(len(T))], np.c_[T[:, 11:14], np.zeros(len(T))]]
(res / 'houses.bin').write_bytes(zlib.compress(b''.join(np.ascontiguousarray(q, np.float32).tobytes() for q in part), 9))

# --- the trees
tx, ty, tz, tr, th = z['tree_x'] + cx, z['tree_y'] + cy, z['tree_z'], z['tree_r'], z['tree_h']
far = np.maximum(abs(tx - mx), abs(ty - my))
keep = (far < 900) & ((far < 420) | (rng.random(len(far)) < 0.5))
grow = np.where(far < 420, 1.0, 1.25)                    # (half of them, far off, each wider)
col = lin(z['sp_col'][z['tree_sp']] * rng.uniform(0.86, 1.14, (len(far), 1)))
Q = np.c_[tx - mx, tz - zmin, my - ty, tr * grow, th, col][keep].astype(np.float32)
(res / 'trees.bin').write_bytes(zlib.compress(Q.tobytes(), 9))

# --- the shade: along the sun's way, the highest thing less what the sun has come down by then
top = np.load(src / 'top_solid.npy').astype(np.float32)
n = len(top)
cell = size / n
yy, xx = np.mgrid[0:n, 0:n]
for i in np.nonzero(far < size / 2 + 12)[0]:             # (the crowns, as domes)
    a, b, r = (tx[i] - u0) / cell, (y0 + size - ty[i]) / cell, tr[i] / cell
    i0, i1, j0, j1 = int(max(0, b - r)), int(min(n, b + r + 2)), int(max(0, a - r)), int(min(n, a + r + 2))
    if i0 >= i1 or j0 >= j1:
        continue
    q = ((yy[i0:i1, j0:j1] - b) ** 2 + (xx[i0:i1, j0:j1] - a) ** 2) / r ** 2
    dome = tz[i] + th[i] * (0.6 + 0.4 * np.sqrt(np.clip(1 - q, 0, 1)))
    top[i0:i1, j0:j1] = np.where(q < 1, np.maximum(top[i0:i1, j0:j1], dome), top[i0:i1, j0:j1])
az, alt = np.radians(SUN)
S = np.full((n, n), -1e3, np.float32)
for d in np.arange(0.5, 75, 0.25):
    di, dj = int(round(-np.cos(az) * d / cell)), int(round(np.sin(az) * d / cell))       # towards the sun
    a = top[max(0, di):n + min(0, di), max(0, dj):n + min(0, dj)] - d * np.tan(alt)
    o = S[max(0, -di):n + min(0, -di), max(0, -dj):n + min(0, -dj)]
    np.maximum(o, a, out=o)
S = ndi.gaussian_filter(np.maximum(S, zmin - 2), 0.7) - zmin
(res / 'shade.bin').write_bytes(zlib.compress(S.astype(np.float16).tobytes(), 9))

# --- the brush, the leaves
m_ = 512
fx, fy = np.meshgrid(np.fft.fftfreq(m_) * m_, np.fft.fftfreq(m_) * m_)


def grain(lo, sx, sy, seed):                             # (a noise that repeats without a seam)
    f = np.hypot(fx * sx, fy * sy)
    w = np.where(f > 0, 1 / np.maximum(f, lo) ** 1.55, 0)
    a = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).normal(size=(m_, m_))) * w).real
    r = np.argsort(np.argsort(a.ravel())).reshape(a.shape) / a.size                       # (every value as often)
    return (r * 255).astype(np.uint8)


Image.fromarray(np.dstack([grain(4, 1, 1, 1), grain(5, 5, 0.8, 2), grain(24, 1, 1, 3)])).save(res / 'noise.png')
K = 256
u, v = np.meshgrid((np.arange(K) + 0.5) / K - 0.5, (np.arange(K) + 0.5) / K - 0.5)
leaf = np.zeros((K, K * 5, 4), np.float32)
for t in range(4):
    r2 = np.random.default_rng(40 + t)
    for i in range(13):
        a, r = i * 2.4 + t, 0.05 + 0.33 * np.sqrt(i / 13)
        x, y = u - r * np.cos(a), v - r * np.sin(a)
        e = r2.uniform(0, 6.28)
        x, y = x * np.cos(e) + y * np.sin(e), -x * np.sin(e) + y * np.cos(e)
        in_ = np.hypot(x / 0.125, y / 0.062) < 1
        shade_ = r2.uniform(0.72, 1.12) * (1 + 0.9 * y / 0.062 * 0.15)
        leaf[:, t * K:(t + 1) * K][in_] = np.stack([shade_[in_]] * 3 + [np.ones(in_.sum())], 1)
r2 = np.random.default_rng(9)
for i in range(16):
    x0_, h_, b_ = r2.uniform(-0.45, 0.45), r2.uniform(0.45, 0.98), r2.uniform(-0.22, 0.22)
    up = 0.5 - v
    in_ = (abs(u - x0_ - b_ * up ** 2) < 0.022 * (1 - up / h_)) & (up < h_)
    leaf[:, 4 * K:][in_] = np.stack([(0.62 + 0.5 * up)[in_]] * 3 + [np.ones(in_.sum())], 1)
rgb = np.where(leaf[..., 3:] > 0, leaf[..., :3], 0.85)
Image.fromarray((np.clip(np.dstack([rgb / 1.3, leaf[..., 3:]]), 0, 1) * 255).astype(np.uint8)).save(res / 'leaf.png', optimize=True)
print(len(T) // 3, 'triangles,', len(Q), 'trees', {p.name: p.stat().st_size // 1024 for p in res.iterdir()})
