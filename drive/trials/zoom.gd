extends Node
## The large place's zoom, tried: --headless --path drive --fixed-fps 60 res://trials/zoom.tscn (exit code: what went wrong)

var bad := 0
var g: Node


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


func wheel(b: int, times: int) -> void:
	for k in times:
		var e := InputEventMouseButton.new()
		e.button_index = b
		e.pressed = true
		Input.parse_input_event(e)
		await get_tree().process_frame


## until every square on the screen is laid as it should be; the seconds it took, by the clock
func settled(most: int) -> float:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 25000:
		await get_tree().process_frame
		var ok: bool = g.wide.most == most and absf(g.width - g.want_width) < 2.0
		for k: Vector2i in g.wide.laid:
			var s: Variant = g.wide.laid[k]
			ok = ok and s != null and s.kind == g.wide._wants(k) and s.node.is_inside_tree()
		if ok: return (Time.get_ticks_msec() - t0) / 1000.0
	return -1.0


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	if g.spider: g.spider.crates.fill(1)                     # (lightly laden)
	var n := await settled(768)
	say(n >= 0 and absf(g.want_width - g.WIDE_NEAR) < 0.1, "it opens at %.0f m across, %d squares after %.1f s" % [g.want_width, g.wide.laid.size(), n])
	await wheel(MOUSE_BUTTON_WHEEL_UP, 3)
	say(absf(g.want_width - g.WIDE_NEAR) < 0.1, "no nearer than %.0f m" % g.want_width)
	for round_ in 2:
		await wheel(MOUSE_BUTTON_WHEEL_DOWN, 15)
		n = await settled(384)
		say(n >= 0 and absf(g.want_width - g.WIDE_FAR) < 0.1, "out to %.0f m: %d squares, small, after %.1f s" % [g.want_width, g.wide.laid.size(), n])
		await wheel(MOUSE_BUTTON_WHEEL_UP, 15)
		n = await settled(768)
		say(n >= 0 and g.wide.laid.size() < 60, "and in again: %d squares, fine, after %.1f s" % [g.wide.laid.size(), n])
	await wheel(MOUSE_BUTTON_WHEEL_DOWN, 15)                 # (to and fro while they are read)
	await wheel(MOUSE_BUTTON_WHEEL_UP, 15)
	await wheel(MOUSE_BUTTON_WHEEL_DOWN, 5)
	n = await settled(768 if g.want_width < 740.0 else 384)
	var shown := 0
	for c in g.wide.holder.get_children(): shown += int(c != g.wide.fell.show_ and c != g.wide.mid and c.is_inside_tree() and not c.is_queued_for_deletion())
	say(n >= 0 and shown == g.wide.laid.size() + 1, "to and fro: %d pictures for %d squares" % [shown - 1, g.wide.laid.size()])
	await wheel(MOUSE_BUTTON_WHEEL_UP, 15)
	for w: int in [384, 768]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_F7
		e.pressed = true
		Input.parse_input_event(e)
		n = await settled(w)
		say(n >= 0, "F7: from near, squares of %d dots after %.1f s" % [w, n])
	print("bad: ", bad)
	get_tree().quit(bad)
