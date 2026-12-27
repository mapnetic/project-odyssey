"""What the picture from above is too coarse to hold, seen from near: grass, gravel, asphalt, plaster, one a channel, in one
texture that repeats every 6 m. Drawn here, nothing photographed. 0.5: the picture's colour as it is.

    python near.py                                            (numpy, scipy, Pillow) -> textures/near.webp
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

N, M = 1024, 6.0
px = N / M
rng = np.random.default_rng(5)


def even(a, wide, spread):                      # no blotches wider than so (they would show the repeating), the mean 0.5
    a = a - ndi.gaussian_filter(a, wide, mode='wrap')
    return np.clip(0.5 + a / a.std() * spread, 0, 1)


def on_all_sides(draw, pts, fill, w):
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    for dx in (-N, 0, N):
        for dy in (-N, 0, N):
            if max(xs) + dx > -30 and min(xs) + dx < N + 30 and max(ys) + dy > -30 and min(ys) + dy < N + 30:
                draw.line([(x + dx, y + dy) for x, y in pts], fill=fill, width=w)


# grass: strokes that stand up, the nearer over the farther; darker at the foot
im = Image.new('L', (N, N), 90)
d = ImageDraw.Draw(im)
n = 26000
lean = ndi.gaussian_filter(rng.normal(size=(64, 64)), 3, mode='wrap')
lean /= lean.std()
for y in np.sort(rng.uniform(0, N, n)):
    x = rng.uniform(0, N)
    tall = rng.uniform(0.07, 0.17) * px
    side = (lean[int(y / 16) % 64, int(x / 16) % 64] * 0.35 + rng.normal() * 0.30) * tall
    c = rng.normal(128, 34)
    on_all_sides(d, [(x, y), (x + side * .35, y - tall * .55)], int(np.clip(c * .72, 0, 255)), 3)
    on_all_sides(d, [(x + side * .35, y - tall * .55), (x + side, y - tall)], int(np.clip(c * 1.12, 0, 255)), 2)
grass = even(np.asarray(im, float), 14, .17)

# gravel: stones of 2 to 7 cm, flat to the eye, light above, their shade below
im = Image.new('L', (N, N), 95)
d = ImageDraw.Draw(im)
for y in np.sort(rng.uniform(0, N, 15000)):
    x, r = rng.uniform(0, N), (0.011 + 0.022 * rng.random() ** 2.5) * px
    c = rng.normal(130, 24)
    for dx in (-N, 0, N):
        for dy in (-N, 0, N):
            if -20 < x + dx < N + 20 and -20 < y + dy < N + 20:
                e = lambda k, up, col: d.ellipse([x + dx - r * k, y + dy - r * .62 * k - up, x + dx + r * k, y + dy + r * .62 * k - up], fill=int(np.clip(col, 0, 255)))
                e(1.15, -r * .3, c * .55); e(1, 0, c); e(.6, r * .2, c * 1.18)
gravel = even(np.asarray(im, float), 14, .15)

# asphalt: grit, a light stone here and there
white = rng.normal(size=(N, N))
tar = ndi.gaussian_filter(white, 1.1, mode='wrap')
tar = tar / tar.std() + 2.2 * (ndi.gaussian_filter((rng.random((N, N)) > .9985).astype(float), 1.2, mode='wrap') * 9)
tar = even(tar, 14, .13)

# plaster, tiles, bark: a soft grain
soft = even(ndi.gaussian_filter(rng.normal(size=(N, N)), 2.2, mode='wrap'), 14, .13)

out = Path(__file__).parent.parent / 'textures' / 'near.webp'
Image.fromarray((np.dstack([grass, gravel, tar, soft]) * 255 + .5).astype(np.uint8), 'RGBA').save(out, quality=88, alpha_quality=88, method=4, exact=True)
print(out, out.stat().st_size >> 10, 'KB', [round(float(a.mean()), 3) for a in (grass, gravel, tar, soft)])
