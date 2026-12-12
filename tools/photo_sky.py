"""A photographed sky made ready for the game (Adrian, 12 Dec 2026: "try an HDRI sky with a low sunrise sun", then
"start with the day cycle": cockpit.gd's PHOTO_DAY). Poly Haven's skies (CC0, the "puresky" ones: no ground) are
photographs with the sun's true light in them, up to half a million times the sky's; the game draws them as they
are (no tone mapping: its colours are tuned on GL Compatibility), so:

  - its light is first brought to the others' (--gain: Poly Haven evens out each photo's exposure, so a dawn comes
    as bright as noon);
  - its sun taken out (--unsun: the sky filled in from a ring round it), the game drawing its own where ours is
    (two photos fading one into the other would show two suns);
  - the brightest light is rolled off softly under white (--knee): the sun's glare round it a white that thins, not
    a whole quarter of the sky burnt white;
  - the photo's low band (taken from the ground, its clouds and grey haze lie along the horizon, odd over a sea of
    fog) is calmed: below --calm LOW,HIGH degrees the sky just above it is carried down (a little brighter, --lift,
    as haze is), but not the sun and its glow (brighter than --keep times that); under LOW, the row at LOW all the
    way down (the fog's far edge melts into the colour seen just above it).

Written as an 8-bit PNG (sRGB): after the roll-off nothing is brighter than white. It prints where its sun is
(across the picture, 0 to 1, and how high, degrees; a dawn's or a dusk's, under the horizon, is not found: Poly
Haven puts every sun 0.6 across).

The day's skies (4k .hdr from polyhaven.com/a/<name>; --calm 2,10 --keep 1.5 for all; --gain as given):

    python tools/photo_sky.py rocky_ridge_puresky_4k.hdr godot/data/skies/rocky_ridge.png --calm 2,10 --keep 1.5 \
        --unsun 2,6
    python tools/photo_sky.py qwantani_<part>_puresky_4k.hdr godot/data/skies/qwantani_<part>.png --calm 2,10 \
        --keep 1.5 --gain G --unsun U
        (G: dawn 0.2, sunrise 0.25, sunset 0.47, dusk_1 0.12, the rest 1; U: morning, mid_morning, noon,
         afternoon, late_afternoon 14,24; sunrise, sunset and Rocky Ridge 2,6, their glow kept; dawn, dusk none)
"""
import argparse
import re

import numpy as np


def read_hdr(path):
    """A Radiance .hdr (RGBE, flat or run-length scanlines) as float32 (h, w, 3)."""
    data = open(path, 'rb').read()
    head_end = data.index(b'\n\n') + 2
    line_end = data.index(b'\n', head_end)
    m = re.match(rb'-Y (\d+) \+X (\d+)', data[head_end:line_end])
    h, w = int(m.group(1)), int(m.group(2))
    buf = data[line_end + 1:]
    out = np.empty((h, w, 4), np.uint8)
    p = 0
    for y in range(h):
        if buf[p] == 2 and buf[p + 1] == 2 and (buf[p + 2] << 8 | buf[p + 3]) == w:
            p += 4
            for c in range(4):
                x = 0
                row = out[y, :, c]
                while x < w:
                    n = int(buf[p])
                    p += 1
                    if n > 128:
                        row[x:x + n - 128] = buf[p]
                        x += n - 128
                        p += 1
                    else:
                        row[x:x + n] = np.frombuffer(buf, np.uint8, n, p)
                        x += n
                        p += n
        else:
            out[y] = np.frombuffer(buf, np.uint8, 4 * w, p).reshape(w, 4)
            p += 4 * w
    rgbe = out.astype(np.float32)
    scale = np.where(out[..., 3] > 0, np.ldexp(1.0, out[..., 3].astype(np.int32) - 136), 0.0)
    return rgbe[..., :3] * scale[..., None]


