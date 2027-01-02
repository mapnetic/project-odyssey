extends Control
## The SAR's own window (Adrian, 14 Dec 2026: "make separate windows for the SAR and the LiDAR"): what the Mother's
## radar gives, as a strip map: the ground from straight above, her way up (track up), what she has scanned in the
## radar's picture, black elsewhere (sar_feed.gdshader). Her place near the top, the strip she has scanned trailing
## below her; on it the ground her swath lights now (outlined), its edges going on ahead of her (dashed), her track
## (the nadir: no echo under her), the ground range across in km from her track, a km scale along it, the quadcopter
## where it is out. Shown whatever is flown: flying a quadcopter, the Mother's radar goes on scanning over it.

const RadarLayer := preload("res://scripts/radar_layer.gd")
const Glider := preload("res://scripts/glider.gd")

const INK := Color("d9dce0")
const DIM := Color("8a919b")
const SWATH := Color(0.6, 0.85, 1.0)        # as the map draws it (rts_map.gd SWATH_COL)
const QUAD := Color("4ea3e0")
const AMBER := Color("e8b13a")
const LIT := 1200.0                         # m: the ground lit now, along her way (as on the map: rts_map SWATH_NOW)
const HER_AT := 0.26                        # her place down the window (its height's share): what she scanned below
const MOST_FAR := 3000.0                    # m: the window's reach across at least (on the strip: a sight of it)

var game: Node
var font: Font
var radar: RadarLayer
var _pic: ColorRect
var _mat: ShaderMaterial
var _marks: Control
var anchor := Vector2.ZERO                  # (for the trials: her place on the window, its metres a pixel)
var mpp := 20.0


func _init(a_game: Node, a_font: Font) -> void:
	game = a_game
	font = a_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic = ColorRect.new()
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.color = Color(RadarLayer.NODATA)
	add_child(_pic)
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	resized.connect(func() -> void:
		_pic.size = size
		_marks.size = size)


func ok() -> bool:
	return radar != null and radar.ok and radar.pic != null


## Each frame: her place, the window's reach (her swath, as high as she is over the ground), the picture there.
func follow() -> void:
	if not is_visible_in_tree():
		return
	if radar == null:
		radar = game.rts_map.radar
	if ok() and _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/sar_feed.gdshader")
		_pic.material = _mat
	var m: Glider = game.plane
	var r := _reach()
	var far := maxf(r.y, MOST_FAR)
	var side := radar.side if radar != null else 1.0
	var w := maxf(size.x, 10.0)
	var mid := RadarLayer.CENTRED       # (her track in the middle: the swath either side of it)
	anchor = Vector2(w * (0.5 if mid else 0.5 - 0.42 * side), size.y * HER_AT)
	mpp = far * 1.1 / (w * (0.42 if mid else 0.84))
	if _mat != null:
		_mat.set_shader_parameter("rect_px", size)
		_mat.set_shader_parameter("her", Vector2(m.x, m.y))
		_mat.set_shader_parameter("hdg", m.hdg)
		_mat.set_shader_parameter("anchor", anchor)
		_mat.set_shader_parameter("mpp", mpp)
	var win: Control = get_parent().get_parent()
	if win != null and "source" in win:
		var s := "MOTHER  ·  " + ("BOTH SIDES" if mid else "RIGHT" if side > 0.0 else "LEFT")
		if r.y > 0.0:
			s += "  ·  %.1f km wide" % (2.0 * r.y / 1000.0) if mid else "  ·  %.1f–%.1f km" % [r.x / 1000.0, r.y / 1000.0]
		if win.source != s:
			win.source = s
			win.queue_redraw()
	_marks.queue_redraw()


func _reach() -> Vector2:                   # her swath now (m across from her track: near, far), (0, 0): none
	if radar == null or not radar.ok:
		return Vector2.ZERO
	var m: Glider = game.plane
	return radar.swath(m.z - game.scene.surface_at(m.x, m.y))


func to_view(x: float, y: float) -> Vector2:   # a place on the ground (east, north) on the window
	var m: Glider = game.plane
	var d := Vector2(x - m.x, y - m.y)
	var fwd := Vector2(sin(m.hdg), cos(m.hdg))
	var right := Vector2(cos(m.hdg), -sin(m.hdg))
	return anchor + Vector2(d.dot(right), -d.dot(fwd)) / mpp


func _write(at: Vector2, text: String, px := 11, align := HORIZONTAL_ALIGNMENT_LEFT, col := INK) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		p.x -= w / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		p.x -= w
	_marks.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, 0.7))
	_marks.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _dashed(a: Vector2, b: Vector2, col: Color, width := 1.2) -> void:
	_marks.draw_dashed_line(a, b, col, width, 6.0)


