extends Node
## The whole round flown by itself, the flight alone (no picture): every meadow reached and landed on, by the keys a
## player has.   godot --headless --path glide res://trials/route.tscn
const Land := preload("res://scripts/land.gd")
const Flight := preload("res://scripts/flight.gd")
const DT := 1.0 / 30.0
var g: Node3D
var f: Flight
var bad := 0

func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	g.auto = true
	add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	f = g.fly
	var words := []
	f.said.connect(func(t: String, _k: bool) -> void: words.append(t))
	for n in g.LEGS.size():
		var to: int = g.LEGS[n][0]
		var s: Dictionary = g.land.strips[to]
		var t := _leg(s)
		var ok: bool = f.state == Flight.GROUND and f.strip == to
		if not ok:
			bad += 1
		print("%s  %s: %d s, battery %d%%, strip %d, state %d, at %.0f from its middle  %s" % ["ok " if ok else "BAD", g.NAMES[to], t, f.battery * 100, f.strip, f.state, Vector2(f.p.x - s.x, f.p.y - s.y).length(), words])
		words.clear()
		if not ok:
			f.stand_on(to)
			g.leg = n + 1 if n + 1 < g.LEGS.size() else n
		f.stand_on(f.strip)
		f.battery = maxf(f.battery, 0.8)
	f.put(0, 0, 300, 0.0)                    # gliding straight: its sink, its best glide
	var z0 := f.p.z
	f.lift_at = func(_x: float, _y: float, _z: float) -> float: return 0.0
	print("lift in a thermal: %.1f m/s" % g.lift(g.clouds[0].x, g.clouds[0].y, 1200.0))
	print("ROUTE bad %d" % bad)
	get_tree().quit(bad)

func _leg(s: Dictionary) -> float:
	var t := 0.0
	var a := deg_to_rad(s.heading)
	if s.along < -0.8:                       # uphill
		a += PI
	var d := Vector2(sin(a), cos(a))
	var best := INF
	for turn in ([0.0] if absf(s.along) > 4.0 else [0.0, PI]):   # from the side with the lower way in
		var w := Vector2(sin(a + turn), cos(a + turn))
		var high := -INF
		for k in [200.0, 350.0, 500.0, 700.0]:
			var q: Vector2 = Vector2(s.x, s.y) - w * k
			high = maxf(high, (g.land.height(q.x, q.y) + g.land.stands(q.x, q.y) - s.z) / k)
		if high < best:
			best = high
			d = w
	var gate := Vector2(s.x, s.y) - d * 750.0
	var phase := 0
	f.motor = true
	while t < 900.0 and f.state != Flight.DOWN:
		t += DT
		var p := Vector2(f.p.x, f.p.y)
		var over: float = f.p.z - s.z
		var aim := gate - p
		if phase == 0:
			f.brake = over > 150.0 and aim.length() < 900.0 and f.over() > 70.0
			f.motor = over < 140.0 or f.state == Flight.GROUND or f.over() < 60.0
			if aim.length() < 130.0:
				phase = 1
		if phase == 1:                       # in along the meadow's line, by the brakes and the motor
			var along := (p - Vector2(s.x, s.y)).dot(d)
			var across := p - Vector2(s.x, s.y) - d * along
			aim = d * 160.0 - across
			var want: float = maxf(0.0, -along - s.length / 2.0 + 25.0) * 0.17 + 1.0
			var here: float = f.p.z - (s.z + clampf(along, -s.length / 2.0, s.length / 2.0) * tan(deg_to_rad(s.along)) * (1.0 if d.dot(Vector2(sin(deg_to_rad(s.heading)), cos(deg_to_rad(s.heading)))) > 0.0 else -1.0))
			f.brake = here > want
			f.motor = here < want - 14.0 and along < -120.0
			if along > 250.0 and f.state == Flight.AIR:      # missed: round again
				phase = 0
		if OS.has_environment("TELL") and int(t / DT) % 60 == 0 and t < 200.0:
			print("%d ph%d gate/aim %.0f over %.0f agl %.0f v %.0f vz %.1f along %.0f brake %s motor %s" % [t, phase, aim.length(), over, f.over(), f.v, f.vz, (p - Vector2(s.x, s.y)).dot(d), f.brake, f.motor])
		var turn := clampf(wrapf(atan2(aim.x, aim.y) - f.hdg, -PI, PI) * 1.5, -1.0, 1.0)
		f.step(DT, turn, -1.0 if phase == 1 and f.want_v > 24.0 else 0.0)
		if f.state == Flight.GROUND and t > 12.0:
			f.brake = true
			if f.v < 0.1:
				return t
	return t