def write_png(path, img):
    """float (h, w, 3), all under 1 after the roll-off, sRGB-encoded into an 8-bit PNG (a tenth of an .hdr's size;
    Godot's panorama reads it as sRGB)."""
    from PIL import Image
    c = np.clip(img, 0, 1)
    c = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)
    Image.fromarray((c * 255 + 0.5).astype(np.uint8)).save(path, optimize=True)


def unsun(img, u, e, r_in, r_out):
    """The photo's sun taken out (Adrian, 12 Dec: "two suns are seen", as two photos fade one into the other; the
    game draws its own, where ours is, photo_sky.gdshaderinc): within r_in degrees of it the sky filled in from a
    ring r_out round it, beyond r_out the photo as it was, eased between."""
    h, w, _ = img.shape
    ppd = w / 360.0
    span = int((r_out * 3.0) * ppd / max(np.cos(np.radians(min(abs(e) + r_out * 3.0, 80.0))), 0.2))
    y0 = int((0.5 - e / 180.0) * h)
    ys = np.clip(np.arange(y0 - int(r_out * 3.0 * ppd), y0 + int(r_out * 3.0 * ppd)), 0, h - 1)
    xs = (int(u * w) + np.arange(-span, span)) % w
    win = img[np.ix_(ys, xs)]
    lat = np.radians((0.5 - (ys + 0.5) / h) * 180.0)[:, None]
    lon = np.radians((xs + 0.5) / w * 360.0)[None, :] - np.radians(u * 360.0)
    sun_lat = np.radians(e)
    cosang = np.sin(lat) * np.sin(sun_lat) + np.cos(lat) * np.cos(sun_lat) * np.cos(lon)
    ang = np.degrees(np.arccos(np.clip(cosang, -1, 1)))
    dlon = lon
    bearing = np.arctan2(np.sin(dlon) * np.cos(lat), np.cos(sun_lat) * np.sin(lat)
                         - np.sin(sun_lat) * np.cos(lat) * np.cos(dlon))
    # (the sky on a ring r_out round it, every degree of bearing, smoothed round the ring: what it is filled from,
    # eased from the ring's mean in its middle to the ring itself at r_out: no seam, no hole)
    th = np.radians(np.arange(360.0))
    dd = np.radians(r_out)
    lat2 = np.arcsin(np.sin(sun_lat) * np.cos(dd) + np.cos(sun_lat) * np.sin(dd) * np.cos(th))
    lon2 = np.radians(u * 360.0) + np.arctan2(np.sin(th) * np.sin(dd) * np.cos(sun_lat),
                                             np.cos(dd) - np.sin(sun_lat) * np.sin(lat2))
    ry = np.clip(((0.5 - np.degrees(lat2) / 180.0) * h).astype(int), 0, h - 1)
    rx = ((np.degrees(lon2) / 360.0 % 1.0) * w).astype(int) % w
    ring = img[ry, rx].copy()
    for _ in range(3):
        ring = sum(np.roll(ring, k, axis=0) for k in range(-10, 11)) / 21.0
    deg = (np.degrees(bearing) % 360.0).astype(int) % 360
    at = np.clip(ang / r_out, 0, 1)[..., None]
    at = at * at * (3 - 2 * at)
    fill = ring.mean(axis=0) * (1 - at) + ring[deg] * at
    m = 1.0 - np.clip((ang - r_in) / (r_out - r_in), 0, 1)
    m = (m * m * (3 - 2 * m))[..., None]
    img[np.ix_(ys, xs)] = win * (1 - m) + fill * m


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('src')
    ap.add_argument('dst')
    ap.add_argument('--calm', default='1,6', help='the low band calmed below LOW, back to the photo by HIGH (deg)')
    ap.add_argument('--lift', type=float, default=1.3, help='the band at most this much brighter than above it')
    ap.add_argument('--keep', type=float, default=3.0, help='brighter than this times the row median: kept')
    ap.add_argument('--gain', type=float, default=1.0, help='its light times this first (Poly Haven evens out each '
                    "photo's exposure: a dawn comes as bright as noon)")
    ap.add_argument('--unsun', default='', help='R_IN,R_OUT degrees: its sun taken out, the sky filled in from round '
                    'it (the game draws its own); none for a sun under the horizon')
    ap.add_argument('--knee', type=float, default=0.7, help='brighter than this rolls off softly under white')
    a = ap.parse_args()
    img = read_hdr(a.src) * a.gain
    h, w, _ = img.shape
    lum = img.max(axis=2)
    y, x = np.unravel_index(np.argmax(lum), lum.shape)
    print(f'its sun: across {(x + 0.5) / w:.4f}, {(0.5 - (y + 0.5) / h) * 180:.2f} degrees up '
          f'(PHOTO_SUN := Vector2({(x + 0.5) / w:.4f}, {(0.5 - (y + 0.5) / h) * 180:.2f}))')

    if a.unsun:
        r_in, r_out = (float(v) for v in a.unsun.split(','))
        unsun(img, (x + 0.5) / w, (0.5 - (y + 0.5) / h) * 180.0, r_in, r_out)
        lum = img.max(axis=2)

    low, high = (float(v) for v in a.calm.split(','))
    e = (0.5 - (np.arange(h) + 0.5) / h) * 180.0
    k = 1.0 - np.clip((e - low) / (high - low), 0, 1)
    k = k * k * (3 - 2 * k)
    y_high = int(np.argmin(np.abs(e - high)))
    ref = img[y_high].copy()                      # the sky just above the band, smoothed across
    box = max(w // 30, 1)
    cs = np.cumsum(np.concatenate([ref[-box:], ref, ref[:box]]), axis=0)
    ref = (cs[2 * box:] - cs[:-2 * box])[:w] / (2 * box)
    ref_lum = ref.max(axis=1)
    ref_med = np.median(ref_lum)
    y_low = int(np.argmin(np.abs(e - low)))       # (how much brighter its haze is low down, once: one lift,
    lift = np.clip(np.median(lum[y_low]) / ref_med, 1.0, a.lift)   # eased in: no step from row to row)
    below = None
    for yy in np.nonzero(k > 0)[0]:
        row = img[yy]
        if yy > y_low and below is not None:       # (under it, the row at LOW carried down, eased in over 1.5
            r = np.clip((yy - y_low) / (1.5 / 180.0 * h), 0, 1)   # degrees: the fog's far edge melts into the
            r = r * r * (3 - 2 * r)                 # colour just above it, fog_sea.gdshader)
            up = lift
            keep = np.clip((lum[yy] / (ref_lum * up) - a.keep) / a.keep, 0, 1)
            own = row * keep[:, None] + ref * up * (1 - keep[:, None])
            img[yy] = own * (1 - r) + below * r
            continue
        up = 1.0 + (lift - 1.0) * k[yy]
        target = ref * up
        keep = np.clip((lum[yy] / (ref_lum * up) - a.keep) / a.keep, 0, 1)  # the sun and its glow kept
        t = (k[yy] * (1 - keep))[:, None]
        img[yy] = row * (1 - t) + target * t
        if yy >= y_low:                             # (smoothed across, its sun held under twice the haze's
            below = np.minimum(img[yy], target * 2.0)   # light first: a sun just over it a broad glow on the haze,
            for _ in range(3):                      # no pillar; three box blurs, near a Gaussian's)
                cs = np.cumsum(np.concatenate([below[-box:], below, below[:box]]), axis=0)
                below = (cs[2 * box:] - cs[:-2 * box])[:w] / (2 * box)

    top = img.max(axis=2, keepdims=True)
    kn = a.knee
    rolled = np.where(top > kn, kn + (1 - kn) * (1 - np.exp(-(top - kn) / (1 - kn))), top)
    img = img * (rolled / np.maximum(top, 1e-9))
    write_png(a.dst, img)
    print(f'{a.dst}: {w}x{h}, brightest {img.max():.3f}')


if __name__ == '__main__':
    main()