func _draw_marks() -> void:
	var w := size.x
	var h := size.y
	if not ok():
		var why := "NO RADAR PICTURE"
		if radar != null and radar.why != "":
			why += ": " + radar.why
		_write(Vector2(w / 2.0, h / 2.0), why, 12, HORIZONTAL_ALIGNMENT_CENTER, DIM)
		_write(Vector2(w / 2.0, h / 2.0 + 18.0), "the studio's Game map renders the radar's tiles", 11, HORIZONTAL_ALIGNMENT_CENTER, DIM)
		return
	var side := radar.side
	var r := _reach()
	var px_km := 1000.0 / mpp
	var a := anchor
	# her track: behind her solid and faint (the nadir: nothing seen under her), ahead dashed
	_marks.draw_line(Vector2(a.x, a.y), Vector2(a.x, h), Color(INK.r, INK.g, INK.b, 0.25), 1.0)
	_dashed(Vector2(a.x, a.y), Vector2(a.x, 0.0), Color(INK.r, INK.g, INK.b, 0.45))
	# the ground range across, every km from her track (on the swath's side), at the window's foot
	var mid := RadarLayer.CENTRED
	var km := 0
	while true:
		var x := a.x + side * km * px_km
		if x < -1.0 or x > w + 1.0:
			break
		if mid and km > 0:              # (and on her other side too)
			var x2 := a.x - side * km * px_km
			_marks.draw_line(Vector2(x2, h - (9.0 if km % 5 == 0 else 5.0)), Vector2(x2, h), DIM, 1.0)
		var long := km % 5 == 0
		_marks.draw_line(Vector2(x, h - (9.0 if long else 5.0)), Vector2(x, h), DIM, 1.0)
		if km > 0 and (km % 2 == 0 or px_km > 45.0):
			_write(Vector2(x, h - 12.0), "%d" % km, 10, HORIZONTAL_ALIGNMENT_CENTER, DIM)
		km += 1
	_write(Vector2(a.x - side * 6.0, h - 12.0), "km", 10,
			HORIZONTAL_ALIGNMENT_RIGHT if side > 0.0 else HORIZONTAL_ALIGNMENT_LEFT, DIM)
	# along her way: a tick every km beside her track, behind her
	var k := 1
	while a.y + k * px_km < h - 16.0:
		var y := a.y + k * px_km
		_marks.draw_line(Vector2(a.x - 4.0, y), Vector2(a.x + 4.0, y), DIM, 1.0)
		k += 1
	if radar.scanning and r.y > 0.0:        # the ground lit now, and where its edges go on ahead
		var x0 := a.x + side * (-r.y if mid else r.x) / mpp
		var x1 := a.x + side * r.y / mpp
		var half := LIT * 0.5 / mpp
		var box := Rect2(Vector2(minf(x0, x1), a.y - half), Vector2(absf(x1 - x0), 2.0 * half))
		_marks.draw_rect(box, Color(SWATH.r, SWATH.g, SWATH.b, 0.14))
		_marks.draw_rect(box, Color(SWATH.r, SWATH.g, SWATH.b, 0.9), false, 1.5)
		for x in [x0, x1]:
			_dashed(Vector2(x, a.y - half), Vector2(x, 0.0), Color(SWATH.r, SWATH.g, SWATH.b, 0.7))
		if not mid:                     # (the nadir gap)
			_dashed(Vector2(a.x, a.y), Vector2(x0, a.y), Color(SWATH.r, SWATH.g, SWATH.b, 0.5), 1.0)
	# the quadcopter, out
	if game.quad_out:
		var q: Glider = game.quad
		var p := to_view(q.x, q.y)
		if Rect2(Vector2.ZERO, size).grow(-4.0).has_point(p):
			_marks.draw_circle(p, 5.0, Color(0, 0, 0, 0.6))
			_marks.draw_circle(p, 3.5, QUAD)
			_write(p + Vector2(8.0, 4.0), game.quad_name(), 10, HORIZONTAL_ALIGNMENT_LEFT, QUAD)
	# her: a small arrow up, at her place
	var tri := PackedVector2Array([a + Vector2(0, -8), a + Vector2(6, 6), a + Vector2(0, 3), a + Vector2(-6, 6)])
	_marks.draw_colored_polygon(tri, Color(0, 0, 0, 0.6))
	_marks.draw_polyline(tri + PackedVector2Array([tri[0]]), INK, 1.5, true)
	# what it shows, and what it is doing
	var m: Glider = game.plane
	_write(Vector2(8.0 if side > 0.0 else w - 8.0, 15.0), "TRACK UP  ·  HDG %03d" % posmod(roundi(rad_to_deg(m.hdg)), 360),
			11, HORIZONTAL_ALIGNMENT_LEFT if side > 0.0 else HORIZONTAL_ALIGNMENT_RIGHT, DIM)
	var state := ""
	var col := INK
	if radar.scanning and r.y > 0.0:
		state = "SCANNING  ·  BOTH SIDES  ·  %.1f km wide" % (2.0 * r.y / 1000.0) if mid else \
				"SCANNING  ·  %s  ·  %.1f–%.1f km" % ["RIGHT" if side > 0.0 else "LEFT", r.x / 1000.0, r.y / 1000.0]
		col = SWATH
	elif m.state != Glider.AIR:
		state = "NOT SCANNING  ·  ON THE GROUND"
		col = DIM
	else:
		state = "NOT SCANNING  ·  TOO LOW"
		col = AMBER
	var x := 8.0 if side > 0.0 else w - 8.0     # (on her track's side: the swath's clear of it)
	var al := HORIZONTAL_ALIGNMENT_LEFT if side > 0.0 else HORIZONTAL_ALIGNMENT_RIGHT
	_write(Vector2(x, 31.0), state, 11, al, col)
	if not mid:
		_write(Vector2(x, 46.0), "O: the other side", 10, al, DIM)
