extends Node3D
## The village's own story (Adrian, 25 Dec 2026: "make the village's goal"): the last car left in it, broken; the next
## petrol 200 km away. Make it ready, then take the road out. One may leave unready: the end says how far it went.

const Shape := preload("res://scripts/shape.gd")
const Motor := preload("res://scripts/motor.gd")
const NEXT := 200.0                      # km to the next place
const OPENING := "[b]The village left three days ago.[/b]\n\nOne car stayed behind: a flat tyre, a leaking hose, hardly any petrol. Now it is yours.\n\nThe next petrol is [b]200 km[/b] away. Make the car ready, then take the main road out, to the east.\n\n[color=#9aa3aa]J: what is left to do.     Press any key.[/color]"

var g: Node
var at := Vector2.ZERO
var ang := 0.0
var time := 0.0
var asking := false                      # at the way out: leave, or not yet
var stay := false                        # "not yet": not asked again until the car has gone off
var over := false
var opening := true
var folded := false
var puncture := 0.0                      # km at which a tyre goes, on the way
var km := 0.0                            # how far it went
var card := RichTextLabel.new()          # the opening, the question, the end
var list := RichTextLabel.new()          # what is left to do


func open(game: Node) -> void:
	g = game
	var m: Motor = g.motor
	var d: Dictionary = g.crew.stops.way_out
	at = Vector2(d.at[0], d.at[1])
	ang = d.angle
	puncture = m.rng.randf_range(45.0, 170.0)
	# where it was left: a lane of the village, far from the pumps
	var far := []
	for i in g.place.loop.size():
		var p: Vector2 = g.place.loop[i]
		if g.place.surface_at(p) == 2 and p.distance_to(at) > 190.0 and g.place.free_at(p) > 2.0:
			far.append(i)
	if far.size():
		g.auto_i = far[m.rng.randi_range(0, far.size() - 1)]
		g._start()
		g.at = g._uv(g.pos)
	# what is wrong with it
	m.fuel = 1.2
	m.water = 2.0
	m.heat = 24.0
	m.leak = 0.045
	m.air[1] = 0.04
	m.holes[1] = 0.1
	g.has = {"wheel": 0, "can": 0, "empty": 1, "bottle": 1.5}
	_sign()
	_dress(list, 17)
	list.position = Vector2(24, 24)
	list.size = Vector2(500, 10)
	_dress(card, 22)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.offset_left = -380; card.offset_right = 380; card.offset_top = -190
	card.z_index = 10
	_show(OPENING)


func _dress(l: RichTextLabel, px: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.075, 0.08, 0.93)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(16 if px < 20 else 30)
	l.add_theme_stylebox_override("normal", box)
	l.bbcode_enabled = true
	l.fit_content = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("normal_font_size", px)
	l.add_theme_font_size_override("bold_font_size", px + 2)
	g.hud.add_child(l)


func _show(t: String) -> void:
	card.visible = t != ""
	card.text = t


## the board where the road leaves
func _sign() -> void:
	var side := Vector2.from_angle(ang - PI / 2)
	var p := at
	for k in range(5, 12):
		p = at + side * k
		if g.place.surface_at(p) == 0 and g.place.free_at(p) > 0.3:
			break
	var s := Shape.new()
	for x: float in [-1.1, 1.05]:
		s.box(x, x + 0.08, 0.0, 0.08, -0.3, 2.6, Color(0.45, 0.46, 0.46))
	s.box(-1.5, 1.5, -0.05, 0.0, 1.6, 2.6, Color(0.03, 0.12, 0.36))
	var n := s.node(g.car_mat, g.lidar.scan if g.lidar else null)
	n.position = g._w(p, g.place.z_at(p))
	add_child(n)
	for back: bool in [false, true]:
		var t := Label3D.new()
		t.text = "SPRE MARE  →" if not back else "SPRE MARE"
		t.font_size = 96
		t.pixel_size = 0.0042
		t.outline_size = 0
		t.modulate = Color(0.95, 0.96, 0.98)
		t.render_priority = 2
		t.layers = 3
		t.position = Shape.g(Vector3(0, 0.02 if back else -0.07, 2.1))
		t.rotation.y = PI if back else 0.0
		n.add_child(t)


# --- the car's state

func petrol() -> float:                  # l, in the tank and in the cans
	return g.motor.fuel + 5.0 * g.has.can


func tyres() -> bool:
	for i in 4:
		if g.motor.air[i] < 0.9 or g.motor.holes[i] > 0.0:
			return false
	return true


func needs() -> Array:                   # [what, is it so]
	var m: Motor = g.motor
	return [
		["16 l of petrol, in the tank and the cans  (the station, the houses)", petrol() >= NEXT / 100.0 * Motor.THIRST - 0.05],
		["Four good tyres  (a wheel lies by a road; the station, the houses)", tyres()],
		["The radiator's hose bound with tape  (the houses)", m.leak == 0.0],
		["The radiator full  (the well)", m.water > Motor.WATER - 0.6],
		["For a puncture on the way: a spare wheel or a patch kit", g.has.wheel > 0 or g.crew.bag.kit > 0],
	]


