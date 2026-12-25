extends Node3D
## One of those who travel: in the car (seat 0 drives, 1 beside) or on foot. It is told what to do (`ask`), it does not read
## the keys: the one at this keyboard and, one day, a partner's over the network are the same to it (Adrian, 25 Dec 2026).

const CarMesh := preload("res://scripts/car_mesh.gd")
const R := 0.28

var seat := 0
var pos := Vector2.ZERO
var z := 0.0
var yaw := 0.0                           # where it looks (0 east, + to the left)
var nod := 0.0
var home := -1                           # the house it is in
var hands := ""                          # "", "can", "empty", "wheel", "bottle"
var doing := {}                          # {say, t, all, what, arg}
var said := ""
var said_t := 0.0
var speed := 0.0
var step := 0.0
var ask := {"move": Vector2.ZERO, "run": false}

var legs := []
var arms := []
var held := Node3D.new()
var mat: Material


func build(m: Material, coat: Color) -> void:
	mat = m
	var skin := Color(0.50, 0.31, 0.21)
	var dark := Color(0.045, 0.055, 0.085)
	_part(self, func(c: CarMesh) -> void:
		c.block([-0.12, 0.12, 0.20, 0.84], [-0.13, 0.14, 0.23, 1.42], coat)
		c.block([-0.17, -0.12, 0.15, 0.98], [-0.24, -0.13, 0.15, 1.38], Color(0.20, 0.13, 0.06))
		c.block([-0.05, 0.06, 0.06, 1.42], [-0.05, 0.06, 0.06, 1.50], skin)
		c.block([-0.10, 0.11, 0.09, 1.49], [-0.09, 0.10, 0.08, 1.70], skin)
		c.block([-0.12, 0.12, 0.105, 1.64], [-0.09, 0.10, 0.08, 1.77], Color(0.09, 0.055, 0.03)))
	for s: float in [1.0, -1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0, 0.88, -0.105 * s)
		add_child(leg)
		_part(leg, func(c: CarMesh) -> void:
			c.block([-0.07, 0.07, 0.070, -0.80], [-0.09, 0.09, 0.088, 0.02], dark)
			c.block([-0.08, 0.17, 0.065, -0.88], [-0.08, 0.11, 0.060, -0.79], Color(0.05, 0.035, 0.03)))
		legs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(0, 1.38, -0.275 * s)
		add_child(arm)
		_part(arm, func(c: CarMesh) -> void:
			c.block([-0.045, 0.045, 0.040, -0.52], [-0.06, 0.06, 0.052, 0.02], coat.darkened(0.12))
			c.block([-0.045, 0.045, 0.040, -0.62], [-0.045, 0.045, 0.040, -0.52], skin))
		arms.append(arm)
	(arms[1] as Node3D).add_child(held)
	held.position = Vector3(0.05, -0.62, -0.05)


func _part(on: Node3D, f: Callable) -> void:
	var c := CarMesh.new()
	c.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	f.call(c)
	var m := MeshInstance3D.new()
	m.mesh = c.st.commit()
	m.material_override = mat
	on.add_child(m)


## on foot: a step of dt; hold(p) -> where it may stand
func walk(dt: float, hold: Callable) -> void:
	var to: Vector2 = ask.move
	var most := 1.9
	if ask.run and hands == "" and home < 0:
		most = 4.2
	elif hands in ["wheel", "can"]:
		most = 1.5
	if not doing.is_empty():
		to = Vector2.ZERO
	speed = move_toward(speed, most * minf(1.0, to.length()), dt * 12.0)
	var was := pos
	if to.length() > 0.05:
		pos = hold.call(pos + to.normalized() * speed * dt)
	else:
		speed = 0.0
	var went := pos.distance_to(was) / maxf(dt, 1e-4)
	step += went * dt * 2.9
	var k := clampf(went / 2.5, 0.0, 1.0) * 0.55
	for i in 2:
		(legs[i] as Node3D).rotation.z = sin(step + PI * i) * k
		(arms[i] as Node3D).rotation.z = sin(step + PI * (1 - i)) * k * (0.2 if i == 1 and hands != "" else 0.8)


func show_at(w: Vector3) -> void:
	visible = seat < 0
	position = w
	rotation.y = yaw


func say(s: String) -> void:
	said = s
	said_t = 6.0
