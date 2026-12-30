extends Control
## The dashboard: the speed, the fuel, the water's heat, the counter; three lamps. Nothing else is told. The electric car's:
## the battery (and how far it still goes), the power it takes or gives back.

const FACE := Color(0.045, 0.045, 0.05, 0.92)
const INK := Color(0.90, 0.88, 0.80)
const RED := Color(0.95, 0.25, 0.12)
const GREEN := Color(0.20, 0.80, 0.45)
const MOST := 80.0                       # kW, the needle's end

var m: RefCounted
var speed := 0.0
var in_car := false
var clock := ""
var shown := [0.0, 0.0, 0.0]              # the needles, a little behind (km/h, fuel, heat)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if in_car:                             # (on the cabin's own dashboard, cabin.gd)
		size = Vector2(412, 180)
		return
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -432; offset_top = -196; offset_right = -20; offset_bottom = -16


func _process(dt: float) -> void:
	if m == null:
		return
	var on := 1.0 if m.running or m.cranking > 0.0 else 0.0
	var to := [speed * 3.6, m.fuel / m.TANK * on, clampf((m.heat - 50.0) / 75.0, 0.0, 1.0) * on]
	if m.electric:
		to[1] = m.charge / m.CELLS
		to[2] = 0.3 + (0.7 * m.power / MOST if m.power > 0.0 else 0.3 * m.power / 40.0)
		if m.charging: to[2] = 0.05
	for i in 3:
		shown[i] = lerpf(shown[i], to[i], 1.0 - exp(-dt * [10.0, 2.5, 3.0][i]))
	queue_redraw()


func _dial(c: Vector2, r: float, a0: float, a1: float, k: float, marks: int, hot0: float, hot1: float) -> void:
	draw_circle(c, r + 5, Color(0.42, 0.42, 0.43))
	draw_circle(c, r + 2, FACE)
	if hot1 > hot0:
		draw_arc(c, r - 5, lerpf(a0, a1, hot0), lerpf(a0, a1, hot1), 16, RED, 4.0, true)
	for i in marks + 1:
		var d := Vector2.from_angle(lerpf(a0, a1, float(i) / marks))
		draw_line(c + d * (r - 3), c + d * (r - (12 if i % 2 == 0 else 8)), INK, 2.0, true)
	var n := Vector2.from_angle(lerpf(a0, a1, clampf(k, -0.03, 1.03)))
	draw_line(c - n * r * 0.16, c + n * (r - 12), Color(1.0, 0.45, 0.12), 3.0, true)
	draw_circle(c, r * 0.10, Color(0.16, 0.16, 0.17))


func _say(at: Vector2, s: String, px: int, col := INK) -> void:
	var f := get_theme_default_font()
	draw_string(f, at - Vector2(f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _draw() -> void:
	if m == null:
		return
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.10, 0.095, 0.09, 0.90)
	box.set_corner_radius_all(18)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var c := Vector2(size.x - 92, 90)
	_dial(c, 76, deg_to_rad(140), deg_to_rad(400), shown[0] / 140.0, 14, 0, 0)
	for v in [0, 40, 80, 120]:
		_say(c + Vector2.from_angle(deg_to_rad(140 + 260 * v / 140.0)) * 50 + Vector2(0, 5), str(v), 13)
	_say(c + Vector2(0, 34), "km/h", 11, Color(INK, 0.7))
	draw_rect(Rect2(c + Vector2(-30, 42), Vector2(60, 17)), Color(0.01, 0.01, 0.01))
	_say(c + Vector2(0, 55), "%05d" % int(48213 + m.odo), 13)
	if m.electric:
		_electric()
		return
	var f := Vector2(62, 72)
	_dial(f, 46, deg_to_rad(200), deg_to_rad(340), shown[1], 4, 0.0, 0.10)
	_say(f + Vector2(-26, 26), "E", 13)
	_say(f + Vector2(26, 26), "F", 13)
	_say(f + Vector2(0, 32), "fuel", 11, Color(INK, 0.7))
	var h := Vector2(174, 72)
	_dial(h, 46, deg_to_rad(200), deg_to_rad(340), shown[2], 4, 0.70, 1.0)
	_say(h + Vector2(-26, 26), "C", 13)
	_say(h + Vector2(26, 26), "H", 13)
	_say(h + Vector2(0, 32), "water", 11, Color(INK, 0.7))
	if clock != "":
		draw_rect(Rect2(212, 143, 52, 20), Color(0.01, 0.01, 0.01))
		_say(Vector2(238, 158), clock, 14, Color(1.0, 0.62, 0.25))
	var lamps := [["FUEL", m.running and m.fuel < 3.0], ["HOT", m.heat > 104.0], ["BATT", not m.running]]
	for i in 3:
		var on: bool = lamps[i][1]
		var r := Rect2(Vector2(26 + i * 62, 142), Vector2(54, 22))
		draw_rect(r, RED if on else Color(0.17, 0.10, 0.09))
		_say(r.get_center() + Vector2(0, 5), lamps[i][0], 12, Color(1, 0.95, 0.9) if on else Color(0.42, 0.34, 0.32))


func _electric() -> void:
	var f := Vector2(62, 60)
	var left: float = m.charge / m.CELLS
	_dial(f, 46, deg_to_rad(200), deg_to_rad(340), shown[1], 4, 0.0, 0.15)
	_say(f + Vector2(-26, 26), "0", 13)
	_say(f + Vector2(24, 26), "1", 13)
	_say(f + Vector2(0, 32), "battery", 11, Color(INK, 0.7))
	var h := Vector2(174, 60)
	_dial(h, 46, deg_to_rad(200), deg_to_rad(340), shown[2], 10, 0, 0)
	draw_arc(h, 41, deg_to_rad(200), deg_to_rad(242), 16, GREEN, 4.0, true)
	_say(h + Vector2(0, 32), "power", 11, Color(INK, 0.7))
	_say(Vector2(118, 133), "%d%%   %d km" % [roundi(left * 100.0), roundi(m.charge / m.USES / m.thirst / 0.95 * 100.0)], 15, RED if left < 0.15 else INK)
	if clock != "":
		draw_rect(Rect2(212, 143, 52, 20), Color(0.01, 0.01, 0.01))
		_say(Vector2(238, 158), clock, 14, Color(1.0, 0.62, 0.25))
	var lamps := [["READY", m.running, GREEN], ["LOW", left < 0.15, RED], ["PLATE", m.charging, GREEN]]
	for i in 3:
		var on: bool = lamps[i][1]
		var r := Rect2(Vector2(26 + i * 62, 142), Vector2(54, 22))
		draw_rect(r, (lamps[i][2] as Color).darkened(0.25) if on else Color(0.12, 0.12, 0.12))
		_say(r.get_center() + Vector2(0, 5), lamps[i][0], 12, Color(1, 0.98, 0.94) if on else Color(0.36, 0.36, 0.35))