func ready() -> bool:
	for n: Array in needs():
		if not n[1]:
			return false
	return true


## how far this car would get, and what stops it
func reach() -> Array:
	var m: Motor = g.motor
	var a := [[petrol() / Motor.THIRST * 100.0, "The petrol ran out."]]
	if not tyres():
		a.append([9.0, "It went on a flat tyre until the wheel broke."])
	elif g.has.wheel < 1 and g.crew.bag.kit < 1:
		a.append([puncture, "A puncture, with no spare wheel and no patch kit."])
	if m.leak > 0.0:                                            # (a rag holds longer; what is in the bottle helps)
		a.append([12.0 + (m.water + g.has.bottle) * (5.0 if m.leak > 0.012 else 14.0), "The radiator ran dry and the engine seized."])
	elif m.water < Motor.WATER - 0.6 and m.water + g.has.bottle < 4.0:
		a.append([20.0 + 25.0 * m.water, "There was too little water in the radiator. The engine overheated."])
	a.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return a[0]


# --- the play

func _process(dt: float) -> void:
	if g == null or over:
		return
	if not opening:
		time += dt
	var p = g.crew.me
	var d: float = g.pos.distance_to(at)
	var there: bool = d < 11.0 and p.seat >= 0
	if d > 20.0:
		stay = false
	if there and not asking and not stay and not opening:
		asking = true
		g.vel = Vector2.ZERO
		_ask()
	elif asking and not there:
		asking = false
		_show("")
	if asking:
		g.vel = Vector2.ZERO
	g.hint_l.visible = not opening and not asking
	list.visible = not opening and not asking and not folded and not g.list_l.visible
	if list.visible:
		var t := "[b]For the road[/b]"
		for n: Array in needs():
			t += "\n[color=%s]%s  %s[/color]" % ["#8fc08a" if n[1] else "#d8d2c4", "✓" if n[1] else "–", n[0].get_slice("  (", 0) if n[1] else n[0]]
		if ready():
			t += "\n\n[b]Ready. Take the main road out, to the east.[/b]"
		if list.text != t:
			list.text = t
		list.position.x = 24.0 if not g.lidar or not g.lidar.visible or g.lidar.right else list.get_viewport_rect().size.x - list.size.x - 24.0


func _ask() -> void:
	var t := "[b]The way out of the village[/b]\n\n"
	if ready():
		t += "The car is ready. 200 km to the next petrol."
	else:
		t += "The next petrol is 200 km away, and the car is not ready:\n"
		for n: Array in needs():
			if not n[1]:
				t += "\n–  " + n[0].get_slice("  (", 0)
	_show(t + "\n\n[b]1[/b]   Leave%s\n[b]2[/b]   Not yet" % ("" if ready() else " all the same"))


func choose(i: int) -> bool:             # (true: it was for this)
	if asking and not over:
		if i == 0: leave()
		elif i == 1:
			asking = false
			stay = true
			_show("")
		return true
	return over or opening


func leave() -> void:
	asking = false
	over = true
	list.visible = false
	g.list_l.visible = false
	g.hint_l.text = ""
	g.said_l.text = ""
	var r := reach()
	km = minf(r[0], NEXT)
	var searched := 0
	for h in g.crew.houses.values():
		for b: Dictionary in h.boxes:
			searched += 1 if b.searched else 0
	var bag: Dictionary = g.crew.bag
	var t := "[b]You made it. 200 km, before dark.[/b]\n\nBehind you the village is quiet. Ahead, the next one." if km >= NEXT \
		else "[b]You got %d km.[/b]\n\n%s The next place was %d km farther." % [roundi(km), r[1], roundi(NEXT - km)]
	t += "\n\n[color=#9aa3aa]In the village: %d min %02d s, %d places searched, %d house%s entered.\nWith you: %d jar%s of zacuscă, %d page%s left by others.[/color]" % [
		int(time) / 60, int(time) % 60, searched, g.crew.houses.size(), "" if g.crew.houses.size() == 1 else "s",
		bag.jar, "" if bag.jar == 1 else "s", bag.note, "" if bag.note == 1 else "s"]
	_show(t + "\n\n[b]R[/b]   Again, from the beginning          [b]Esc[/b]   Quit")


func again() -> void:
	get_tree().reload_current_scene()


func unfold() -> void:
	folded = not folded


func _input(e: InputEvent) -> void:
	if opening and e is InputEventKey and e.pressed and not e.echo and time == 0.0 and e.physical_keycode != KEY_ESCAPE:
		opening = false
		_show("")
		get_viewport().set_input_as_handled()


func mark(on: Control, pt: Callable) -> void:                 # the way out, on the small map
	on.draw_circle(pt.call(at), 5.0, Color(0.05, 0.08, 0.15))
	on.draw_circle(pt.call(at), 3.6, Color(0.35, 0.65, 1.0))
