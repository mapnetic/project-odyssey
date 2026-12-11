"""The sea of fog seen from straight above as a volume, as Blender's Cycles draws it (Adrian, 11 Dec 2026: "the fog
not as thick everywhere... and a bake with Blender Cycles?", then "ok, do option 2 too"): the land round the scene
(far.json's near level: its heights and its painted picture, 120 km square) under a closed body of fog whose top is
its field (fog.json: the B-spline as drawn, without its moving swells) and whose bottom lies under the land; inside
it an even fog (--density: 0.004 a metre, some 750 m of sight in it; at 0.012, some 250 m, it hid all of the
land, even where it is thinnest, 167 m over the ridges), white, scattering the light many times. Lit by an even sky alone
(no sun: it goes with any time of day). Where it is thin, over the ridges, the land shows through, darkened and
greyed; where it is thick, in the deep valleys, a soft white. One picture over all of its field: nothing repeats.

    python tools/fog_volume_bake.py godot/data/craiului [--px 2048] [--samples 64] [--density 0.004]

Out, beside fog.json: fog_volume.png (8 bits, sRGB: its colour under the sky, over that of open, thick fog:
1 where it is so) and fog_volume.json (its extent). fog_top.gdshaderinc's fog_colour tints its light by it.
bpy (pip install bpy==5.2.3), numpy, scipy, Pillow.
"""
import argparse
import json
import os
import tempfile

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

STEP = 200.0            # m: the meshes' points


def grid_mesh(bpy, name, z, side, uv=False):
    """A grid of n by n points over the square (row 0 the north), its heights z; with uv, (0..1) over it."""
    n = z.shape[0]
    xs = (np.arange(n) / (n - 1) - 0.5) * side
    ys = (0.5 - np.arange(n) / (n - 1)) * side
    gx, gy = np.meshgrid(xs, ys)
    verts = np.stack([gx, gy, z], axis=-1).reshape(-1, 3)
    i = np.arange(n * n).reshape(n, n)
    quads = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], axis=-1).reshape(-1, 4)
    return verts, quads, (np.stack([gx / side + 0.5, gy / side + 0.5], axis=-1).reshape(-1, 2) if uv else None)


def make_mesh(bpy, name, verts, quads, uvs=None):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(verts))
    me.vertices.foreach_set("co", verts.astype(np.float32).ravel())
    me.loops.add(quads.size)
    me.loops.foreach_set("vertex_index", quads.ravel().astype(np.int32))
    me.polygons.add(len(quads))
    me.polygons.foreach_set("loop_start", (np.arange(len(quads)) * 4).astype(np.int32))
    me.polygons.foreach_set("loop_total", np.full(len(quads), 4, dtype=np.int32))
    me.update(calc_edges=True)
    if uvs is not None:
        layer = me.uv_layers.new(name="uv")
        layer.data.foreach_set("uv", uvs[quads.ravel()].astype(np.float32).ravel())
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def fog_body(top, bottom, side):
    """A closed body: its top the fog's (n by n), its bottom flat at `bottom`, its four sides."""
    n = top.shape[0]
    v_top, q_top, _ = grid_mesh(None, "", top, side)
    v_bot, q_bot, _ = grid_mesh(None, "", np.full_like(top, bottom), side)
    q_bot = q_bot[:, ::-1] + n * n      # (facing down)
    verts = np.concatenate([v_top, v_bot])
    i = np.arange(n * n).reshape(n, n)
    rims = [i[0, :], i[:, -1], i[-1, ::-1], i[::-1, 0]]   # (round the edge, the same way)
    sides = []
    for r in rims:
        a, b = r[:-1], r[1:]
        sides.append(np.stack([a, a + n * n, b + n * n, b], axis=-1))
    return verts, np.concatenate([q_top, q_bot] + sides)


