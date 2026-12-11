"""The sea of fog's top over a scene and the land round it, varying (Adrian, 10 Dec 2026: "the fog's height will
vary ... only 1% will be seen at every mountain group"): at each place, the height over which only 1% of the ground
within RADIUS stands, as drawn (the field between its points). Worked out on the ground at 100 m out to the land
beyond's near level (far.json, 60 km round; the scene's own ground inside it): the field raised or lowered, place
by place, till the share out of it round each is the one asked (a disc's share by convolution), kept smooth;
off the mountains, raised so that the hills stay under it.
Written as fog.json beside the scene's scene.json; cockpit.gd reads it (without it, its top is level, FOG_TOP;
past its edge, its edge's).

    python tools/fog_field.py godot/data/craiului [--out-share 0.01] [--radius 5000]
    python tools/fog_field.py godot/data/craiului --cover 80 --radius 1500 --heap 1.0 --flat 1.0 --fill 1.0 --raise 80
"""
import argparse
import json
import os

import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates, maximum_filter
from scipy.signal import fftconvolve

CELL = 500.0        # m: the field's points this far apart
STEP = 100.0        # m: the ground it is worked out on
HILLS = 150.0       # m: off the mountains its top raised by up to so much (none of the hills out)
HEAP_ROUND = 4000.0 # m: --heap: its mean round a place, so far round (a gaussian's)
DEPTH_MOST = 1600.0 # m: fog_depth.png's deepest
FILL_ROUND = 6000.0 # m: --fill: its mean round a place, so far round (a gaussian's)
FLAT_HIGH = 350.0   # m: --flat: its mounds over their surroundings (HEAP_ROUND) at most some so high, their tops
                    # rounded off into plateaus
LOW_RELIEF = 400.0  # m: the mountains: round a place, its ground's highest (all but the share) over its middle


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("scene")
    ap.add_argument("--out-share", type=float, default=0.01)
    ap.add_argument("--radius", type=float, default=5000.0)
    ap.add_argument("--cover", type=float, default=None, metavar="M",
                    help="none of the ground out: its top at least M over it everywhere (its swells lower it by up "
                         "to 35 m), following the relief in broad swells (--radius: how far round, then smoothed)")
    ap.add_argument("--heap", type=float, default=0.0, metavar="K",
                    help="its mounds over the ridges heaped higher (Adrian, 11 Dec: 'the crests of cloud matching the "
                         "peaks don't show'): raised by K times how much its top stands over its mean round it "
                         "(HEAP_ROUND); only raised, so still none of the ground out")
    ap.add_argument("--fill", type=float, default=0.0, metavar="F",
                    help="its valleys filled (Adrian, 11 Dec: 'raise the fog a bit, I want the valleys to have more "
                         "of it, even if the peaks are less prominent'): raised by F times how much its top lies "
                         "under its mean FILL_ROUND round (after --heap)")
    ap.add_argument("--flat", type=float, default=0.0, metavar="F",
                    help="its tops flattened (Adrian, 11 Dec: 'the tops flattened'; a sea of fog under an inversion is "
                         "flat-topped, soft plateaus, not domes): what its mounds rise over their surroundings "
                         "(HEAP_ROUND) eased off (a tanh) to at most FLAT_HIGH/F; never under the cover asked (after --heap)")
    ap.add_argument("--raise", dest="lift", type=float, default=0.0, metavar="M", help="and all of it raised by M")
    a = ap.parse_args()
    s = json.load(open(os.path.join(a.scene, "scene.json")))["ground"]
    nx, ny = int(s["nx"]), int(s["ny"])
    g = np.fromfile(os.path.join(a.scene, "ground.u16"), dtype="<u2").reshape(ny, nx).astype(np.float64) * s["unit"]
    far = json.load(open(os.path.join(a.scene, "far.json")))
    lv = [v for v in far["levels"] if v["name"] == "near"][0]
    fh = np.fromfile(os.path.join(a.scene, lv["heights"]), dtype="<u2").reshape(lv["ny"], lv["nx"]) * lv["unit"]
    # the ground at STEP over the near level's square, the scene's own inside it
    X0, Y1 = lv["x0"], lv["y1"]
    n = int(round((lv["nx"] - 1) * lv["cell"] / STEP)) + 1
    xs = X0 + np.arange(n) * STEP
    ys = Y1 - np.arange(n) * STEP
    gx, gy = np.meshgrid(xs, ys)
    H = map_coordinates(fh.astype(np.float64), [(Y1 - gy) / lv["cell"], (gx - X0) / lv["cell"]], order=1)
    u = (gx - s["x0"]) / s["cell"]
    v = (s["y1"] - gy) / s["cell"]
    inside = (u >= 0) & (v >= 0) & (u <= nx - 1) & (v <= ny - 1)
    H[inside] = map_coordinates(g, [v[inside], u[inside]], order=1)
    # the field's points over it
    fn = int(round((n - 1) * STEP / CELL)) + 1
    per = int(round(CELL / STEP))
    r = int(round(a.radius / STEP))
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
    disc = (xx * xx + yy * yy <= r * r).astype(np.float64)
    count = fftconvolve(np.ones_like(H), disc, mode="same")

    def up(t):                          # the field at the ground's points, between its points as drawn (a cubic
                                        # B-spline, not through its points: fog_top.gdshaderinc's fog_base)
        k = np.arange(n) / per
        return map_coordinates(t, np.meshgrid(k, k, indexing="ij"), order=3, mode="nearest", prefilter=False)

    def share(t):                       # round each of the field's points, the share of the ground over it
        out = fftconvolve((H > up(t)).astype(np.float64), disc, mode="same") / count
        return np.clip(out[::per, ::per], 0.0, 1.0)

    if a.cover is not None:
        t, covers = cover(H, a, n, fn, per, up), True
        least = t.copy()                # (the cover asked: none of the ground out)
        if a.heap > 0.0:
            t = t + a.heap * np.maximum(t - gaussian_filter(t, HEAP_ROUND / CELL), 0.0)
        if a.flat > 0.0:                # (its mounds eased off at the top: plateaus, not domes)
            mean = gaussian_filter(t, HEAP_ROUND / CELL)
            most = FLAT_HIGH / a.flat
            t = np.where(t > mean, mean + most * np.tanh(np.maximum(t - mean, 0.0) / most), t)
            t = np.maximum(gaussian_filter(t, 0.7), least)
        if a.fill > 0.0:
            t = t + a.fill * np.maximum(gaussian_filter(t, FILL_ROUND / CELL) - t, 0.0)
        t = t + a.lift
    else:
        t, covers = share_field(H, a, fn, per, r, xx, yy, share), False
    base = up(t)
    print("the fog's top: %.0f to %.0f m; out of it: over the scene %.2f%%, over all of it %.2f%%"
          % (t.min(), t.max(), 100 * (H[inside] > base[inside]).mean(), 100 * (H > base).mean()))
    print("  under it at least: %.1f m" % (base - H).min())
    for name, (px, py) in {"Piatra Craiului's top": (-3047.0, -1517.0)}.items():
        for rr in (3000.0, 5000.0, 8000.0):
            m = (gx - px) ** 2 + (gy - py) ** 2 <= rr * rr
            print("  %s, within %.0f km: %.2f%% out" % (name, rr / 1000, 100 * (H[m] > base[m]).mean()))
    out = {"x0": X0, "y1": Y1, "cell": CELL, "nx": fn, "ny": fn, "out_share": 0.0 if covers else a.out_share,
           "radius": a.radius, "covers": covers, "tops": [round(float(x), 1) for x in t.ravel()]}
    json.dump(out, open(os.path.join(a.scene, "fog.json"), "w"), separators=(",", ":"))
    depth(a.scene, base - H, X0, Y1, (n - 1) * STEP)
    print("written:", os.path.join(a.scene, "fog.json"), "(%d by %d points, %.0f m apart)" % (fn, fn, CELL))


