extends Control
## The drones' buttons along the top of the screen (Adrian, 15 Dec 2026: "at the top of the screen we have a button
## for each drone, we click a drone's button and it switches to it, each drone has its own HUD"; then "and maybe each
## drone has a status, battery and whatever else"). One view at a time (main.gd one_view): over the camera's screen
## and the map's. One button per drone, as the fleet's cards have them (fleet.gd vehicles()): its name, its mode, its
## battery or fuel (a bar, how long it lasts), its height over the ground, its speed, its link to the Mother. The one
## flown marked in blue; amber a caution, red a warning. A click: flown (the Mother; the quadcopter out); the one
## aboard and ready: LAUNCH; the spare, the lost ones, the places not filled yet (WING, ROVER): dim, nothing.

const HEIGHT := 62.0                    # px: the bar
const WIDE := 270.0                     # px: a live drone's button
const NARROW := 96.0                    # px: a place not filled (dim)
const GAP := 6.0
const PAD := 6.0
const BACK := Color("121417")
const KEY_BACK := Color("1c1f24")
const KEY_HOVER := Color("262a31")
const LINE := Color("30343b")
const INK := Color("d9dce0")
const DIM := Color("8a919b")
const FAINT := Color("50565f")
const SELECTED := Color("4ea3e0")
const CAUTION := Color("e8b13a")
const WARNING := Color("e0524a")
const BAR_FILL := Color("8a919b")

var game: Node                          # main.gd
var font: Font
var keys: Array[Dictionary] = []        # as last drawn: {key, rect, act: Callable}
var _hover := -1
var _tick := 0.0


func _init(a_game: Node, a_font: Font) -> void:
	game = a_game
	font = a_font
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	custom_minimum_size.y = HEIGHT
	offset_bottom = HEIGHT


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 0.25 and is_visible_in_tree():   # (4 times a second: numbers, cheap)
		_tick = 0.0
		queue_redraw()


## What a click on a drone's button does: its name in the help, a Callable (none: nothing).
func act_for(v: Dictionary) -> Callable:
	if not v.live or v.mode == "LOST" or v.flown:
		return Callable()
	if v.key == "mother":
		return func() -> void: game.fly_drone("mother")
	if v.at != null:                    # (out: flown)
		return func() -> void: game.fly_drone(v.key)
	if v.get("button", "") == "LAUNCH":
		return v.act if (v.act as Callable).is_valid() else game._launch_quad
	if v.get("button", "") == "DEPLOY":
		return game.deploy_robot
	return Callable()


func _draw() -> void:
	keys.clear()
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	draw_line(Vector2(0, size.y - 0.5), Vector2(size.x, size.y - 0.5), LINE, 1.0)
	var x := PAD
	var h := size.y - 2.0 * PAD
	for v: Dictionary in game.fleet.vehicles():
		var live: bool = v.live and v.mode != "LOST" and not (v.at == null and v.key != "mother"
				and not v.get("button", "") in ["LAUNCH", "DEPLOY"])
		var w := WIDE if live else NARROW
		if x + w > size.x - PAD:
			break
		var r := Rect2(x, PAD, w, h)
		var key := {key = v.key, rect = r, act = act_for(v)}
		if live:
			_draw_key(v, r, key)
		else:
			draw_rect(r, LINE, false, 1.0)
			draw_string(font, r.position + Vector2(8.0, 18.0), v.name, HORIZONTAL_ALIGNMENT_LEFT, w - 12.0, 11,
					WARNING if v.mode == "LOST" else FAINT)
			var why: String = "LOST" if v.mode == "LOST" else ("SPARE" if v.live else "NOT ABOARD")
			draw_string(font, r.position + Vector2(8.0, 36.0), why, HORIZONTAL_ALIGNMENT_LEFT, w - 12.0, 9,
					WARNING if v.mode == "LOST" else FAINT)
		keys.append(key)
		x += w + GAP


func _draw_key(v: Dictionary, r: Rect2, key: Dictionary) -> void:
	var k := keys.size()
	var can := (key.act as Callable).is_valid()
	draw_rect(r, KEY_HOVER if k == _hover and can else KEY_BACK)
	var level: int = v.level
	draw_rect(r, SELECTED if v.flown else LINE, false, 1.0)
	draw_rect(Rect2(r.position.x, r.end.y - 3.0, r.size.x, 3.0), SELECTED if v.flown else
			(WARNING if level == 2 else (CAUTION if level == 1 else LINE)))
	var x := r.position.x + 8.0
	var y := r.position.y + 15.0
	draw_string(font, Vector2(x, y), v.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, SELECTED if v.flown else INK)
	var nw := font.get_string_size(v.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var mode: String = (v.button + " ▸") if v.get("button", "") in ["LAUNCH", "DEPLOY"] and not v.flown else v.mode
	draw_string(font, Vector2(x + nw + 8.0, y), mode, HORIZONTAL_ALIGNMENT_LEFT, r.end.x - x - nw - 16.0, 10,
			WARNING if level == 2 else (CAUTION if level == 1 else DIM))
	# the battery (or the Mother's fuel): its bar, how much and how long
	y += 15.0
	var bars: Array = v.get("bars", [])
	var bx := x
	var room := r.size.x - 16.0
	if not bars.is_empty():
		var b: Array = bars[0]
		var col := _ink(b[3]) if b[3] > 0 else BAR_FILL
		draw_string(font, Vector2(bx, y), b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, DIM)
		var tx := bx + 30.0
		var bw := 54.0
		draw_rect(Rect2(tx, y - 6.0, bw, 5.0), Color("2a2e34"))
		draw_rect(Rect2(tx, y - 6.0, bw * clampf(b[1], 0.0, 1.0), 5.0), col)
		draw_string(font, Vector2(tx + bw + 6.0, y), b[2], HORIZONTAL_ALIGNMENT_LEFT, room - (tx + bw + 6.0 - x), 10, _ink(b[3]))
	# its height over the ground, its speed, its link
	y += 15.0
	var parts: Array[Array] = []
	for row: Array in v.get("rows", []):
		if row[0] in ["AGL", "GS"]:
			parts.append([row[0], row[1], row[2]])
		elif row[0] == "" and row[1] != "":
			parts.append(["", row[1], row[2]])
	if bars.size() > 1:
		var l: Array = bars[1]
		parts.append(["LINK", "%d%%" % roundi(l[1] * 100.0) if l[0] == "LINK" and v.key != "mother" else str(l[2]), l[3]])
	var cx := x
	for p: Array in parts:
		if p[0] != "":
			draw_string(font, Vector2(cx, y), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, DIM)
			cx += font.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 4.0
		if cx >= r.end.x - 12.0:
			break
		draw_string(font, Vector2(cx, y), p[1], HORIZONTAL_ALIGNMENT_LEFT, r.end.x - 8.0 - cx, 10, _ink(p[2]))
		cx += font.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0


func _ink(level: int) -> Color:
	return [INK, CAUTION, WARNING][clampi(level, 0, 2)]


func key_at(p: Vector2) -> int:
	for k in keys.size():
		if (keys[k].rect as Rect2).has_point(p):
			return k
	return -1


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var k := key_at(e.position)
		if k != _hover:
			_hover = k
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var k := key_at(e.position)
		if k >= 0 and (keys[k].act as Callable).is_valid():
			(keys[k].act as Callable).call()
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover >= 0:
		_hover = -1
		queue_redraw()
