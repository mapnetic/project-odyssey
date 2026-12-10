"""The sea of fog's cloud deck for the game, from tiles of tools/fog_tile.py (Adrian, 10 Dec 2026: "a mask with
Blender ... something dramatic"; then, "does the same texture repeat forever?": no, so several of them, which the
fog's shader lays on the hexagons of a lattice, each hexagon from one of them, shifted at random, blended between).

    python tools/fog_deck.py godot/data/fog_deck <tile folder> [<tile folder> ...]   (up to 3)

Out: fog_deck.png (each tile's light, its brightness only: red, green, blue for the first, second, third), fog_deck_h.bin
(their tops, 0 at each one's lowest, 1 at its highest: half floats, red green blue a texel, rows from the north) and
fog_deck.json. numpy, Pillow.
"""
import json
import os
import sys

import numpy as np
from PIL import Image


def main():
    out, tiles = sys.argv[1], sys.argv[2:]
    if not 1 <= len(tiles) <= 3:
        sys.exit(__doc__)
    tiles = (tiles * 3)[:3]             # (fewer than three: repeated)
    lit, high, info = [], [], None
    for t in tiles:
        info = json.load(open(os.path.join(t, "fog_tile.json")))
        a = np.asarray(Image.open(os.path.join(t, "fog_tile.png")).convert("RGB"), dtype=np.float64) / 255.0
        lit.append(a @ np.array([0.2126, 0.7152, 0.0722]))
        h = np.asarray(Image.open(os.path.join(t, "fog_tile_h.png")), dtype=np.float64)
        high.append((h - h.min()) / (h.max() - h.min()))
    os.makedirs(out, exist_ok=True)
    rgb = np.clip(np.stack(lit, -1) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(rgb).save(os.path.join(out, "fog_deck.png"))
    np.stack(high, -1).astype("<f2").tofile(os.path.join(out, "fog_deck_h.bin"))
    json.dump({"tile_m": info["tile_m"], "px": int(rgb.shape[0]), "sun_az": info["sun_az"], "sun_alt": info["sun_alt"],
               "tiles": [os.path.basename(os.path.normpath(t)) for t in sys.argv[2:]]},
              open(os.path.join(out, "fog_deck.json"), "w"), indent=1)
    print("written:", out, rgb.shape)


if __name__ == "__main__":
    main()
