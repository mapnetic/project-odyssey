"""The sea of fog's top lit by the sky alone, as Blender draws it (Adrian, 11 Dec 2026: "ok, try the bake in
Blender"): its field (fog.json: the B-spline cockpit.gd and the shaders draw, without its moving swells) as a
surface, white, under an even sky (Cycles: no sun, so it goes with any time of day); seen from straight above, one
picture over all of the field (no tile, nothing repeats). Where it lies open to the sky, 1; in its hollows and at
the foot of its mounds, less (the sky partly hidden by them; its slopes too, facing part of the sky). Its heights
lifted LIFT times for the bake alone, so its broad mounds (a few hundred metres over kilometres) show.

    python tools/fog_sky_bake.py godot/data/craiului [--px 2048] [--samples 64] [--lift 3]

Out, beside fog.json: fog_sky.png (8 bits, grey: the light, 0 to 1) and fog_sky.json (its extent). The fog's
shader (fog_top.gdshaderinc's fog_colour) makes it cooler and darker where it is less than 1.
bpy (pip install bpy==5.2.3), numpy, scipy, Pillow.
"""
import argparse
import json
import os
import tempfile

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

STEP = 200.0            # m: the surface's points (its field's are 500 m apart: smooth between them)


def field(f):
    """Its top over all of the field at STEP: the cubic B-spline over its points (not through them), as drawn."""
    t = np.array(f["tops"], dtype=np.float64).reshape(f["ny"], f["nx"])
    per = f["cell"] / STEP
    n = int(round((f["nx"] - 1) * per)) + 1
    k = np.arange(n) / per
    return map_coordinates(t, np.meshgrid(k, k, indexing="ij"), order=3, mode="nearest", prefilter=False), n


def build(bpy, h, n, side, px, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 1           # (white under a white sky: a bounce or two of its own light into its hollows)
    sc.cycles.diffuse_bounces = 1
    sc.render.resolution_x = sc.render.resolution_y = px
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "BW"
    sc.render.image_settings.color_depth = "16"
    w = bpy.data.worlds.new("sky")      # an even sky, 1 all round
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bg.inputs["Strength"].default_value = 1.0
    sc.world = w
    # the surface: its points, row 0 the north
    xs = (np.arange(n) / (n - 1) - 0.5) * side
    ys = (0.5 - np.arange(n) / (n - 1)) * side
    gx, gy = np.meshgrid(xs, ys)
    verts = np.stack([gx, gy, h], axis=-1).reshape(-1, 3).astype(np.float32)
    i = np.arange(n * n).reshape(n, n)
    quads = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], axis=-1).reshape(-1, 4)
    me = bpy.data.meshes.new("fog")
    me.vertices.add(len(verts))
    me.vertices.foreach_set("co", verts.ravel())
    me.loops.add(quads.size)
    me.loops.foreach_set("vertex_index", quads.ravel().astype(np.int32))
    me.polygons.add(len(quads))
    me.polygons.foreach_set("loop_start", (np.arange(len(quads)) * 4).astype(np.int32))
    me.polygons.foreach_set("loop_total", np.full(len(quads), 4, dtype=np.int32))
    me.update(calc_edges=True)
    me.validate()
    me.shade_smooth()
    ob = bpy.data.objects.new("fog", me)
    sc.collection.objects.link(ob)
    m = bpy.data.materials.new("white")
    m.use_nodes = True
    nt = m.node_tree
    for nd in list(nt.nodes):
        nt.nodes.remove(nd)
    d = nt.nodes.new("ShaderNodeBsdfDiffuse")
    d.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(d.outputs["BSDF"], o.inputs["Surface"])
    me.materials.append(m)
    cam = bpy.data.cameras.new("cam")   # straight down, the whole field in view
    cam.type = "ORTHO"
    cam.ortho_scale = side
    cam.clip_end = 1.0e6
    co = bpy.data.objects.new("cam", cam)
    co.location = (0.0, 0.0, float(h.max()) + 1000.0)
    sc.collection.objects.link(co)
    sc.camera = co


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("scene")
    ap.add_argument("--px", type=int, default=2048)
    ap.add_argument("--samples", type=int, default=64)
    ap.add_argument("--lift", type=float, default=3.0)
    a = ap.parse_args()
    f = json.load(open(os.path.join(a.scene, "fog.json")))
    h, n = field(f)
    side = (f["nx"] - 1) * f["cell"]
    import bpy
    build(bpy, (h - h.mean()) * a.lift, n, side, a.px, a.samples)
    out = os.path.join(tempfile.mkdtemp(), "sky.png")
    bpy.context.scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    v = np.asarray(Image.open(out), dtype=np.float64)
    if v.ndim == 3:
        v = v[..., 0]
    v = v / (65535.0 if v.max() > 255 else 255.0)
    v = np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)   # (its sRGB undone: the light itself)
    v = gaussian_filter(v, 1.0)         # (what noise is left)
    flat = np.percentile(v, 99.0)       # (open to the sky: 1)
    v = np.clip(v / flat, 0.0, 1.0)
    print("the sky's light on it: %.2f to 1 (5%%: %.2f, half: %.2f)" % (v.min(), np.percentile(v, 5), np.median(v)))
    Image.fromarray((v * 255.0 + 0.5).astype(np.uint8)).save(os.path.join(a.scene, "fog_sky.png"))
    json.dump({"x0": f["x0"], "y1": f["y1"], "side": side, "px": a.px, "lift": a.lift},
              open(os.path.join(a.scene, "fog_sky.json"), "w"))
    print("written:", os.path.join(a.scene, "fog_sky.png"), "(%d px, %.0f m a pixel)" % (a.px, side / a.px))


if __name__ == "__main__":
    main()
