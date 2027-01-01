extends Node
## What is found on the way: heard, sought, opened, kept. Also with: -- --place res://data/pecineagu

var g: Node
var s: RefCounted
var f: RefCounted
var bad := 0


func say(ok: bool, what: String) -> void:
	print("ok    " if ok else "BAD   ", what)
	bad += int(not ok)


func press(k: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	g._unhandled_input(e)
	await get_tree().process_frame


func put(p: Vector2) -> void:
	g.pos = p; g.vel = Vector2.ZERO
	s.round_at = Vector2.INF; s.put()


func wait(sec: float) -> void: for i in int(sec * Engine.physics_ticks_per_second): await get_tree().physics_frame


func one(id_kind: String) -> Dictionary: return f.all.filter(func(o: Dictionary) -> bool: return o.kind == id_kind)[0]


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	for i in 20: await get_tree().process_frame
	s = g.spider
	f = g.plan.finds
	say(f.all.size() >= 4, "%d things lie about" % f.all.size())
	for o: Dictionary in f.all:
		var q := Vector2i((g._uv(o.pos) / g.place.side).floor())
		say(g.place.known.has(q) and (g.place.slope_at(o.pos) as Vector2).length() < 0.6 and (not g.place.water or g.place.water.depth(o.pos) < 0.05), "%s: on drawn, level, dry ground" % o.id)
		say(f.LETTERS.has(o.call) and o.node.visible and o.shadow.mesh.get_surface_count() == 1, "   its letter %s, itself, its shadow" % f._name(o.id))
	# heard from two places
	var b := one("box")
	var right := 0
	var from := [b.pos + Vector2(-330, -60), b.pos + Vector2(40, 300)]
	for p: Vector2 in from:
		put(p)
		await press(KEY_L)
		say(f.busy(), "it listens")
		var was: Vector2 = g.pos
		await wait(f.TAKES + 0.3)
		say(not f.busy() and was.distance_to(g.pos) < 2.0, "it stood still meanwhile; " + s.rolls.said)
	var mine: Array = f.lines.filter(func(l: Dictionary) -> bool: return l.id == b.id)
	for l: Dictionary in mine: right += int(absf(wrapf((b.pos - l.from).angle() - l.to, -PI, PI)) <= l.wide)
	say(mine.size() == 2 and right == 2, "two lines for the container, the thing within both")
	await press(KEY_TAB)
	for i in 5: await get_tree().process_frame
	await press(KEY_TAB)
	# come near, opened
	put(b.pos + Vector2(60, 0))
	await wait(0.3)
	say(b.seen and f.near().is_empty(), "near it is seen: " + s.rolls.said)
	put(b.pos + Vector2(20, 5))
	var n: int = s.crates.all.size()
	await press(KEY_E)
	say(b.got and f.card.visible and s.crates.all.size() == n + 1 and s.crates.standing().size() == 1 and not b.node.visible, "opened: one more container stands there")
	await press(KEY_V)
	say(not s.crates.busy(), "with four on board it is not taken up: " + s.rolls.said)
	await press(KEY_E)
	say(not f.card.visible, "the card closed")
	s.crates.fill(0)
	s.crates.all[-1].slot = -1
	s.crates._show()
	await press(KEY_V)
	await wait(4.5)
	say(s.crates.aboard().size() == 1 and g.tons > 3.4, "with room, it is: %.1f t" % g.tons)
	# the mast
	var m := one("mast")
	put(m.pos + Vector2(-22, 0))
	await press(KEY_E)
	say(f.busy() and not m.got, "the mast goes up")
	await wait(f.RAISES + 0.3)
	say(m.got and m.up == 1.0 and f.card.visible, "it stands")
	var far := 0
	for o: Dictionary in f.all: far += int(o.seen)
	say(far == f.all.size(), "and hears %d of %d" % [far, f.all.size()])
	say((m.node.transform.basis.y.normalized()).dot(Vector3.UP) > 0.999, "upright")
	# the others
	for o: Dictionary in f.left():
		put(o.pos + Vector2(20, 0))
		await press(KEY_E)
		if f.card.visible and o.got: await press(KEY_E)
		say(o.got, "%s: found" % o.id)
	say(f.left().is_empty() and f.line().begins_with("Found"), f.line())
	await press(KEY_L)
	say(not f.busy(), s.rolls.said)
	# kept
	var file := "user://trial_finds.save"
	var count: int = s.crates.all.size()
	say(g.plan.save(file), "saved")
	f.forget()
	s.crates.only()
	say(f.left().size() == f.all.size() and s.crates.all.size() == 4, "a new game: all is to be found again")
	say(g.plan.load_(file), "loaded")
	say(f.left().is_empty() and m.up == 1.0 and s.crates.all.size() == count and s.crates.aboard().size() == 1, "as it was: all found, the mast up, %d containers" % count)
	say(("magura" in g.plan.file) == ("magura" in g.place_dir), "kept apart from the other place: " + g.plan.file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("bad: ", bad)
	get_tree().quit(bad)
