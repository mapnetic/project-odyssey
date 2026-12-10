"""A tile of the sea of fog's top as Blender draws it (Adrian, 10 Dec 2026: "can we make a mask with Blender? a
static one, and then maybe add some cheaper effects so that it moves?"): a cloud deck seen from straight above, a
volume (Cycles: light scattered inside it) whose top is a billowed height field, lit by the scene's sun; and that
height field itself. Rendered a little larger than the tile, then made to repeat without seams (its margins
cross-faded over the opposite edge).

    python tools/fog_tile.py <out folder> [--px 1024] [--samples 64] [--sun-az 96.3] [--sun-alt 22] [--seed 0]

Out: fog_tile.png (lit, sRGB), fog_tile_h.png (its top's height, 16 bits: 0 = TILE_LOW, 65535 = TILE_HIGH m) and
fog_tile.json. bpy (pip install bpy==5.2.3), numpy, Pillow.
"""
import argparse
import json
import math
import os

import numpy as np
from PIL import Image

TILE = 1024.0           # m: the tile's side (it repeats)
MARGIN = 128.0          # m: rendered past each edge, to cross-fade
TILE_LOW, TILE_HIGH = -160.0, 160.0   # m: its top's height range in the volume


def build(bpy, px, samples, az, alt):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.cycles.volume_step_rate = 1.0
    sc.cycles.volume_max_steps = 256
    sc.cycles.max_bounces = 32          # (a cloud is white from light scattered in it many times over)
    sc.cycles.volume_bounces = 24
    sc.cycles.transparent_max_bounces = 8
    side = TILE + 2 * MARGIN
    sc.render.resolution_x = sc.render.resolution_y = int(round(px * side / TILE))
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "Standard"
    sc.unit_settings.system = "METRIC"
    # the world: the sky's light from all round
    w = bpy.data.worlds.new("sky")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.56, 0.85, 1.0)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.35
    # the sun
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 4.2
    sun.angle = math.radians(0.6)
    so = bpy.data.objects.new("sun", sun)
    sc.collection.objects.link(so)
    so.rotation_euler = (math.radians(90.0 - alt), 0.0, math.radians(180.0 - az))   # (from the south-east: az from north)
    # the camera, straight down
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    cam.ortho_scale = side
    cam.clip_end = 1000.0
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    co.location = (0.0, 0.0, 300.0)
    sc.camera = co
    return sc, side


def height_nodes(nt, coord, seed=0):
    """Its top's height (m) at a place: billows (cells, rounded on top, creased between), on broad swells, with a
    fine fleece; the same nodes for the volume and for the height pass."""
    N = nt.nodes
    L = nt.links
    if seed:                            # (another deck: the same nodes, somewhere else in their noise)
        sh = N.new("ShaderNodeVectorMath")
        sh.operation = "ADD"
        L.new(coord, sh.inputs[0])
        sh.inputs[1].default_value = (seed * 10007.0, seed * 7919.0, 0.0)
        coord = sh.outputs[0]
    sep = N.new("ShaderNodeSeparateXYZ")
    L.new(coord, sep.inputs[0])
    def noise(scale, detail, rough, dims="2D"):
        n = N.new("ShaderNodeTexNoise")
        n.noise_dimensions = dims
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        L.new(coord, n.inputs["Vector"])
        return n.outputs["Fac"]
    def vor(scale, rand):
        v = N.new("ShaderNodeTexVoronoi")
        v.voronoi_dimensions = "2D"
        v.feature = "SMOOTH_F1"
        v.inputs["Scale"].default_value = scale
        v.inputs["Smoothness"].default_value = 0.6
        v.inputs["Randomness"].default_value = rand
        warp = N.new("ShaderNodeVectorMath")
        warp.operation = "MULTIPLY_ADD"
        wn = N.new("ShaderNodeTexNoise")
        wn.noise_dimensions = "2D"
        wn.inputs["Scale"].default_value = scale * 0.6
        wn.inputs["Detail"].default_value = 2.0
        L.new(coord, wn.inputs["Vector"])
        L.new(wn.outputs["Color"], warp.inputs[0])
        warp.inputs[1].default_value = (0.7 / scale, 0.7 / scale, 0.0)
        L.new(coord, warp.inputs[2])
        L.new(warp.outputs[0], v.inputs["Vector"])
        return v.outputs["Distance"]
    def mad(a, k, b=None, c=0.0):       # a * k + (b or c)
        m = N.new("ShaderNodeMath")
        m.operation = "MULTIPLY_ADD"
        L.new(a, m.inputs[0])
        m.inputs[1].default_value = k
        if b is not None:
            L.new(b, m.inputs[2])
        else:
            m.inputs[2].default_value = c
        return m.outputs[0]
    def dome(scale, high):              # a rounded head over each cell (a sphere's cap): high at its middle
        d = vor(scale, 1.0)
        sq = N.new("ShaderNodeMath")
        sq.operation = "MULTIPLY"
        L.new(d, sq.inputs[0])
        L.new(d, sq.inputs[1])
        cap = N.new("ShaderNodeMath")
        cap.operation = "SUBTRACT"
        cap.inputs[0].default_value = 0.45
        L.new(sq.outputs[0], cap.inputs[1])
        cap.use_clamp = True
        rt = N.new("ShaderNodeMath")
        rt.operation = "SQRT"
        L.new(cap.outputs[0], rt.inputs[0])
        return rt.outputs[0], high / math.sqrt(0.45)
    swell = noise(1.0 / 900.0, 2.0, 0.5)          # 0..1, broad
    big, kb = dome(1.0 / 340.0, 150.0)
    mid, km = dome(1.0 / 115.0, 40.0)
    small, ks = dome(1.0 / 38.0, 10.0)
    h = mad(swell, 40.0, None, -130.0)
    h = mad(big, kb, h)
    h = mad(mid, km, h)
    h = mad(small, ks, h)
    return h, sep.outputs["Z"]


