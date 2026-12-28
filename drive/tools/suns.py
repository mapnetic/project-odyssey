#!/usr/bin/env python3
"""render.py's DRIVE_PARTS=sun -> the shadows of some hours, as the game takes them (scripts/drive.gd, _open_suns):

    python suns.py <its folder> <data folder> <u0> <v0> <size> 15,17.5

sun15.webp ...   how much sun falls on each thing seen, with what it bounces (the picture over the things' own colours:
                 so the 0.05 m colours stay as sharp), 0..2, its root
suns.json        the hours, the files, the piece of the place's picture they are of
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

src, out = Path(sys.argv[1]), Path(sys.argv[2])
u0, v0, size = (float(a) for a in sys.argv[3:6])
hours = sys.argv[6].split(',')
pl = json.loads((out / 'place.json').read_text())
SP = np.sin(np.radians(35))
Image.MAX_IMAGE_PIXELS = None
win = [(u0 - pl['u0']) / pl['size'], 1 - (v0 + size * SP - pl['v0']) / (pl['size'] * SP), size / pl['size'], size / pl['size']]
assert min(win[:2]) >= -1e-6 and max(win[0] + win[2], win[1] + win[3]) <= 1 + 1e-6, win
files, tint = [], None
for h in hours:
    lit = np.nan_to_num(np.load(src / f"sun{h.replace('.', 'p')}_lit.npy").astype(np.float32))
    if tint is None:
        im = Image.open(out / 'tint.jpg')
        W, H = im.size
        c = np.asarray(im.resize((lit.shape[1], lit.shape[0]), Image.BOX, box=(win[0] * W, win[1] * H, (win[0] + win[2]) * W, (win[1] + win[3]) * H)), np.float32) / 255
        tint = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    e = np.clip(lit / np.maximum(tint, 0.012), 0, 2)
    print(h, lit.shape, 'sun on it', np.percentile(e, (5, 25, 50, 75, 95, 99)).round(2), 'over 2: %.2f%%' % (100 * (e >= 2).mean()))
    files.append(f'sun{h}.webp')
    Image.fromarray((np.sqrt(e / 2) * 255 + .5).astype(np.uint8)).save(out / files[-1], quality=88, method=4)
    print(files[-1], (out / files[-1]).stat().st_size // 1024, 'kB')
(out / 'suns.json').write_text(json.dumps(dict(hours=[float(h) for h in hours], files=files, win=win)))
