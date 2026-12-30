"""Where the ground is rock or scree, for the walking machine's feet (Adrian: "the tips go a little into soft ground, not into rock"):
python tools/firm.py <painted-map> <project> <place folder>
firm.bin: x of its west, y of its north, m a cell (float32), its cells across and down (int32), then a byte each, deflated: 255 rock"""
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image

pm, project, out = sys.argv[1:4]
work = Path(pm) / 'projects' / project / 'maptiles' / 'chunks' / '0_0'
z = np.load(work / 'scene.npz')
a = np.asarray(Image.open(work / 'rocksoft.png'))[..., 2]                  # (the rock's and the scree's share, painted-map's prep.py)
x0, y1 = float(z['mesh_x'].min() + z['cx']), float(z['mesh_y'].max() + z['cy'])
cell = float(z['mesh_x'].max() - z['mesh_x'].min()) / a.shape[1]
(Path(out) / 'firm.bin').write_bytes(zlib.compress(np.array([x0, y1, cell], '<f4').tobytes() + np.array(a.shape[::-1], '<i4').tobytes() + a.tobytes(), 9))
print('firm: %d x %d cells of %.2f m, %.1f%% rock' % (*a.shape[::-1], cell, (a > 127).mean() * 100))
