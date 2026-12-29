extends Control
## What the pilot reads: speed, height, the air, the battery; what is carried and where to; a word now and then.

const Flight := preload("res://scripts/flight.gd")
const INK := Color(1.0, 0.98, 0.93)
const GOLD := Color(1.0, 0.86, 0.42)
const DIM := Color(0.10, 0.12, 0.09, 0.62)

var game: Node3D
var help := true
var fps := false
var text := ""
var good := true
var left := 0.0
var font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font


func say(t: String, ok: bool) -> void:
	text = t
	good = ok
	left = 5.0 + t.length() * 0.06


func _process(dt: float) -> void:
	size = get_viewport_rect().size
	left -= dt


func _words(at: Vector2, t: String, s: int, col: Color, mid := false) -> float:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	draw_string(font, at - Vector2(w / 2.0 if mid else 0.0, 0.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)
	return w


func _box(r: Rect2, col := DIM) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = col
	b.set_corner_radius_all(8)
	draw_style_box(b, r)


func _draw() -> void:
	if game == null or game.fly == null:
		return
	var f: Flight = game.fly
	var c := size
	var w := 560.0
	var o := Vector2(c.x / 2.0 - w / 2.0, c.y - 92.0)
	_box(Rect2(o, Vector2(w, 70)))
	var rise: float = f.vz
	var cells := [["SPEED", "%d km/h" % roundi(f.v * 3.6)], ["ABOVE GROUND", "%d m" % maxi(0, roundi(f.over()))],
		["CLIMB", "%+.1f m/s" % rise if f.state == Flight.AIR else "0"], ["BATTERY", "%d%%" % roundi(f.battery * 100.0)]]
	for i in 4:
		var x := o.x + w * (i + 0.5) / 4.0
		_words(Vector2(x, o.y + 24), cells[i][0], 12, Color(INK, 0.65), true)
		var col := INK
		if i == 2 and f.state == Flight.AIR:
			col = Color(0.62, 0.95, 0.52) if rise > 0.2 else (Color(1.0, 0.68, 0.45) if rise < -1.8 else INK)
		if i == 3 and f.motor:
			col = GOLD
		_words(Vector2(x, o.y + 53), cells[i][1], 24, col, true)
	if f.motor:
		_words(Vector2(c.x / 2.0, o.y - 12), "MOTOR", 14, GOLD, true)
	elif f.brake and f.state == Flight.AIR:
		_words(Vector2(c.x / 2.0, o.y - 12), "AIRBRAKES", 14, INK, true)
	if not game.done:
		_goal(f, c)
	if left > 0.0 and text != "":
		var a := clampf(left, 0.0, 1.0)
		var tw := minf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, c.x - 200.0)
		_box(Rect2(c.x / 2.0 - tw / 2.0 - 22, 34, tw + 44, 46), Color(DIM, DIM.a * a))
		draw_string(font, Vector2(c.x / 2.0 - tw / 2.0, 64), text, HORIZONTAL_ALIGNMENT_LEFT, tw + 2, 20, Color(INK if good else Color(1.0, 0.75, 0.55), a))
	if help:
		var rows := ["Mouse   fly towards it  (or A D)", "W S   faster, slower", "E   motor on, off", "Space   airbrakes: to come down", "Wheel   nearer, farther", "R   back to the last meadow", "H   hide this"]
		_box(Rect2(24, 34, 290, rows.size() * 22 + 20))
		for i in rows.size():
			_words(Vector2(40, 60 + i * 22), rows[i], 15, Color(INK, 0.9))
	if fps:
		_words(Vector2(c.x - 100, 34), "%d FPS" % Engine.get_frames_per_second(), 18, INK)


# where the parcel goes: over its meadow, or at the screen's edge with an arrow; at what height it would arrive gliding
func _goal(f: Flight, c: Vector2) -> void:
	var s: Dictionary = game.goal()
	var far := Vector2(s.x - f.p.x, s.y - f.p.y).length()
	var at: Vector2 = game.screen(Vector3(s.x, s.y, s.z + 25.0))
	var over: float = f.p.z - s.z - far / 26.0
	var head := "%s  →  %s" % [game.LEGS[game.leg][1], game.NAMES[game.LEGS[game.leg][0]]]
	var tail := "%.1f km" % (far / 1000.0)
	if f.state == Flight.AIR:
		tail += "   ·   gliding, you arrive %d m %s" % [absi(roundi(over)), "above it" if over >= 0.0 else "too low"]
	var w := maxf(font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, font.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 28.0
	var safe := Rect2(w / 2.0 + 20, 290, c.x - w - 40, c.y - 440)
	var q := at.clamp(safe.position, safe.end)
	var tip := q
	var away := at - q
	_box(Rect2(q.x - w / 2.0, q.y - 58, w, 48))
	_words(Vector2(q.x, q.y - 38), head, 17, GOLD, true)
	_words(Vector2(q.x, q.y - 18), tail, 14, INK if over >= 0.0 or f.state != Flight.AIR else Color(1.0, 0.75, 0.55), true)
	if away.length() > 4.0:
		var d := away.normalized()
		tip = q + Vector2(0, -34) + d * Vector2(w / 2.0 + 16, 44)
		var n := d.orthogonal()
		draw_colored_polygon(PackedVector2Array([tip + d * 14.0, tip + n * 8.0, tip - n * 8.0]), GOLD)
	else:
		draw_colored_polygon(PackedVector2Array([q + Vector2(-7, -10), q + Vector2(7, -10), q + Vector2(0, 0)]), DIM)
