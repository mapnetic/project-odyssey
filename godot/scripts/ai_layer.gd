extends Node2D
## The Corporation's AI and its products (Adrian, 13 Dec 2026: "the radar does a scan and we get a coarse picture;
## from the menu we can compute, with the help of the corporation's AI, different outputs that then stay in the
## game"): a menu on the map (CORPORATE AI · ANALYSIS) where a product is ordered from the radar's picture. It takes
## time to compute (more the more ground is scanned), then it is drawn as a layer of its own over the map, only over
## the ground scanned when it was computed (a copy of the radar's mask), and stays (between games too). Computed again
## later, it covers what has been scanned since.
## The first product: the main roads and the railways ("da, fa drumurile si caile ferate ca strat AI"), from the map
## tool's data (tools/harta/products.py: harta\products\roads_rails.json, Overture Maps' lines, OpenStreetMap's). The
## AI is not perfect: it misses some (MISS: by class, the same ones every time), and says how sure it is.
## Drawn on the screen's pixels (crisp at every zoom), clipped to the computed ground by its shader.

const RadarLayer := preload("res://scripts/radar_layer.gd")

const KINDS := {                        # each class: its colour, its width (screen px), the share the AI misses
	motorway = {c = Color(1.0, 0.72, 0.28), w = 3.2, miss = 0.0},
	trunk = {c = Color(1.0, 0.72, 0.28), w = 2.6, miss = 0.02},
	primary = {c = Color(1.0, 0.80, 0.42), w = 2.0, miss = 0.04},
	secondary = {c = Color(1.0, 0.86, 0.58), w = 1.4, miss = 0.10},
	rail = {c = Color(0.92, 0.95, 1.0), w = 1.8, miss = 0.03},
}
const CASING := Color(0.0, 0.0, 0.0, 0.65)
const BASE_S := 6.0                     # s: a product computed at least so long
const PER_SCANNED := 40.0               # s more for the whole land scanned
const PANEL_W := 250.0

var map: Control                        # rts_map.gd
var radar: RadarLayer
var ok := false                         # the product's data read
var why := ""
var lines: Array[Dictionary] = []       # each: k (class), pts (the map's px), box (the map's px), kept (not missed)
var state := "none"                     # none / computing / done
var progress := 0.0                     # 0 to 1, computing
var shown := true
var confidence := {}                    # road / rail: the AI's own % for it
var cover: Image                        # the ground scanned when it was computed (the radar's mask then)
var cover_tex: ImageTexture
var _total := 0.0                       # s the computing takes
var _keep := ""                         # the cover's file ("": not kept: a trial)
var _panel: PanelContainer
var _state_label: Label
var _do: Button
var _show: CheckBox
var _bar: ProgressBar