def volume_material(bpy, seed):
    m = bpy.data.materials.new("fog")
    m.use_nodes = True
    nt = m.node_tree
    N = nt.nodes
    L = nt.links
    N.clear()
    out = N.new("ShaderNodeOutputMaterial")
    geo = N.new("ShaderNodeNewGeometry")         # (the world's position: the box is scaled)
    h, z = height_nodes(nt, geo.outputs["Position"], seed)
    d = N.new("ShaderNodeMath")                    # how far under its top
    d.operation = "SUBTRACT"
    L.new(h, d.inputs[0])
    L.new(z, d.inputs[1])
    ramp = N.new("ShaderNodeMapRange")              # its edge soft, thickening over 25 m (a cloud's top is no
    ramp.inputs["From Min"].default_value = -2.0    # surface: wisps, then denser)
    ramp.inputs["From Max"].default_value = 10.0
    ramp.inputs["To Min"].default_value = 0.0
    ramp.inputs["To Max"].default_value = 0.15
    L.new(d.outputs[0], ramp.inputs["Value"])
    vol = N.new("ShaderNodeVolumePrincipled")
    vol.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    vol.inputs["Anisotropy"].default_value = 0.35
    L.new(ramp.outputs[0], vol.inputs["Density"])
    L.new(vol.outputs[0], out.inputs["Volume"])
    return m


def height_material(bpy, seed):
    m = bpy.data.materials.new("height")
    m.use_nodes = True
    nt = m.node_tree
    N = nt.nodes
    L = nt.links
    N.clear()
    out = N.new("ShaderNodeOutputMaterial")
    geo = N.new("ShaderNodeNewGeometry")
    h, _ = height_nodes(nt, geo.outputs["Position"], seed)
    k = N.new("ShaderNodeMapRange")
    k.inputs["From Min"].default_value = TILE_LOW
    k.inputs["From Max"].default_value = TILE_HIGH
    L.new(h, k.inputs["Value"])
    em = N.new("ShaderNodeEmission")
    L.new(k.outputs[0], em.inputs["Color"])
    L.new(em.outputs[0], out.inputs["Surface"])
    return m


def seamless(a, px):
    """The render (MARGIN past each edge) made to repeat: near each edge of the tile, what it shows cross-faded
    with what lay past the opposite edge (half and half at the edge, the tile's own a margin in), so where the tile
    meets its own copy each part carries on."""
    m = (a.shape[0] - px) // 2
    k = np.arange(m) / m
    w = 0.5 + 0.5 * k * k * (3.0 - 2.0 * k)

    def one(A):                         # along the first axis
        T = A[m:m + px].copy()
        ww = w.reshape((-1,) + (1,) * (A.ndim - 1))
        T[:m] = ww * A[m:2 * m] + (1.0 - ww) * A[m + px:2 * m + px]
        T[px - m:] = (ww * A[m + px - 1:px - 1:-1] + (1.0 - ww) * A[m - 1::-1])[::-1] if m > 0 else T[px - m:]
        return T
    A = a.astype(np.float64)
    B = one(A)
    return np.swapaxes(one(np.swapaxes(B, 0, 1)), 0, 1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--px", type=int, default=1024)
    ap.add_argument("--samples", type=int, default=64)
    ap.add_argument("--sun-az", type=float, default=96.3)
    ap.add_argument("--sun-alt", type=float, default=22.0)
    ap.add_argument("--seed", type=int, default=0)
    a = ap.parse_args()
    import bpy
    os.makedirs(a.out, exist_ok=True)
    sc, side = build(bpy, a.px, a.samples, a.sun_az, a.sun_alt)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.0))
    box = bpy.context.active_object
    box.scale = (side * 1.02, side * 1.02, 400.0)
    box.data.materials.append(volume_material(bpy, a.seed))
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_depth = "16"
    lit = os.path.join(a.out, "_lit.png")
    sc.render.filepath = lit
    bpy.ops.render.render(write_still=True)
    box.data.materials.clear()                      # the height pass: a plane showing its top's height
    bpy.data.objects.remove(box)
    bpy.ops.mesh.primitive_plane_add(size=side * 1.02, location=(0.0, 0.0, 0.0))
    plane = bpy.context.active_object
    plane.data.materials.append(height_material(bpy, a.seed))
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    sc.view_settings.view_transform = "Raw"
    sc.cycles.samples = 4
    sc.cycles.use_denoising = False
    hp = os.path.join(a.out, "_h.png")
    sc.render.filepath = hp
    bpy.ops.render.render(write_still=True)
    L = np.asarray(Image.open(lit).convert("RGB"), dtype=np.float64) / 255.0
    H = np.asarray(Image.open(hp), dtype=np.float64)
    if H.ndim == 3:
        H = H[..., 0]
    H = H / (65535.0 if H.max() > 255 else 255.0)
    px = a.px
    Image.fromarray((np.clip(seamless(L, px), 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(a.out, "fog_tile.png"))
    Image.fromarray((np.clip(seamless(H, px), 0, 1) * 65535 + 0.5).astype(np.uint16)).save(os.path.join(a.out, "fog_tile_h.png"))
    json.dump({"tile_m": TILE, "px": px, "low": TILE_LOW, "high": TILE_HIGH, "sun_az": a.sun_az, "sun_alt": a.sun_alt, "seed": a.seed},
              open(os.path.join(a.out, "fog_tile.json"), "w"))
    for f in (lit, hp):
        os.remove(f)
    print("written:", a.out)


if __name__ == "__main__":
    main()
