extends Control
## The frame meter (Adrian, 27 Dec 2026: "can we put an fps meter, to check?"): frames a second, large; the last frames as bars, a
## long one stands out; below, the detail and the card. F3 shows and hides it.

const W := 300.0
const H := 126.0
const N := 146

var times := PackedFloat32Array()         # the last frames, ms
var at := 0
var before := 0
var fps := 0.0
var worst := 0.0
var detail := ""


func _init() -> void:
	times.resize(N)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()                          # (the clock's own time: the engine smooths what it hands out)
	if before > 0:
		times[at] = (now - before) / 1000.0
		at = (at + 1) % N
	before = now
	if visible: queue_redraw()


func tell(f: float, w: float, d: String) -> void:
	fps = f
	worst = w
	detail = d


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, W, H), Color(0.06, 0.06, 0.06, 0.78))
	var c := Color(0.55, 0.85, 0.5) if fps >= 50.0 else Color(0.95, 0.78, 0.35) if fps >= 30.0 else Color(0.95, 0.42, 0.32)
	draw_string(font, Vector2(10, 32), "%d" % roundi(fps), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, c)
	draw_string(font, Vector2(66, 32), "FPS", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.8))
	draw_string(font, Vector2(110, 32), "slowest frame %d ms" % roundi(worst), HORIZONTAL_ALIGNMENT_RIGHT, W - 120, 13, Color(1, 1, 1, 0.8))
	var base := 78.0
	for i in N:
		var ms := times[(at + i) % N]
		var h := clampf(ms * 0.55, 0.0, 36.0)                  # (36 high: 65 ms and more)
		draw_rect(Rect2(4 + i * 2, base - h, 1.5, h), Color(0.55, 0.85, 0.5) if ms < 20.5 else Color(0.95, 0.78, 0.35) if ms < 34.0 else Color(0.95, 0.42, 0.32))
	draw_line(Vector2(4, base - 9.2), Vector2(W - 4, base - 9.2), Color(1, 1, 1, 0.35))      # 60 a second
	var lines := detail.split("\n")
	for i in lines.size():
		draw_string(font, Vector2(8, 91 + i * 14), lines[i], HORIZONTAL_ALIGNMENT_LEFT, W - 14, 11, Color(1, 1, 1, 0.75))
