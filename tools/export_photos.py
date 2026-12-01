# The field photographs of a block of tiles (painted-map's map3d/diorama/ground_photo.py: projects photo_<x>_<y>,
# photos/b<bearing>_<W>px.png and .json), for the game's Photograph: the ones taken inside the block's tiles.
#   python tools/export_photos.py <painted-map folder> <name> [width]
# Writes game/data/<name>/photos/<x>_<y>_<bearing>.jpg and photos.js (window.PHOTOS: each one's place, bearing,
# field of view and file). In the prototype the team can photograph only where such photographs were rendered (the
# camera spots); a render client will make them anywhere.
import json
import math
import sys
from pathlib import Path


def main():
    if len(sys.argv) < 3:
        raise SystemExit('python tools/export_photos.py <painted-map folder> <name> [width]')
    eng, name = Path(sys.argv[1]).resolve(), sys.argv[2]
    W = int(sys.argv[3]) if len(sys.argv) > 3 else 960
    from PIL import Image
    out = Path(__file__).resolve().parents[1] / 'game' / 'data' / name
    ts = json.loads((out / 'tileset.js').read_text(encoding='utf-8').split('=', 1)[1].strip().rstrip(';'))
    S = ts['S']
    have = {(t['i'], t['j']) for t in ts['tiles']}
    (out / 'photos').mkdir(exist_ok=True)
    photos = []
    for js in sorted(eng.glob(f'projects/photo_*/photos/b*_{W}px.json')):
        d = json.loads(js.read_text(encoding='utf-8'))
        if d.get('origin') != ts['origin'] or (math.floor(d['x'] / S), math.floor(d['y'] / S)) not in have:
            continue
        f = f"{round(d['x'])}_{round(d['y'])}_{round(d['bearing']):03d}.jpg"
        Image.open(js.with_suffix('.png')).convert('RGB').save(out / 'photos' / f, quality=88)
        photos.append(dict(x=round(d['x'], 1), y=round(d['y'], 1), bearing=round(d['bearing'], 1), hfov=d['hfov'],
                           file='photos/' + f))
    (out / 'photos.js').write_text('window.PHOTOS = ' + json.dumps(photos, separators=(',', ':')) + ';\n', encoding='utf-8')
    spots = {(p['x'], p['y']) for p in photos}
    print(f'{name}: {len(photos)} photographs at {len(spots)} camera spots -> {out / "photos"}')


if __name__ == '__main__':
    main()