## Reads the product's data and lays it on the map (map: rts_map.gd, its scene and frame set, the radar laid).
func setup(a_map: Control, dir: String, keep: bool) -> void:
	map = a_map
	radar = map.radar
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/ai_lines.gdshader")
	_make_panel()
	if radar == null or not radar.ok:
		why = "no radar to compute from"
		_refresh_panel()
		return
	var path := RadarLayer.harta_root().path_join("products/roads_rails.json")
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var sj: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("scene.json")))
	if not (doc is Dictionary) or not doc.has("lines") or not (sj is Dictionary):
		why = "no data: harta.bat, \"Prepare the data\""
		_refresh_panel()
		return
	var lat0 := float(sj.origin[0])
	var lon0 := float(sj.origin[1])
	var kx := RadarLayer.kx(lat0)
	var ky := RadarLayer.ky(lat0)
	var bounds: Rect2 = radar.seen_at
	var counts := {}
	var missed := {}
	var n := 0
	for l: Dictionary in doc.lines:
		var k: String = l.k
		if not KINDS.has(k):
			continue
		var p: Array = l.p
		var pts := PackedVector2Array()
		for i in range(0, p.size() - 1, 2):
			var x := (float(p[i]) - lon0) * kx
			var y := (float(p[i + 1]) - lat0) * ky
			pts.append(map.map_px(x, y, map.scene.ground_at(x, y)))
		if pts.size() < 2:
			continue
		var box := Rect2(pts[0], Vector2.ZERO)
		for q in pts:
			box = box.expand(q)
		if not box.intersects(bounds):
			continue
		n += 1
		var group := "rail" if k == "rail" else "road"
		var kept := _hash(n) >= float(KINDS[k].miss)       # (the AI's misses: the same lines every time)
		counts[group] = int(counts.get(group, 0)) + 1
		if not kept:
			missed[group] = int(missed.get(group, 0)) + 1
		lines.append({k = k, pts = pts, box = box.grow(4.0), kept = kept})
	lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:   # (the larger drawn over the smaller)
		return float(KINDS[a.k].w) < float(KINDS[b.k].w))
	for g: String in counts:
		confidence[g] = roundi(100.0 * (1.0 - float(missed.get(g, 0)) / float(counts[g])) - 2.0)
	ok = not lines.is_empty()
	if not ok:
		why = "no roads or railways over this scene"
	cover = Image.create(radar.seen.get_width(), radar.seen.get_height(), false, Image.FORMAT_RGBA8)
	cover.fill(Color(0, 0, 0, 1))
	_keep = "user://ai_roads_%s.png" % dir.trim_suffix("/").get_file() if keep else ""
	if _keep != "" and FileAccess.file_exists(_keep):
		var old := Image.load_from_file(ProjectSettings.globalize_path(_keep))
		if old != null and old.get_size() == cover.get_size():
			old.convert(Image.FORMAT_RGBA8)
			cover = old
			state = "done"
	cover_tex = ImageTexture.create_from_image(cover)
	material.set_shader_parameter("cover", cover_tex)
	material.set_shader_parameter("cover_at", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
	_refresh_panel()


static func _hash(n: int) -> float:     # 0 to 1, fixed for a line
	var h := (n * 2654435761) & 0xffffffff
	h = ((h ^ (h >> 15)) * 2246822519) & 0xffffffff
	return float(h ^ (h >> 13)) / 4294967296.0


func scanned_share() -> float:          # how much of the land the radar has scanned (0 to 1)
	var small := radar.seen.duplicate() as Image
	small.resize(64, 64, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	for j in 64:
		for i in 64:
			sum += small.get_pixel(i, j).r
	return sum / 4096.0


## The product ordered: it computes for a while, then covers the ground scanned now.
func compute() -> void:
	if not ok or state == "computing":
		return
	_total = BASE_S + PER_SCANNED * scanned_share()
	progress = 0.0
	state = "computing"
	_refresh_panel()


func _process(delta: float) -> void:
	if state == "computing":
		progress = minf(1.0, progress + delta / _total)
		if progress >= 1.0:
			cover = radar.seen.duplicate() as Image
			cover_tex.update(cover)
			state = "done"
			if _keep != "":
				cover.save_png(_keep)
			queue_redraw()
		_refresh_panel()
	visible = shown and state != "none" and map.radar_on()
	_panel.visible = map.radar_on()
	if visible:
		material.set_shader_parameter("view_o", map.view_o)
		material.set_shader_parameter("view_s", map.view_s)
		queue_redraw()                  # (the view moves: the lines on the screen's pixels with it)


func _draw() -> void:
	if not ok:
		return
	var view := Rect2(map.to_map(Vector2.ZERO), map.size / map.view_s)
	var xf := Transform2D(0.0, Vector2(map.view_s, map.view_s), 0.0, map.view_o)
	var k := clampf(map.view_s * 6.0, 0.7, 1.5)          # (a little thinner far, a little thicker near)
	for pass_n in 2:
		for l: Dictionary in lines:
			if not l.kept or not (l.box as Rect2).intersects(view):
				continue
			var kind: Dictionary = KINDS[l.k]
			var pts: PackedVector2Array = xf * (l.pts as PackedVector2Array)
			if pass_n == 0:
				draw_polyline(pts, CASING, (float(kind.w) + 2.0) * k, true)
			else:
				draw_polyline(pts, kind.c, float(kind.w) * k, true)
				if l.k == "rail" and map.view_s > 0.15:      # (a railway, near: dark dashes on it)
					for i in pts.size() - 1:
						draw_dashed_line(pts[i], pts[i + 1], CASING, float(kind.w) * k * 0.6, 6.0)


# --- the menu ------------------------------------------------------------------------------------------------------

func _make_panel() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.04, 0.82)
	sb.border_color = Color(0.6, 0.85, 1.0, 0.35)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)
	var head := Label.new()
	head.text = "CORPORATE AI  ·  ANALYSIS"
	head.add_theme_font_size_override("font_size", 12)
	head.add_theme_color_override("font_color", Color("9ad8ff"))
	box.add_child(head)
	var name_l := Label.new()
	name_l.text = "ROADS · RAILWAYS  (from the radar)"
	name_l.add_theme_font_size_override("font_size", 12)
	box.add_child(name_l)
	_state_label = Label.new()
	_state_label.add_theme_font_size_override("font_size", 11)
	_state_label.add_theme_color_override("font_color", Color("9fb0b8"))
	_state_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state_label.custom_minimum_size.x = PANEL_W - 20.0
	box.add_child(_state_label)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 6
	box.add_child(_bar)
	var row := HBoxContainer.new()
	box.add_child(row)
	_do = Button.new()
	_do.focus_mode = Control.FOCUS_NONE
	_do.pressed.connect(compute)
	row.add_child(_do)
	_show = CheckBox.new()
	_show.text = "shown"
	_show.button_pressed = true
	_show.focus_mode = Control.FOCUS_NONE
	_show.toggled.connect(func(on: bool) -> void: shown = on)
	row.add_child(_show)
	map.add_child(_panel)
	_panel.position = Vector2(map.size.x - PANEL_W - 14.0, 100.0)
	_panel.custom_minimum_size.x = PANEL_W
	map.resized.connect(func() -> void: _panel.position = Vector2(map.size.x - PANEL_W - 14.0, 100.0))


func _refresh_panel() -> void:
	if _panel == null:
		return
	_bar.visible = state == "computing"
	_bar.value = progress * 100.0
	_show.visible = state == "done"
	_do.visible = ok
	_do.disabled = state == "computing"
	match state:
		"none":
			_state_label.text = why if not ok else "not computed. The AI extracts them from what the radar has scanned."
			_do.text = "Compute"
		"computing":
			_state_label.text = "computing...  %d%%" % roundi(progress * 100.0)
			_do.text = "Computing"
		"done":
			_state_label.text = "ROADS %d%% CONFIDENCE  ·  RAILWAYS %d%%\nover the ground scanned when computed" % [
					int(confidence.get("road", 0)), int(confidence.get("rail", 0))]
			_do.text = "Compute again"
