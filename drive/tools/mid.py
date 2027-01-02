"""The whole of a large place at 0.4 m a dot, in one picture, that lies under its squares: seen while they are read (Adrian, 31 Dec 2026: "squares flicker
when I zoom in and out"). As the place is at first: its roads lost, its houses of the trial under the woods. To be run again when squares are rendered anew.
    python tools/mid.py data/magura_sat"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image

out = Path(sys.argv[1])
T = 192                                                  # dots a square (fewer where there are very many)
d = json.loads((out / 'place.json').read_text())
ks = sorted(tuple(map(int, f.stem.split('_'))) for f in (out / 's').glob('*.webp') if f.stem.count('_') == 1)
h = out / 'h' / 'houses.json'
woods = [p for p in json.loads(h.read_text())['patches'] if p['stage'] == 0] if h.exists() else []
n = int(np.ceil(np.sqrt(len(ks))))
T = min(T, 8192 // n // 4 * 4)
all_ = Image.new('RGB', (n * T, n * T))
for i, k in enumerate(ks):
    f = out / 's' / ('%d_%d' % k)
    im = np.asarray(Image.open(str(f) + '.webp').convert('RGB'), np.float32)
    size = im.shape[0]
    for p in woods:
        if tuple(p['square']) == k:
            a = np.asarray(Image.open(out / 'h' / (p['file'] + '.webp')).convert('RGBA'), np.float32)
            x, y = p['at']
            q = np.s_[y:y + a.shape[0], x:x + a.shape[1]]
            im = im.copy()
            im[q] += (a[..., :3] - im[q]) * a[..., 3:] / 255
    lost = Path(str(f) + '_lost.webp')
    if lost.exists():
        g = np.asarray(Image.open(lost).convert('RGBA').resize((size, size), Image.BILINEAR), np.float32)
        hide = np.asarray(Image.open(str(f) + '.png').convert('L').resize((size, size), Image.NEAREST), np.float32) * d['hide_step']
        im = im + (g[..., :3] - im) * (g[..., 3:] / 255) * (1 - np.clip((hide - 0.15) / 0.3, 0, 1))[..., None]
    all_.paste(Image.fromarray(im.clip(0, 255).astype(np.uint8)).resize((T, T), Image.BOX), (i % n * T, i // n * T))
all_.save(out / 'mid.webp', quality=82, method=5)
(out / 'mid.json').write_text(json.dumps({'dots': T, 'across': n, 'squares': [list(k) for k in ks]}, separators=(',', ':')) + '\n')
print(len(ks), 'squares', all_.size, '%.1f MB' % ((out / 'mid.webp').stat().st_size / 1e6))
