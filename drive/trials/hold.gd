extends SceneTree
## How it holds the road, on a flat ground without end: godot --headless --path drive -s res://trials/hold.gd   (exit code 1: BAD)

const Hold := preload("res://scripts/hold.gd")
var bad := 0
var jeep := false
var h: Hold
var yaw := 0.0
var pos := Vector2.ZERO
var worst := 0.0                         # deg between where it points and where it goes


func say(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "BAD ", what])
	bad += 0 if ok else 1


func new_(kmh: float, ground := 1) -> void:
	h = Hold.new()
	if jeep: h.off_road()
	h.vf = kmh / 3.6
	h.under = [ground, ground, ground, ground]
	yaw = 0.0; pos = Vector2.ZERO; worst = 0.0


func go(s: float, gas := 0.0, brk := 0.0, turn := 0.0, hand := false, keep := -1.0, slope := Vector2.ZERO) -> void:
	for i in roundi(s * 60.0):
		var g := gas
		if keep >= 0.0: g = clampf((keep / 3.6 - h.vf) * 0.8 + 0.1, 0.0, 1.0)
		h.step(1.0 / 60.0, g, brk, turn, hand, g, false, slope, Vector3(0, 1, 0))
		yaw += h.spin / 60.0
		pos += (Vector2(h.vf, h.vl) / 60.0).rotated(yaw)
		if h.vf > 3.0 or absf(h.vl) > 2.0: worst = maxf(worst, absf(rad_to_deg(atan2(h.vl, h.vf))))


func kmh() -> float: return Vector2(h.vf, h.vl).length() * 3.6


func _init() -> void:
	new_(0); var t := 0.0
	while kmh() < 60.0 and t < 30.0: go(0.1, 1.0); t += 0.1
	say(t > 4.0 and t < 9.0, "0 to 60 km/h in %.1f s" % t)
	for g in 3:
		new_(50, g); t = 0.0
		while h.vf > 0.3 and t < 20.0: go(0.05, 0.0, 1.0); t += 0.05
		say(pos.x < [28.0, 16.0, 21.0][g], "%s: from 50 km/h it stops in %.0f m" % [["grass", "asphalt", "street"][g], pos.x])
	for g in 3:                                                 # the wheel held over, the speed kept
		new_(20, g); go(4.0, 0, 0, 1.0, false, 20.0); var r1 := h.vf / h.spin
		new_(50, g); go(5.0, 0, 0, 1.0, false, 50.0)
		say(worst < [34.0, 14.0, 14.0][g] and h.spin > 0.1, "%s, A held: %.0f m round at 20 km/h; from 50: %.0f km/h, %.0f m round, %.2f g, the tail out %.0f deg at most" % [["grass", "asphalt", "street"][g], r1, kmh(), h.vf / h.spin, h.vf * h.spin / 9.81, worst])
	new_(60); go(0.25, 0, 0, 1.0, false, 60.0); var y0 := yaw; go(1.5, 0, 0, 0, false, 60.0)
	say(absf(h.spin) < 0.02 and rad_to_deg(yaw) < 20.0, "a tap of A at 60 km/h: %.1f deg, then straight" % rad_to_deg(yaw))
	for k: Array in [["the gas let go", 0.0, 0.0], ["full brakes", 0.0, 1.0], ["full gas", 1.0, 0.0]]:
		new_(50); go(1.5, 0, 0, 1.0, false, 50.0); worst = 0.0; go(1.2, k[1], k[2], 1.0)
		say(worst < 16.0, "in a curve, %s: the tail goes out %.0f deg" % [k[0], worst])
	new_(70); go(0.5, 0, 0, 1.0, false, 70.0); go(0.6, 0, 0, -1.0, false, 70.0); go(0.6, 0, 0, 1.0, false, 70.0); go(2.0, 0, 0, 0, false, 60.0)
	say(absf(h.spin) < 0.05 and worst < 25.0, "left, right, left at 70 km/h: it straightens out (tail %.0f deg)" % worst)
	new_(45); go(0.3, 0, 0, 1.0); var a := yaw; go(0.9, 0, 0, 1.0, true); var w := rad_to_deg(yaw - a); go(1.6, 0.6)
	say(w > 45.0 and absf(h.spin) < 0.4 and h.vf > 1.0, "the handbrake in a curve: %.0f deg round in 0.9 s, then it goes on at %.0f km/h" % [w, kmh()])
	new_(50, 0); go(1.0, 1.0, 0, 1.0); go(1.5, 1.0)
	say(worst < 35.0 and absf(h.spin) < 0.1, "gas and wheel on the grass: the tail %.0f deg, then straight (%.2f)" % [worst, h.spin])
	new_(50); h.under = [1, 0, 1, 0]; go(1.0, 0.3); say(yaw < -0.002 and yaw > -0.15, "two wheels on the grass: it draws that way, %.1f deg in a second" % rad_to_deg(yaw))
	new_(0); go(5.0, 0, 0, 0, false, -1.0, Vector2(0.1, 0.1)); say(pos.length() < 0.05, "it stands on a hill (%.2f m)" % pos.length())
	new_(3); go(3.0, 0.15, 0, 1.0); say(h.vf / h.spin < 5.5 and is_finite(h.spin), "at a walk it turns in %.1f m" % (h.vf / h.spin))
	_off_road()
	print("bad: ", bad)
	quit(1 if bad else 0)


