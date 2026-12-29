#!/usr/bin/env python3
"""The painted piece into the game's data:  python put.py <painted.png> <under.png> <data folder> <u0> <v0> <size m> <hour> <from: the loop's point the car starts at> [the sun: degrees from north, degrees high: a pure render]"""
import json
import math
import sys
from pathlib import Path

from PIL import Image

Image.MAX_IMAGE_PIXELS = None

a, b, d = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
u0, v0, size, hour = (float(q) for q in sys.argv[4:8])
pl, sp = json.loads((d / 'place.json').read_text()), math.sin(math.radians(35))
pic = Image.open(a).convert('RGB')
tall = size * pic.height / pic.width                              # (its height, m of the picture: any shape)
win = [(u0 - pl['u0']) / pl['size'], 1 - (v0 + tall - pl['v0']) / (pl['size'] * sp), size / pl['size'], tall / (pl['size'] * sp)]
pic.save(d / 'oil.jpg', quality=93, subsampling=0)
b = Image.open(b).convert('RGB')
b.resize((b.width // 2, b.height // 2), Image.LANCZOS).save(d / 'oil_under.jpg', quality=90, subsampling=0)
js = {'hour': hour, 'file': 'oil.jpg', 'under': 'oil_under.jpg', 'win': win, 'from': int(sys.argv[8])}
if len(sys.argv) > 10:                                            # (a pure render: painted-map's own sun, no brush on the car)
    js.update(sun=[float(sys.argv[9]), float(sys.argv[10])], paint=False)
(d / 'oil.json').write_text(json.dumps(js))