def depth(scene, d, x0, y1, side):
    """How thick it is at each place (its top before its swells over the ground, at STEP; Adrian, 11 Dec: "the fog
    not as thick everywhere"): over the ridges thin, greyer; in the deep valleys thick, whiter (fog_top.gdshaderinc's
    fog_colour). fog_depth.png: 8 bits, the square root of its depth over DEPTH_MOST (finer where it is thin)."""
    from PIL import Image
    v = np.sqrt(np.clip(gaussian_filter(d, 1.0) / DEPTH_MOST, 0.0, 1.0))
    Image.fromarray((v * 255.0 + 0.5).astype(np.uint8)).save(os.path.join(scene, "fog_depth.png"))
    json.dump({"x0": x0, "y1": y1, "side": side, "most": DEPTH_MOST},
              open(os.path.join(scene, "fog_depth.json"), "w"))
    print("its depth: %.0f to %.0f m (half under %.0f m); written: fog_depth.png (%d px, %.0f m a pixel)"
          % (d.min(), d.max(), np.median(d), d.shape[0], side / (d.shape[0] - 1)))


def cover(H, a, n, fn, per, up):
    """All of the ground under it (Adrian, 10 Dec: "cover the crests completely, nothing seen, but the waves
    stay"): at each point the highest ground within the radius, smoothed, then raised where, between its points,
    the ground would come within a.cover of it."""
    r = int(round(a.radius / STEP))
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
    high = maximum_filter(H, footprint=(xx * xx + yy * yy <= r * r))
    t = gaussian_filter(high[::per, ::per], 2.0) + a.cover
    for _ in range(30):
        short = maximum_filter(H + a.cover - up(t), size=2 * per + 1)[::per, ::per]
        if short.max() < 0.05:
            break
        t += np.maximum(short, 0.0)
    return t


def share_field(H, a, fn, per, r, xx, yy, share):
    relief = np.zeros((fn, fn))         # (its highest share over its middle: small on the plains and hills)
    t = np.zeros((fn, fn))              # first, at each point the height over which the share stands of the ground
    hs = H[::2, ::2]                    # in the disc round it (at 200 m)
    r2 = r // 2
    oy, ox = np.nonzero((xx[::2, ::2] ** 2 + yy[::2, ::2] ** 2) <= r * r)
    oy, ox = oy - r2, ox - r2
    for i in range(fn):
        ci = np.clip(i * per // 2 + oy, 0, hs.shape[0] - 1)
        cj = np.clip(np.arange(fn)[:, None] * per // 2 + ox[None, :], 0, hs.shape[1] - 1)
        q = np.percentile(hs[np.broadcast_to(ci, cj.shape), cj], [100.0 * (1.0 - a.out_share), 50.0], axis=1)
        t[i] = q[0]
        relief[i] = q[0] - q[1]
    t = gaussian_filter(t, 1.0)
    step = 30.0                         # then raised or lowered a little, place by place, till as drawn (between its
    for _ in range(30):                 # points, smoothed) the share round each is the one asked
        t += gaussian_filter(step * np.clip((share(t) - a.out_share) / a.out_share, -1.0, 1.0), 1.0)
        step = max(step * 0.9, 2.0)
    # off the mountains (the ground round a place within LOW_RELIEF of its middle), its top raised by up to HILLS:
    # there the hills under it (Adrian: "at every mountain group"; the plains and hills not dotted with them)
    t += gaussian_filter(HILLS * np.clip(1.0 - relief / LOW_RELIEF, 0.0, 1.0), 2.0)
    return t


if __name__ == "__main__":
    main()