## the courier's off-road car beside the saloon
func _off_road() -> void:
	var up := []                                                # on the grass: 0 to 40 km/h, the speed it reaches, the hill it climbs
	for j: bool in [false, true]:
		jeep = j
		new_(0, 0); var t := 0.0
		while kmh() < 40.0 and t < 30.0: go(0.1, 1.0); t += 0.1
		new_(30, 0); go(25.0, 1.0); var top := kmh()
		var hill := 0.0
		for k in range(5, 80, 5):
			new_(8, 0); go(6.0, 1.0, 0, 0, false, -1.0, Vector2(k / 100.0, 0))
			if h.vf > 1.0: hill = k
		up.append([t, top, hill])
	say(up[1][0] < up[0][0] and up[1][1] > up[0][1] + 8.0 and up[1][2] > up[0][2] + 5.0,
		"grass, saloon and off-road car: 0 to 40 km/h in %.1f and %.1f s, up to %.0f and %.0f km/h, a hill of %d and %d %%" % [up[0][0], up[1][0], up[0][1], up[1][1], up[0][2], up[1][2]])
	new_(0); var s := 0.0
	while kmh() < 60.0 and s < 30.0: go(0.1, 1.0); s += 0.1
	say(s > 4.0 and s < 10.0, "off-road car, asphalt: 0 to 60 km/h in %.1f s" % s)
	for g in 3:
		new_(50, g); go(5.0, 0, 0, 1.0, false, 50.0)
		say(worst < 30.0 and h.spin > 0.1, "%s, A held from 50: %.0f km/h, %.0f m round, the tail out %.0f deg at most" % [["grass", "asphalt", "street"][g], kmh(), h.vf / h.spin, worst])
	new_(60); go(0.5, 0, 0, 1.0, false, 60.0); go(0.6, 0, 0, -1.0, false, 60.0); go(2.5, 0, 0, 0, false, 55.0)
	say(absf(h.spin) < 0.05 and worst < 25.0, "left, right at 60 km/h: it straightens out (tail %.0f deg)" % worst)
	new_(50, 0); go(1.0, 1.0, 0, 1.0); go(1.5, 1.0)
	say(worst < 35.0 and absf(h.spin) < 0.1, "gas and wheel on the grass: the tail %.0f deg, then straight" % worst)
	new_(45, 0); go(0.3, 0, 0, 1.0); var a := yaw; go(0.9, 0, 0, 1.0, true); var w := rad_to_deg(yaw - a); go(1.6, 0.6)
	say(w > 35.0 and absf(h.spin) < 0.4, "the handbrake on the grass: %.0f deg round in 0.9 s" % w)
	new_(0, 0); go(5.0, 0, 0, 0, false, -1.0, Vector2(0.1, 0.1)); say(pos.length() < 0.05, "it stands on a hill")
	new_(3, 0); go(3.0, 0.15, 0, 1.0); say(h.vf / h.spin < 5.5, "at a walk it turns in %.1f m" % (h.vf / h.spin))
