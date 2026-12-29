extends Node
## Pictures of the probe: OUT=<folder> godot --path glide res://trials/shots.tscn
var g: Node3D
var n := 0
var at := 0
const VIEWS := [["start", 0, 420.0], ["over", 1, 480.0], ["hairpins", 2, 480.0], ["cloud", 3, 700.0], ["land", 4, 420.0], ["far", 5, 1300.0]]

func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	g.auto = true
	add_child(g)

func _go(k: int) -> void:
	match k:
		1: g.fly.put(-330, -520, 90, 0.9)
		2: g.fly.put(-150, 900, 260, 3.4); g.fly.bank = 0.5
		3: g.fly.put(g.clouds[1].x + 60, g.clouds[1].y, 330, 0.7); g.fly.bank = 0.6; g.hands.x = 0.7
		4: g.fly.put(1320, -140, 40, deg_to_rad(20)); g.fly.brake = true; g.hands.x = 0.0
		5: g.fly.put(-600, 700, 500, 2.4); g.fly.brake = false; g.fly.motor = true
	g.size = VIEWS[k][2]; g.size_to = g.size
	g.look = g._middle()

func _process(_dt: float) -> void:
	n += 1
	if n == 2: _go(at)
	if n == 45:
		get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "/%s.png" % VIEWS[at][0])
		at += 1
		if at == VIEWS.size():
			print("END"); get_tree().quit()
		else:
			n = 1