def build(bpy, land_h, picture, top, side, px, samples, density):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 16
    sc.cycles.volume_bounces = 16       # (a white fog: its light scattered many times inside it)
    sc.cycles.diffuse_bounces = 2
    sc.cycles.transparent_max_bounces = 4
    sc.render.resolution_x = sc.render.resolution_y = px
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    sc.render.image_settings.color_depth = "16"
    w = bpy.data.worlds.new("sky")      # an even sky, 1 all round
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    sc.world = w
    # the land, its painted picture on it (its light painted in it: lit by the sky, as near as can be)
    v, q, uv = grid_mesh(bpy, "land", land_h, side, uv=True)
    land = make_mesh(bpy, "land", v, q, uv)
    m = bpy.data.materials.new("land")
    m.use_nodes = True
    nt = m.node_tree
    for nd in list(nt.nodes):
        nt.nodes.remove(nd)
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(picture)
    d = nt.nodes.new("ShaderNodeBsdfDiffuse")
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(tex.outputs["Color"], d.inputs["Color"])
    nt.links.new(d.outputs["BSDF"], o.inputs["Surface"])
    land.data.materials.append(m)
    # the fog: a closed body, an even volume inside, no surface
    v, q = fog_body(top, float(land_h.min()) - 50.0, side)
    fog = make_mesh(bpy, "fog", v, q)
    f = bpy.data.materials.new("fog")
    f.use_nodes = True
    nt = f.node_tree
    for nd in list(nt.nodes):
        nt.nodes.remove(nd)
    vol = nt.nodes.new("ShaderNodeVolumePrincipled")
    vol.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    vol.inputs["Density"].default_value = density
    vol.inputs["Anisotropy"].default_value = 0.0
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(vol.outputs["Volume"], o.inputs["Volume"])
    fog.data.materials.append(f)
    cam = bpy.data.cameras.new("cam")   # straight down, the whole field in view
    cam.type = "ORTHO"
    cam.ortho_scale = side
    cam.clip_end = 1.0e6
    co = bpy.data.objects.new("cam", cam)
    co.location = (0.0, 0.0, float(top.max()) + 1000.0)
    sc.collection.objects.link(co)
    sc.camera = co


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("scene")
    ap.add_argument("--px", type=int, default=2048)
    ap.add_argument("--samples", type=int, default=64)
    ap.add_argument("--density", type=float, default=0.004, help="1/m: its fog's (some 3/density of sight)")
    ap.add_argument("--blur", type=float, default=150.0, metavar="M",
                    help="the land seen through it blurred over so much (a fog blurs what lies in it; Adrian, 11 Dec: "
                         "from 10 km up the painted land showed through blotchy, as camouflage)")
    a = ap.parse_args()
    f = json.load(open(os.path.join(a.scene, "fog.json")))
    far = json.load(open(os.path.join(a.scene, "far.json")))
    lv = [v for v in far["levels"] if v["name"] == "near"][0]
    side = (f["nx"] - 1) * f["cell"]
    assert lv["x0"] == f["x0"] and lv["y1"] == f["y1"] and abs((lv["nx"] - 1) * lv["cell"] - side) < 1.0, \
        "the land's near level and the fog's field are to lie on the same square"
    n = int(round(side / STEP)) + 1
    k = np.arange(n) * STEP
    t = np.array(f["tops"], dtype=np.float64).reshape(f["ny"], f["nx"])
    top = map_coordinates(t, np.meshgrid(k / f["cell"], k / f["cell"], indexing="ij"), order=3, mode="nearest",
                          prefilter=False)
    h = np.fromfile(os.path.join(a.scene, lv["heights"]), dtype="<u2").reshape(lv["ny"], lv["nx"]) * lv["unit"]
    land_h = map_coordinates(h.astype(np.float64), np.meshgrid(k / lv["cell"], k / lv["cell"], indexing="ij"), order=1)
    print("the land %.0f to %.0f m; the fog's top %.0f to %.0f m; its depth at least %.0f m"
          % (land_h.min(), land_h.max(), top.min(), top.max(), (top - land_h).min()))
    import bpy
    build(bpy, land_h, os.path.abspath(os.path.join(a.scene, lv["picture"])), top, side, a.px, a.samples, a.density)
    out = os.path.join(tempfile.mkdtemp(), "volume.png")
    bpy.context.scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    v = np.asarray(Image.open(out).convert("RGB"), dtype=np.float64) / 255.0
    v = np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)   # (its light itself)
    v = gaussian_filter(v, (max(a.blur * a.px / side, 0.7),) * 2 + (0,))   # (what noise is left; the land blurred)
    lum = v @ np.array([0.2126, 0.7152, 0.0722])
    white = np.percentile(lum, 99.0)    # (open, thick fog: 1)
    v = np.clip(v / white, 0.0, 1.0)
    print("its light over open, thick fog's: 5%% %.2f, half %.2f" % (np.percentile(lum / white, 5), np.median(lum / white)))
    s = np.where(v <= 0.0031308, v * 12.92, 1.055 * v ** (1 / 2.4) - 0.055)
    Image.fromarray((s * 255.0 + 0.5).astype(np.uint8)).save(os.path.join(a.scene, "fog_volume.png"))
    json.dump({"x0": f["x0"], "y1": f["y1"], "side": side, "px": a.px, "density": a.density},
              open(os.path.join(a.scene, "fog_volume.json"), "w"))
    print("written:", os.path.join(a.scene, "fog_volume.png"), "(%d px, %.0f m a pixel)" % (a.px, side / a.px))


if __name__ == "__main__":
    main()
